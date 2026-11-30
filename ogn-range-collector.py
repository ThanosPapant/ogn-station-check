#!/usr/bin/env python3

import json
import os
import re
import tempfile
import urllib.request
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

DEFAULT_URL = "http://127.0.0.1:8083/aircraft-list-short.txt"
DEFAULT_STATE = "/var/lib/ogn-station-check/maximum-range.json"
TIMEZONE = ZoneInfo(os.environ.get("TZ", "Europe/Athens"))
MAX_AGE_SECONDS = 120

HEADER_RE = re.compile(
    r"^([A-Z0-9]+)\s+\[\s*(\d+)\s*/\s*(\d+)sec\]"
)
RANGE_RE = re.compile(r"\b(\d+(?:\.\d+)?)km\b")


def parse_aircraft_list(content):
    """Return fresh aircraft observations from aircraft-list-short.txt."""
    observations = []
    current_callsign = None
    current_age = None

    for line in content.splitlines():
        header = HEADER_RE.match(line)

        if header:
            current_callsign = header.group(1)
            current_age = max(int(header.group(2)), int(header.group(3)))
            continue

        if current_callsign is None or current_age is None:
            continue

        if current_age > MAX_AGE_SECONDS:
            continue

        match = RANGE_RE.search(line)
        if not match:
            continue

        distance = float(match.group(1))
        if distance <= 0:
            continue

        observations.append({
            "callsign": current_callsign,
            "distance_km": distance,
        })

    return observations


def load_state(path, today):
    try:
        state = json.loads(path.read_text(encoding="utf-8"))
        if state.get("date") == today:
            return state
    except (OSError, ValueError, TypeError):
        pass

    return {
        "date": today,
        "max_distance_km": None,
        "callsign": None,
        "time": None,
    }


def save_state(path, state):
    path.parent.mkdir(parents=True, exist_ok=True)

    fd, temporary = tempfile.mkstemp(
        prefix="maximum-range-",
        suffix=".tmp",
        dir=path.parent,
    )

    try:
        with os.fdopen(fd, "w", encoding="utf-8") as file:
            json.dump(state, file, indent=2)
            file.write("\n")
            file.flush()
            os.fsync(file.fileno())

        os.chmod(temporary, 0o644)
        os.replace(temporary, path)
    finally:
        try:
            os.unlink(temporary)
        except FileNotFoundError:
            pass


def main():
    url = os.environ.get("OGN_AIRCRAFT_LIST_URL", DEFAULT_URL)
    state_path = Path(os.environ.get("OGN_RANGE_STATE", DEFAULT_STATE))

    now = datetime.now(TIMEZONE)
    today = now.date().isoformat()

    request = urllib.request.Request(
        url,
        headers={"User-Agent": "OGN-Station-Check/1.0"},
    )

    try:
        with urllib.request.urlopen(request, timeout=5) as response:
            content = response.read().decode("utf-8", errors="replace")
    except Exception as error:
        print(f"Range collector: decoder list unavailable: {error}")
        return 1

    observations = parse_aircraft_list(content)
    state = load_state(state_path, today)

    best = max(
        observations,
        key=lambda item: item["distance_km"],
        default=None,
    )

    if best and (
        state["max_distance_km"] is None
        or best["distance_km"] > state["max_distance_km"]
    ):
        state.update({
            "max_distance_km": best["distance_km"],
            "callsign": best["callsign"],
            "time": now.strftime("%H:%M:%S"),
        })

    save_state(state_path, state)

    if state["max_distance_km"] is None:
        print(f"{today}: No aircraft range recorded yet.")
    else:
        print(
            f"{today}: {state['max_distance_km']:.1f} km "
            f"({state['callsign']} at {state['time']})"
        )

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
