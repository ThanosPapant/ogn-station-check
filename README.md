# OGN Station Check

A universal, configurable health-check tool for Open Glider Network (OGN) receiver stations.

OGN Station Check is a lightweight Bash utility designed to help station operators monitor the health and operation of their OGN receiver systems. The project aims to support different Linux computers, OGN station configurations and SDR hardware, without being tied to a particular airfield, station callsign or USB dongle. It automatically detects common installation settings wherever possible and allows manual configuration when automatic detection is not available.

Project repository: https://github.com/ThanosPapant/ogn-station-check

## 1. Main Features

**System Monitoring**
- CPU usage.
- Available RAM.
- Disk space.
- CPU temperature.
- System uptime.
- Raspberry Pi power and throttling status, where supported.

**OGN Receiver Monitoring**
- RF receiver process status.
- OGN decoder process status.
- SDR USB device detection.
- RF and decoder status-page availability.
- OGN system service status.
- RF noise and timestamp jitter, when available.

**Network Monitoring**
- APRS server connection status.
- Internet connectivity.
- Optional FlightBook website availability.
- Decoder connection information.

**Aircraft Reception**
- Aircraft received during the last minute.
- Aircraft received during the last hour.
- Aircraft received during the last 12 hours.
- Positions received during the last minute.
- Daily maximum aircraft reception range.
- Aircraft callsign and time of maximum reception.
- Automatic range collection every two minutes.
- Daily reset at midnight (Europe/Athens).

**Aircraft Activity Dashboard**

The integrated dashboard provides seven additional statistics: Unique A/C Today, Last A/C Seen, Last Message Received, Max Range Today, Active A/C, Positions/h and Peak Activity/h. Activity data is collected automatically every 15 seconds by an independent background service. The dashboard appears automatically when running `ogn-station-check`.

Active A/C counts aircraft heard within the previous five minutes. Positions/h counts distinct position records received during the previous rolling 60 minutes. Peak Activity/h shows the highest number of positions recorded in a completed clock hour; the current incomplete hour is excluded.

**USB Hardware Diagnostics**
- Recent USB device resets.
- USB disconnections.
- Common USB kernel errors.
- Historical USB events from the system journal.

## 2. Universal Design and Hardware Compatibility

OGN Station Check is designed to be station-independent and hardware-flexible. It is not designed exclusively for EdessaGR or for one particular Raspberry Pi installation.

The checker can be configured for different:
- OGN station names and callsigns.
- Linux computers and architectures.
- OGN installation directories.
- Process and service names.
- RF and decoder status-page addresses.
- USB SDR device identifiers.

It can identify common SDR USB descriptions, including:
- RTL-SDR / RTL2832U
- Airspy
- HackRF
- LimeSDR
- SDRplay

A specific USB vendor/product ID can also be configured manually.

**Important compatibility information:**
- The project is intended for Linux systems running Bash. It is not currently a native Windows or macOS application.
- The current implementation uses common RTLSDR-OGN installation conventions for automatic discovery, including Template.conf and the standard OGN receiver processes. Other receiver software or installation layouts may require configuration changes or additional development.
- Recognising an SDR USB device does not mean that the checker itself provides drivers or receiver support. The underlying OGN receiver software must support the hardware.
- The current version has been tested on a Raspberry Pi 3 B+ running Debian GNU/Linux 13 (ARM64) with RTLSDR-OGN. Compatibility with other distributions, computers and SDR devices is a project goal and requires further testing.

## 3. Automatic Detection
Where possible, OGN Station Check automatically discovers:
- The OGN installation directory.
- The RF status-page port.
- The decoder status-page address.
- The station name from Template.conf.
- Common OGN systemd service names.
- The standard RF and decoder process names.

The checker searches common installation locations and can inspect the working directory of a running OGN RF process. Automatic detection is best-effort. If your installation uses a different layout, the configuration file can override the detected values.

## 4. Installation and First Run
OGN Station Check includes an installer for supported Linux distributions.

**Requirements**
- Linux with Bash and systemd.
- Python 3.9 or newer (used by the maximum-range collector).
- sudo/root privileges for installation.
- Internet access to download the project files.

**Optional dry run**
Preview the installation without installing packages or changing files:
```bash
curl -fsSL https://raw.githubusercontent.com/ThanosPapant/ogn-station-check/main/install.sh | sudo bash -s -- --dry-run
```

