#!/bin/bash
# OGN Station Check - Shared Functions

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

CONFIG_FILE_OVERRIDE="${CONFIG_FILE:-}"
CONFIG_FILE="${CONFIG_FILE_OVERRIDE:-${OGN_STATION_CONFIG:-$SCRIPT_DIR/ogn-station-check.conf}}"

load_config() {
    # Configuration files must be trusted shell configuration files.
    if [[ -r "$CONFIG_FILE" ]]; then
        source "$CONFIG_FILE"
    fi

    # An explicitly supplied CONFIG_FILE takes precedence.
    [[ -n "$CONFIG_FILE_OVERRIDE" ]] && return 0

    # Automatically load a profile matching the OGN station callsign.
    local detected_dir callsign profile_name profile_file

    detected_dir="${OGN_DIR:-$(detect_ogn_dir 2>/dev/null || true)}"
    [[ -n "$detected_dir" ]] || return 0

    callsign=$(detect_station_name "$detected_dir/Template.conf" 2>/dev/null || true)
    [[ -n "$callsign" ]] || return 0

    profile_name=$(printf '%s' "$callsign" |
        tr '[:upper:]' '[:lower:]' |
        sed 's/[^a-z0-9_-]//g')

    [[ -n "$profile_name" ]] || return 0

    profile_file="$SCRIPT_DIR/profiles/${profile_name}.conf"

    if [[ -r "$profile_file" ]]; then
        source "$profile_file"
    fi
}

detect_ogn_dir() {
    local candidate pid detected dir
    if [[ -n "${OGN_DIR:-}" && -f "$OGN_DIR/Template.conf" ]]; then
        printf '%s\n' "$OGN_DIR"
        return 0
    fi

    if command -v pgrep >/dev/null 2>&1 && command -v readlink >/dev/null 2>&1; then
        pid=$(pgrep -xo "${OGN_RF_PROCESS:-ogn-rf}" 2>/dev/null || true)
        if [[ -n "$pid" ]]; then
            detected=$(readlink -f "/proc/$pid/cwd" 2>/dev/null || true)
            if [[ -n "$detected" && -f "$detected/Template.conf" ]]; then
                printf '%s\n' "$detected"
                return 0
            fi
        fi
    fi

    shopt -s nullglob
    for candidate in /home/*/rtlsdr-ogn* /home/*/*/rtlsdr-ogn* \
                     /usr/local/rtlsdr-ogn* /opt/rtlsdr-ogn*; do
        if [[ -f "$candidate/Template.conf" ]]; then
            printf '%s\n' "$candidate"
            shopt -u nullglob
            return 0
        fi
    done
    shopt -u nullglob
    return 1
}

detect_http_port() {
    local config="$1"
    [[ -r "$config" ]] || return 1
    awk '
        /^[[:space:]]*HTTP[[:space:]]*:/ { in_http=1; next }
        in_http && /^[[:space:]]*}/ { exit }
        in_http && /Port[[:space:]]*=/ {
            sub(/#.*/, "")
            if (match($0, /[0-9]+/)) {
                print substr($0, RSTART, RLENGTH)
                exit
            }
        }
    ' "$config"
}

detect_station_name() {
    local config="$1"
    [[ -r "$config" ]] || return 1
    sed -nE 's/^[[:space:]]*Call[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' \
        "$config" | head -n1
}

detect_ogn_service() {
    command -v systemctl >/dev/null 2>&1 || return 1
    local service
    for service in rtlsdr-ogn.service ogn.service; do
        if systemctl list-unit-files --type=service --no-legend 2>/dev/null |
            awk '{print $1}' | grep -Fxq "$service"; then
            printf '%s\n' "$service"
            return 0
        fi
    done
    systemctl list-unit-files --type=service --no-legend 2>/dev/null |
        awk '{print $1}' |
        grep -Ei 'ogn.*\.service$' |
        grep -Eiv '^flight(lgo|log).*\.service$' |
        head -n1
}

detect_flightlog_service() {
    command -v systemctl >/dev/null 2>&1 || return 1
    systemctl list-unit-files --type=service --no-legend 2>/dev/null |
        awk '{print $1}' |
        grep -Ei '^flight(lgo|log).*\.service$' |
        head -n1
}

detect_settings() {
    OGN_RF_PROCESS="${OGN_RF_PROCESS:-ogn-rf}"
    OGN_DECODER_PROCESS="${OGN_DECODER_PROCESS:-ogn-decode}"

    local detected_dir port
    detected_dir=$(detect_ogn_dir 2>/dev/null || true)
    if [[ -n "$detected_dir" ]]; then
        OGN_DIR="${OGN_DIR:-$detected_dir}"
        if [[ -r "$OGN_DIR/Template.conf" ]]; then
            port=$(detect_http_port "$OGN_DIR/Template.conf" 2>/dev/null || true)
            if [[ "$port" =~ ^[0-9]+$ ]] && (( port > 0 && port < 65535 )); then
                RF_STATUS_URL="${RF_STATUS_URL:-http://127.0.0.1:$port/}"
                DECODER_STATUS_URL="${DECODER_STATUS_URL:-http://127.0.0.1:$((port + 1))/}"
            fi
            STATION_NAME="${STATION_NAME:-$(detect_station_name "$OGN_DIR/Template.conf" 2>/dev/null || true)}"
        fi
    fi

    OGN_SERVICE="${OGN_SERVICE:-$(detect_ogn_service 2>/dev/null || true)}"
    FLIGHTLOG_SERVICE="${FLIGHTLOG_SERVICE:-$(detect_flightlog_service 2>/dev/null || true)}"
    STATION_NAME="${STATION_NAME:-OGN Station}"
    RF_STATUS_URL="${RF_STATUS_URL:-}"
    DECODER_STATUS_URL="${DECODER_STATUS_URL:-}"
}

ogn_process_running() {
    command -v pgrep >/dev/null 2>&1 || return 2
    pgrep -x "$1" >/dev/null 2>&1
}

status_page_available() {
    local url="$1"
    [[ -n "$url" ]] || return 1
    command -v curl >/dev/null 2>&1 || return 2
    curl -fsS --max-time 10 "$url" >/dev/null 2>&1
}
