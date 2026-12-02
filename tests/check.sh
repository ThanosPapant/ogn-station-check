#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

echo "Checking required files..."
for file in \
  ogn-station-check \
  ogn-common.sh \
  ogn-station-check.conf \
  install.sh \
  uninstall.sh \
  ogn-range-collector.py \
  ogn-station-check-range.service \
  ogn-station-check-range.timer \
  ogn-activity-collector.py \
  ogn-activity-report.py \
  ogn-activity-collector.service \
  ogn-activity-collector.timer
do
  test -f "$file"
done
echo "PASS: Required files"

echo "Checking Bash syntax..."
bash -n ogn-station-check
bash -n ogn-common.sh
bash -n install.sh
bash -n uninstall.sh
echo "PASS: Bash syntax"

echo "Checking configuration syntax..."
bash -n ogn-station-check.conf
for file in profiles/*.conf; do
  test -f "$file" || continue
  bash -n "$file"
done
echo "PASS: Configuration syntax"

echo "Checking Python syntax..."
python3 -m py_compile ogn-range-collector.py
python3 -m py_compile ogn-activity-collector.py
python3 -m py_compile ogn-activity-report.py
echo "PASS: Python syntax"

echo "Checking activity dashboard integration..."
grep -q "ogn-activity-report.py" ogn-station-check
grep -q "ogn-activity-collector.timer" install.sh
grep -q "ogn-activity-collector.timer" uninstall.sh
echo "PASS: Activity dashboard integration"

if command -v systemd-analyze >/dev/null 2>&1; then
  echo "Checking systemd unit files..."
  systemd-analyze verify \
    ogn-station-check-range.service \
    ogn-station-check-range.timer \
  ogn-activity-collector.service \
  ogn-activity-collector.timer
  echo "PASS: systemd unit files"
else
  echo "SKIP: systemd-analyze is not installed."
fi

echo "All repository checks passed."