**Install**

Run:
```bash
curl -fsSL https://raw.githubusercontent.com/ThanosPapant/ogn-station-check/main/install.sh | sudo bash
```

The installer detects a supported package manager and checks for required commands. It installs only missing packages from its supported dependency list.

The installer also installs two independent background collectors and their systemd services and timers. It automatically enables and starts both timers.

The maximum-range collector reads the local decoder aircraft list every 120 seconds and stores its daily maximum in `/var/lib/ogn-station-check/maximum-range.json`. Its service is `ogn-station-check-range.service` and its timer is `ogn-station-check-range.timer`.

The activity collector reads the local decoder aircraft list every 15 seconds and stores its statistics in `/var/lib/ogn-station-check/activity.json`. Its service is `ogn-activity-collector.service` and its timer is `ogn-activity-collector.timer`.

Both collectors operate independently in the background. They read the local decoder status page and do not change, restart or interfere with the OGN receiver.

The daily maximum resets according to the Europe/Athens local date. The collector reads the decoder's local status page only; it does not change or restart the OGN receiver.

**Installation locations:**
- Program files: /usr/local/lib/ogn-station-check/
- Command: /usr/local/bin/ogn-station-check
- Configuration: /etc/ogn-station-check.conf

An existing configuration file is preserved.

**Run the checker**

After installation, run:
```bash
ogn-station-check
```

Root privileges are not normally required to run the checks. Some information may be unavailable depending on system permissions.

**Manual / development use**

To run the scripts without installing them:
```bash
git clone https://github.com/ThanosPapant/ogn-station-check.git
cd ogn-station-check
chmod +x ogn-station-check
./ogn-station-check
```

Keep ogn-station-check, ogn-common.sh and ogn-station-check.conf together in the same directory.

**Maximum range collection**

The collector samples the decoder's current aircraft list every two minutes. It records the greatest range found during those samples, together with the aircraft callsign and observation time. Because this is periodic sampling, a short reception that begins and ends between two samples may not be recorded. The displayed value is therefore the maximum observed by the collector, not a guarantee of the maximum range of every received packet.

The daily record uses the Raspberry Pi's Europe/Athens local date and is reset automatically when a new local day is detected.

**Activity statistics**

The activity collector identifies position records by aircraft callsign and timestamp to avoid counting duplicates. The rolling Positions/h figure covers the previous 60 minutes. Peak Activity/h is calculated from completed clock hours only; the current partial hour is excluded. Active A/C uses a five-minute reception window.

The activity dashboard waits 15 seconds before displaying its report, allowing the background collector to gather recent data. On a first installation, historical daily statistics build up over time.

## 5. Configuration
The configuration file depends on how you run the checker:
- Installed version: /etc/ogn-station-check.conf
- Manual / development version: ogn-station-check.conf in the project directory

The installer creates /etc/ogn-station-check.conf only if it does not already exist. Re-running the installer to upgrade the program preserves the existing configuration.

The configuration is designed to be generic. Leave values empty when you want the checker to attempt automatic detection.

| Setting | Description |
|---|---|
| STATION_NAME | Station display name |
| OGN_DIR | OGN installation directory |
| RF_STATUS_URL | RF status-page URL |
| DECODER_STATUS_URL | Decoder status-page address |
| OGN_SERVICE | OGN systemd service name |
| OGN_RF_PROCESS | RF receiver process name |
| OGN_DECODER_PROCESS | Decoder process name |
| FLIGHTLOG_SERVICE | Optional FlightLog service name |
| SDR_USB_ID | SDR USB vendor/product ID |
| FLIGHTBOOK_URL | Optional FlightBook website URL |

For example, an SDR USB identifier can be specified as:
```bash
SDR_USB_ID="0bda:2838"
```

**Using a Separate Configuration File**
You can create a separate configuration file for each station.
Run the checker with:
```bash
CONFIG_FILE="$HOME/ogn-station.conf" ./ogn-station-check
```
This allows the same program to be used on multiple OGN stations with different settings.
Configuration files are loaded as Bash shell files. Only use configuration files you trust.

## 6. Optional Check Switches
Some checks can be enabled or disabled through the configuration file. Use "true" to enable a check and "false" to disable it.

