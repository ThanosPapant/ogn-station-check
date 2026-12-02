#!/usr/bin/env python3

import json
import os
import re
import urllib.request
from datetime import datetime, timezone, timedelta
from zoneinfo import ZoneInfo

URL = "http://127.0.0.1:8083/aircraft-list.txt"
STATE_DIR = "/var/lib/ogn-station-check"
STATE_FILE = STATE_DIR + "/activity.json"
TZ = ZoneInfo("Europe/Athens")

HEADER_RE = re.compile(r"^([A-Z0-9]+)\s+\[")
POSITION_RE = re.compile(r"^(\d{6}):")
RANGE_RE = re.compile(r"\b(\d+(?:\.\d+)?)km\b")


def position_timestamp(hhmmss, now):
    hour = int(hhmmss[0:2])
    minute = int(hhmmss[2:4])
    second = int(hhmmss[4:6])

    candidates = []
    for offset in (-1, 0, 1):
        day = now.date() + timedelta(days=offset)
        dt = datetime(
            day.year, day.month, day.day,
            hour, minute, second,
            tzinfo=timezone.utc
        )
        candidates.append(dt)

    return min(candidates, key=lambda dt: abs((dt - now).total_seconds()))


def load_state(today):
    if os.path.exists(STATE_FILE):
        try:
            with open(STATE_FILE) as f:
                state = json.load(f)
            if state.get("date") == today:
                return state
        except (OSError, ValueError):
            pass

    return {
        "date": today,
        "recent_keys": {},
        "positions": [],
        "unique_aircraft": [],
        "aircraft_last_seen": {},
        "hour_counts": {},
        "last_aircraft": None,
        "last_timestamp": None
    }


def save_state(state):
    os.makedirs(STATE_DIR, exist_ok=True)
    temp = STATE_FILE + ".tmp"

    with open(temp, "w") as f:
        json.dump(state, f, indent=2)

    os.replace(temp, STATE_FILE)


def main():
    now = datetime.now(timezone.utc)
    now_epoch = int(now.timestamp())
    local_now = now.astimezone(TZ)
    today = local_now.strftime("%Y-%m-%d")

    request = urllib.request.Request(
        URL,
        headers={"User-Agent": "OGN-Activity-Collector/1.0"}
    )

    with urllib.request.urlopen(request, timeout=8) as response:
        content = response.read().decode("ascii", errors="replace")

    state = load_state(today)

    state["recent_keys"] = {
        key: ts for key, ts in state["recent_keys"].items()
        if now_epoch - ts <= 180
    }

    state["positions"] = [
        ts for ts in state["positions"]
        if now_epoch - ts <= 3600
    ]

    aircraft = set(state["unique_aircraft"])
    last_seen = state["aircraft_last_seen"]
    hour_counts = state["hour_counts"]

    current_aircraft = None
    new_positions = 0

    for line in content.splitlines():
        header = HEADER_RE.match(line)
        if header:
            current_aircraft = header.group(1)
            continue

        position = POSITION_RE.match(line)
        if not position or not current_aircraft:
            continue

        dt = position_timestamp(position.group(1), now)
        timestamp = int(dt.timestamp())
        age = now_epoch - timestamp

        if age < -30 or age > 180:
            continue

        key = f"{current_aircraft}|{timestamp}"

        if key in state["recent_keys"]:
            continue

        state["recent_keys"][key] = now_epoch

        local_dt = dt.astimezone(TZ)
        aircraft.add(current_aircraft)
        last_seen[current_aircraft] = max(
            timestamp,
            last_seen.get(current_aircraft, 0)
        )

        state["positions"].append(timestamp)

        if local_dt.strftime("%Y-%m-%d") == today:
            hour_key = local_dt.strftime("%Y-%m-%d %H")
            hour_counts[hour_key] = hour_counts.get(hour_key, 0) + 1

        if (
            state["last_timestamp"] is None
            or timestamp > state["last_timestamp"]
        ):
            state["last_timestamp"] = timestamp
            state["last_aircraft"] = current_aircraft

        new_positions += 1

    state["unique_aircraft"] = sorted(aircraft)
    state["aircraft_last_seen"] = last_seen
    state["hour_counts"] = hour_counts

    active = sum(
        1 for ts in last_seen.values()
        if now_epoch - ts <= 300
    )

    positions_hour = len(state["positions"])

    save_state(state)

    print("OGN ACTIVITY COLLECTOR")
    print("----------------------")
    print(f"New positions:       {new_positions}")
    print(f"Unique A/C today:    {len(aircraft)}")
    print(f"Active A/C:          {active}")
    print(f"Positions/h:         {positions_hour}")
    print(f"Last A/C seen:       {state['last_aircraft'] or 'N/A'}")
    last_message = (
        datetime.fromtimestamp(state["last_timestamp"], TZ).strftime("%H:%M:%S")
        if state["last_timestamp"] else "N/A"
    )
    print(f"Last message:        {last_message}")
    print("State saved:         " + STATE_FILE)


if __name__ == "__main__":
    main()
