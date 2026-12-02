#!/bin/bash
set -euo pipefail

REPO="ThanosPapant/ogn-station-check"
BRANCH="main"
BASE_URL="https://raw.githubusercontent.com/${REPO}/${BRANCH}"
INSTALL_DIR="/usr/local/lib/ogn-station-check"
BIN_PATH="/usr/local/bin/ogn-station-check"
CONFIG_PATH="/etc/ogn-station-check.conf"
SYSTEMD_DIR="/etc/systemd/system"
SERVICE_NAME="ogn-station-check-range.service"
TIMER_NAME="ogn-station-check-range.timer"
ACTIVITY_SERVICE="ogn-activity-collector.service"
ACTIVITY_TIMER="ogn-activity-collector.timer"

DRY_RUN=false
if [[ "${1:-}" == "--dry-run" ]]; then
    DRY_RUN=true
fi

if [[ "$(uname -s)" != "Linux" ]]; then
    echo "ERROR: Linux is required."
    exit 1
fi

PKG_MANAGER=""
for manager in apt-get dnf yum pacman zypper apk; do
    if command -v "$manager" >/dev/null 2>&1; then
        PKG_MANAGER="$manager"
        break
    fi
done

if [[ -z "$PKG_MANAGER" ]]; then
    echo "ERROR: No supported package manager found."
    exit 1
fi

echo "Package manager: $PKG_MANAGER"

if ! command -v systemctl >/dev/null 2>&1; then
    echo "ERROR: systemctl is required for automatic range collection."
    echo "No installation changes have been made."
    exit 1
fi

# Detect missing commands
MISSING_PACKAGES=()

command_missing() {
    ! command -v "$1" >/dev/null 2>&1
}

case "$PKG_MANAGER" in
    apt-get)
        command_missing curl && MISSING_PACKAGES+=(curl)
        command_missing pgrep && MISSING_PACKAGES+=(procps)
        command_missing lsusb && MISSING_PACKAGES+=(usbutils)
        command_missing ping && MISSING_PACKAGES+=(iputils-ping)
        command_missing python3 && MISSING_PACKAGES+=(python3)
        ;;
    dnf|yum)
        command_missing curl && MISSING_PACKAGES+=(curl)
        command_missing pgrep && MISSING_PACKAGES+=(procps-ng)
        command_missing lsusb && MISSING_PACKAGES+=(usbutils)
        command_missing ping && MISSING_PACKAGES+=(iputils)
        command_missing python3 && MISSING_PACKAGES+=(python3)
        ;;
    pacman)
        command_missing curl && MISSING_PACKAGES+=(curl)
        command_missing pgrep && MISSING_PACKAGES+=(procps)
        command_missing lsusb && MISSING_PACKAGES+=(usbutils)
        command_missing ping && MISSING_PACKAGES+=(iputils)
        command_missing python3 && MISSING_PACKAGES+=(python)
        ;;
    zypper)
        command_missing curl && MISSING_PACKAGES+=(curl)
        command_missing pgrep && MISSING_PACKAGES+=(procps)
        command_missing lsusb && MISSING_PACKAGES+=(usbutils)
        command_missing ping && MISSING_PACKAGES+=(iputils)
        command_missing python3 && MISSING_PACKAGES+=(python3)
        ;;
    apk)
        command_missing curl && MISSING_PACKAGES+=(curl)
        command_missing pgrep && MISSING_PACKAGES+=(procps)
        command_missing lsusb && MISSING_PACKAGES+=(usbutils)
        command_missing ping && MISSING_PACKAGES+=(iputils)
        command_missing python3 && MISSING_PACKAGES+=(python3)
        ;;
esac