| Configuration switch | Default | Function |
|---|---|---|
| APRS_CHECK_ENABLED | "true" | Enables or disables APRS connection checks |
| USB_CHECK_ENABLED | "true" | Enables or disables USB kernel-event monitoring |
| AIRCRAFT_CHECK_ENABLED | "true" | Enables or disables aircraft and position reception statistics |

**Example:**
```bash
APRS_CHECK_ENABLED="true"
USB_CHECK_ENABLED="false"
AIRCRAFT_CHECK_ENABLED="true"
```

These are configuration switches, not command-line options. Installation and uninstallation are handled by the separate install.sh and uninstall.sh scripts.

## 7. Dependencies
The checker uses Bash and standard Linux command-line utilities.
The following optional tools provide additional information:

| Tool | Purpose |
|---|---|
| curl | Status pages, APRS data and website checks |
| pgrep | OGN process detection |
| lsusb | SDR USB identification |
| systemctl | System service monitoring |
| journalctl | USB kernel-event history |
| ping | Internet connectivity |
| vcgencmd | Raspberry Pi temperature and throttling information |

If an optional tool is unavailable, the corresponding check may report INFO or N/A.
Some standard utilities such as awk, grep, sed, df and free are also expected on a typical Linux installation.
The installer checks for curl, pgrep, lsusb and ping, and installs their corresponding packages only when the commands are missing. Other tools, such as systemctl, journalctl and vcgencmd, are used when available.

## 8. Understanding the Results

**STATUS LEGEND**
- 🟢 OK = Everything operating normally
- 🔵 INFO = Informational status / No action required
- 🟡 CHECK = Attention required / Check when possible
- 🔴 FAIL = Problem detected / Immediate attention

The report uses four status indicators:
- OK — The check succeeded.
- FAIL — A required process or configured device check failed.
- CHECK — A warning or condition requires attention.
- INFO — Information is unavailable, unsupported, not configured or disabled.

A zero aircraft count does not necessarily mean that the receiver is faulty. It may simply mean that no aircraft were received during the selected time window.

Likewise, unavailable status-page data is reported as unavailable rather than being presented as a false zero value.

## 9. Safety and Operation
OGN Station Check is designed as a read-only diagnostic tool.

It does not:
- Modify OGN receiver configuration.
- Edit Template.conf.
- Install or remove SDR drivers.
- Start, stop or restart OGN services.
- Change network or firewall settings.
- Change radio or receiver settings.

It reads system information, checks running processes and services, queries status pages and reads available system logs.

## 10. Updating and Uninstalling

**Updating**

To install the latest version from the main branch, run the installer command again:
```bash
curl -fsSL https://raw.githubusercontent.com/ThanosPapant/ogn-station-check/main/install.sh | sudo bash
```

The installer replaces the program files and preserves an existing /etc/ogn-station-check.conf.
**Uninstalling**

Download and run the uninstaller:
```bash
curl -fsSL https://raw.githubusercontent.com/ThanosPapant/ogn-station-check/main/uninstall.sh -o /tmp/ogn-station-check-uninstall.sh
sudo bash /tmp/ogn-station-check-uninstall.sh
```

The uninstaller disables and removes the range collector timer and service, then removes the installed command and program directory. It deliberately preserves /etc/ogn-station-check.conf and the recorded range data in /var/lib/ogn-station-check/. Remove those manually only if you no longer need them.

The installer and uninstaller do not install, remove, stop or reconfigure the OGN receiver software itself.

## 11. Tests

To run the repository's basic checks:
```bash
bash tests/check.sh
```

The tests verify required files, Bash syntax, configuration syntax, Python syntax, activity dashboard integration and (when available) systemd unit-file syntax.
They are not a complete integration test for every Linux distribution, OGN receiver implementation or SDR device.

## 12. Contributing

Contributions and compatibility reports are welcome.

If you test OGN Station Check on another system, please share:
- Linux distribution and version.
- Computer model and CPU architecture.
- OGN receiver software and version.
- SDR model and USB identifier.
- Relevant configuration settings.
- Checker output and any error messages.

Please remove private information before publishing logs or configuration files.

The long-term goal is to make OGN Station Check a reliable, widely reusable diagnostic tool for the OGN community.

## 13. License

Released under the MIT License. See LICENSE.
