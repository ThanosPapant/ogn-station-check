#!/usr/bin/env python3

import json
import os
import sys
import time
from datetime import datetime
from zoneinfo import ZoneInfo

STATE_DIR = "/var/lib/ogn-station-check"
ACTIVITY_FILE = STATE_DIR + "/activity.json"
RANGE_FILE = STATE_DIR + "/maximum-range.json"
TZ = ZoneInfo("Europe/Athens")

if sys.stdout.isatty():
    GREEN = "\033[92m"
    CYAN = "\033[96m"
    YELLOW = "\033[93m"
    RED = "\033[91m"
    RESET = "\033[0m"
    BOLD = "\033[1m"
else:
    GREEN = CYAN = YELLOW = RED = RESET = BOLD = ""


def read_json(path):
    try:
        with open(path) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def colored(value, color):
    return color + str(value) + RESET


def main():
    print()
    print("OGN ACTIVITY DASHBOARD")
    print("======================")
    print()
    print("Collecting aircraft activity data.")
    print("Please wait 15 seconds...")
    time.sleep(15)

    activity = read_json(ACTIVITY_FILE)
    maximum = read_json(RANGE_FILE)

    now = datetime.now(TZ)
    today = now.strftime("%Y-%m-%d")
    now_epoch = int(time.time())

    if activity.get("date") != today:
        activity = {}

    if maximum.get("date") != today:
        maximum = {}

    aircraft = activity.get("unique_aircraft", [])
    last_seen = activity.get("aircraft_last_seen", {})
    positions = activity.get("positions", [])
    hour_counts = activity.get("hour_counts", {})

    active = sum(
        1 for ts in last_seen.values()
        if 0 <= now_epoch - ts <= 300
    )

    positions_hour = sum(
        1 for ts in positions
        if 0 <= now_epoch - ts <= 3600
    )

    current_hour = now.strftime("%Y-%m-%d %H")
    completed_hours = {
        hour: count
        for hour, count in hour_counts.items()
        if hour < current_hour
    }
    peak_hour = max(
        completed_hours.items(),
        key=lambda item: item[1],
        default=None
    )

    last_aircraft = activity.get("last_aircraft") or "N/A"
    last_timestamp = activity.get("last_timestamp")

    if last_timestamp:
        last_message = datetime.fromtimestamp(
            last_timestamp, TZ
        ).strftime("%H:%M:%S")
    else:
        last_message = "N/A"

    max_range = maximum.get("max_distance_km")
    max_callsign = maximum.get("callsign") or "N/A"
    max_time = maximum.get("time") or "N/A"

    print()
    print("=" * 54)
    print(BOLD + "             OGN STATION ACTIVITY" + RESET)
    print("=" * 54)
    station_name = sys.argv[1] if len(sys.argv) > 1 else "OGN Station"
    print("Station:              " + station_name)
    print("Date:                 " + today)
    print("Report time:          " + now.strftime("%H:%M:%S"))
    print("-" * 54)

    print("Unique A/C Today:     " + colored(len(aircraft), GREEN))
    aircraft_timestamp = last_seen.get(last_aircraft)
    aircraft_time = (
        datetime.fromtimestamp(aircraft_timestamp, TZ).strftime("%H:%M:%S")
        if aircraft_timestamp else "N/A"
    )
    print("Last A/C Seen:        " + colored(
        f"{last_aircraft} ({aircraft_time})", CYAN
    ))
    print("Last Message Received:" + colored(" " + last_message, CYAN))
    print("Max Range Today:      " + colored(
        f"{max_range} km" if max_range is not None else "N/A",
        GREEN
    ))
    print("  A/C:                " + max_callsign)
    print("  Time:               " + max_time)
    print("Active A/C:           " + colored(active, GREEN))
    print("Positions/h:          " + colored(positions_hour, CYAN))

    if peak_hour:
        hour = datetime.strptime(
            peak_hour[0], "%Y-%m-%d %H"
        )
        hour_label = hour.strftime("%H:00") + "-" + \
                     f"{(hour.hour + 1) % 24:02d}:00"
        peak_text = f"{peak_hour[1]} ({hour_label})"
    else:
        peak_text = "N/A (no completed hour yet)"

    print("Peak Activity/h:      " + colored(peak_text, YELLOW))

    print("-" * 54)
    print("Active A/C = aircraft heard within the last 5 minutes.")
    print("Positions/h = received positions in the last 60 minutes.")
    print("=" * 54)
    print()


if __name__ == "__main__":
    main()