if [[ ${#MISSING_PACKAGES[@]} -gt 0 ]]; then
    echo "Missing packages: ${MISSING_PACKAGES[*]}"
else
    echo "All required commands are already available."
fi

if $DRY_RUN; then
    echo
    echo "DRY RUN: No packages, files or system settings will be changed."
    [[ ${#MISSING_PACKAGES[@]} -gt 0 ]] && echo "Would install: ${MISSING_PACKAGES[*]}"
    echo "Would download OGN Station Check from GitHub."
    echo "Would install program to: $INSTALL_DIR"
    echo "Would download and install station profiles from profiles/manifest.txt."
    echo "Would create launcher: $BIN_PATH"
    echo "Would preserve existing configuration: $CONFIG_PATH"
    echo "Would install the independent range collector and systemd units."
    echo "Would enable and start the range timer automatically."
    echo "Would install and enable the activity collector (every 15 seconds)."
    exit 0
fi

if [[ $EUID -ne 0 ]]; then
    echo "ERROR: Run the installer with sudo."
    exit 1
fi

install_packages() {
    [[ ${#MISSING_PACKAGES[@]} -eq 0 ]] && return 0

    case "$PKG_MANAGER" in
        apt-get)
            apt-get update
            DEBIAN_FRONTEND=noninteractive apt-get install -y "${MISSING_PACKAGES[@]}"
            ;;
        dnf)
            dnf install -y "${MISSING_PACKAGES[@]}"
            ;;
        yum)
            yum install -y "${MISSING_PACKAGES[@]}"
            ;;
        pacman)
            pacman -Sy --noconfirm "${MISSING_PACKAGES[@]}"
            ;;
        zypper)
            zypper --non-inter install "${MISSING_PACKAGES[@]}"
            ;;
        apk)
            apk add "${MISSING_PACKAGES[@]}"
            ;;
    esac
}

install_packages

if ! command -v curl >/dev/null 2>&1; then
    echo "ERROR: curl is required to download the program."
    exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

download_file() {
    local file="$1"
    echo "Downloading $file..."
    mkdir -p "$(dirname "${TMP_DIR}/${file}")"
    curl -fsSL "${BASE_URL}/${file}" -o "${TMP_DIR}/${file}"
}

download_file "ogn-station-check"
download_file "ogn-common.sh"
download_file "ogn-station-check.conf"
download_file "ogn-range-collector.py"
download_file "ogn-station-check-range.service"
download_file "ogn-station-check-range.timer"
download_file "ogn-activity-collector.py"
download_file "ogn-activity-report.py"
download_file "ogn-activity-collector.service"
download_file "ogn-activity-collector.timer"

# Download all profiles listed in the repository manifest.
download_file "profiles/manifest.txt"
while IFS= read -r profile || [[ -n "$profile" ]]; do
    [[ -z "$profile" || "$profile" == \#* ]] && continue
    if [[ ! "$profile" =~ ^[a-z0-9_-]+\.conf$ ]]; then
        echo "ERROR: Invalid profile name in manifest: $profile"
        exit 1
    fi
    download_file "profiles/$profile"
done < "${TMP_DIR}/profiles/manifest.txt"

echo "Installing program..."
install -d "$INSTALL_DIR" "$INSTALL_DIR/profiles"
install -m 755 "${TMP_DIR}/ogn-station-check" "$INSTALL_DIR/ogn-station-check"
install -m 644 "${TMP_DIR}/ogn-common.sh" "$INSTALL_DIR/ogn-common.sh"
install -m 755 "${TMP_DIR}/ogn-range-collector.py" "$INSTALL_DIR/ogn-range-collector.py"
install -m 755 "${TMP_DIR}/ogn-activity-collector.py" "$INSTALL_DIR/ogn-activity-collector.py"
install -m 755 "${TMP_DIR}/ogn-activity-report.py" "$INSTALL_DIR/ogn-activity-report.py"
install -m 644 "${TMP_DIR}/profiles/manifest.txt" "$INSTALL_DIR/profiles/manifest.txt"
if compgen -G "${TMP_DIR}/profiles/*.conf" > /dev/null; then
    install -m 644 "${TMP_DIR}"/profiles/*.conf "$INSTALL_DIR/profiles/"
fi

echo "Installing collector systemd units..."
install -m 644 "${TMP_DIR}/ogn-station-check-range.service" "${SYSTEMD_DIR}/${SERVICE_NAME}"
install -m 644 "${TMP_DIR}/ogn-station-check-range.timer" "${SYSTEMD_DIR}/${TIMER_NAME}"
install -m 644 "${TMP_DIR}/ogn-activity-collector.service" "${SYSTEMD_DIR}/${ACTIVITY_SERVICE}"
install -m 644 "${TMP_DIR}/ogn-activity-collector.timer" "${SYSTEMD_DIR}/${ACTIVITY_TIMER}"

if [[ ! -e "$CONFIG_PATH" ]]; then
    install -m 644 "${TMP_DIR}/ogn-station-check.conf" "$CONFIG_PATH"
    echo "Created configuration: $CONFIG_PATH"
else
    echo "Existing configuration preserved."
fi

cat > "$BIN_PATH" <<'LAUNCHER'
#!/bin/bash
export OGN_STATION_CONFIG="/etc/ogn-station-check.conf"
unset CONFIG_FILE
exec /usr/local/lib/ogn-station-check/ogn-station-check "$@"
LAUNCHER

chmod 755 "$BIN_PATH"

echo
echo "OGN Station Check installed successfully."
echo "Run: ogn-station-check"
echo "Configuration: $CONFIG_PATH"

if command -v systemctl >/dev/null 2>&1; then
    systemctl daemon-reload
    systemctl enable --now "$TIMER_NAME"
    echo "Range collector timer enabled and started."
    echo "Collection interval: every 120 seconds."
    systemctl enable --now "$ACTIVITY_TIMER"
    echo "Activity collector timer enabled and started."
    echo "Activity collection interval: every 15 seconds."
fi
