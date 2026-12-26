#!/bin/bash
set -e

REPO_RAW_NE="https://raw.githubusercontent.com/Dealer-Dev/SCRIPT-DEALER-ADM/main/ne"
DSRAY_BIN="/usr/local/bin/dsray-server"
SERVICE_FILE="/etc/systemd/system/dsray-internal.service"
DB_FILE="/etc/dealer-adm/public_ports_dsray.db"

PUB_PORT="${1:-}"
BACKEND_HOST="${2:-127.0.0.1}"
BACKEND_PORT="${3:-22}"
INTERNAL_PORT="${4:-10085}"

mkdir -p /etc/dealer-adm /usr/local/bin
touch "$DB_FILE"

command -v python3 >/dev/null 2>&1 || {
    apt-get update -qq && apt-get install -y -qq python3
}

wget -q -O "$DSRAY_BIN" "${REPO_RAW_NE}/dsray-server.py"
sed -i 's/\r$//' "$DSRAY_BIN"
chmod +x "$DSRAY_BIN"

cat > "$SERVICE_FILE" << EOF
[Unit]
Description=DS-Ray Internal Engine
After=network.target

[Service]
Type=simple
User=root
ExecStart=/usr/bin/python3 -O ${DSRAY_BIN} --host 127.0.0.1 --port ${INTERNAL_PORT} --backend-host ${BACKEND_HOST} --backend-port ${BACKEND_PORT}
Restart=always
RestartSec=2
LimitNOFILE=1048576

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now dsray-internal >/dev/null 2>&1
systemctl restart dsray-internal >/dev/null 2>&1

if [ -n "$PUB_PORT" ]; then
    PUB_PORT=$(echo "$PUB_PORT" | tr -dc '0-9')
    if [ -n "$PUB_PORT" ]; then
        grep -qx "$PUB_PORT" "$DB_FILE" || echo "$PUB_PORT" >> "$DB_FILE"
        if declare -f activar_puerto_compartido >/dev/null 2>&1; then
            activar_puerto_compartido "dsray" "$PUB_PORT"
        else
            iptables -C INPUT -p tcp --dport "$PUB_PORT" -j ACCEPT 2>/dev/null || \
                iptables -I INPUT 1 -p tcp --dport "$PUB_PORT" -j ACCEPT 2>/dev/null
            command -v ufw >/dev/null 2>&1 && ufw allow "${PUB_PORT}/tcp" >/dev/null 2>&1 || true
        fi
    fi
fi

echo "[OK] DS-Ray instalado en 127.0.0.1:${INTERNAL_PORT}"
