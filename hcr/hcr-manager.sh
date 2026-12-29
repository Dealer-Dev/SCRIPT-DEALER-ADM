#!/usr/bin/env bash
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "Ejecuta como root." >&2; exit 1; }

HCR_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="/opt/dealer-hcr"
BIN_PATH="$BIN_DIR/hcr-server"
STATE_DIR="/etc/dealer-adm/hcr"
PORTS_DB="/etc/dealer-adm/public_ports_hcr.db"
MULTI_JSON="/etc/dealer-adm/multiport.json"
BACKEND_PORT="${HCR_BACKEND_PORT:-10095}"
HCR_URL="${HCR_BINARY_URL:-https://raw.githubusercontent.com/eddyme23/hrc-server/884d19e224a53b6ef8828d7f1bb204d9d7092a69/hcr-server}"
EXPECTED_SHA="${HCR_EXPECTED_SHA:-68a66ed49750965680315a60ce05260cdbb77c2b86b3a80938844cb4855fa085}"

mkdir -p "$STATE_DIR" /etc/dealer-adm
touch "$PORTS_DB"

write_unit() {
    local port="$1"
    local hcr_opts="$2"
    local bind_addr="${3:-}"
    local unit="/etc/systemd/system/dealer-hcr-${port}.service"
    local cap_lines
    local listen_arg

    if [[ -n "$bind_addr" ]]; then
        listen_arg="${bind_addr}:${port}"
    else
        listen_arg=":${port}"
    fi

    if [[ -z "$bind_addr" ]] && (( 10#$port < 1024 )); then
        cap_lines=$'CapabilityBoundingSet=CAP_NET_BIND_SERVICE\nAmbientCapabilities=CAP_NET_BIND_SERVICE'
    else
        cap_lines=$'NoNewPrivileges=true\nCapabilityBoundingSet=\nAmbientCapabilities='
    fi

    cat > "$unit" <<EOF
[Unit]
Description=Dealer HCR SSH transport (port ${port})
Wants=network-online.target
After=network-online.target ssh.service sshd.service
StartLimitIntervalSec=60
StartLimitBurst=3

[Service]
Type=exec
User=root
WorkingDirectory=${BIN_DIR}
ExecStart=${BIN_PATH} --listen ${listen_arg} --target 127.0.0.1:22 --transport plain ${hcr_opts}
Restart=on-failure
RestartSec=5s
TimeoutStopSec=15s
UMask=0077
${cap_lines}
PrivateTmp=true
PrivateDevices=true
ProtectSystem=strict
ProtectHome=read-only
ProtectControlGroups=true
RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX
RestrictNamespaces=true
ReadOnlyPaths=${BIN_DIR}
LimitNOFILE=4096
LimitCORE=0
TasksMax=512
MemoryMax=384M
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF
    chmod 644 "$unit"
    systemd-analyze verify "$unit" >/dev/null 2>&1 || true
    systemctl daemon-reload
    systemctl enable --now "dealer-hcr-${port}.service"
}

install_binary() {
    [[ $(uname -s) == Linux && $(uname -m) == x86_64 ]] || { echo "Se requiere Linux x86_64." >&2; exit 1; }
    local tmp_dir
    tmp_dir=$(mktemp -d)
    trap 'rm -rf -- "$tmp_dir"' RETURN

    curl -fsSL --connect-timeout 10 --max-time 120 --retry 2 -o "$tmp_dir/hcr-server" "$HCR_URL"
    local actual_sha
    actual_sha=$(sha256sum -- "$tmp_dir/hcr-server" | awk '{print $1}')
    [[ "$actual_sha" == "$EXPECTED_SHA" ]] || { echo "Checksum SHA-256 no coincide." >&2; exit 1; }

    install -d -o root -g root -m 700 "$BIN_DIR"
    install -o root -g root -m 755 "$tmp_dir/hcr-server" "$BIN_PATH"
    "$BIN_PATH" -version || true
}

sync_multiport_hcr_backend() {
    local target_backend="127.0.0.1:${BACKEND_PORT}"
    if [[ -f "$MULTI_JSON" ]]; then
        python3 - "$MULTI_JSON" "$target_backend" <<'PYEOF' 2>/dev/null || true
import json, sys
path, backend = sys.argv[1], sys.argv[2]
try:
    with open(path, "r") as f:
        data = json.load(f)
    if isinstance(data, dict) and data.get("hcr") != backend:
        data["hcr"] = backend
        with open(path, "w") as f:
            json.dump(data, f, indent=2)
except Exception:
    pass
PYEOF
    fi
}

ensure_backend() {
    local hcr_opts="$1"
    sync_multiport_hcr_backend
    if ! systemctl is-active --quiet "dealer-hcr-${BACKEND_PORT}.service" 2>/dev/null; then
        write_unit "$BACKEND_PORT" "$hcr_opts" "127.0.0.1"
    fi
}

is_shared_port_active() {
    local port="$1"
    systemctl is-active --quiet "dealer-multi-${port}.service" 2>/dev/null && return 0
    if declare -f activar_puerto_compartido >/dev/null 2>&1; then
        return 0
    fi
    return 1
}

cmd="${1:-menu}"
case "$cmd" in
    install-bin)
        install_binary
        sync_multiport_hcr_backend
        ;;
    install)
        [[ -n "${2:-}" ]] || { echo "Indica un puerto: $0 install <puerto>" >&2; exit 1; }
        port="$2"
        frame="${HCR_MAX_DOWNLOAD_FRAME:-6144}"
        poll="${HCR_DOWNLOAD_POLL_TIMEOUT:-8s}"
        [[ "$port" =~ ^[0-9]{1,5}$ ]] && (( 10#$port >= 1 && 10#$port <= 65535 )) || { echo "Puerto inválido." >&2; exit 1; }
        [[ -x "$BIN_PATH" ]] || install_binary
        hcr_opts=$(HCR_MAX_DOWNLOAD_FRAME="$frame" HCR_DOWNLOAD_POLL_TIMEOUT="$poll" python3 "$HCR_DIR/hcr-settings.py" --binary "$BIN_PATH")

        if [[ "$port" == "$BACKEND_PORT" ]]; then
            write_unit "$port" "$hcr_opts" "127.0.0.1"
            sync_multiport_hcr_backend
        elif is_shared_port_active "$port"; then
            ensure_backend "$hcr_opts"
            systemctl disable --now "dealer-hcr-${port}.service" 2>/dev/null || true
            rm -f "/etc/systemd/system/dealer-hcr-${port}.service"
            systemctl daemon-reload
            grep -qx "$port" "$PORTS_DB" || echo "$port" >> "$PORTS_DB"
            if declare -f activar_puerto_compartido >/dev/null 2>&1; then
                activar_puerto_compartido "hcr" "$port"
            fi
        else
            ensure_backend "$hcr_opts"
            grep -qx "$port" "$PORTS_DB" || echo "$port" >> "$PORTS_DB"
            if declare -f activar_puerto_compartido >/dev/null 2>&1; then
                activar_puerto_compartido "hcr" "$port"
            else
                write_unit "$port" "$hcr_opts"
            fi
        fi

        printf 'HCR_PORT=%s\nHCR_BACKEND_PORT=%s\nHCR_MAX_DOWNLOAD_FRAME=%s\nHCR_DOWNLOAD_POLL_TIMEOUT=%s\n' "$port" "$BACKEND_PORT" "$frame" "$poll" > "$STATE_DIR/hcr.env"
        chmod 600 "$STATE_DIR/hcr.env"
        ;;
    remove-port)
        port="${2:-}"
        [[ -n "$port" ]] || exit 1
        systemctl disable --now "dealer-hcr-${port}.service" 2>/dev/null || true
        rm -f "/etc/systemd/system/dealer-hcr-${port}.service"
        systemctl daemon-reload
        sed -i "/^${port}\$/d" "$PORTS_DB"
        if declare -f eliminar_puerto_compartido >/dev/null 2>&1; then
            eliminar_puerto_compartido "hcr" "$port"
        fi
        ;;
    audit)
        bash "$HCR_DIR/hcr-audit.sh"
        ;;
    uninstall)
        if [[ -s "$PORTS_DB" ]]; then
            while read -r p; do
                [[ -n "$p" ]] && "$0" remove-port "$p"
            done < "$PORTS_DB"
        fi
        systemctl disable --now "dealer-hcr-${BACKEND_PORT}.service" 2>/dev/null || true
        rm -f "/etc/systemd/system/dealer-hcr-${BACKEND_PORT}.service"
        systemctl daemon-reload
        rm -rf "$BIN_DIR" "$STATE_DIR"
        ;;
    menu|*)
        echo "Uso: $0 {install-bin|install <puerto>|remove-port <puerto>|audit|uninstall}"
        ;;
esac
