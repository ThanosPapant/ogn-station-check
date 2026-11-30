# OGN Station Check

A lightweight Bash health-check utility for Open Glider Network (OGN) receiver stations.

## Features
- Automatic detection of common RTLSDR-OGN installations.
- Optional station-specific configuration profiles.
- System health and OGN process checks.
- SDR USB and status-page checks.
- APRS, internet and FlightBook connectivity checks.
- USB kernel-event and aircraft reception statistics.

## Safety
This utility is designed for read-only health checks. It does not change receiver configuration or restart OGN services.

## Tests
Run the repository checks with: `bash tests/check.sh`
