#!/bin/bash
set -euo pipefail

INSTALL_DIR="/usr/local/lib/ogn-station-check"
BIN_PATH="/usr/local/bin/ogn-station-check"
CONFIG_PATH="/etc/ogn-station-check.conf"
SERVICE_NAME="ogn-station-check-range.service"
TIMER_NAME="ogn-station-check-range.timer"

if [[ $EUID -ne 0 ]]; then
    echo "Please run as root: sudo bash uninstall.sh"
    exit 1
fi

if command -v systemctl >/dev/null 2>&1; then
    systemctl disable --now "$TIMER_NAME" 2>/dev/null || true
    systemctl stop "$SERVICE_NAME" 2>/dev/null || true
fi

rm -f "/etc/systemd/system/$TIMER_NAME"
rm -f "/etc/systemd/system/$SERVICE_NAME"

if command -v systemctl >/dev/null 2>&1; then
    systemctl daemon-reload
fi

rm -f "$BIN_PATH"
rm -rf "$INSTALL_DIR"

echo "OGN Station Check program and its range collector units removed."
echo "Range history preserved at: /var/lib/ogn-station-check/"

if [[ -f "$CONFIG_PATH" ]]; then
    echo "Configuration preserved at: $CONFIG_PATH"
    echo "Remove it manually only if you no longer need it."
fi
