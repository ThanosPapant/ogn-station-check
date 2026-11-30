#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
echo "Checking required files..."
test -f ogn-station-check
test -f ogn-common.sh
test -f ogn-station-check.conf
echo "PASS: Required files"
echo "Checking Bash syntax..."
bash -n ogn-station-check
bash -n ogn-common.sh
echo "PASS: Bash syntax"
echo "Checking configuration syntax..."
bash -n ogn-station-check.conf
for file in profiles/*.conf; do
  test -f "$file" || continue
  bash -n "$file"
done
echo "PASS: Configuration syntax"
echo "All repository checks passed."
