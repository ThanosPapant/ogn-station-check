#!/bin/bash
set -euo pipefail

INSTALL_DIR="/usr/local/lib/ogn-station-check"
BIN_PATH="/usr/local/bin/ogn-station-check"
CONFIG_PATH="/etc/ogn-station-check.conf"

if [[ $EUID -ne 0 ]]; then
    echo "Please run as root: sudo bash uninstall.sh"
    exit 1
fi

rm -f "$BIN_PATH"
rm -rf "$INSTALL_DIR"

echo "OGN Station Check program removed."

if [[ -f "$CONFIG_PATH" ]]; then
    echo "Configuration preserved at: $CONFIG_PATH"
    echo "Remove it manually only if you no longer need it."
fi
