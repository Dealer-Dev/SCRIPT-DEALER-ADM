#!/bin/bash
# ═══════════════════════════════════════════════════════
#   SCRIPT DEALER ADM — Gestor de Servicios VPN
#   by Dealer • @DealerServices235
#   Ubuntu 20/22/24/25 & Debian 10/11/12+
# ═══════════════════════════════════════════════════════

SCRIPT_VERSION="1.4"
R='\033[0;31m'
G='\033[0;32m'
Y='\033[1;33m'
C='\033[0;96m'
W='\033[1;97m'
B='\033[0;34m'
P='\033[0;35m'
NC='\033[0m'
BOLD='\033[1m'
NEON='\033[1;92m'
DIM='\033[2;37m'
LINE='◆━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━◆'
LINE2='◇─────────────────────────────────────────────◇'

DIR_SCRIPTS="/etc/dealer-adm"
DIR_SERVICES="/etc/systemd/system"
DIR_BHTTP="/etc/dealer-adm/bhttp"
BHTTP_BIN="/usr/local/bin/bhttp-server"
CONFIG_BHTTP_DB="$DIR_BHTTP/ports.db"
HCR_REPO_BASE="https://raw.githubusercontent.com/Dealer-Dev/SCRIPT-DEALER-ADM/main/hcr"
HCR_MODULE_DIR="/etc/dealer-adm/hcr-module"
CONFIG_HCR_DB="/etc/dealer-adm/public_ports_hcr.db"
mkdir -p "$HCR_MODULE_DIR"
touch "$CONFIG_HCR_DB"

# Crear directorios del sistema y otorgar permisos full
mkdir -p $DIR_SCRIPTS
mkdir -p $DIR_SCRIPTS/userDIR
mkdir -p $DIR_SCRIPTS/resellers
mkdir -p $DIR_SCRIPTS/scripts
mkdir -p $DIR_BHTTP
mkdir -p $DIR_HCR
touch $CONFIG_BHTTP_DB
touch $CONFIG_HCR_DB

chmod -R 777 $DIR_SCRIPTS

wget -qO /etc/dealer-adm/scripts/zivpn_manager.sh \
"https://raw.githubusercontent.com/Dealer-Dev/SCRIPT-DEALER-ADM/main/scripts/zivpn_manager.sh" >/dev/null 2>&1

chmod +x /etc/dealer-adm/scripts/zivpn_manager.sh 2>/dev/null

# Cargar funciones de ZIVPN en silencio sin imprimir mensajes al iniciar
[ -f /etc/dealer-adm/scripts/zivpn_manager.sh ] && source /etc/dealer-adm/scripts/zivpn_manager.sh >/dev/null 2>&1

# ==========================================
# CONFIGURAR CHECKUSER Y BANNER PAM OFICIAL
# ==========================================
cat > /etc/dealer-adm/checkuser.sh << 'EOF'
#!/bin/bash
USR="$PAM_USER"
FILE=$(grep -l "^usuario: $USR$" /etc/dealer-adm/userDIR/* 2>/dev/null | head -1)
[ -z "$FILE" ] && exit 0

NOMBRE=$(grep '^nombre:' "$FILE" | cut -d' ' -f2-)
EXP=$(grep '^fecha:' "$FILE" | awk '{print $2}')
EXP_SHOW=$(date -d "$EXP" +%d-%m-%Y 2>/dev/null)
[ -z "$EXP_SHOW" ] && EXP_SHOW="$EXP"

cat > /etc/dealer-adm/banner.txt << BANNER
&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<font color="#0095b6"><br>❒════════════════════════❒</font><br>
&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<font color="#FF8000"><b>Usuario: </b></font>
<font color="#FFD700">$NOMBRE</font><br>
&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;<font color="#ff00ff"><b>Expira: </b></font>
<font color="#ff0000">$EXP_SHOW</font><br><font color="#0095b6">❒══════</font><font color="#00ff00"> Script Dealer Adm </font><font color="#0095b6">══════❒</font>
BANNER
exit 0
EOF

chmod +x /etc/dealer-adm/checkuser.sh
touch /etc/dealer-adm/banner.txt

if ! grep -q "Dealer CheckUser" /etc/pam.d/sshd; then
cat >> /etc/pam.d/sshd << 'EOF'

# Dealer CheckUser
auth optional pam_exec.so /etc/dealer-adm/checkuser.sh
auth optional pam_echo.so file=/etc/dealer-adm/banner.txt
EOF
fi

# ==========================================
# CREAR HERRAMIENTA PUENTE DE SINCRONIZACIÓN HYSTERIA
# ==========================================
cat > /etc/dealer-adm/scripts/sync_hysteria.sh << 'EOF'
#!/bin/bash

USER="$1"
PASS="$2"

[ -z "$USER" ] || [ -z "$PASS" ] && exit 1
[ ! -f /etc/hysteria/config.json ] && exit 0

python3 -c "
import json, os

p = '/etc/hysteria/config.json'
u = '$USER'
pwd = '$PASS'

if os.path.exists(p):
    try:
        with open(p, 'r') as f:
            c = json.load(f)
        
        auth = c.get('auth', {})
        cfg = auth.get('config', [])
        if not isinstance(cfg, list):
            cfg = []
            
        entry = f'{u}:{pwd}'
        if entry not in cfg:
            cfg.append(entry)
            c['auth'] = {'mode': 'passwords', 'config': cfg}
            with open(p, 'w') as f:
                json.dump(c, f, indent=2)
    except Exception:
        pass
"

systemctl restart hysteria-server >/dev/null 2>&1
EOF

chmod +x /etc/dealer-adm/scripts/sync_hysteria.sh
chmod 777 /etc/dealer-adm/scripts/sync_hysteria.sh

chmod 777 /etc/hysteria/config.json 2>/dev/null
if ! grep -q "sync_hysteria.sh" /etc/sudoers; then
    echo "www-data ALL=(ALL) NOPASSWD: /etc/dealer-adm/scripts/sync_hysteria.sh" >> /etc/sudoers
    echo "www-data ALL=(ALL) NOPASSWD: /bin/systemctl restart hysteria-server" >> /etc/sudoers
    echo "www-data ALL=(ALL) NOPASSWD: /usr/bin/systemctl restart hysteria-server" >> /etc/sudoers
fi

# Desactivar restricciones PAM de contraseña
sed -i 's/pam_unix.so obscure/pam_unix.so/' /etc/pam.d/common-password 2>/dev/null
sed -i 's/use_authtok //' /etc/pam.d/common-password 2>/dev/null
sed -i '/pam_pwquality/d' /etc/pam.d/common-password 2>/dev/null
sed -i '/pam_cracklib/d' /etc/pam.d/common-password 2>/dev/null

# Configurar UFW si esta activo
if command -v ufw > /dev/null 2>&1 && ufw status | grep -q "Status: active"; then
    ufw allow 22/tcp > /dev/null 2>&1
    ufw allow 80/tcp > /dev/null 2>&1
    ufw allow 443/tcp > /dev/null 2>&1
    ufw allow 8080/tcp > /dev/null 2>&1
    ufw allow 8388/tcp > /dev/null 2>&1
    ufw allow 8388/udp > /dev/null 2>&1
    ufw allow 7200/tcp > /dev/null 2>&1
    ufw allow 7300/tcp > /dev/null 2>&1
    ufw allow 5667/udp > /dev/null 2>&1
    ufw allow 36712/udp > /dev/null 2>&1
    ufw allow 90/tcp > /dev/null 2>&1
    ufw reload > /dev/null 2>&1
fi

# ==========================================
# CONFIGURACIÓN GLOBAL DE RED UDP
# ==========================================
configurar_red_udp_global() {
    if ! command -v netfilter-persistent &>/dev/null; then
        echo "iptables-persistent iptables-persistent/autosave_v4 boolean true" | debconf-set-selections 2>/dev/null
        echo "iptables-persistent iptables-persistent/autosave_v6 boolean true" | debconf-set-selections 2>/dev/null
        DEBIAN_FRONTEND=noninteractive apt-get install -y -qq iptables-persistent netfilter-persistent >/dev/null 2>&1
    fi

    iptables -t nat -F PREROUTING 2>/dev/null
    iptables -t nat -A PREROUTING -p udp --dport 6000:19999 -j REDIRECT --to-port 5667 2>/dev/null

    if command -v netfilter-persistent &>/dev/null; then
        netfilter-persistent save >/dev/null 2>&1
    elif [ -d /etc/iptables ]; then
        iptables-save > /etc/iptables/rules.v4 2>/dev/null
    fi

    if command -v ufw &>/dev/null && ufw status | grep -q "Status: active"; then
        ufw allow 5667/udp >/dev/null 2>&1
        ufw allow 6000:19999/udp >/dev/null 2>&1
        ufw allow 36712/udp >/dev/null 2>&1
        ufw allow 8443/udp >/dev/null 2>&1
        ufw allow 5300/udp >/dev/null 2>&1
        ufw reload >/dev/null 2>&1
    fi
}

configurar_red_udp_global

# ==============================================================================
# GESTION DE PUERTOS COMPARTIDOS (MULTI-PROTOCOLO)
# ==============================================================================
activar_puerto_compartido() {
    local PROTO="$1"
    local PPORT
    PPORT=$(echo "$2" | tr -dc '0-9')
    [ -z "$PPORT" ] && return 1

    local DB_PROTO="/etc/dealer-adm/public_ports_${PROTO}.db"
    mkdir -p /etc/dealer-adm
    touch "$DB_PROTO"
    sed -i '/^[[:space:]]*$/d' "$DB_PROTO"
    grep -qx "${PPORT}" "$DB_PROTO" || echo "${PPORT}" >> "$DB_PROTO"

    if [ "$PROTO" = "hcr" ]; then
        for other_db in /etc/dealer-adm/public_ports_bhttp.db /etc/dealer-adm/public_ports_ws.db; do
            if [ -f "$other_db" ]; then
                sed -i "/^${PPORT}\$/d" "$other_db"
            fi
        done
    fi

    systemctl stop "bhttp-${PPORT}" "hcr-${PPORT}" "dealer-hcr-${PPORT}" "ws-proxy-${PPORT}" "dsray-${PPORT}" 2>/dev/null || true
    systemctl disable "bhttp-${PPORT}" "hcr-${PPORT}" "dealer-hcr-${PPORT}" "ws-proxy-${PPORT}" "dsray-${PPORT}" 2>/dev/null || true
    rm -f "/etc/systemd/system/dealer-hcr-${PPORT}.service"

    cat > "/etc/systemd/system/dealer-multi-${PPORT}.service" << EOF
[Unit]
Description=Dealer Multi-Protocol Router Port ${PPORT}
After=network.target

[Service]
Type=simple
User=root
ExecStart=/usr/bin/python3 -O /usr/local/bin/dealer-router --port ${PPORT}
Restart=always
RestartSec=2
LimitNOFILE=1048576

[Install]
WantedBy=multi-user.target
EOF

    iptables -C INPUT -p tcp --dport "${PPORT}" -j ACCEPT 2>/dev/null || \
    iptables -I INPUT 1 -p tcp --dport "${PPORT}" -j ACCEPT 2>/dev/null
    if command -v ufw >/dev/null 2>&1 && ufw status | grep -q "Status: active"; then
        ufw allow "${PPORT}/tcp" >/dev/null 2>&1 || true
    fi

    systemctl daemon-reload
    systemctl enable "dealer-multi-${PPORT}" >/dev/null 2>&1
    systemctl restart "dealer-multi-${PPORT}" >/dev/null 2>&1

    touch /etc/dealer-adm/multiport_ports.db
    grep -qx "${PPORT}" /etc/dealer-adm/multiport_ports.db || echo "${PPORT}" >> /etc/dealer-adm/multiport_ports.db
}

# ======================================================================
#   MOTOR MULTIPUERTO INVISIBLE (PERMITE COMPARTIR CUALQUIER PUERTO)
# ======================================================================
instalar_multipuerto_auto() {
    export DEBIAN_FRONTEND=noninteractive

    if ! command -v python3 >/dev/null 2>&1 || ! command -v ss >/dev/null 2>&1; then
        apt-get update -qq >/dev/null 2>&1 || true
        apt-get install -y -qq python3 iproute2 iptables net-tools >/dev/null 2>&1 || true
    fi

    mkdir -p /etc/dealer-adm /etc/systemd/system /usr/local/bin
    touch /etc/dealer-adm/multiport_ports.db /etc/dealer-adm/public_ports_dsray.db /etc/dealer-adm/public_ports_hcr.db

    cat > /usr/local/bin/dealer-router << 'PYEOF'
#!/usr/bin/env python3
import argparse
import json
import os
import select
import socket
import threading

CONFIG_FILE = "/etc/dealer-adm/multiport.json"
PROTO_DB_MAP = {
    "bhttp": "/etc/dealer-adm/public_ports_bhttp.db",
    "hcr": "/etc/dealer-adm/public_ports_hcr.db",
    "dsray": "/etc/dealer-adm/public_ports_dsray.db",
    "v2ray": "/etc/dealer-adm/public_ports_v2ray.db",
    "ws": "/etc/dealer-adm/public_ports_ws.db",
}

DEFAULT_ROUTES = {
    "bhttp": "127.0.0.1:10090",
    "hcr": "127.0.0.1:10095",
    "dsray": "127.0.0.1:10085",
    "ws": "127.0.0.1:10081",
    "v2ray": "127.0.0.1:10080",
    "v2ray_path": "/v2ray",
    "ssh": "127.0.0.1:22",
}

def load_routes():
    if os.path.exists(CONFIG_FILE):
        try:
            with open(CONFIG_FILE, "r") as f:
                data = json.load(f)
                merged = DEFAULT_ROUTES.copy()
                if isinstance(data, dict):
                    merged.update({k: v for k, v in data.items() if v})
                return merged
        except Exception:
            pass
    return DEFAULT_ROUTES.copy()

def parse_host_port(addr_str: str) -> tuple:
    host, port = addr_str.rsplit(":", 1)
    return host, int(port)

def port_in_db(db_path: str, port: int) -> bool:
    if not os.path.exists(db_path):
        return False
    try:
        with open(db_path, "r") as f:
            ports = {line.strip() for line in f if line.strip().isdigit()}
        return str(port) in ports
    except Exception:
        return False

def detect_target(peek_data: bytes, routes: dict, local_port: int) -> tuple:
    header_lower = peek_data.lower() if peek_data else b""

    is_dsray_port = port_in_db(PROTO_DB_MAP["dsray"], local_port)
    is_hcr_port = port_in_db(PROTO_DB_MAP["hcr"], local_port)
    is_ws_port = port_in_db(PROTO_DB_MAP["ws"], local_port)
    is_bhttp_port = port_in_db(PROTO_DB_MAP["bhttp"], local_port)

    # 1. SSH directo
    if peek_data.startswith(b"SSH-"):
        return parse_host_port(routes["ssh"])

    # 2. V2Ray por path
    v2_path = routes.get("v2ray_path", "/v2ray").encode("utf-8", errors="ignore").lower()
    if v2_path and v2_path in header_lower:
        return parse_host_port(routes["v2ray"])

    # 3. Firma explícita DS-Ray
    if (
        b"upgrade: dsray" in header_lower
        or b"x-dsray" in header_lower
        or b"dsray" in header_lower
    ):
        return parse_host_port(routes["dsray"])

    # 4. Firma explícita HCR (antes que BHTTP para no robar handshakes en puertos compartidos)
    if (
        b"hcr" in header_lower
        or b"x-hcr" in header_lower
        or b"upgrade: hcr" in header_lower
        or b"proxy-connection:" in header_lower
    ):
        return parse_host_port(routes["hcr"])

    # 5. Firma explícita BHTTP (nunca en puerto exclusivo HCR/WS/DS-Ray)
    if peek_data and not is_hcr_port and not is_ws_port and not is_dsray_port and (
        b"bhttp" in header_lower
        or b"bhp1" in header_lower
        or (peek_data[0] in (0, 1, 2, 3, 4) and is_bhttp_port)
    ):
        return parse_host_port(routes["bhttp"])

    # 6. Puerto exclusivo HCR
    if is_hcr_port and not is_ws_port and not is_bhttp_port:
        return parse_host_port(routes["hcr"])

    # 7. Puerto exclusivo DS-Ray
    if is_dsray_port and not is_ws_port and not is_bhttp_port and not is_hcr_port:
        return parse_host_port(routes["dsray"])

    # 8. HTTP / WebSocket por puerto registrado
    http_verbs = (
        b"upgrade: websocket", b"x-real-host", b"get ", b"connect ",
        b"post ", b"head ", b"put ", b"options "
    )
    if any(v in header_lower for v in http_verbs):
        if is_ws_port:
            return parse_host_port(routes["ws"])
        if is_hcr_port and not is_bhttp_port:
            return parse_host_port(routes["hcr"])
        if is_dsray_port:
            return parse_host_port(routes["dsray"])

    return parse_host_port(routes["ssh"])

def pipe(client: socket.socket, target: socket.socket):
    sockets = [client, target]
    try:
        while True:
            r, _, _ = select.select(sockets, [], [], 180)
            if not r:
                break
            for s in r:
                data = s.recv(65536)
                if not data:
                    return
                if s is client:
                    target.sendall(data)
                else:
                    client.sendall(data)
    except Exception:
        pass
    finally:
        for s in (client, target):
            try: s.close()
            except Exception: pass

def handle_connection(client: socket.socket, local_port: int):
    try:
        client.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        client.settimeout(5.0)
        peek_data = client.recv(2048, socket.MSG_PEEK)
        client.settimeout(None)

        routes = load_routes()
        t_host, t_port = detect_target(peek_data, routes, local_port)

        target = socket.create_connection((t_host, t_port), timeout=5.0)
        target.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        target.settimeout(None)

        pipe(client, target)
    except Exception:
        try: client.close()
        except Exception: pass

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, required=True)
    args = parser.parse_args()

    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("0.0.0.0", args.port))
    srv.listen(4096)
    while True:
        try:
            conn, _ = srv.accept()
            threading.Thread(
                target=handle_connection,
                args=(conn, args.port),
                daemon=True,
            ).start()
        except Exception:
            pass

if __name__ == "__main__":
    main()
PYEOF

    sed -i 's/\r$//' /usr/local/bin/dealer-router
    chmod +x /usr/local/bin/dealer-router

    if [ ! -f /etc/dealer-adm/multiport.json ]; then
        cat > /etc/dealer-adm/multiport.json << 'EOF'
{
  "bhttp": "127.0.0.1:10090",
  "hcr": "127.0.0.1:10095",
  "dsray": "127.0.0.1:10085",
  "ws": "127.0.0.1:10081",
  "v2ray": "127.0.0.1:10080",
  "v2ray_path": "/v2ray",
  "ssh": "127.0.0.1:22"
}
EOF
    else
        python3 - << 'PYEOF' 2>/dev/null || true
import json
p = "/etc/dealer-adm/multiport.json"
try:
    with open(p, "r") as f:
        d = json.load(f)
    if isinstance(d, dict):
        changed = False
        defaults = {
            "bhttp": "127.0.0.1:10090",
            "hcr": "127.0.0.1:10095",
            "dsray": "127.0.0.1:10085",
            "ws": "127.0.0.1:10081",
            "v2ray": "127.0.0.1:10080",
            "v2ray_path": "/v2ray",
            "ssh": "127.0.0.1:22",
        }
        for k, v in defaults.items():
            if k not in d or (k == "hcr" and d.get(k) == "127.0.0.1:8880"):
                d[k] = v
                changed = True
        if changed:
            with open(p, "w") as f:
                json.dump(d, f, indent=2)
except Exception:
    pass
PYEOF
    fi
}

# ══════════════════════════════════════════
# VERIFICACION DE LICENCIA DEALER
# ══════════════════════════════════════════
if [ ! -f /etc/dealer-adm/.licensed ]; then

    mkdir -p /etc/dealer-adm

    clear
    echo -e "\033[1;92m"
    figlet -f small "Script Dealer" 2>/dev/null || echo "Script Dealer"
    echo -e "\033[0m"

    echo -e "\033[1;92m◆━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━◆\033[0m"
    echo -e "  \033[1;97m SCRIPT DEALER ADM ${Y}v${SCRIPT_VERSION}${NC}\033[0m"
    echo -e "\033[1;92m◆━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━◆\033[0m"
    echo ""
    echo -e "  \033[1;33m A continuación ingresa tu Key\033[0m"
    echo -e "  \033[2;37m   Obtén tu KEY con @DealerServices235\033[0m"
    echo -e "\033[1;92m◆━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━◆\033[0m"

    read -p "  Ingresa tu KEY: " INPUT_KEY
    echo -e "\033[1;92m◆━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━◆\033[0m"

    command -v curl >/dev/null 2>&1 || apt-get install -y -qq curl >/dev/null 2>&1

    echo -e "  \033[0;36m[*] Verificando key...\033[0m"
    echo -e "\033[1;92m◆━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━◆\033[0m"
    API_URL="https://dealerbotgenkeys.mcmilton235.workers.dev/validate"

    RESPONSE=$(curl -s --max-time 15 "$API_URL?key=$INPUT_KEY&client=vps")
    OWNER=$(echo "$RESPONSE" | grep -oP '"owner":"\K[^"]+')
    [ -z "$OWNER" ] && OWNER="Desconocido"

    VALID=$(echo "$RESPONSE" | grep -o '"valid":true')

    if [[ "$VALID" == '"valid":true' ]]; then
        echo "$INPUT_KEY" > /etc/dealer-adm/.licensed
        echo "$OWNER" > /etc/dealer-adm/reseller

        echo -e "  \033[0;32m Key válida [OK]\033[0m"
        echo -e "\033[1;92m◆━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━◆\033[0m"
        sleep 2
    else
        if echo "$RESPONSE" | grep -q '"expired"'; then
            MSG="[!] Key expirada [!]"
        elif echo "$RESPONSE" | grep -q '"used"'; then
            MSG="[!] Key ya usada [!]"
        elif echo "$RESPONSE" | grep -q '"not_found"'; then
            MSG="[X] La key no existe [X]"
        else
            MSG="[X] Error de validación [X]"
        fi
        echo -e "  \033[0;31m$MSG\033[0m"
        echo -e "\033[1;92m◆━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━◆\033[0m"
        sleep 3
        exit 1
    fi
fi

touch ~/.hushlogin 2>/dev/null
chmod -x /etc/update-motd.d/* 2>/dev/null
> /etc/motd 2>/dev/null

if [ -d /etc/letsencrypt ]; then
    chmod 755 /etc/letsencrypt/live/ /etc/letsencrypt/archive/ 2>/dev/null
    find /etc/letsencrypt -name "*.pem" -exec chmod 644 {} \; 2>/dev/null
fi

if [ ! -f /etc/dealer-adm/server_name ]; then
    mkdir -p /etc/dealer-adm
    apt-get install -y -qq figlet > /dev/null 2>&1
    echo -e "\033[1;33mEscribe el nombre para el servidor\033[0m"
    read -p "Nombre: " INSTALL_NAME
    INSTALL_NAME=${INSTALL_NAME:-"Dealer"}
    echo "$INSTALL_NAME" > /etc/dealer-adm/server_name
    echo "$(date +%d-%m-%Y)" > /etc/dealer-adm/install_date
fi

cat > /etc/profile.d/sshfree-motd.sh << 'MOTDSCRIPT'
#!/bin/bash
PURPLE='\033[0;35m' CYAN='\033[0;36m' GREEN='\033[0;32m'
YELLOW='\033[1;33m' WHITE='\033[1;37m' NC='\033[0m'
INSTALL_DATE=$(cat /etc/dealer-adm/install_date 2>/dev/null || echo "N/A")
SRV_NAME=$(cat /etc/dealer-adm/server_name 2>/dev/null || echo "Dealer")
CURRENT_DATE=$(date +%d-%m-%Y)
CURRENT_TIME=$(date +%H:%M:%S)
UPTIME=$(uptime -p | sed 's/up //')
RAM_FREE=$(free -h | awk '/^Mem:/{print $4}')
echo -e "${GREEN}"
figlet -f small "$SRV_NAME" 2>/dev/null || echo "  $SRV_NAME"
echo -e "${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "  ${YELLOW}SERVIDOR INSTALADO EL${NC}    : ${WHITE}$INSTALL_DATE${NC}"
echo -e "  ${YELLOW}FECHA/HORA ACTUAL${NC}        : ${WHITE}$CURRENT_DATE - $CURRENT_TIME${NC}"
echo -e "  ${YELLOW}NOMBRE DEL SERVIDOR${NC}      : ${WHITE}$(hostname)${NC}"
echo -e "  ${YELLOW}TIEMPO EN LINEA${NC}          : ${WHITE}$UPTIME${NC}"
echo -e "  ${YELLOW}MEMORIA RAM LIBRE${NC}        : ${WHITE}$RAM_FREE${NC}"
echo -e "  ${YELLOW}CREADOR DEL SCRIPT${NC}       : ${GREEN}@DealerServices235 𓃹${NC}"
echo -e "  ${GREEN}BIENVENIDO DE NUEVO!${NC}"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "  Escribe ${YELLOW}menu${NC} para ver el menú"
echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
MOTDSCRIPT
chmod +x /etc/profile.d/sshfree-motd.sh
[ -f /etc/motd ] && > /etc/motd

banner() {
    clear
    SRV_NAME=$(cat /etc/dealer-adm/server_name 2>/dev/null || echo "Dealer")
    RESELLER=$(cat /etc/dealer-adm/reseller 2>/dev/null)
    [ -z "$RESELLER" ] && RESELLER="Desconocido"
    echo -e "${NEON}"
    figlet -f small "$SRV_NAME" 2>/dev/null || echo "  $SRV_NAME"
    echo -e "${NC}"
    echo -e "${NEON}◆━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━◆${NC}"
    echo -e "                ${NEON}SCRIPT DEALER ADM${NC} 𓃹"
    echo -e "${NEON}◆━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━◆${NC}"
    echo -e "  Key por: ${Y}$RESELLER   ${NC}"
}
sep() { echo -e "${NEON}${LINE}${NC}"; }
sep2() { echo -e "${DIM}${LINE2}${NC}"; }

status_service() {
    systemctl is-active --quiet "$1" 2>/dev/null && echo -e "${NEON}◆ ON ${NC}" || echo -e "${R}◇ OFF${NC}"
}

status_port() {
    ss -${2:-t}lnp 2>/dev/null | grep -q ":${1} " && echo -e "${NEON}◆ ON ${NC}" || echo -e "${R}◇ OFF${NC}"
}

toggle_automenu() {
    if [ -f /etc/dealer-adm/automenu ]; then
        rm -f /etc/dealer-adm/automenu
        rm -f /etc/profile.d/dealer-automenu.sh
        sed -i '/dealer-automenu/d' /root/.bashrc 2>/dev/null
        echo -e "\n  ${R}Auto Menú desactivado [OFF]${NC}"
    else
        mkdir -p /etc/dealer-adm
        touch /etc/dealer-adm/automenu
        cat > /etc/profile.d/dealer-automenu.sh << 'EOF'
#!/bin/bash
if [ -f /etc/dealer-adm/automenu ] && [ -t 1 ] && [ -z "$DEALER_MENU_ACTIVE" ]; then
    export DEALER_MENU_ACTIVE=1
    [ -f /usr/local/bin/menu ] && /usr/local/bin/menu
fi
EOF
        chmod +x /etc/profile.d/dealer-automenu.sh
        if ! grep -q "dealer-automenu" /root/.bashrc 2>/dev/null; then
            echo '[ -f /etc/profile.d/dealer-automenu.sh ] && . /etc/profile.d/dealer-automenu.sh # dealer-automenu' >> /root/.bashrc
        fi
        echo -e "\n  ${G}Auto Menú activado [ON]${NC}"
    fi
    sleep 1.5
}

# ══════════════════════════════════════════════════════════════════════
#   MÓDULO BHTTPTUNNEL (DEALER VPN - PUERTO INTERNO INVISIBLE 10090)
# ══════════════════════════════════════════════════════════════════════

DIR_BHTTP="/usr/local/bin"
BHTTP_BIN="$DIR_BHTTP/bhttp-server"
DIR_SERVICES="/etc/systemd/system"
CONFIG_BHTTP_DB="/etc/dealer-adm/public_ports_bhttp.db"

W="\033[1;97m"
G="\033[0;32m"
R="\033[0;31m"
Y="\033[0;33m"
C="\033[0;36m"
NC="\033[0m"

bhttp_abrir_firewall() {
    local PORT="$1"
    [ -z "$PORT" ] && return
    iptables -C INPUT -p tcp --dport "$PORT" -j ACCEPT 2>/dev/null || \
    iptables -I INPUT 1 -p tcp --dport "$PORT" -j ACCEPT 2>/dev/null
    if command -v ufw >/dev/null 2>&1; then
        ufw allow "${PORT}/tcp" >/dev/null 2>&1 || true
    fi
}

bhttp_optimizar_kernel() {
    modprobe tcp_bbr 2>/dev/null
    mkdir -p /etc/modules-load.d
    grep -q "^tcp_bbr" /etc/modules-load.d/bbr.conf 2>/dev/null || echo "tcp_bbr" > /etc/modules-load.d/bbr.conf 2>/dev/null

    cat > /etc/sysctl.d/99-bhttp.conf << 'EOF'
net.ipv4.ip_forward = 1
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
net.core.somaxconn = 65535
net.core.netdev_max_backlog = 65535
net.ipv4.tcp_max_syn_backlog = 65535
net.ipv4.tcp_slow_start_after_idle = 0
net.ipv4.tcp_notsent_lowat = 16384
net.core.rmem_max = 67108864
net.core.wmem_max = 67108864
net.ipv4.tcp_rmem = 4096 87380 33554432
net.ipv4.tcp_wmem = 4096 65536 33554432
net.ipv4.tcp_window_scaling = 1
net.ipv4.tcp_timestamps = 1
net.ipv4.tcp_sack = 1
net.ipv4.tcp_dsack = 1
net.ipv4.tcp_fack = 1
net.ipv4.tcp_fin_timeout = 15
net.ipv4.tcp_tw_reuse = 1
fs.file-max = 1048576
EOF
    sysctl --system >/dev/null 2>&1

    iptables -C FORWARD -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu 2>/dev/null || \
    iptables -A FORWARD -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu 2>/dev/null

    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq python3 python3-pam net-tools >/dev/null 2>&1

    if [ -f /etc/ssh/sshd_config ]; then
        sed -i 's/\r$//' /etc/ssh/sshd_config
        sed -i 's/^[[:space:]]*#\?[[:space:]]*AllowTcpForwarding.*/AllowTcpForwarding yes/' /etc/ssh/sshd_config
        sed -i 's/^[[:space:]]*#\?[[:space:]]*GatewayPorts.*/GatewayPorts yes/' /etc/ssh/sshd_config
        sed -i 's/^[[:space:]]*#\?[[:space:]]*UseDNS.*/UseDNS no/' /etc/ssh/sshd_config
        grep -q "^AllowTcpForwarding yes" /etc/ssh/sshd_config || echo "AllowTcpForwarding yes" >> /etc/ssh/sshd_config
        grep -q "^UseDNS no" /etc/ssh/sshd_config || echo "UseDNS no" >> /etc/ssh/sshd_config
        grep -q "^MaxStartups" /etc/ssh/sshd_config && sed -i 's/^MaxStartups.*/MaxStartups 100:30:200/' /etc/ssh/sshd_config || echo "MaxStartups 100:30:200" >> /etc/ssh/sshd_config

        if ! grep -q "Compatibilidad para TrileadSSH2Java" /etc/ssh/sshd_config; then
            cat >> /etc/ssh/sshd_config << 'EOF'

# Compatibilidad para TrileadSSH2Java_213 (DEALER VPN)
HostKeyAlgorithms +ssh-rsa,ssh-dss
PubkeyAcceptedKeyTypes +ssh-rsa,ssh-dss
KexAlgorithms +diffie-hellman-group1-sha1,diffie-hellman-group14-sha1,diffie-hellman-group-exchange-sha1,diffie-hellman-group-exchange-sha256
Ciphers +aes128-cbc,3des-cbc,aes128-ctr,aes192-ctr,aes256-ctr
EOF
        fi

        systemctl restart ssh 2>/dev/null || systemctl restart sshd 2>/dev/null || service ssh restart 2>/dev/null || true
    fi
}

bhttp_instalar_binario() {
    clear
    echo -e "${Y}INSTALAR MOTOR BHTTP (DEALER VPN)${NC}\n"
    read -p "Digita el puerto público para BHTTP (ej. 80, 90, 8080): " PUB_PORT
    PUB_PORT=$(echo "$PUB_PORT" | tr -dc '0-9')
    [ -z "$PUB_PORT" ] && return

    echo -e "\n${C}Optimizando kernel e instalando motor BHTTP...${NC}"
    bhttp_optimizar_kernel

    mkdir -p "$DIR_BHTTP"
    touch "$CONFIG_BHTTP_DB"

    cat > "$BHTTP_BIN" << 'PYEOF'
#!/usr/bin/env python3
"""BHTTP - concurrent HTTP-upgrade relay for SSH.
Full Engine adaptation for multi-port systemd services.
"""

import socket
import struct
import hashlib
import threading
import time
import logging
import ipaddress
import argparse
from dataclasses import dataclass, field
from typing import Optional, Dict, Tuple

CONFIG = {
    "server": {
        "virtual_subnet_cidr": "10.10.0.0/16",
        "auth": {"system": True}
    },
    "proxy": {
        "target": {"host": "127.0.0.1", "port": 22},
    },
    "tls": {
        "certificate": "/etc/ssl/certs/bhttp.crt",
        "private_key": "/etc/ssl/private/bhttp.key",
    },
}

logging.basicConfig(
    format="%(asctime)s %(levelname)s [%(name)s] %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
    level=logging.INFO,
)
log = logging.getLogger("BHTTP")

MODE_PROBE    = 0
MODE_UPLOAD   = 1
MODE_DOWNLOAD = 2
MODE_BATCH    = 3
MODE_ACK      = 4

STATUS_OK     = 0
STATUS_ERR    = 1
STATUS_DATA   = 2

HEADER_SIZE = 29
SESSIONS_LOCK = threading.Lock()

def bhttp_crypt(data: bytes, sid: bytes, mode: int, seq: int, isr: bool) -> bytes:
    if not data:
        return b""
    out = bytearray(len(data))
    sb = bytearray(26)
    sb[0:16] = sid[:16]
    sb[16] = mode & 0xFF
    struct.pack_into(">Q", sb, 17, seq)
    sb[25] = 1 if isr else 0
    o = i = 0
    while o < len(data):
        k = hashlib.sha256(bytes(sb) + struct.pack(">I", i)).digest()
        n = min(32, len(data) - o)
        for j in range(n):
            out[o + j] = data[o + j] ^ k[j]
        o += n
        i += 1
    return bytes(out)

class IPPool:
    def __init__(self, cidr: str):
        self.network = ipaddress.ip_network(cidr, strict=False)
        self.hosts = iter(self.network.hosts())
        next(self.hosts)
        self.assigned: Dict[str, str] = {}
        self.lock = threading.Lock()

    def assign(self, sid_hex: str) -> Optional[str]:
        with self.lock:
            if sid_hex in self.assigned:
                return self.assigned[sid_hex]
            try:
                ip = str(next(self.hosts))
                self.assigned[sid_hex] = ip
                return ip
            except StopIteration:
                return None

    def release(self, sid_hex: str):
        with self.lock:
            self.assigned.pop(sid_hex, None)

@dataclass
class Session:
    sid: bytes
    target: Optional[socket.socket] = None
    target_started: bool = False
    target_eof: bool = False
    target_error: str = ""
    banner_delivered: bool = False
    download_buffer: bytearray = field(default_factory=bytearray)
    upload_pending: Dict[int, bytes] = field(default_factory=dict)
    upload_next_seq: int = 0
    first_upload_logged: bool = False
    lock: threading.RLock = field(default_factory=threading.RLock)
    download_next_seq: int = 0
    download_acked_seq: int = -1
    download_closed: bool = False
    download_frames: Dict[int, bytes] = field(default_factory=dict)
    download_order_lock: threading.Lock = field(default_factory=threading.Lock)
    download_order: threading.Condition = field(init=False)
    ready: threading.Condition = field(init=False)
    last_seen: float = field(default_factory=time.time)

    def __post_init__(self):
        self.ready = threading.Condition(self.lock)
        self.download_order = threading.Condition(self.download_order_lock)

    def acknowledge_download(self, seq: int):
        with self.download_order:
            if seq <= self.download_acked_seq:
                return
            self.download_acked_seq = seq
            stale = [number for number in self.download_frames if number <= seq]
            for number in stale:
                self.download_frames.pop(number, None)

    def open_target(self, host: str, port: int) -> bool:
        with self.lock:
            if self.target is not None:
                return True
            if self.target_started:
                return not self.target_error
            self.target_started = True

        try:
            target = socket.create_connection((host, port), timeout=10)
            target.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            target.settimeout(None)
        except OSError as exc:
            log.error(f"Error connecting to backend SSH {host}:{port} -> {exc}")
            with self.ready:
                self.target_error = str(exc)
                self.target_eof = True
                self.ready.notify_all()
            return False

        with self.ready:
            self.target = target
            self.ready.notify_all()
        threading.Thread(target=self._read_target, daemon=True).start()
        return True

    def _read_target(self):
        try:
            while True:
                data = self.target.recv(65536) if self.target else b""
                if not data:
                    break
                with self.ready:
                    self.download_buffer.extend(data)
                    self.last_seen = time.time()
                    self.ready.notify_all()
        except OSError as exc:
            with self.lock:
                if not self.target_error:
                    self.target_error = str(exc)
        finally:
            with self.ready:
                self.target_eof = True
                self.ready.notify_all()
            with self.download_order:
                self.download_closed = True
                self.download_order.notify_all()

    def write_upload(self, seq: int, payload: bytes):
        with self.lock:
            if seq < self.upload_next_seq:
                return
            self.upload_pending.setdefault(seq, payload)
            while self.upload_next_seq in self.upload_pending:
                chunk = self.upload_pending.pop(self.upload_next_seq)
                if not self.first_upload_logged and chunk:
                    self.first_upload_logged = True
                    tag = self.sid.hex()[:8]
                    if chunk.startswith(b"SSH-"):
                        line = chunk.split(b"\n", 1)[0] + b"\n"
                        log.info(f"[{tag}] Client SSH identification seq={self.upload_next_seq}: {line!r}")
                if chunk and self.target is not None:
                    self.target.sendall(chunk)
                self.upload_next_seq += 1
                self.last_seen = time.time()

    def take_download(self, seq: int, size: int, banner_timeout: float = 5.0) -> bytes:
        size = min(max(size, 1), 524284)
        deadline = time.monotonic() + banner_timeout
        with self.ready:
            if not self.banner_delivered and seq != 0:
                return b""

            while not self.download_buffer and not self.target_eof:
                if self.banner_delivered:
                    return b""
                remaining = deadline - time.monotonic()
                if remaining <= 0:
                    return b""
                self.ready.wait(remaining)

            if not self.download_buffer:
                return b""
            chunk = bytes(self.download_buffer[:size])
            del self.download_buffer[:len(chunk)]
            if not self.banner_delivered:
                self.banner_delivered = True
            self.last_seen = time.time()
            return chunk

    def close(self):
        with self.ready:
            target = self.target
            self.target = None
            self.target_eof = True
            self.ready.notify_all()
        with self.download_order:
            self.download_closed = True
            self.download_order.notify_all()
        if target:
            try:
                target.close()
            except OSError:
                pass

def read_bhttp_frame_buf(sock: socket.socket, buf: bytes) -> Tuple[int, bytes, int, bytes, bytes]:
    while len(buf) < HEADER_SIZE:
        chunk = sock.recv(4096)
        if not chunk:
            raise ConnectionError("Connection closed")
        buf += chunk
    header = buf[:HEADER_SIZE]
    buf = buf[HEADER_SIZE:]
    mode = header[0]
    sid = header[1:17]
    seq = struct.unpack(">Q", header[17:25])[0]
    length = struct.unpack(">I", header[25:29])[0]
    if mode in (MODE_DOWNLOAD, MODE_ACK):
        return mode, sid, seq, b"", buf
    while len(buf) < length:
        chunk = sock.recv(max(4096, length - len(buf)))
        if not chunk:
            raise ConnectionError("Connection closed")
        buf += chunk
    payload = buf[:length]
    buf = buf[length:]
    return mode, sid, seq, payload, buf

def send_bhttp_status(sock: socket.socket, status: int, data: bytes = b""):
    sock.sendall(struct.pack(">BI", status, len(data)) + data)

def send_bhttp_download(sock: socket.socket, sid: bytes, data: bytes, mode: int = MODE_DOWNLOAD, seq: int = 0):
    enc = bhttp_crypt(data, sid, mode, seq, True)
    payload = struct.pack(">I", len(data)) + enc
    sock.sendall(struct.pack(">BI", STATUS_DATA, len(payload)) + payload)

def handle_bhttp_probe(conn: socket.socket):
    mode, sid, seq, encrypted, _ = read_bhttp_frame_buf(conn, b"")
    if mode != MODE_PROBE:
        return
    clear = bhttp_crypt(encrypted, sid, MODE_PROBE, seq, False)
    if len(clear) < 10 or clear[:4] != b"BHP1" or clear[4] != 1:
        send_bhttp_status(conn, 1, b"invalid BHTTP v1 probe")
        return

    submode = clear[5]
    parameter = struct.unpack_from(">I", clear, 6)[0]
    response_size = max(parameter, 10) if submode == MODE_DOWNLOAD else 10
    if response_size > 524288:
        return

    response = bytearray(response_size)
    response[:4] = b"BHP1"
    response[4] = 1
    response[5] = submode
    struct.pack_into(">I", response, 6, parameter)
    for index in range(10, response_size):
        response[index] = (index * 31) & 0xFF

    encrypted_response = bhttp_crypt(bytes(response), sid, MODE_PROBE, seq, True)
    response_count = min(max(parameter, 1), 256) if submode == MODE_ACK else 1
    for _ in range(response_count):
        send_bhttp_status(conn, STATUS_OK, encrypted_response)

class SessionHandler:
    def __init__(self, conn: socket.socket, addr, sessions: dict, ip_pool: IPPool, extra_bytes: bytes = b""):
        self.conn = conn
        self.addr = addr
        self.sessions = sessions
        self.ip_pool = ip_pool
        self.extra_bytes = extra_bytes

    def get_session(self, sid: bytes) -> Session:
        sid_hex = sid.hex()
        with SESSIONS_LOCK:
            session = self.sessions.get(sid_hex)
            if session is None:
                session = Session(sid=sid)
                self.sessions[sid_hex] = session
            return session

    def handle(self):
        try:
            while True:
                mode, sid, seq, enc_payload, self.extra_bytes = read_bhttp_frame_buf(self.conn, self.extra_bytes)
                session = self.get_session(sid)
                session.last_seen = time.time()

                payload = b""
                if enc_payload and mode == MODE_UPLOAD:
                    payload = bhttp_crypt(enc_payload, sid, mode, seq, False)

                if mode == MODE_UPLOAD:
                    with session.lock:
                        self._handle_upload(session, seq, payload)
                elif mode == MODE_DOWNLOAD:
                    with session.download_order:
                        while seq > session.download_next_seq and not session.download_closed:
                            session.download_order.wait()
                        is_new = seq == session.download_next_seq
                        if is_new:
                            chunk = session.take_download(seq, 65536)
                            if chunk:
                                session.download_frames[seq] = chunk
                            session.download_next_seq += 1
                            session.download_order.notify_all()
                        else:
                            chunk = session.download_frames.get(seq, b"")
                        send_bhttp_download(self.conn, session.sid, chunk, mode, seq)
                elif mode == MODE_BATCH:
                    try:
                        clear = bhttp_crypt(enc_payload, sid, mode, seq, False)
                        chunk_size, count = struct.unpack(">IH", clear)
                        chunk_size = min(max(chunk_size, 1), 524284)
                        count = min(max(count, 1), 256)
                    except struct.error:
                        send_bhttp_status(self.conn, 1, b"invalid BHTTP batch request")
                        continue
                    with session.download_order:
                        while seq > session.download_next_seq and not session.download_closed:
                            session.download_order.wait()
                        is_new = seq == session.download_next_seq
                        chunks = []
                        for offset in range(count):
                            current_seq = seq + offset
                            if is_new:
                                chunk = session.take_download(current_seq, chunk_size)
                                if chunk:
                                    session.download_frames[current_seq] = chunk
                            else:
                                chunk = session.download_frames.get(current_seq, b"")
                            chunks.append(chunk)
                        if is_new:
                            session.download_next_seq += count
                            session.download_order.notify_all()
                        for offset, chunk in enumerate(chunks):
                            current_seq = seq + offset
                            send_bhttp_download(self.conn, session.sid, chunk, mode, current_seq)
                elif mode == MODE_ACK:
                    session.acknowledge_download(seq)
                    send_bhttp_status(self.conn, STATUS_OK)
        except (ConnectionError, OSError):
            pass
        except Exception:
            pass
        finally:
            self.conn.close()

    def _handle_upload(self, session: Session, seq: int, payload: bytes):
        target = CONFIG["proxy"]["target"]
        if seq == 0 and not payload:
            if session.open_target(target["host"], target["port"]):
                send_bhttp_status(self.conn, STATUS_OK)
            else:
                send_bhttp_status(self.conn, 1, b"SSH target unavailable")
            return
        if session.target is None:
            if not session.open_target(target["host"], target["port"]):
                send_bhttp_status(self.conn, 1, b"SSH target unavailable")
                return
        try:
            session.write_upload(seq, payload)
            send_bhttp_status(self.conn, STATUS_OK)
        except OSError:
            send_bhttp_status(self.conn, 1, b"SSH upload failed")

def handle_http_upgrade(conn: socket.socket) -> Tuple[bool, bytes]:
    try:
        buf = b""
        while b"\r\n\r\n" not in buf:
            chunk = conn.recv(1024)
            if not chunk:
                return False, b""
            buf += chunk
    except OSError:
        return False, b""

    idx = buf.find(b"\r\n\r\n") + 4
    extra = buf[idx:]

    conn.sendall(
        b"HTTP/1.1 101 BHTTP\r\n"
        b"Upgrade: websocket\r\n"
        b"Connection: Upgrade\r\n"
        b"\r\n"
        b"HTTP/1.1 200 BHTTP\r\n"
        b"\r\n"
    )
    return True, extra

def handle_client(conn: socket.socket, addr, sessions: dict, ip_pool: IPPool):
    try:
        conn.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        first = conn.recv(1, socket.MSG_PEEK)
        if not first:
            conn.close()
            return

        if first[0] == 0:
            handle_bhttp_probe(conn)
            conn.close()
            return

        extra_bytes = b""
        if first[0] not in (MODE_UPLOAD, MODE_DOWNLOAD, MODE_BATCH, MODE_ACK):
            success, extra_bytes = handle_http_upgrade(conn)
            if not success:
                conn.close()
                return

        handler = SessionHandler(conn, addr, sessions, ip_pool, extra_bytes)
        handler.handle()
    except Exception:
        conn.close()

def start_listener(host: str, port: int, sessions: dict, ip_pool: IPPool):
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind((host, port))
    srv.listen(1024)
    while True:
        try:
            conn, addr = srv.accept()
            t = threading.Thread(
                target=handle_client,
                args=(conn, addr, sessions, ip_pool),
                daemon=True,
            )
            t.start()
        except Exception:
            pass

def cleanup_sessions(sessions: dict, ip_pool: IPPool, timeout: int = 120):
    while True:
        time.sleep(30)
        now = time.time()
        with SESSIONS_LOCK:
            dead = [k for k, s in sessions.items() if now - s.last_seen > timeout]
        for k in dead:
            with SESSIONS_LOCK:
                session = sessions.pop(k, None)
            if session:
                session.close()
                ip_pool.release(k)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, required=True)
    ap.add_argument("--backend-host", default="127.0.0.1")
    ap.add_argument("--backend-port", type=int, default=22)
    a = ap.parse_args()

    CONFIG["proxy"]["target"]["host"] = a.backend_host
    CONFIG["proxy"]["target"]["port"] = a.backend_port

    ip_pool = IPPool(CONFIG["server"]["virtual_subnet_cidr"])
    sessions: Dict[str, Session] = {}

    threading.Thread(
        target=cleanup_sessions,
        args=(sessions, ip_pool),
        daemon=True,
    ).start()

    start_listener(a.host, a.port, sessions, ip_pool)

if __name__ == "__main__":
    main()
PYEOF

    sed -i 's/\r$//' "$BHTTP_BIN"
    chmod +x "$BHTTP_BIN"

    cat > "$DIR_SERVICES/bhttp-internal.service" << EOF
[Unit]
Description=BHTTP Internal Engine
After=network.target

[Service]
Type=simple
User=root
ExecStart=/usr/bin/python3 -O $BHTTP_BIN --host 127.0.0.1 --port 10090 --backend-host 127.0.0.1 --backend-port 22
Restart=always
RestartSec=2
LimitNOFILE=1048576

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    systemctl enable bhttp-internal >/dev/null 2>&1
    systemctl restart bhttp-internal >/dev/null 2>&1

    activar_puerto_compartido "bhttp" "$PUB_PORT"

    echo -e "\n${G}[OK] BHTTP instalado y activo en puerto público ${PUB_PORT}.${NC}"
    sleep 2
}

bhttp_agregar_puerto() {
    clear
    echo -e "${Y}AGREGAR PUERTO BHTTP (DEALER VPN)${NC}\n"
    read -p "Digita el puerto público para BHTTP (ej. 90, 8080, 8880): " L_PORT
    L_PORT=$(echo "$L_PORT" | tr -dc '0-9')
    [ -z "$L_PORT" ] && return

    if ! systemctl is-active --quiet bhttp-internal 2>/dev/null; then
        echo -e "\n${R}[!] Primero instala el motor BHTTP con la opción [1].${NC}"
        sleep 2
        return
    fi

    activar_puerto_compartido "bhttp" "$L_PORT"
    echo -e "\n${G}[OK] Puerto BHTTP ${L_PORT} activo y compatible con los demás protocolos.${NC}"
    sleep 2
}

bhttp_listar_puertos() {
    clear
    echo -e "${Y}Puertos Públicos BHTTP Activos:${NC}\n"
    if [ ! -s "$CONFIG_BHTTP_DB" ]; then
        echo -e "  ${R}No hay puertos configurados.${NC}"
    else
        while read -r L_PORT; do
            [ -z "$L_PORT" ] && continue
            if systemctl is-active --quiet "dealer-multi-$L_PORT" 2>/dev/null; then
                STATUS="${G}[ACTIVO]${NC}"
            else
                STATUS="${R}[INACTIVO]${NC}"
            fi
            echo -e "  Puerto BHTTP: ${W}$L_PORT${NC} $STATUS"
        done < "$CONFIG_BHTTP_DB"
    fi
    echo ""
    read -p "  Presiona ENTER para continuar..."
}

bhttp_reiniciar_puerto() {
    clear
    read -p "Digita el puerto a reiniciar: " P
    P=$(echo "$P" | tr -dc '0-9')
    [ -z "$P" ] && return
    systemctl restart bhttp-internal 2>/dev/null
    if [ -f "$DIR_SERVICES/dealer-multi-$P.service" ]; then
        bhttp_abrir_firewall "$P"
        systemctl restart "dealer-multi-$P"
        echo -e "${G}Puerto BHTTP $P reiniciado con éxito.${NC}"
    else
        echo -e "${R}El puerto $P no está configurado.${NC}"
    fi
    sleep 2
}

bhttp_eliminar_puerto() {
    clear
    read -p "Digita el puerto a eliminar: " P
    P=$(echo "$P" | tr -dc '0-9')
    [ -z "$P" ] && return
    eliminar_puerto_compartido "bhttp" "$P"
    echo -e "${G}Puerto BHTTP $P eliminado correctamente.${NC}"
    sleep 2
}

bhttp_detener_todos() {
    clear
    systemctl stop bhttp-internal 2>/dev/null
    echo -e "${Y}Motor BHTTP detenido.${NC}"
    sleep 2
}

bhttp_datos_http_custom() {
    clear
    SRV_IP=$(curl -s -4 ifconfig.me 2>/dev/null || hostname -I | awk '{print $1}')
    PORTS=$(paste -sd "," "$CONFIG_BHTTP_DB" 2>/dev/null)
    echo -e "${Y}DATOS DE CONEXIÓN BHTTP (DEALER VPN)${NC}\n"
    echo -e "  ${W}IP del Servidor:${NC} ${G}$SRV_IP${NC}"
    echo -e "  ${W}Puertos Activos:${NC} ${C}${PORTS:-Ninguno}${NC}"
    echo -e "  ${W}Compatibilidad:${NC}  Multiprotocolo simultáneo activo"
    echo -e "  ${W}Autenticación:${NC}   Cualquier usuario SSH de tu sistema"
    echo ""
    read -p "  Presiona ENTER para continuar..."
}

bhttp_reiniciar_todos() {
    clear
    systemctl restart bhttp-internal 2>/dev/null
    if [ -s "$CONFIG_BHTTP_DB" ]; then
        while read -r L_PORT; do
            [ -n "$L_PORT" ] && systemctl restart "dealer-multi-$L_PORT" 2>/dev/null
        done < "$CONFIG_BHTTP_DB"
    fi
    echo -e "${G}Todos los puertos BHTTP han sido reiniciados.${NC}"
    sleep 2
}

bhttp_ver_logs() {
    clear
    journalctl -u bhttp-internal -n 40 --no-pager
    echo ""
    read -p "  Presiona ENTER para volver..."
}

bhttp_desinstalar_todo() {
    clear
    read -p "¿Estás seguro de desinstalar todo BHTTP? (si/no): " CONFIRM
    [ "$CONFIRM" != "si" ] && return

    if [ -s "$CONFIG_BHTTP_DB" ]; then
        while read -r L_PORT; do
            [ -n "$L_PORT" ] && eliminar_puerto_compartido "bhttp" "$L_PORT"
        done < "$CONFIG_BHTTP_DB"
    fi

    systemctl stop bhttp-internal 2>/dev/null
    systemctl disable bhttp-internal 2>/dev/null
    rm -f "$DIR_SERVICES/bhttp-internal.service"
    systemctl daemon-reload
    rm -rf "$DIR_BHTTP/bhttp-server"
    rm -f "$CONFIG_BHTTP_DB"
    echo -e "${G}BHTTP desinstalado por completo.${NC}"
    sleep 2
}

menu_bhttp() {
    while true; do
        clear
        ACTIVOS=0
        PUERTOS=""
        if systemctl is-active --quiet bhttp-internal 2>/dev/null && [ -s "$CONFIG_BHTTP_DB" ]; then
            while read -r L_PORT; do
                [ -z "$L_PORT" ] && continue
                if systemctl is-active --quiet "dealer-multi-$L_PORT" 2>/dev/null; then
                    ((ACTIVOS++))
                    [ -z "$PUERTOS" ] && PUERTOS="$L_PORT" || PUERTOS="$PUERTOS,$L_PORT"
                fi
            done < "$CONFIG_BHTTP_DB"
        fi
        [ -z "$PUERTOS" ] && PUERTOS="Ninguno"

        echo -e "\033[0;33m╔═══════════════════════════════════════════════════════════════════════╗\033[0m"
        echo -e "\033[0;33m║\033[0m      \033[43;30m PANEL DE GESTIÓN KTUN OFICIAL \033[0m                    \033[0;33m║\033[0m"
        echo -e "\033[0;33m╚═══════════════════════════════════════════════════════════════════════╝\033[0m"
        echo ""
        echo -e "       \033[1;97mEstado [OK]:\033[0m \033[1;97m${ACTIVOS} activo(s)\033[0m"
        echo -e "       \033[1;97mPuerto(s):\033[0m   \033[1;97m${PUERTOS}\033[0m"
        echo ""
        echo -e "\033[0;33m╞═══════════════════════════════════════════════════════════════════════╡\033[0m"
        echo -e " \033[1;97m[1]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mInstalar / Re-instalar motor KTUN\033[0m"
        echo -e " \033[1;97m[2]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mAgregar nuevo puerto público KTUN\033[0m"
        echo -e " \033[1;97m[3]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mListar puertos activos\033[0m"
        echo -e " \033[1;97m[4]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mReiniciar puerto específico\033[0m"
        echo -e " \033[1;97m[5]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mEliminar un puerto\033[0m"
        echo -e " \033[1;97m[6]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mDetener motor KTUN\033[0m"
        echo -e " \033[1;97m[7]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mConfiguración y datos Dealer VPN\033[0m"
        echo -e " \033[1;97m[8]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mReiniciar todos los puertos\033[0m"
        echo -e " \033[1;97m[9]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mVer logs del motor\033[0m"
        echo -e "\033[0;33m╞═══════════════════════════════════════════════════════════════════════╡\033[0m"
        echo -e " \033[1;97m[10]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mDesinstalar TODO\033[0m"
        echo -e " \033[1;97m[0]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mVolver al menú principal\033[0m"
        echo -e "\033[0;33m╚═══════════════════════════════════════════════════════════════════════╝\033[0m"
        echo ""
        read -p " Selecciona una opción: " B_OPT
        case $B_OPT in
            1) bhttp_instalar_binario ;;
            2) bhttp_agregar_puerto ;;
            3) bhttp_listar_puertos ;;
            4) bhttp_reiniciar_puerto ;;
            5) bhttp_eliminar_puerto ;;
            6) bhttp_detener_todos ;;
            7) bhttp_datos_http_custom ;;
            8) bhttp_reiniciar_todos ;;
            9) bhttp_ver_logs ;;
            10) bhttp_desinstalar_todo ;;
            0) break ;;
            *) echo -e "\n${R}Opción inválida.${NC}"; sleep 1 ;;
        esac
    done
}

# ══════════════════════════════════════════════════════════════════════
#   MÓDULO HCR CORREGIDO (DEALER VPN - PUERTO INTERNO INVISIBLE 10095)
# ══════════════════════════════════════════════════════════════════════

hcr_instalar_binario() {
    clear
    echo -e "${Y}INSTALAR MOTOR HCR (DEALER VPN)${NC}\n"
    read -p "Digita el puerto público para HCR (ej. 80, 90, 8080): " PUB_PORT
    PUB_PORT=$(echo "$PUB_PORT" | tr -dc '0-9')
    [ -z "$PUB_PORT" ] && return

    echo -e "\n${C}Optimizando kernel e instalando motor HCR...${NC}"
    bhttp_optimizar_kernel

    mkdir -p "$DIR_HCR"
    touch "$CONFIG_HCR_DB"

    cat > "$HCR_BIN" << 'PYEOF'
#!/usr/bin/env python3
import socket
import threading
import select
import argparse

def pipe(client: socket.socket, target: socket.socket, initial_client_data: bytes = b""):
    try:
        if initial_client_data:
            target.sendall(initial_client_data)
        sockets = [client, target]
        while True:
            r, _, _ = select.select(sockets, [], [], 180)
            if not r:
                break
            for s in r:
                data = s.recv(65536)
                if not data:
                    return
                if s is client:
                    target.sendall(data)
                else:
                    client.sendall(data)
    except Exception:
        pass
    finally:
        try: client.close()
        except Exception: pass
        try: target.close()
        except Exception: pass

def extract_header_target(headers_bytes: bytes, default_host: str, default_port: int):
    for line in headers_bytes.split(b"\r\n"):
        low = line.lower()
        if low.startswith(b"x-real-host:") or low.startswith(b"x-hcr-target:"):
            val = line.split(b":", 1)[1].strip().decode("utf-8", errors="ignore")
            if ":" in val:
                h, p = val.rsplit(":", 1)
                if h in ("127.0.0.1", "localhost") and p.isdigit():
                    return ("127.0.0.1", int(p))
    return (default_host, default_port)

def handle_client(conn: socket.socket, backend_host: str, backend_port: int):
    try:
        conn.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        conn.settimeout(5.0)
        peek = conn.recv(16, socket.MSG_PEEK)
        if not peek:
            conn.close()
            return

        extra_data = b""
        target_host, target_port = backend_host, backend_port

        if not peek.startswith(b"SSH-"):
            buf = bytearray()
            while b"\r\n\r\n" not in buf and len(buf) < 16384:
                chunk = conn.recv(1024)
                if not chunk:
                    break
                buf.extend(chunk)
            raw = bytes(buf)
            sep_idx = raw.find(b"\r\n\r\n")
            if sep_idx != -1:
                headers = raw[:sep_idx]
                extra_data = raw[sep_idx + 4:]
                target_host, target_port = extract_header_target(headers, backend_host, backend_port)
                first_line = headers.split(b"\r\n", 1)[0].upper()
                if first_line.startswith(b"CONNECT "):
                    conn.sendall(b"HTTP/1.1 200 Connection Established\r\n\r\n")
                else:
                    conn.sendall(
                        b"HTTP/1.1 101 Switching Protocols\r\n"
                        b"Upgrade: hcr\r\n"
                        b"Connection: Upgrade\r\n\r\n"
                    )
            else:
                extra_data = raw

        conn.settimeout(None)
        target = socket.create_connection((target_host, target_port), timeout=10)
        target.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        target.settimeout(None)
        pipe(conn, target, extra_data)
    except Exception:
        try: conn.close()
        except Exception: pass

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, required=True)
    ap.add_argument("--backend-host", default="127.0.0.1")
    ap.add_argument("--backend-port", type=int, default=22)
    args = ap.parse_args()

    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind((args.host, args.port))
    srv.listen(4096)
    while True:
        try:
            conn, _ = srv.accept()
            threading.Thread(
                target=handle_client,
                args=(conn, args.backend_host, args.backend_port),
                daemon=True,
            ).start()
        except Exception:
            pass

if __name__ == "__main__":
    main()
PYEOF

    sed -i 's/\r$//' "$HCR_BIN"
    chmod +x "$HCR_BIN"

    cat > "$DIR_SERVICES/hcr-internal.service" << EOF
[Unit]
Description=HCR Internal Engine
After=network.target

[Service]
Type=simple
User=root
ExecStart=/usr/bin/python3 -O $HCR_BIN --host 127.0.0.1 --port 10095 --backend-host 127.0.0.1 --backend-port 22
Restart=always
RestartSec=2
LimitNOFILE=1048576

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    systemctl enable hcr-internal >/dev/null 2>&1
    systemctl restart hcr-internal >/dev/null 2>&1

    activar_puerto_compartido "hcr" "$PUB_PORT"

    echo -e "\n${G}[OK] HCR instalado y activo en puerto público ${PUB_PORT}.${NC}"
    sleep 2
}

hcr_agregar_puerto() {
    clear
    echo -e "${Y}AGREGAR PUERTO HCR (DEALER VPN)${NC}\n"
    read -p "Digita el puerto público para HCR (ej. 90, 8080, 8880): " L_PORT
    L_PORT=$(echo "$L_PORT" | tr -dc '0-9')
    if [ -z "$L_PORT" ] || [ "$L_PORT" -lt 1 ] || [ "$L_PORT" -gt 65535 ]; then
        echo -e "\n${R}[!] Puerto inválido.${NC}"
        sleep 1.5
        return
    fi

    if ! systemctl is-active --quiet hcr-internal 2>/dev/null; then
        echo -e "\n${R}[!] Primero instala el motor HCR con la opción [1].${NC}"
        sleep 2
        return
    fi

    mkdir -p /etc/dealer-adm
    touch "$CONFIG_HCR_DB"
    if grep -qx "$L_PORT" "$CONFIG_HCR_DB" 2>/dev/null; then
        echo -e "\n${Y}[!] El puerto HCR ${L_PORT} ya está registrado; re-sincronizando router...${NC}"
    fi

    activar_puerto_compartido "hcr" "$L_PORT"
    echo -e "\n${G}[OK] Puerto HCR ${L_PORT} activo y compatible con los demás protocolos.${NC}"
    sleep 2
}

hcr_listar_puertos() {
    clear
    echo -e "${Y}Puertos Públicos HCR Activos:${NC}\n"
    if [ ! -s "$CONFIG_HCR_DB" ]; then
        echo -e "  ${R}No hay puertos configurados.${NC}"
    else
        sort -u "$CONFIG_HCR_DB" | while read -r L_PORT; do
            [ -z "$L_PORT" ] && continue
            if systemctl is-active --quiet "dealer-multi-$L_PORT" 2>/dev/null; then
                STATUS="${G}[ACTIVO]${NC}"
            else
                STATUS="${R}[INACTIVO]${NC}"
            fi
            echo -e "  Puerto HCR: ${W}$L_PORT${NC} $STATUS"
        done
    fi
    echo ""
    read -p "  Presiona ENTER para continuar..."
}

hcr_reiniciar_puerto() {
    clear
    read -p "Digita el puerto a reiniciar: " P
    P=$(echo "$P" | tr -dc '0-9')
    [ -z "$P" ] && return
    systemctl restart hcr-internal 2>/dev/null
    if [ -f "$DIR_SERVICES/dealer-multi-$P.service" ]; then
        bhttp_abrir_firewall "$P"
        systemctl restart "dealer-multi-$P"
        echo -e "${G}Puerto HCR $P reiniciado con éxito.${NC}"
    else
        echo -e "${R}El puerto $P no está configurado.${NC}"
    fi
    sleep 2
}

hcr_eliminar_puerto() {
    clear
    read -p "Digita el puerto a eliminar: " P
    P=$(echo "$P" | tr -dc '0-9')
    [ -z "$P" ] && return
    eliminar_puerto_compartido "hcr" "$P"
    echo -e "${G}Puerto HCR $P eliminado correctamente.${NC}"
    sleep 2
}

hcr_detener_todos() {
    clear
    systemctl stop hcr-internal 2>/dev/null
    echo -e "${Y}Motor HCR detenido.${NC}"
    sleep 2
}

hcr_datos_http_custom() {
    clear
    SRV_IP=$(curl -s -4 ifconfig.me 2>/dev/null || hostname -I | awk '{print $1}')
    PORTS=$(paste -sd "," "$CONFIG_HCR_DB" 2>/dev/null)
    echo -e "${Y}DATOS DE CONEXIÓN HCR (DEALER VPN)${NC}\n"
    echo -e "  ${W}IP del Servidor:${NC} ${G}$SRV_IP${NC}"
    echo -e "  ${W}Puertos Activos:${NC} ${C}${PORTS:-Ninguno}${NC}"
    echo -e "  ${W}Compatibilidad:${NC}  Multiprotocolo simultáneo activo"
    echo -e "  ${W}Autenticación:${NC}   Cualquier usuario SSH de tu sistema"
    echo ""
    read -p "  Presiona ENTER para continuar..."
}

hcr_reiniciar_todos() {
    clear
    systemctl restart hcr-internal 2>/dev/null
    if [ -s "$CONFIG_HCR_DB" ]; then
        while read -r L_PORT; do
            [ -n "$L_PORT" ] && systemctl restart "dealer-multi-$L_PORT" 2>/dev/null
        done < "$CONFIG_HCR_DB"
    fi
    echo -e "${G}Todos los puertos HCR han sido reiniciados.${NC}"
    sleep 2
}

hcr_ver_logs() {
    clear
    journalctl -u hcr-internal -n 40 --no-pager
    echo ""
    read -p "  Presiona ENTER para volver..."
}

hcr_desinstalar_todo() {
    clear
    read -p "¿Estás seguro de desinstalar todo HCR? (si/no): " CONFIRM
    [ "$CONFIRM" != "si" ] && return

    if [ -s "$CONFIG_HCR_DB" ]; then
        while read -r L_PORT; do
            [ -n "$L_PORT" ] && eliminar_puerto_compartido "hcr" "$L_PORT"
        done < "$CONFIG_HCR_DB"
    fi

    systemctl stop hcr-internal 2>/dev/null
    systemctl disable hcr-internal 2>/dev/null
    rm -f "$DIR_SERVICES/hcr-internal.service"
    systemctl daemon-reload
    rm -f "$HCR_BIN"
    rm -f "$CONFIG_HCR_DB"
    echo -e "${G}HCR desinstalado por completo.${NC}"
    sleep 2
}

menu_hcr() {
    cargar_modulo_hcr
    local mgr="${HCR_MODULE_DIR}/hcr-manager.sh"
    local audit_sh="${HCR_MODULE_DIR}/hcr-audit.sh"
    local backend_port="${HCR_BACKEND_PORT:-10095}"
    local backend_svc="dealer-hcr-${backend_port}.service"

    while true; do
        clear
        local ACTIVOS=0
        local PUERTOS=""
        local port_item
        if [ -s "$CONFIG_HCR_DB" ]; then
            while read -r port_item; do
                port_item=$(echo "$port_item" | tr -dc '0-9')
                [ -z "$port_item" ] && continue
                [ "$port_item" = "$backend_port" ] && continue
                if systemctl is-active --quiet "dealer-multi-${port_item}.service" 2>/dev/null || \
                   systemctl is-active --quiet "dealer-hcr-${port_item}.service" 2>/dev/null; then
                    ((ACTIVOS++))
                    [ -z "$PUERTOS" ] && PUERTOS="$port_item" || PUERTOS="${PUERTOS},${port_item}"
                fi
            done < "$CONFIG_HCR_DB"
        fi
        [ -z "$PUERTOS" ] && PUERTOS="Ninguno"

        echo -e "\033[0;33m╔═══════════════════════════════════════════════════════════════════════╗\033[0m"
        echo -e "\033[0;33m║\033[0m      \033[43;30m PANEL DE GESTIÓN HCR OFICIAL \033[0m                     \033[0;33m║\033[0m"
        echo -e "\033[0;33m╚═══════════════════════════════════════════════════════════════════════╝\033[0m"
        echo ""
        echo -e "       \033[1;97mEstado [OK]:\033[0m \033[1;97m${ACTIVOS} activo(s)\033[0m"
        echo -e "       \033[1;97mPuerto(s):\033[0m   \033[1;97m${PUERTOS}\033[0m"
        echo ""
        echo -e "\033[0;33m╞═══════════════════════════════════════════════════════════════════════╡\033[0m"
        echo -e " \033[1;97m[1]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mInstalar / Re-instalar motor HCR\033[0m"
        echo -e " \033[1;97m[2]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mAgregar nuevo puerto público HCR\033[0m"
        echo -e " \033[1;97m[3]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mListar puertos activos\033[0m"
        echo -e " \033[1;97m[4]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mReiniciar puerto específico\033[0m"
        echo -e " \033[1;97m[5]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mEliminar un puerto\033[0m"
        echo -e " \033[1;97m[6]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mDetener motor HCR\033[0m"
        echo -e " \033[1;97m[7]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mConfiguración y datos Dealer VPN\033[0m"
        echo -e " \033[1;97m[8]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mReiniciar todos los puertos\033[0m"
        echo -e " \033[1;97m[9]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mVer logs del motor\033[0m"
        echo -e "\033[0;33m╞═══════════════════════════════════════════════════════════════════════╡\033[0m"
        echo -e " \033[1;97m[10]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mDesinstalar TODO\033[0m"
        echo -e " \033[1;97m[0]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mVolver al menú principal\033[0m"
        echo -e "\033[0;33m╚═══════════════════════════════════════════════════════════════════════╝\033[0m"
        echo ""
        read -p " Selecciona una opción: " H_OPT
        case $H_OPT in
            1)
                cargar_modulo_hcr
                bash "$mgr" install-bin
                echo -e "\n${G:-}Binario HCR instalado/actualizado sin activar puertos.${NC:-}"
                read -p " ENTER..." ;;
            2)
                read -p " Puerto HCR (1-65535): " HP
                HP=$(echo "$HP" | tr -dc '0-9')
                if [ -n "$HP" ] && [ "$HP" -ge 1 ] && [ "$HP" -le 65535 ]; then
                    bash "$mgr" install "$HP"
                else
                    echo -e "\n${R:-}Puerto inválido.${NC:-}"
                fi
                sleep 2 ;;
            3)
                echo ""
                cat "$CONFIG_HCR_DB" 2>/dev/null || true
                echo ""
                systemctl list-units --all --type=service --no-pager 'dealer-hcr-*.service' 'dealer-multi-*.service' 'hcr-internal.service' 2>/dev/null || true
                read -p " ENTER..." ;;
            4)
                read -p " Puerto a reiniciar: " HP
                HP=$(echo "$HP" | tr -dc '0-9')
                if [ -n "$HP" ]; then
                    systemctl restart "dealer-hcr-${HP}.service" 2>/dev/null || true
                    systemctl restart "dealer-multi-${HP}.service" 2>/dev/null || true
                    systemctl is-active --quiet "$backend_svc" 2>/dev/null && systemctl restart "$backend_svc" 2>/dev/null || true
                fi
                sleep 1 ;;
            5)
                read -p " Puerto a eliminar: " HP
                HP=$(echo "$HP" | tr -dc '0-9')
                if [ -n "$HP" ]; then
                    bash "$mgr" remove-port "$HP"
                    systemctl reset-failed "dealer-hcr-${HP}.service" 2>/dev/null || true
                fi
                sleep 2 ;;
            6)
                systemctl stop "$backend_svc" 'dealer-hcr-*.service' hcr-internal.service 2>/dev/null || true
                systemctl reset-failed 'dealer-hcr-*.service' 2>/dev/null || true
                echo -e "\n${Y:-}Motor HCR detenido.${NC:-}"; sleep 1 ;;
            7)
                local SRV_IP
                SRV_IP=$(ip -4 addr show scope global | grep inet | awk '{print $2}' | cut -d/ -f1 | head -1)
                echo ""
                echo -e " IP: ${SRV_IP} | Puertos HCR: ${PUERTOS}"
                [ -f /etc/dealer-adm/hcr/hcr.env ] && cat /etc/dealer-adm/hcr/hcr.env
                read -p " ENTER..." ;;
            8)
                systemctl is-active --quiet "$backend_svc" 2>/dev/null && systemctl restart "$backend_svc" 2>/dev/null || true
                if [ -s /etc/dealer-adm/multiport_ports.db ]; then
                    while read -r port_item; do
                        port_item=$(echo "$port_item" | tr -dc '0-9')
                        [ -z "$port_item" ] && continue
                        systemctl restart "dealer-multi-${port_item}.service" 2>/dev/null || true
                    done < /etc/dealer-adm/multiport_ports.db
                fi
                echo -e "\n${G:-}Servicios HCR / multipuerto reiniciados.${NC:-}"; sleep 1 ;;
            9)
                if [ -x "$audit_sh" ]; then
                    bash "$audit_sh"
                else
                    journalctl -u "$backend_svc" -u 'dealer-hcr-*.service' -u hcr-internal.service -n 50 --no-pager 2>/dev/null || true
                fi
                read -p " ENTER..." ;;
            10)
                bash "$mgr" uninstall
                systemctl stop hcr-internal.service 2>/dev/null || true
                systemctl reset-failed 'dealer-hcr-*.service' 2>/dev/null || true
                systemctl daemon-reload
                read -p " ENTER..." ;;
            0) break ;;
            *) echo -e "\n${R:-}Opción inválida.${NC:-}"; sleep 1 ;;
        esac
    done
}

# ══════════════════════════════════════════
#   WEBSOCKET PYTHON (PUERTO INTERNO OCULTO 10081)
# ══════════════════════════════════════════

instalar_ws() {
    banner; sep
    echo -e "  ${Y}Configurar WebSocket Python${NC}"; sep; echo ""
    read -p "  Digita el puerto público para WebSocket (ej: 80, 8080): " PUB_WS_PORT
    PUB_WS_PORT=$(echo "$PUB_WS_PORT" | tr -dc '0-9')
    [ -z "$PUB_WS_PORT" ] && return

    read -p "  Puerto local SSH (default 22): " SSH_PORT; SSH_PORT=${SSH_PORT:-22}
    echo ""; sep
    echo -e "  ${W}RESPONSE (101 para WebSocket, 200 default):${NC}"
    read -p "  RESPONSE: " STATUS_RESP; STATUS_RESP=${STATUS_RESP:-200}
    echo ""; read -p "  Mini-Banner: " BANNER_MSG
    BANNER_MSG=${BANNER_MSG:-"<font color=\"#00ff00\">Script Dealer Adm"}
    echo ""; sep
    echo -e "  ${W}Encabezado personalizado (ENTER para default):${NC}"
    read -p "  Cabecera: " CUSTOM_HEADER
    [ -z "$CUSTOM_HEADER" ] && CUSTOM_HEADER="\r\nContent-length: 0\r\n\r\nHTTP/1.1 200 Connection Established\r\n\r\n"

    WS_INTERNAL=10081

    cat > $DIR_SCRIPTS/proxy_ws_internal.py << PYEOF
#!/usr/bin/env python3
import socket, threading, select, sys, time
LISTENING_ADDR = '127.0.0.1'
LISTENING_PORT = ${WS_INTERNAL}
BUFLEN = 4096 * 4
TIMEOUT = 60
DEFAULT_HOST = b'127.0.0.1:${SSH_PORT}'
MSG = '${BANNER_MSG}'.encode('utf-8')
STATUS_RESP = b'${STATUS_RESP}'
FTAG = b'${CUSTOM_HEADER}'
RESPONSE = b'HTTP/1.1 ' + STATUS_RESP + b' ' + MSG + b' ' + FTAG

class Server(threading.Thread):
    def __init__(self, host, port):
        threading.Thread.__init__(self)
        self.running = False; self.host = host; self.port = port
        self.threads = []; self.threadsLock = threading.Lock(); self.logLock = threading.Lock()
    def run(self):
        self.soc = socket.socket(socket.AF_INET)
        self.soc.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.soc.settimeout(2); self.soc.bind((self.host, int(self.port))); self.soc.listen(0)
        self.running = True
        try:
            while self.running:
                try: c, addr = self.soc.accept(); c.setblocking(1)
                except socket.timeout: continue
                conn = ConnectionHandler(c, self, addr); conn.start(); self.addConn(conn)
        finally: self.running = False; self.soc.close()
    def printLog(self, log):
        self.logLock.acquire(); print(log); self.logLock.release()
    def addConn(self, conn):
        try:
            self.threadsLock.acquire()
            if self.running: self.threads.append(conn)
        finally: self.threadsLock.release()
    def removeConn(self, conn):
        try: self.threadsLock.acquire(); self.threads.remove(conn)
        finally: self.threadsLock.release()
    def close(self):
        try:
            self.running = False; self.threadsLock.acquire()
            for c in list(self.threads): c.close()
        finally: self.threadsLock.release()

class ConnectionHandler(threading.Thread):
    def __init__(self, socClient, server, addr):
        threading.Thread.__init__(self)
        self.clientClosed = False; self.targetClosed = True
        self.client = socClient; self.client_buffer = b''
        self.server = server; self.log = 'Connection: ' + str(addr)
    def close(self):
        try:
            if not self.clientClosed: self.client.shutdown(socket.SHUT_RDWR); self.client.close()
        except: pass
        finally: self.clientClosed = True
        try:
            if not self.targetClosed: self.target.shutdown(socket.SHUT_RDWR); self.target.close()
        except: pass
        finally: self.targetClosed = True
    def run(self):
        try:
            self.client_buffer = self.client.recv(BUFLEN)
            hostPort = self.findHeader(self.client_buffer, b'X-Real-Host')
            if hostPort == b'': hostPort = DEFAULT_HOST
            split = self.findHeader(self.client_buffer, b'X-Split')
            if split != b'': self.client.recv(BUFLEN)
            if hostPort != b'':
                if hostPort.startswith(b'127.0.0.1') or hostPort.startswith(b'localhost'):
                    self.method_CONNECT(hostPort)
                else: self.client.send(b'HTTP/1.1 403 Forbidden!\r\n\r\n')
            else: self.client.send(b'HTTP/1.1 400 NoXRealHost!\r\n\r\n')
        except Exception as e:
            self.log += ' - error: ' + str(e); self.server.printLog(self.log)
        finally: self.close(); self.server.removeConn(self)
    def findHeader(self, head, header):
        aux = head.find(header + b': ')
        if aux == -1: return b''
        aux = head.find(b':', aux); head = head[aux + 2:]
        aux = head.find(b'\r\n')
        if aux == -1: return b''
        return head[:aux]
    def connect_target(self, host):
        i = host.find(b':')
        if i != -1: port = int(host[i + 1:]); host = host[:i]
        else: port = ${SSH_PORT}
        (soc_family, soc_type, proto, _, address) = socket.getaddrinfo(host, port)[0]
        self.target = socket.socket(soc_family, soc_type, proto)
        self.targetClosed = False; self.target.connect(address)
    def method_CONNECT(self, path):
        self.log += ' - CONNECT ' + path.decode()
        self.connect_target(path); self.client.sendall(RESPONSE)
        self.client_buffer = b''; self.server.printLog(self.log); self.doCONNECT()
    def doCONNECT(self):
        socs = [self.client, self.target]; count = 0; error = False
        while True:
            count += 1
            (recv, _, err) = select.select(socs, [], socs, 3)
            if err: error = True
            if recv:
                for in_ in recv:
                    try:
                        data = in_.recv(BUFLEN)
                        if data:
                            if in_ is self.target: self.client.send(data)
                            else:
                                while data: byte = self.target.send(data); data = data[byte:]
                            count = 0
                        else: break
                    except: error = True; break
            if count == TIMEOUT: error = True
            if error: break

if __name__ == '__main__':
    server = Server(LISTENING_ADDR, LISTENING_PORT); server.start()
    while True:
        try: time.sleep(2)
        except KeyboardInterrupt: server.close(); break
PYEOF

    chmod +x $DIR_SCRIPTS/proxy_ws_internal.py
    cat > $DIR_SERVICES/ws-proxy-internal.service << EOF
[Unit]
Description=WebSocket Proxy Python Internal
After=network.target
[Service]
Type=simple
User=root
ExecStart=/usr/bin/python3 ${DIR_SCRIPTS}/proxy_ws_internal.py
Restart=always
RestartSec=3
[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    systemctl enable ws-proxy-internal >/dev/null 2>&1
    systemctl restart ws-proxy-internal

    activar_puerto_compartido "ws" "$PUB_WS_PORT"

    sleep 1
    if systemctl is-active --quiet ws-proxy-internal; then
        echo -e "\n  ${G}[OK] WebSocket activo en puerto público ${PUB_WS_PORT}${NC}"
    else
        echo -e "\n  ${R}[X] Error al iniciar WebSocket${NC}"
    fi
    read -p "  ENTER..."
}

menu_ws() {
    while true; do
        banner; sep; echo -e "  ${Y}   WEBSOCKET PYTHON${NC}"; sep; echo ""
        if systemctl is-active --quiet ws-proxy-internal 2>/dev/null && [ -s /etc/dealer-adm/public_ports_ws.db ]; then
            while read -r P; do
                [ -z "$P" ] && continue
                echo -e "  Puerto ${Y}${P}${NC} $(status_service dealer-multi-${P})"
            done < /etc/dealer-adm/public_ports_ws.db
        else
            echo -e "  ${DIM}Sin puertos WebSocket activos${NC}"
        fi
        echo ""; sep
        echo -e "  ${W}[1]${NC} Instalar / Agregar puerto WebSocket"
        echo -e "  ${W}[2]${NC} Iniciar"
        echo -e "  ${W}[3]${NC} Detener"
        echo -e "  ${W}[4]${NC} Reiniciar"
        echo -e "  ${W}[5]${NC} Eliminar puerto"
        echo -e "  ${W}[0]${NC} Volver"; sep
        read -p "  Opcion: " OPT
        case $OPT in
            1) instalar_ws ;;
            2) systemctl start ws-proxy-internal 2>/dev/null && echo -e "  ${G}Iniciado${NC}"; sleep 1 ;;
            3) systemctl stop ws-proxy-internal 2>/dev/null && echo -e "  ${Y}Detenido${NC}"; sleep 1 ;;
            4) systemctl restart ws-proxy-internal 2>/dev/null && echo -e "  ${G}Reiniciado${NC}"; sleep 1 ;;
            5)
                read -p "  Puerto a eliminar (0=todos): " DEL_PORT
                if [ "$DEL_PORT" = "0" ]; then
                    if [ -s /etc/dealer-adm/public_ports_ws.db ]; then
                        while read -r P; do
                            [ -n "$P" ] && eliminar_puerto_compartido "ws" "$P"
                        done < /etc/dealer-adm/public_ports_ws.db
                    fi
                    systemctl stop ws-proxy-internal 2>/dev/null; systemctl disable ws-proxy-internal 2>/dev/null
                    rm -f $DIR_SERVICES/ws-proxy-internal.service $DIR_SCRIPTS/proxy_ws_internal.py
                else
                    eliminar_puerto_compartido "ws" "$DEL_PORT"
                fi
                systemctl daemon-reload; echo -e "  ${G}Eliminado${NC}"; sleep 1 ;;
            0) break ;;
        esac
    done
}

# ══════════════════════════════════════════
#   BADVPN
# ══════════════════════════════════════════

menu_badvpn() {
    while true; do
        banner; sep; echo -e "  ${Y}   BADVPN UDP GATEWAY${NC}"; sep; echo ""
        echo -e "  BadVPN 7200 $(status_service badvpn-7200)"
        echo -e "  BadVPN 7300 $(status_service badvpn-7300)"
        echo ""; sep
        echo -e "  ${W}[1]${NC} Instalar BadVPN"
        echo -e "  ${W}[2]${NC} Iniciar"
        echo -e "  ${W}[3]${NC} Detener"
        echo -e "  ${W}[4]${NC} Reiniciar"
        echo -e "  ${W}[5]${NC} Puerto personalizado"
        echo -e "  ${W}[0]${NC} Volver"; sep
        read -p "  Opcion: " OPT
        case $OPT in
            1)
                if [ ! -f /usr/local/bin/badvpn-udpgw ] || [ ! -s /usr/local/bin/badvpn-udpgw ]; then
                    rm -f /usr/local/bin/badvpn-udpgw
                    echo -e "\n  ${C}Actualizando repositorios...${NC}"
                    apt-get update -y > /dev/null 2>&1
                    echo -e "  ${C}Instalando dependencias...${NC}"
                    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq cmake make gcc g++ git > /dev/null 2>&1
                    echo -e "  ${C}Compilando BadVPN...${NC}"
                    cd /tmp || cd /root
                    rm -rf badvpn
                    git clone https://github.com/ambrop72/badvpn.git > /dev/null 2>&1
                    cd /tmp/badvpn && mkdir -p build && cd build
                    cmake .. -DBUILD_NOTHING_BY_DEFAULT=1 -DBUILD_UDPGW=1 > /dev/null 2>&1
                    make > /dev/null 2>&1
                    cd /tmp
                    if [ -f /tmp/badvpn/build/udpgw/badvpn-udpgw ] && [ -s /tmp/badvpn/build/udpgw/badvpn-udpgw ]; then
                        cp /tmp/badvpn/build/udpgw/badvpn-udpgw /usr/local/bin/
                        chmod +x /usr/local/bin/badvpn-udpgw
                        echo -e "  ${G}OK Binario compilado${NC}"
                    else
                        echo -e "  ${R}Error: compilacion fallida${NC}"
                        read -p "  ENTER..."; return
                    fi
                fi
                for PORT in 7200 7300; do
                    cat > $DIR_SERVICES/badvpn-${PORT}.service << EOF
[Unit]
Description=BadVPN UDP Gateway ${PORT}
After=network.target
[Service]
Type=simple
ExecStart=/usr/local/bin/badvpn-udpgw --listen-addr 127.0.0.1:${PORT} --max-clients 500 --max-connections-for-client 10
Restart=always
RestartSec=5
[Install]
WantedBy=multi-user.target
EOF
                    systemctl daemon-reload; systemctl enable badvpn-${PORT}; systemctl start badvpn-${PORT}
                done
                echo -e "  ${G}OK BadVPN 7200 y 7300${NC}"; sleep 2 ;;
            2) systemctl start badvpn-7200 badvpn-7300 && echo -e "  ${G}Iniciado${NC}"; sleep 1 ;;
            3) systemctl stop badvpn-7200 badvpn-7300 && echo -e "  ${Y}Detenido${NC}"; sleep 1 ;;
            4) systemctl restart badvpn-7200 badvpn-7300 && echo -e "  ${G}Reiniciado${NC}"; sleep 1 ;;
            5)
                read -p "  Puerto: " BPORT
                cat > $DIR_SERVICES/badvpn-${BPORT}.service << EOF
[Unit]
Description=BadVPN UDP Gateway ${BPORT}
After=network.target
[Service]
Type=simple
ExecStart=/usr/local/bin/badvpn-udpgw --listen-addr 127.0.0.1:${BPORT} --max-clients 500
Restart=always
RestartSec=5
[Install]
WantedBy=multi-user.target
EOF
                systemctl daemon-reload; systemctl enable badvpn-${BPORT}; systemctl start badvpn-${BPORT}
                echo -e "  ${G}OK BadVPN puerto ${BPORT}${NC}"; sleep 2 ;;
            0) break ;;
        esac
    done
}

# ══════════════════════════════════════════
#   UDP CUSTOM
# ══════════════════════════════════════════

menu_udp() {
    EXCLUDE_PORTS="5300,5667,8443,36712,6000:19999"

    while true; do
        banner; sep; echo -e "  ${Y}    UDP CUSTOM${NC}"; sep; echo ""
        ps aux | grep -i "udp-custom\|UDP-Custom" | grep -v grep | grep -q . && echo -e "  UDP Custom ${G}[ON]${NC}" || echo -e "  UDP Custom ${R}[OFF]${NC}"
        echo ""; sep
        echo -e "  ${W}[1]${NC} Instalar UDP Custom"
        echo -e "  ${W}[2]${NC} Iniciar"
        echo -e "  ${W}[3]${NC} Detener"
        echo -e "  ${W}[4]${NC} Reiniciar"
        echo -e "  ${W}[5]${NC} Ver estado"
        echo -e "  ${W}[0]${NC} Volver"; sep
        read -p "  Opcion: " OPT
        case $OPT in
            1)
                echo -e "\n  ${C}Instalando UDP Custom (Epro Dev Team)...${NC}"
                wget -O /tmp/install-udp "https://drive.usercontent.google.com/download?id=1S3IE25v_fyUfCLslnujFBSBMNunDHDk2&export=download&confirm=t"
                chmod +x /tmp/install-udp; bash /tmp/install-udp $EXCLUDE_PORTS
                echo -e "  ${G}UDP Custom instalado correctamente ${NC}"; sleep 2 ;;
            2) systemctl start udp-custom 2>/dev/null || (/root/udp/udp-custom server -exclude $EXCLUDE_PORTS &); echo -e "  ${G}Iniciado${NC}"; sleep 1 ;;
            3) systemctl stop udp-custom 2>/dev/null; pkill -f udp-custom 2>/dev/null; echo -e "  ${Y}Detenido${NC}"; sleep 1 ;;
            4) pkill -f udp-custom 2>/dev/null; sleep 1; systemctl start udp-custom 2>/dev/null || (/root/udp/udp-custom server -exclude $EXCLUDE_PORTS &); echo -e "  ${G}Reiniciado${NC}"; sleep 1 ;;
            5) ss -ulnp | grep udp; echo ""; read -p "  ENTER..." ;;
            0) break ;;
        esac
    done
}

# ══════════════════════════════════════════
#   SSL/TLS STUNNEL (PUERTO PÚBLICO ELEGIBLE)
# ══════════════════════════════════════════

menu_ssl() {
    while true; do
        banner; sep; echo -e "  ${Y}   SSL/TLS STUNNEL${NC}"; sep; echo ""
        echo -e "  Stunnel $(status_service stunnel4)"
        SSL_CURR=$(cat /etc/dealer-adm/ssl_port 2>/dev/null)
        [ -n "$SSL_CURR" ] && echo -e "  Puerto SSL: ${Y}${SSL_CURR}${NC} $(status_port $SSL_CURR)"
        echo ""; sep
        echo -e "  ${W}[1]${NC} Instalar SSL/TLS Stunnel"
        echo -e "  ${W}[2]${NC} Iniciar"
        echo -e "  ${W}[3]${NC} Detener"
        echo -e "  ${W}[4]${NC} Reiniciar SSL"
        echo -e "  ${W}[0]${NC} Volver"; sep
        read -p "  Opcion: " OPT
        case $OPT in
            1)
                DEBIAN_FRONTEND=noninteractive apt-get install -y -qq stunnel4 > /dev/null 2>&1
                read -p "  Digita el puerto público para SSL (default 443): " SSL_PORT; SSL_PORT=${SSL_PORT:-443}
                SSL_PORT=$(echo "$SSL_PORT" | tr -dc '0-9')
                [ -z "$SSL_PORT" ] && continue

                echo "$SSL_PORT" > /etc/dealer-adm/ssl_port

                TARGET_MULTI=$(head -n 1 /etc/dealer-adm/multiport_ports.db 2>/dev/null)
                if [ -z "$TARGET_MULTI" ]; then
                    activar_puerto_compartido "ssl" "80"
                    TARGET_MULTI=80
                fi

                openssl req -new -x509 -days 3650 -nodes -out /etc/stunnel/stunnel.pem -keyout /etc/stunnel/stunnel.pem -subj "/C=US/ST=Miami/L=Miami/O=DEALER/CN=dealervpn" 2>/dev/null
                
                cat > /etc/stunnel/stunnel.conf << EOF
pid = /var/run/stunnel4/stunnel.pid
cert = /etc/stunnel/stunnel.pem
socket = a:SO_REUSEADDR=1
[dealer_multi_ssl]
accept = ${SSL_PORT}
connect = 127.0.0.1:${TARGET_MULTI}
EOF
                bhttp_abrir_firewall "$SSL_PORT"
                sed -i 's/ENABLED=0/ENABLED=1/' /etc/default/stunnel4 2>/dev/null
                systemctl enable stunnel4 >/dev/null 2>&1
                systemctl restart stunnel4
                echo -e "\n  ${G}[OK] SSL/TLS activo en puerto ${SSL_PORT} (Compatible con todos los protocolos)${NC}"; sleep 2 ;;
            2) systemctl start stunnel4 && echo -e "  ${G}Iniciado${NC}"; sleep 1 ;;
            3) systemctl stop stunnel4 && echo -e "  ${Y}Detenido${NC}"; sleep 1 ;;
            4) systemctl restart stunnel4 && echo -e "  ${G}Reiniciado${NC}"; sleep 1 ;;
            0) break ;;
        esac
    done
}

# ══════════════════════════════════════════
#   V2RAY (PUERTO INTERNO OCULTO 10080 + PUERTO PÚBLICO ELEGIBLE)
# ══════════════════════════════════════════

menu_v2ray() {
    while true; do
        banner; sep
        echo -e "  ${NEON}◆ V2RAY VMESS${NC}"; sep; echo ""
        echo -e "  V2Ray $(status_service v2ray)"
        if [ -s /etc/dealer-adm/public_ports_v2ray.db ]; then
            V2_PUBS=$(paste -sd "," /etc/dealer-adm/public_ports_v2ray.db)
            echo -e "  Puertos públicos activos: ${Y}${V2_PUBS}${NC}"
        fi
        echo ""; sep
        printf " ${Y}❬1❭ [+] Instalar V2Ray      ❬2❭ [+] Agregar puerto público${NC}\n"
        printf " ${Y}❬3❭ [-] Eliminar puerto     ❬4❭ [>] Iniciar${NC}\n"
        printf " ${Y}❬5❭ [X] Detener             ❬6❭ [*] Reiniciar${NC}\n"
        printf " ${Y}❬7❭ [U] Crear usuario       ❬8❭ [L] Ver usuarios${NC}\n"
        printf " ${R}❬9❭ [!] Desinstalar V2Ray${NC}\n"
        sep
        printf " ${R}❬0❭ Volver${NC}\n"; sep; echo ""
        read -p " Opcion: " OPT
        case $OPT in
            1)
                read -p "  Dominio (para SSL / Host): " DOMAIN
                read -p "  Digita el puerto público para V2Ray (ej: 80, 8080): " V2_PUB_PORT
                V2_PUB_PORT=$(echo "$V2_PUB_PORT" | tr -dc '0-9')
                [ -z "$V2_PUB_PORT" ] && continue

                EMAIL="admin@${DOMAIN#*.}"
                echo -e "  ${C}Instalando V2Ray...${NC}"
                bash <(curl -s https://raw.githubusercontent.com/v2fly/fhs-install-v2ray/master/install-release.sh) > /dev/null 2>&1
                echo -e "  ${C}Obteniendo certificado SSL...${NC}"
                DEBIAN_FRONTEND=noninteractive apt-get install -y -qq certbot > /dev/null 2>&1
                systemctl stop dealer-multi-80 2>/dev/null || true
                pkill -f "python3.*:80" 2>/dev/null; sleep 1
                certbot certonly --standalone -d $DOMAIN --non-interactive --agree-tos -m $EMAIL
                systemctl start dealer-multi-80 2>/dev/null || true
                chmod 755 /etc/letsencrypt/live/ /etc/letsencrypt/archive/ 2>/dev/null
                chmod 644 /etc/letsencrypt/live/$DOMAIN/*.pem 2>/dev/null
                chmod 644 /etc/letsencrypt/archive/$DOMAIN/*.pem 2>/dev/null

                cat > /usr/local/etc/v2ray/config.json << EOF
{
  "log": { "loglevel": "warning" },
  "inbounds": [
    {
      "listen": "127.0.0.1",
      "port": 10080,
      "protocol": "vmess",
      "settings": { "clients": [] },
      "streamSettings": {
        "network": "ws",
        "security": "none",
        "wsSettings": { "path": "/v2ray" }
      }
    }
  ],
  "outbounds": [ { "protocol": "freedom" } ]
}
EOF
                mkdir -p /etc/dealer-adm
                echo "$DOMAIN" > /etc/dealer-adm/v2ray_domain
                systemctl enable v2ray >/dev/null 2>&1
                systemctl restart v2ray

                activar_puerto_compartido "v2ray" "$V2_PUB_PORT"
                echo -e "  ${G}[OK] V2Ray activo en puerto público ${V2_PUB_PORT} (Path: /v2ray)${NC}"; sleep 2 ;;
            2)
                banner; sep
                echo -e "  ${Y}  AGREGAR PUERTO PÚBLICO V2RAY${NC}"; sep; echo ""
                read -p "  Digita el nuevo puerto público (ej: 80, 8080, 8880): " V2_NEW_P
                V2_NEW_P=$(echo "$V2_NEW_P" | tr -dc '0-9')
                [ -z "$V2_NEW_P" ] && continue
                activar_puerto_compartido "v2ray" "$V2_NEW_P"
                echo -e "  ${G}[OK] Puerto ${V2_NEW_P} agregado a V2Ray${NC}"; sleep 2 ;;
            3)
                banner; sep; echo -e "  ${R}  ELIMINAR PUERTO PÚBLICO V2RAY${NC}"; sep; echo ""
                read -p "  Puerto a eliminar: " DEL_P
                DEL_P=$(echo "$DEL_P" | tr -dc '0-9')
                [ -z "$DEL_P" ] && continue
                eliminar_puerto_compartido "v2ray" "$DEL_P"
                echo -e "  ${G}[OK] Puerto ${DEL_P} eliminado de V2Ray${NC}"; sleep 1 ;;
            4) systemctl start v2ray && echo -e "  ${G}Iniciado${NC}"; sleep 1 ;;
            5) systemctl stop v2ray && echo -e "  ${Y}Detenido${NC}"; sleep 1 ;;
            6) systemctl restart v2ray && echo -e "  ${G}Reiniciado${NC}"; sleep 1 ;;
            7)
                banner; sep; echo -e "  ${Y}  CREAR USUARIO VMESS${NC}"; sep; echo ""
                read -p "  Nombre del perfil: " VNAME
                [ -z "$VNAME" ] && continue
                DEFAULT_V2_P=$(head -n 1 /etc/dealer-adm/public_ports_v2ray.db 2>/dev/null)
                DEFAULT_V2_P=${DEFAULT_V2_P:-80}
                read -p "  Puerto de conexión [default ${DEFAULT_V2_P}]: " CLIENT_PORT; CLIENT_PORT=${CLIENT_PORT:-$DEFAULT_V2_P}
                read -p "  Dias de validez (default 30): " V2_DAYS; V2_DAYS=${V2_DAYS:-30}
                EXP_SHOW=$(date -d "+${V2_DAYS} days" +%d/%m/%Y)
                VDOMAIN=$(cat /etc/dealer-adm/v2ray_domain 2>/dev/null || hostname -I | awk '{print $1}')
                python3 - << PYEOF
import json, uuid, base64, datetime
name, days, domain, out_port = "$VNAME", int("$V2_DAYS"), "$VDOMAIN", str("$CLIENT_PORT")
with open('/usr/local/etc/v2ray/config.json') as f: config = json.load(f)
inbounds = config.get('inbounds', [])
if not inbounds: print("V2Ray no instalado"); exit(1)
ib = inbounds[0]
uid = str(uuid.uuid4())
exp = (datetime.datetime.now() + datetime.timedelta(days=days)).strftime("%Y-%m-%d")
if 'clients' not in ib['settings']: ib['settings']['clients'] = []
ib['settings']['clients'].append({"id": uid, "alterId": 0, "email": name, "expires": exp})
with open('/usr/local/etc/v2ray/config.json', 'w') as f: json.dump(config, f, indent=2)
out_tls = "tls" if out_port == "443" else ""
vmess = {"v":"2","ps":name,"add":domain,"port":out_port,"id":uid,"aid":"0","net":"ws","type":"none","host":domain,"path":"/v2ray","tls":out_tls}
link = "vmess://" + base64.b64encode(json.dumps(vmess).encode()).decode()
print("")
print("\033[1;96m◆━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━◆\033[0m")
print("  \033[1;32m[OK] CUENTA VMESS CREADA\033[0m")
print("\033[1;96m◆━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━◆\033[0m")
print(f"  \033[1;96m◈\033[0m \033[2;37mPerfil :\033[0m  \033[1;97m{name}\033[0m")
print(f"  \033[1;96m◈\033[0m \033[2;37mHost   :\033[0m  \033[1;97m{domain}\033[0m")
print(f"  \033[1;96m◈\033[0m \033[2;37mPuerto :\033[0m  \033[1;33m{out_port}\033[0m")
print(f"  \033[1;96m◈\033[0m \033[2;37mRed    :\033[0m  \033[1;96mws (/v2ray)\033[0m")
print(f"  \033[1;96m◈\033[0m \033[2;37mExpira :\033[0m  \033[1;33m$EXP_SHOW\033[0m")
print("\033[1;96m◆━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━◆\033[0m")
print("  \033[1;96m[KEY] VMESS LINK:\033[0m")
print("")
print("\033[1;97m" + link + "\033[0m")
print("")
print("\033[1;96m◆━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━◆\033[0m")
PYEOF
                systemctl restart v2ray; read -p "  ENTER..." ;;
            8)
                python3 -c "
import json
try:
    with open('/usr/local/etc/v2ray/config.json') as f: c=json.load(f)
    for ib in c['inbounds']:
        for u in ib['settings'].get('clients',[]):
            print(f'    - {u.get(\"email\",\"?\")} | expira: {u.get(\"expires\",\"sin exp\")}')
except Exception as e: print(f'Error: {e}')
"; read -p "  ENTER..." ;;
            9)
                read -p "  Confirmar desinstalar V2Ray (si/no): " CONFIRM
                if [ "$CONFIRM" = "si" ]; then
                    if [ -s /etc/dealer-adm/public_ports_v2ray.db ]; then
                        while read -r P; do
                            [ -n "$P" ] && eliminar_puerto_compartido "v2ray" "$P"
                        done < /etc/dealer-adm/public_ports_v2ray.db
                    fi
                    systemctl stop v2ray; systemctl disable v2ray
                    bash <(curl -s https://raw.githubusercontent.com/v2fly/fhs-install-v2ray/master/install-release.sh) --remove > /dev/null 2>&1
                    rm -f /etc/dealer-adm/v2ray_domain /etc/dealer-adm/public_ports_v2ray.db
                    echo -e "  ${G}OK V2Ray desinstalado${NC}"; sleep 2
                fi ;;
            0) break ;;
            *) echo -e "  ${R}Opcion invalida${NC}"; sleep 1 ;;
        esac
    done
}

# ══════════════════════════════════════════
#   ZIV VPN
# ══════════════════════════════════════════

menu_ziv() {
    while true; do
        banner; sep; echo -e "  ${Y}    ZIVPN UDP${NC}"; sep; echo ""
        echo -e "  ZIV VPN $(status_service zivpn)"
        [ -f /etc/zivpn/config.json ] && PORT=$(cat /etc/zivpn/config.json | python3 -c "import json,sys; print(json.load(sys.stdin).get('listen',':5667').replace(':',''))" 2>/dev/null) && echo -e "  Puerto: ${Y}${PORT}${NC}"
        echo ""; sep
        echo -e "  ${W}[1]${NC} Instalar ZIV VPN V2 (Recomendado)"
        echo -e "  ${W}[2]${NC} Instalar ZIV VPN V1"
        echo -e "  ${W}[3]${NC} Iniciar"
        echo -e "  ${W}[4]${NC} Detener"
        echo -e "  ${W}[5]${NC} Reiniciar"
        echo -e "  ${W}[6]${NC} Ver configuracion"
        echo -e "  ${W}[7]${NC} Desinstalar"
        echo -e "  ${W}[0]${NC} Volver"; sep
        read -p "  Opcion: " OPT
        case $OPT in
            1) 
                bash <(curl -fsSL https://raw.githubusercontent.com/powermx/zivpn/main/ziv2.sh)
                sincronizar_usuarios_zivpn >/dev/null 2>&1
                ;;
            2) 
                bash <(curl -fsSL https://raw.githubusercontent.com/powermx/zivpn/main/ziv1.sh)
                sincronizar_usuarios_zivpn >/dev/null 2>&1
                ;;
            3) 
                sincronizar_usuarios_zivpn >/dev/null 2>&1
                systemctl start zivpn && echo -e "  ${G}Iniciado${NC}"; sleep 1 
                ;;
            4) 
                systemctl stop zivpn && echo -e "  ${Y}Detenido${NC}"; sleep 1 
                ;;
            5) 
                sincronizar_usuarios_zivpn >/dev/null 2>&1
                systemctl restart zivpn && echo -e "  ${G}Reiniciado${NC}"; sleep 1 
                ;;
            6) 
                cat /etc/zivpn/config.json 2>/dev/null; echo ""; read -p "  ENTER..." 
                ;;
            7) 
                bash <(curl -fsSL https://raw.githubusercontent.com/powermx/zivpn/main/uninstall.sh) 2>/dev/null; echo -e "  ${G}Desinstalado${NC}"; sleep 1 
                ;;
            0) break ;;
        esac
    done
}

aplicar_passwords_ziv() {
    [ ! -f /etc/zivpn/users.json ] && echo "[]" > /etc/zivpn/users.json
    python3 - << PYEOF
import json, datetime
with open("/etc/zivpn/users.json") as f: users = json.load(f)
now = datetime.datetime.now()
active = [u["password"] for u in users if datetime.datetime.fromisoformat(u["expires"].split("+")[0].split(".")[0]) > now]
if not active: active = ["zi"]
with open("/etc/zivpn/config.json") as f: config = json.load(f)
existing = config["auth"]["config"]
merged = list(set(existing + active))
config["auth"]["config"] = merged
with open("/etc/zivpn/config.json", "w") as f: json.dump(config, f, indent=2)
PYEOF
    systemctl restart zivpn 2>/dev/null
}

crear_user_ziv() {
    banner; sep; echo -e "  ${Y}  CREAR USUARIO ZIV VPN${NC}"; sep; echo ""
    read -p "  Contraseña: " ZIV_PASS
    [ -z "$ZIV_PASS" ] && echo -e "  ${R}Contraseña requerida${NC}" && sleep 1 && return
    read -p "  Dias de validez (default 30): " ZIV_DAYS; ZIV_DAYS=${ZIV_DAYS:-30}
    EXP_DATE=$(date -d "+${ZIV_DAYS} days" -Iseconds)
    EXP_SHOW=$(date -d "+${ZIV_DAYS} days" +"%d/%m/%Y")
    SERVER_IP=$(curl -s -4 ifconfig.me 2>/dev/null || ip -4 addr show scope global | grep inet | awk '{print $2}' | cut -d/ -f1 | head -1)
    [ ! -f /etc/zivpn/users.json ] && echo "[]" > /etc/zivpn/users.json
    python3 - << PYEOF
import json, datetime
with open("/etc/zivpn/users.json") as f: users = json.load(f)
users.append({"password": "$ZIV_PASS", "expires": "$EXP_DATE", "created": datetime.datetime.now().isoformat()})
with open("/etc/zivpn/users.json", "w") as f: json.dump(users, f, indent=2)
PYEOF
    aplicar_passwords_ziv
    echo ""; sep
    echo -e "  ${Y}  CREDENCIALES ZIVPN${NC}"; sep
    echo -e "  ${W}IP:${NC}        $SERVER_IP"
    echo -e "  ${W}Puerto:${NC}    5667"
    echo -e "  ${W}Pass:${NC}      $ZIV_PASS"
    echo -e "  ${W}Expira:${NC}    $EXP_SHOW ($ZIV_DAYS dias)"
    echo ""; sep; read -p "  ENTER..."
}

listar_users_ziv() {
    banner; sep; echo -e "  ${Y}  USUARIOS ZIVPN${NC}"; sep; echo ""
    [ ! -f /etc/zivpn/users.json ] && echo "[]" > /etc/zivpn/users.json
    python3 - << PYEOF
import json, datetime
with open("/etc/zivpn/users.json") as f: users = json.load(f)
if not users: print("  Sin usuarios")
else:
    now = datetime.datetime.now()
    for u in users:
        exp = datetime.datetime.fromisoformat(u["expires"])
        estado = "\033[0;32m[ACTIVO]\033[0m" if exp > now else "\033[0;31m[EXPIRADO]\033[0m"
        print(f"  Pass: {u['password']:<20} Expira: {exp.strftime('%d/%m/%Y')}  {estado}")
PYEOF
    echo ""; read -p "  ENTER..."
}

eliminar_user_ziv() {
    banner; sep; echo -e "  ${R}  ELIMINAR USUARIO ZIVPN${NC}"; sep; echo ""
    [ ! -f /etc/zivpn/users.json ] && echo "[]" > /etc/zivpn/users.json
    python3 -c "
import json
with open('/etc/zivpn/users.json') as f: u=json.load(f)
[print(f'  - {x[\"password\"]}') for x in u] if u else print('  Sin usuarios')
"
    echo ""; read -p "  Contraseña a eliminar: " DEL_PASS
    python3 - << PYEOF
import json
with open("/etc/zivpn/users.json") as f: users = json.load(f)
users = [u for u in users if u["password"] != "$DEL_PASS"]
with open("/etc/zivpn/users.json", "w") as f: json.dump(users, f, indent=2)
PYEOF
    aplicar_passwords_ziv; echo -e "  ${G}Eliminado${NC}"; sleep 1
}

limpiar_expirados_ziv() {
    [ ! -f /etc/zivpn/users.json ] && echo "[]" > /etc/zivpn/users.json
    python3 - << PYEOF
import json, datetime
with open("/etc/zivpn/users.json") as f: users = json.load(f)
now = datetime.datetime.now()
activos = [u for u in users if datetime.datetime.fromisoformat(u["expires"]) > now]
exp = len(users) - len(activos)
with open("/etc/zivpn/users.json", "w") as f: json.dump(activos, f, indent=2)
print(f"  {exp} expirados eliminados" if exp > 0 else "  Sin expirados")
PYEOF
}

menu_users_ziv() {
    while true; do
        banner; sep; echo -e "  ${Y}    USUARIOS ZIVPN${NC}"; sep; echo ""
        [ ! -f /etc/zivpn/users.json ] && echo "[]" > /etc/zivpn/users.json
        TOTAL=$(python3 -c "import json; print(len(json.load(open('/etc/zivpn/users.json'))))" 2>/dev/null || echo 0)
        echo -e "  Total usuarios: ${G}${TOTAL}${NC}"
        echo -e "  ZIV VPN: $(status_service zivpn)"
        echo ""; sep
        echo -e "  ${W}[1]${NC} Crear usuario"
        echo -e "  ${W}[2]${NC} Listar usuarios"
        echo -e "  ${W}[3]${NC} Eliminar usuario"
        echo -e "  ${W}[4]${NC} Limpiar expirados"
        echo -e "  ${W}[5]${NC} ZIVPN Online"
        echo -e "  ${W}[0]${NC} Volver"; sep
        read -p "  Opción: " OPT
        case $OPT in
            1) crear_user_ziv ;;
            2) listar_users_ziv ;;
            3) eliminar_user_ziv ;;
            4) limpiar_expirados_ziv; aplicar_passwords_ziv; echo -e "  ${G}Limpiado${NC}"; sleep 1 ;;
            5) usuarios_ziv_online_count ;;
            0) break ;;
            *) echo -e "  ${R}Opción inválida${NC}"; sleep 1 ;;
        esac
    done
}

# ══════════════════════════════════════════
#   USUARIOS SSH
# ══════════════════════════════════════════

listar_usuarios() {
    banner; sep
    echo -e "  ${Y}    USUARIOS REGISTRADOS${NC}"; sep; echo ""

    NUM=1
    TODAY_SEC=$(date +%s)

    for FILE in $(find /etc/dealer-adm/userDIR -type f -printf '%T@ %p\n' 2>/dev/null | sort -n | cut -d' ' -f2-); do
        [ ! -f "$FILE" ] && continue

        TIPO=$(grep '^tipo:' "$FILE" | cut -d' ' -f2-)
        NOMBRE=$(grep '^nombre:' "$FILE" | cut -d' ' -f2-)
        USUARIO=$(grep '^usuario:' "$FILE" | cut -d' ' -f2-)
        PASSWORD=$(grep '^password:' "$FILE" | cut -d' ' -f2-)
        FECHA=$(grep '^fecha:' "$FILE" | cut -d' ' -f2-)
        LIMITE=$(grep '^limite:' "$FILE" | cut -d' ' -f2-)

        [ -z "$USUARIO" ] && USUARIO=$(basename "$FILE")
        [ -z "$NOMBRE" ] && NOMBRE="$USUARIO"
        [ -z "$TIPO" ] && TIPO="ssh"
        [ -z "$LIMITE" ] && LIMITE="1"

        EXP_SEC=$(date -d "$FECHA" +%s 2>/dev/null || echo 0)
        if [ "$EXP_SEC" -le "$TODAY_SEC" ]; then
            FECHA_DISPLAY="${R}EXP${NC}"
        else
            FECHA_DISPLAY="${G}$(date -d "$FECHA" +%d-%m-%Y 2>/dev/null || echo "$FECHA")${NC}"
        fi

        case "$TIPO" in
            ssh)
                echo -e " ${W}[$NUM]${NC} ${G}$NOMBRE${NC}"
                echo -e "      └ ${G}SSH${NC} | ${W}$PASSWORD${NC} | Limite:${LIMITE} | Expira:${FECHA_DISPLAY}"
            ;;
            token)
                echo -e " ${W}[$NUM]${NC} ${Y}$NOMBRE${NC}"
                echo -e "      └ ${Y}TOKEN${NC} | ${W}$USUARIO${NC} | Expira:${FECHA_DISPLAY}"
            ;;
            hwid)
                echo -e " ${W}[$NUM]${NC} ${C}$NOMBRE${NC}"
                echo -e "      └ ${C}HWID${NC} | ${W}$USUARIO${NC} | Expira:${FECHA_DISPLAY}"
            ;;
            *)
                echo -e " ${W}[$NUM]${NC} ${G}$NOMBRE${NC}"
                echo -e "      └ ${W}$TIPO${NC} | ${W}$USUARIO${NC} | Expira:${FECHA_DISPLAY}"
            ;;
        esac

        ((NUM++))
    done

    echo ""; sep; read -p "  Presiona ENTER para continuar..."
}

crear_usuario() {
    while true; do
        banner
        sep
        echo -e "  ${Y}  CREAR USUARIO${NC}"
        sep
        echo ""

        echo -e "  ${W}[1]${NC} SSH | DROPBEAR"
        echo -e "  ${W}[2]${NC} HWID"
        echo -e "  ${W}[3]${NC} TOKEN"
        echo -e "  ${W}[4]${NC} PASSWORD TOKEN"
        echo -e "  ${W}[0]${NC} Volver"

        echo ""
        sep

        read -p "  Opcion: " OP

        case $OP in
            1) crear_usuario_ssh ;;
            2) crear_usuario_hwid ;;
            3) crear_usuario_token ;;
            4) modificar_password_token ;;
            0) break ;;
        esac
    done
}

crear_usuario_ssh() {
    banner; sep; echo -e "   ${Y}    CREAR USUARIO SSH${NC}"; sep; echo ""

    read -p "  Nombre de usuario: " USR_NAME
    [ -z "$USR_NAME" ] && echo -e "  ${R}Nombre requerido${NC}" && sleep 1 && return

    read -p "  Contraseña (ENTER para generar): " USR_PASS
    [ -z "$USR_PASS" ] && USR_PASS=$(cat /dev/urandom | tr -dc 'a-zA-Z0-9' | fold -w 10 | head -n 1) && echo -e "  ${G}Generada: ${W}${USR_PASS}${NC}"

    read -p "  Dias de validez (default 30): " USR_DAYS
    USR_DAYS=${USR_DAYS:-30}

    read -p "  Limite de conexiones (default 1): " USR_LIMIT
    USR_LIMIT=${USR_LIMIT:-1}

    EXP_DATE=$(date -d "+${USR_DAYS} days" +%Y-%m-%d)
    EXP_SHOW=$(date -d "+${USR_DAYS} days" +%d/%m/%Y)

    SERVER_IP=$(curl -s -4 ifconfig.me 2>/dev/null || ip -4 addr show scope global | grep inet | awk '{print $2}' | cut -d/ -f1 | head -1)

    echo ""
    echo -e "  ${C}Creando usuario...${NC}"

    if id "$USR_NAME" &>/dev/null; then
        usermod -e "$EXP_DATE" "$USR_NAME"
        echo "$USR_NAME:$USR_PASS" | chpasswd
    else
        useradd -M -s /bin/false -e "$EXP_DATE" "$USR_NAME"
        echo "$USR_NAME:$USR_PASS" | chpasswd
        chage -E "$EXP_DATE" -M 99999 "$USR_NAME"
        usermod -f 0 "$USR_NAME"
    fi

    mkdir -p /etc/dealer-adm/userDIR

    cat > /etc/dealer-adm/userDIR/$USR_NAME << EOF
tipo: ssh
nombre: $USR_NAME
usuario: $USR_NAME
password: $USR_PASS
fecha: $EXP_DATE
limite: $USR_LIMIT
EOF

    if [ -f /etc/dealer-adm/scripts/sync_hysteria.sh ]; then
        /etc/dealer-adm/scripts/sync_hysteria.sh "$USR_NAME" "$USR_PASS"
    fi

    if [ -f /etc/zivpn/passwords.db ]; then
        if ! grep -q "^$USR_NAME|" /etc/zivpn/passwords.db; then
            echo "$USR_NAME|$USR_PASS|$EXP_DATE|active" >> /etc/zivpn/passwords.db
            if [ -f /etc/dealer-adm/scripts/zivpn_manager.sh ]; then
                bash /etc/dealer-adm/scripts/zivpn_manager.sh rebuild_zivpn_json >/dev/null 2>&1
            fi
        fi
    fi

    echo ""
    sep
    echo -e "  ${Y}    CREDENCIALES${NC}"
    sep

    echo -e "  ${W}Usuario:${NC}  $USR_NAME"
    echo -e "  ${W}Password:${NC} $USR_PASS"
    echo -e "  ${W}IP:${NC}        $SERVER_IP"
    echo -e "  ${W}Expira:${NC}    $EXP_SHOW ($USR_DAYS dias)"
    echo ""
    sep
    echo -e "  ${Y}    CONEXIONES DISPONIBLES${NC}"
    sep
    echo ""
    echo -e "  ${C}SSH Directo:${NC}"
    echo -e "  ${W}$SERVER_IP:22@$USR_NAME:$USR_PASS${NC}"
    echo ""

    if systemctl is-active --quiet bhttp-internal 2>/dev/null && [ -s "$CONFIG_BHTTP_DB" ]; then
        B_P=$(paste -sd "," "$CONFIG_BHTTP_DB")
        echo -e "  ${C}BHTTP (Puerto ${B_P}):${NC}"
        echo -e "  ${W}$SERVER_IP:${B_P}@$USR_NAME:$USR_PASS${NC}"
        echo ""
    fi

    if hcr_estado_activo; then
        H_P=$(paste -sd "," "$CONFIG_HCR_DB")
        echo -e "  ${C}HCR (Puerto ${H_P}):${NC}"
        echo -e "  ${W}$SERVER_IP:${H_P}@$USR_NAME:$USR_PASS${NC}"
        echo ""
    fi

    if systemctl is-active --quiet ws-proxy-internal 2>/dev/null && [ -s /etc/dealer-adm/public_ports_ws.db ]; then
        W_P=$(paste -sd "," /etc/dealer-adm/public_ports_ws.db)
        echo -e "  ${C}WebSocket (Puerto ${W_P}):${NC}"
        echo -e "  ${W}$SERVER_IP:${W_P}@$USR_NAME:$USR_PASS${NC}"
        echo ""
    fi

    if systemctl is-active --quiet stunnel4 2>/dev/null; then
        S_P=$(cat /etc/dealer-adm/ssl_port 2>/dev/null || echo "443")
        echo -e "  ${C}SSL/TLS (${S_P}):${NC}"
        echo -e "  ${W}$SERVER_IP:${S_P}@$USR_NAME:$USR_PASS${NC}"
        echo ""
    fi

    ps aux | grep -i "udp-custom\|UDP-Custom" | grep -v grep | grep -q . && echo -e "  ${C}UDP Custom:${NC}" && echo -e "  ${W}$SERVER_IP:1-65535@$USR_NAME:$USR_PASS${NC}" && echo ""

    systemctl is-active --quiet zivpn 2>/dev/null && echo -e "  ${C}ZIVPN UDP:${NC}" && echo -e "  ${W}$SERVER_IP:5667@$USR_NAME:$USR_PASS${NC}" && echo ""

    (systemctl is-active --quiet badvpn-7200 2>/dev/null || systemctl is-active --quiet badvpn-7300 2>/dev/null) && \
    echo -e "  ${C}BadVPN:${NC}" && \
    systemctl is-active --quiet badvpn-7200 && echo -e "  ${W}Puerto 7200 activo${NC}" && \
    systemctl is-active --quiet badvpn-7300 && echo -e "  ${W}Puerto 7300 activo${NC}" && echo ""

    if [ -f /etc/hysteria/config.json ]; then
        echo -e "  ${C}UDP Hysteria:${NC}"
        echo -e "  ${W}$SERVER_IP@$USR_NAME:$USR_PASS${NC}"
        echo ""
    fi

    sep
    read -p "  ENTER..."
}

crear_usuario_hwid() {
    banner; sep; echo -e "   ${Y}    CREAR USUARIO HWID${NC}"; sep; echo ""

    read -p "  Nombre: " NOMBRE
    [ -z "$NOMBRE" ] && return

    read -p "  HWID : " HWID
    [ -z "$HWID" ] && return

    read -p "  Dias de validez (default 30): " USR_DAYS
    USR_DAYS=${USR_DAYS:-30}

    EXP_DATE=$(date -d "+${USR_DAYS} days" +%Y-%m-%d)
    EXP_SHOW=$(date -d "+${USR_DAYS} days" +%d/%m/%Y)

    SERVER_IP=$(curl -s -4 ifconfig.me 2>/dev/null || ip -4 addr show scope global | grep inet | awk '{print $2}' | cut -d/ -f1 | head -1)

    echo ""
    echo -e "  ${C}Creando usuario HWID...${NC}"

    LINUX_USER=$(echo "$HWID" | cut -c1-31)

    if id "$LINUX_USER" &>/dev/null; then
        usermod -e "$EXP_DATE" "$LINUX_USER"
        echo "$LINUX_USER:$HWID" | chpasswd
    else
        useradd -M -s /bin/false -e "$EXP_DATE" "$LINUX_USER"
        echo "$LINUX_USER:$HWID" | chpasswd
        chage -E "$EXP_DATE" -M 99999 "$LINUX_USER"
        usermod -f 0 "$LINUX_USER"
    fi

    mkdir -p /etc/dealer-adm/userDIR
    cat > /etc/dealer-adm/userDIR/$HWID << EOF
tipo: hwid
nombre: $NOMBRE
usuario: $HWID
password: $HWID
linux_user: $LINUX_USER
fecha: $EXP_DATE
limite: 1
EOF

    echo ""
    sep
    echo -e "  ${Y}    DATOS HWID${NC}"
    sep

    echo -e "  ${W}Nombre:${NC}    $NOMBRE"
    echo -e "  ${W}HWID:${NC}      $HWID"
    echo -e "  ${W}Expira:${NC}    $EXP_SHOW"
    echo ""
    sep
    read -p "  ENTER..."
}

crear_usuario_token() {
    banner
    sep
    echo -e "  ${Y}    CREAR USUARIO TOKEN${NC}"
    sep
    echo ""

    if [ ! -f /etc/dealer-adm/token_password ]; then
        echo -e "  ${Y}No existe contraseña TOKEN global${NC}"
        echo ""
        read -p "  Crear contraseña TOKEN: " TOKEN_PASS
        [ -z "$TOKEN_PASS" ] && return
        echo "$TOKEN_PASS" > /etc/dealer-adm/token_password
    fi

    TOKEN_PASS=$(cat /etc/dealer-adm/token_password)

    read -p "  Nombre: " NOMBRE
    [ -z "$NOMBRE" ] && return

    read -p "  Token: " TOKEN
    [ -z "$TOKEN" ] && return

    read -p "  Dias de validez (default 30): " USR_DAYS
    USR_DAYS=${USR_DAYS:-30}

    EXP_DATE=$(date -d "+${USR_DAYS} days" +%Y-%m-%d)
    EXP_SHOW=$(date -d "+${USR_DAYS} days" +%d/%m/%Y)

    SERVER_IP=$(curl -s -4 ifconfig.me 2>/dev/null || ip -4 addr show scope global | grep inet | awk '{print $2}' | cut -d/ -f1 | head -1)

    echo ""
    echo -e "  ${C}Creando usuario TOKEN...${NC}"

    if id "$TOKEN" &>/dev/null; then
        usermod -e "$EXP_DATE" "$TOKEN"
        echo "$TOKEN:$TOKEN_PASS" | chpasswd
    else
        useradd -M -s /bin/false -e "$EXP_DATE" "$TOKEN"
        echo "$TOKEN:$TOKEN_PASS" | chpasswd
        chage -E "$EXP_DATE" -M 99999 "$TOKEN"
        usermod -f 0 "$TOKEN"
    fi

    cat > /etc/dealer-adm/userDIR/$TOKEN << EOF
tipo: token
nombre: $NOMBRE
usuario: $TOKEN
password: $TOKEN_PASS
fecha: $EXP_DATE
limite: 1
EOF

    if [ -f /etc/dealer-adm/scripts/sync_hysteria.sh ]; then
        /etc/dealer-adm/scripts/sync_hysteria.sh "$TOKEN" "$TOKEN_PASS"
    fi

    echo ""
    sep
    echo -e "  ${Y}    DATOS TOKEN${NC}"
    sep

    echo -e "  ${W}Nombre:${NC}      $NOMBRE"
    echo -e "  ${W}Token:${NC}       $TOKEN"
    echo -e "  ${W}Password:${NC}    $TOKEN_PASS"
    echo -e "  ${W}Expira:${NC}      $EXP_SHOW"

    echo ""
    echo -e "  ${C}Hysteria:${NC}"
    echo -e "  ${W}$SERVER_IP@$TOKEN:$TOKEN_PASS${NC}"

    echo ""
    sep
    read -p "  ENTER..."
}

modificar_password_token() {
    banner
    sep
    echo -e "  ${Y}  PASSWORD GLOBAL TOKEN${NC}"
    sep
    echo ""

    read -p "  Nueva contraseña TOKEN: " TOKEN_PASS
    [ -z "$TOKEN_PASS" ] && return
    echo "$TOKEN_PASS" > /etc/dealer-adm/token_password

    echo ""
    echo -e "  ${G}Password actualizada${NC}"
    sleep 2
}

crear_usuario_ssh_api() {
    USR_NAME="$1"
    USR_PASS="$2"
    USR_DAYS="${3:-30}"
    USR_LIMIT="${4:-1}"
    CREADOR_ID="${5:-0}"
    CREADOR_NOMBRE="${6:-ADMIN}"

    EXP_DATE=$(date -d "+${USR_DAYS} days" +%Y-%m-%d)

    if id "$USR_NAME" &>/dev/null; then
        usermod -e "$EXP_DATE" "$USR_NAME"
        echo "$USR_NAME:$USR_PASS" | chpasswd
    else
        useradd -M -s /bin/false -e "$EXP_DATE" "$USR_NAME"
        echo "$USR_NAME:$USR_PASS" | chpasswd
        chage -E "$EXP_DATE" -M 99999 "$USR_NAME"
        usermod -f 0 "$USR_NAME"
    fi

    mkdir -p /etc/dealer-adm/userDIR

    cat > /etc/dealer-adm/userDIR/$USR_NAME << EOF
tipo: ssh
nombre: $USR_NAME
usuario: $USR_NAME
password: $USR_PASS
fecha: $EXP_DATE
limite: $USR_LIMIT
creador_id: $CREADOR_ID
creador_nombre: $CREADOR_NOMBRE
EOF

    if [ -f /etc/hysteria/config.json ] && command -v jq >/dev/null 2>&1; then
        if ! jq -e --arg user "$USR_NAME" '
            .auth.config[] | startswith($user + ":")
        ' /etc/hysteria/config.json >/dev/null 2>&1; then
            TMPFILE=$(mktemp)
            jq --arg user "$USR_NAME" --arg pass "$USR_PASS" '
                .auth.config += [($user + ":" + $pass)]
            ' /etc/hysteria/config.json > "$TMPFILE"
            mv "$TMPFILE" /etc/hysteria/config.json
            systemctl restart hysteria-server >/dev/null 2>&1
        fi
    fi
}

crear_usuario_hwid_api() {
    NOMBRE="$1"
    HWID="$2"
    USR_DAYS="${3:-30}"
    CREADOR_ID="${4:-0}"
    CREADOR_NOMBRE="${5:-ADMIN}"

    EXP_DATE=$(date -d "+${USR_DAYS} days" +%Y-%m-%d)

    if id "$HWID" &>/dev/null; then
        usermod -e "$EXP_DATE" "$HWID"
        echo "$HWID:$HWID" | chpasswd
    else
        useradd -M -s /bin/false -e "$EXP_DATE" "$HWID"
        echo "$HWID:$HWID" | chpasswd
        chage -E "$EXP_DATE" -M 99999 "$HWID"
        usermod -f 0 "$HWID"
    fi

    mkdir -p /etc/dealer-adm/userDIR

    cat > /etc/dealer-adm/userDIR/$HWID << EOF
tipo: hwid
nombre: $NOMBRE
usuario: $HWID
password: HWID
fecha: $EXP_DATE
limite: 1
creador_id: $CREADOR_ID
creador_nombre: $CREADOR_NOMBRE
EOF

    if [ -f /etc/hysteria/config.json ] && command -v jq >/dev/null 2>&1; then
        if ! jq -e --arg user "$HWID" '
            .auth.config[] | startswith($user + ":")
        ' /etc/hysteria/config.json >/dev/null 2>&1; then
            TMPFILE=$(mktemp)
            jq --arg user "$HWID" --arg pass "$HWID" '
                .auth.config += [($user + ":" + $pass)]
            ' /etc/hysteria/config.json > "$TMPFILE"
            mv "$TMPFILE" /etc/hysteria/config.json
            systemctl restart hysteria-server >/dev/null 2>&1
        fi
    fi
}

crear_usuario_token_api() {
    NOMBRE="$1"
    TOKEN="$2"
    USR_DAYS="${3:-30}"
    CREADOR_ID="${4:-0}"
    CREADOR_NOMBRE="${5:-ADMIN}"

    [ ! -f /etc/dealer-adm/token_password ] && return 1
    TOKEN_PASS=$(cat /etc/dealer-adm/token_password)
    EXP_DATE=$(date -d "+${USR_DAYS} days" +%Y-%m-%d)

    if id "$TOKEN" &>/dev/null; then
        usermod -e "$EXP_DATE" "$TOKEN"
        echo "$TOKEN:$TOKEN_PASS" | chpasswd
    else
        useradd -M -s /bin/false -e "$EXP_DATE" "$TOKEN"
        echo "$TOKEN:$TOKEN_PASS" | chpasswd
        chage -E "$EXP_DATE" -M 99999 "$TOKEN"
        usermod -f 0 "$TOKEN"
    fi

    mkdir -p /etc/dealer-adm/userDIR

    cat > /etc/dealer-adm/userDIR/$TOKEN << EOF
tipo: token
nombre: $NOMBRE
usuario: $TOKEN
password: $TOKEN_PASS
fecha: $EXP_DATE
limite: 1
creador_id: $CREADOR_ID
creador_nombre: $CREADOR_NOMBRE
EOF

    if [ -f /etc/hysteria/config.json ] && command -v jq >/dev/null 2>&1; then
        if ! jq -e --arg user "$TOKEN" '
            .auth.config[] | startswith($user + ":")
        ' /etc/hysteria/config.json >/dev/null 2>&1; then
            TMPFILE=$(mktemp)
            jq --arg user "$TOKEN" --arg pass "$TOKEN_PASS" '
                .auth.config += [($user + ":" + $pass)]
            ' /etc/hysteria/config.json > "$TMPFILE"
            mv "$TMPFILE" /etc/hysteria/config.json
            systemctl restart hysteria-server >/dev/null 2>&1
        fi
    fi
}

renovar_usuario_api() {
    USER="$1"
    DAYS="${2:-30}"
    ADMIN_ID="${3:-0}"
    OWNER_ID="${4:-0}"

    [ -z "$USER" ] && return 1
    USER_FILE="/etc/dealer-adm/userDIR/$USER"
    [ ! -f "$USER_FILE" ] && return 1

    CREADOR_ID=$(grep '^creador_id:' "$USER_FILE" | cut -d' ' -f2-)
    if [ "$ADMIN_ID" != "$OWNER_ID" ]; then
        [ "$CREADOR_ID" != "$ADMIN_ID" ] && return 2
    fi

    EXP_DATE=$(date -d "+${DAYS} days" +%Y-%m-%d)

    if id "$USER" &>/dev/null; then
        usermod -e "$EXP_DATE" "$USER"
        chage -E "$EXP_DATE" "$USER"
    fi

    sed -i "s/^fecha:.*/fecha: $EXP_DATE/" "$USER_FILE"

    if [ -f /etc/zivpn/passwords.db ]; then
        if grep -q "^$USER|" /etc/zivpn/passwords.db; then
            awk -F"|" -v user="$USER" -v new_exp="$EXP_DATE" 'BEGIN{OFS="|"} $1==user {$3=new_exp} {print}' /etc/zivpn/passwords.db > tmp_zi.db && mv tmp_zi.db /etc/zivpn/passwords.db
            if [ -f /etc/dealer-adm/scripts/zivpn_manager.sh ]; then
                bash /etc/dealer-adm/scripts/zivpn_manager.sh rebuild >/dev/null 2>&1
            fi
        fi
    fi
}

eliminar_usuario_api() {
    USER="$1"
    ADMIN_ID="${2:-0}"
    OWNER_ID="${3:-0}"

    [ -z "$USER" ] && return 1
    USER_FILE="/etc/dealer-adm/userDIR/$USER"
    [ ! -f "$USER_FILE" ] && return 1

    CREADOR_ID=$(grep '^creador_id:' "$USER_FILE" | cut -d' ' -f2-)
    if [ "$ADMIN_ID" != "$OWNER_ID" ]; then
        [ "$CREADOR_ID" != "$ADMIN_ID" ] && return 2
    fi

    pkill -u "$USER" 2>/dev/null
    userdel -f "$USER" 2>/dev/null
    rm -f "$USER_FILE"

    if [ -f /etc/hysteria/config.json ] && command -v jq >/dev/null 2>&1; then
        TMPFILE=$(mktemp)
        jq --arg user "$USER" '
            .auth.config |= map(
                select(startswith($user + ":") | not)
            )
        ' /etc/hysteria/config.json > "$TMPFILE"
        mv "$TMPFILE" /etc/hysteria/config.json
        systemctl restart hysteria-server >/dev/null 2>&1
    fi
}

usuarios_online_api() {
    ADMIN_ID="${1:-0}"
    OWNER_ID="${2:-0}"

    for user in $(awk -F: '$3>=1000 && $1!="nobody" {print $1}' /etc/passwd); do
        ONLINE=$(ps -ef | grep -E "sshd: ${user}$" | grep -v grep | wc -l)
        [ "$ONLINE" -eq 0 ] && continue
        USER_FILE="/etc/dealer-adm/userDIR/$user"
        [ ! -f "$USER_FILE" ] && continue

        CREADOR_ID=$(grep '^creador_id:' "$USER_FILE" | cut -d' ' -f2-)
        [ -z "$CREADOR_ID" ] && CREADOR_ID="0"

        if [ "$ADMIN_ID" != "$OWNER_ID" ]; then
            [ "$CREADOR_ID" != "$ADMIN_ID" ] && continue
        fi

        NOMBRE=$(grep '^nombre:' "$USER_FILE" | cut -d' ' -f2-)
        [ -z "$NOMBRE" ] && NOMBRE="$user"
        LIMITE=$(grep '^limite:' "$USER_FILE" | awk '{print $2}')
        [ -z "$LIMITE" ] && LIMITE="1"
        TIPO=$(grep '^tipo:' "$USER_FILE" | awk '{print $2}')

        echo "$NOMBRE | $TIPO | $ONLINE/$LIMITE"
    done
}

usuarios_ssh_online_count() {
    banner
    sep
    echo -e "  ${Y}  USUARIOS ONLINE${NC}"
    sep
    echo ""

    CONTADOR=0
    while IFS= read -r LINEA; do
        [ -z "$LINEA" ] && continue
        CONTADOR=$((CONTADOR + 1))

        NOMBRE=$(echo "$LINEA" | cut -d'|' -f1 | xargs)
        TIPO=$(echo "$LINEA" | cut -d'|' -f2 | xargs)
        INFO=$(echo "$LINEA" | cut -d'|' -f3 | xargs)

        case "$TIPO" in
            ssh) TIPO_COLOR="${G}SSH${NC}" ;;
            token) TIPO_COLOR="\e[38;5;214mTOKEN${NC}" ;;
            hwid) TIPO_COLOR="\e[35mHWID${NC}" ;;
            *) TIPO_COLOR="$TIPO" ;;
        esac

        echo -e "  [${CONTADOR}].- ${NOMBRE} | ${TIPO_COLOR} | ${INFO}"
    done <<< "$(usuarios_online_api)"

    if [ "$CONTADOR" -eq 0 ]; then
        echo -e "  ${R}No hay usuarios conectados${NC}"
    fi

    echo ""
    sep
    echo -e "  ${G}TIENES${NC}  ${W}[ ${CONTADOR} ]${NC}  ${G}USUARIOS CONECTADOS${NC}"
    sep
    echo ""
    read -p "  ENTER..."
}

usuarios_ziv_online_count() {
    banner; sep; echo -e "  ${Y}    USUARIOS ONLINE ZIVPN UDP${NC}"; sep; echo ""

    ZIV_PORT=$(cat /etc/zivpn/config.json 2>/dev/null | python3 -c "import json,sys; print(json.load(sys.stdin).get('listen',':5667').replace(':',''))" 2>/dev/null)
    ZIV_PORT=${ZIV_PORT:-5667}

    CONTADOR=0
    echo -e "  ${C}Buscando conexiones activas en el puerto ${ZIV_PORT}...${NC}"
    echo " ──────────────────────────────────────────────────"

    IPS_CONECTADAS=$(ss -ulnp 2>/dev/null | grep ":$ZIV_PORT " | awk '{print $5}' | cut -d: -f1 | grep -vE '127.0.0.1|^$' | sort -u)

    if [ -n "$IPS_CONECTADAS" ]; then
        while read -r IP; do
            [ -z "$IP" ] && continue
            ((CONTADOR++))
            echo -e "  [${CONTADOR}] ◈ Cliente IP: ${G}${IP}${NC} conectado"
        done <<< "$IPS_CONECTADAS"
    fi

    echo ""; sep
    if [ "$CONTADOR" -eq 0 ]; then
        echo -e "  ${R}No hay clientes UDP conectados a ZIVPN en este momento.${NC}"
    else
        echo -e "  ${G}TIENES${NC}  ${W}[ ${CONTADOR} ]${NC}  ${G}CONEXIONES UDP ACTIVAS EN ZIVPN${NC}"
    fi
    sep; echo ""; read -p "  ENTER para continuar..."
}

obtener_usuario_api() {
    USER="$1"
    FILE="/etc/dealer-adm/userDIR/$USER"
    [ ! -f "$FILE" ] && return 1
    cat "$FILE"
}

listar_usuarios_api() {
    ADMIN_ID="${1:-0}"
    OWNER_ID="${2:-0}"

    for FILE in /etc/dealer-adm/userDIR/*; do
        [ ! -f "$FILE" ] && continue
        CREADOR_ID=$(grep '^creador_id:' "$FILE" | cut -d' ' -f2-)
        [ -z "$CREADOR_ID" ] && CREADOR_ID="0"

        if [ "$ADMIN_ID" != "$OWNER_ID" ]; then
            [ "$CREADOR_ID" != "$ADMIN_ID" ] && continue
        fi
        echo "----------------"
        cat "$FILE"
    done
}

crear_admin_api() {
    NOMBRE="$1"
    ADMIN_ID="$2"
    CREDITOS="${3:-0}"

    mkdir -p /etc/dealer-adm/admins
    ARCHIVO="/etc/dealer-adm/admins/$ADMIN_ID"
    ACTUALES=0

    if [ -f "$ARCHIVO" ]; then
        ACTUALES=$(grep '^creditos:' "$ARCHIVO" | awk '{print $2}')
        [ -z "$ACTUALES" ] && ACTUALES=0
    fi

    NUEVOS=$((ACTUALES + CREDITOS))

    cat > "$ARCHIVO" << EOF
nombre: $NOMBRE
id: $ADMIN_ID
creditos: $NUEVOS
EOF
}

listar_admins_api() {
    mkdir -p /etc/dealer-adm/admins
    for FILE in /etc/dealer-adm/admins/*; do
        [ ! -f "$FILE" ] && continue
        echo "----------------"
        cat "$FILE"
    done
}

obtener_creditos_api() {
    ADMIN_ID="$1"
    ARCHIVO="/etc/dealer-adm/admins/$ADMIN_ID"
    [ ! -f "$ARCHIVO" ] && { echo 0; return; }
    grep '^creditos:' "$ARCHIVO" | awk '{print $2}'
}

descontar_credito_api() {
    ADMIN_ID="$1"
    ARCHIVO="/etc/dealer-adm/admins/$ADMIN_ID"
    [ ! -f "$ARCHIVO" ] && return 1
    CREDITOS=$(grep '^creditos:' "$ARCHIVO" | awk '{print $2}')
    [ -z "$CREDITOS" ] && CREDITOS=0
    [ "$CREDITOS" -le 0 ] && return 1

    NUEVOS=$((CREDITOS - 1))
    sed -i "s/^creditos:.*/creditos: $NUEVOS/" "$ARCHIVO"
}

es_admin_api() {
    ADMIN_ID="$1"
    [ -f "/etc/dealer-adm/admins/$ADMIN_ID" ] && echo "1" || echo "0"
}

obtener_nombre_admin_api() {
    ADMIN_ID="$1"
    ARCHIVO="/etc/dealer-adm/admins/$ADMIN_ID"
    [ ! -f "$ARCHIVO" ] && return
    grep '^nombre:' "$ARCHIVO" | cut -d' ' -f2-
}

eliminar_admin_api() {
    ADMIN_ID="$1"
    rm -f "/etc/dealer-adm/admins/$ADMIN_ID"
}

admin_activo_api() {
    ADMIN_ID="$1"
    ARCHIVO="/etc/dealer-adm/admins/$ADMIN_ID"
    [ ! -f "$ARCHIVO" ] && { echo "0"; return; }

    CREDITOS=$(grep '^creditos:' "$ARCHIVO" | awk '{print $2}')
    [ -z "$CREDITOS" ] && CREDITOS=0

    if [ "$CREDITOS" -gt 0 ]; then
        echo "1"
        return
    fi

    HOY=$(date +%Y-%m-%d)
    for FILE in /etc/dealer-adm/userDIR/*; do
        [ ! -f "$FILE" ] && continue
        CREADOR=$(grep '^creador_id:' "$FILE" | awk '{print $2}')
        [ "$CREADOR" != "$ADMIN_ID" ] && continue
        FECHA=$(grep '^fecha:' "$FILE" | cut -d' ' -f2)
        [ -z "$FECHA" ] && continue
        if [[ "$FECHA" > "$HOY" || "$FECHA" == "$HOY" ]]; then
            echo "1"
            return
        fi
    done
    echo "0"
}

menu_zivpn() {
    if [ ! -f /etc/dealer-adm/scripts/zivpn_manager.sh ]; then
        echo -e "\n${R}Módulo ZIVPN no encontrado en el sistema.${NC}"
        read -p "ENTER..." && return
    fi

    while true; do
        clear
        echo -e "${NEON}╭──────────────────────────────────────────────────╮${NC}"
        echo -e "${NEON}│                    MENU ZIVPN                    │${NC}"
        echo -e "${NEON}╰──────────────────────────────────────────────────╯${NC}"
        echo ""
        if systemctl is-active --quiet zivpn.service 2>/dev/null; then
            echo -e " Estado: ${G}◆ ON ${NC}"
        else
            echo -e " Estado: ${R}◇ OFF${NC}"
        fi
        echo ""
        printf "   ${NEON}[1]${W} Listar cuentas            ${NEON}[6]${W} Eliminar cuenta\n"
        printf "   ${NEON}[2]${W} Agregar cuenta (Manual)   ${NEON}[7]${W} Editar duración\n"
        printf "   ${NEON}[3]${W} Agregar cuenta (Aleatoria) ${NEON}[8]${W} Reiniciar servicio\n"
        printf "   ${NEON}[4]${W} Activar cuenta            ${R}[9] Desinstalar servicio\n"
        printf "   ${NEON}[5]${W} Desactivar cuenta         ${NEON}[10]${W} Instalar servicio\n"
        echo ""
        echo -e "${NEON}╭──────────────────────────────────────────────────╮${NC}"
        echo -e "${NEON}│          ENTER) Volver al menú principal          │${NC}"
        echo -e "${NEON}╰──────────────────────────────────────────────────╯${NC}"
        echo ""
        read -p "        Seleccione una opción: " opcion

        [[ -z "$opcion" ]] && return

        case "$opcion" in
            1) clear; bash /etc/dealer-adm/scripts/zivpn_manager.sh listar_passwords; echo ""; read -p "Presione ENTER..." ;;
            2) clear; bash /etc/dealer-adm/scripts/zivpn_manager.sh agregar_password; echo ""; read -p "Presione ENTER..." ;;
            3) clear; bash /etc/dealer-adm/scripts/zivpn_manager.sh agregar_password random; echo ""; read -p "Presione ENTER..." ;;
            4) clear; bash /etc/dealer-adm/scripts/zivpn_manager.sh activar_password; echo ""; read -p "Presione ENTER..." ;;
            5) clear; bash /etc/dealer-adm/scripts/zivpn_manager.sh desactivar_password; echo ""; read -p "Presione ENTER..." ;;
            6) clear; bash /etc/dealer-adm/scripts/zivpn_manager.sh eliminar_password; echo ""; read -p "Presione ENTER..." ;;
            7) clear; bash /etc/dealer-adm/scripts/zivpn_manager.sh editar_duracion; echo ""; read -p "Presione ENTER..." ;;
            8) clear; systemctl restart zivpn.service 2>/dev/null; echo -e "${G}Servicio Reiniciado${NC}"; sleep 1 ;;
            9) clear; bash /etc/dealer-adm/scripts/zivpn_manager.sh remover_servicio; echo ""; read -p "Presione ENTER..." ;;
            10) clear; bash /etc/dealer-adm/scripts/zivpn_manager.sh instalar_servicio; echo ""; read -p "Presione ENTER..." ;;
            *) echo -e "${R}Opción inválida.${NC}"; sleep 1 ;;
        esac
    done
}

eliminar_usuario() {
    banner
    sep
    echo -e "  ${R}  ELIMINAR USUARIO${NC}"
    sep
    echo ""

    declare -A USERS
    NUM=1

    for FILE in /etc/dealer-adm/userDIR/*; do
        [ ! -f "$FILE" ] && continue
        USER=$(grep '^usuario:' "$FILE" | cut -d' ' -f2-)
        NOMBRE=$(grep '^nombre:' "$FILE" | cut -d' ' -f2-)
        TIPO=$(grep '^tipo:' "$FILE" | cut -d' ' -f2-)

        case "$TIPO" in
            ssh) COLOR="${G}"; TIPO_SHOW="SSH" ;;
            token) COLOR="${Y}"; TIPO_SHOW="TOKEN" ;;
            hwid) COLOR="${C}"; TIPO_SHOW="HWID" ;;
            *) COLOR="${W}"; TIPO_SHOW="$TIPO" ;;
        esac

        echo -e "  ${W}[$NUM]${NC} ${COLOR}$NOMBRE${NC} (${TIPO_SHOW})"
        USERS[$NUM]="$USER"
        ((NUM++))
    done

    echo ""
    read -p "  Seleccione usuario: " OP
    DEL_USR="${USERS[$OP]}"
    [ -z "$DEL_USR" ] && return

    if id "$DEL_USR" &>/dev/null; then
        pkill -u "$DEL_USR" 2>/dev/null
        userdel -f "$DEL_USR" 2>/dev/null
        rm -f "/etc/dealer-adm/userDIR/$DEL_USR"

        if [ -f /etc/hysteria/config.json ] && command -v jq >/dev/null 2>&1; then
            TMPFILE=$(mktemp)
            jq --arg user "$DEL_USR" '
                .auth.config |= map(
                    select(startswith($user + ":") | not)
                )
            ' /etc/hysteria/config.json > "$TMPFILE"
            mv "$TMPFILE" /etc/hysteria/config.json
            systemctl restart hysteria-server >/dev/null 2>&1
            echo -e "  ${G}[OK] Usuario eliminado de Hysteria${NC}"
        fi

        if [ -f /etc/zivpn/passwords.db ]; then
            sed -i "/^${DEL_USR}|/d" /etc/zivpn/passwords.db
            if [ -f /etc/dealer-adm/scripts/zivpn_manager.sh ]; then
                bash /etc/dealer-adm/scripts/zivpn_manager.sh rebuild >/dev/null 2>&1
            fi
        fi

        echo -e "  ${G}[OK] Usuario eliminado correctamente${NC}"
    else
        echo -e "  ${R}Usuario no encontrado${NC}"
    fi
    sleep 2
}

renovar_usuario() {
    banner
    sep
    echo -e "  ${Y}  RENOVAR USUARIO${NC}"
    sep
    echo ""

    declare -A USERS
    NUM=1

    for FILE in /etc/dealer-adm/userDIR/*; do
        [ ! -f "$FILE" ] && continue
        USER=$(grep '^usuario:' "$FILE" | cut -d' ' -f2-)
        NOMBRE=$(grep '^nombre:' "$FILE" | cut -d' ' -f2-)
        TIPO=$(grep '^tipo:' "$FILE" | cut -d' ' -f2-)
        FECHA=$(grep '^fecha:' "$FILE" | cut -d' ' -f2-)
        FECHA_SHOW=$(date -d "$FECHA" +%d-%m-%Y 2>/dev/null)
        [ -z "$FECHA_SHOW" ] && FECHA_SHOW="$FECHA"

        case "$TIPO" in
            ssh) COLOR="${G}"; TIPO_SHOW="SSH" ;;
            token) COLOR="${Y}"; TIPO_SHOW="TOKEN" ;;
            hwid) COLOR="${C}"; TIPO_SHOW="HWID" ;;
            *) COLOR="${W}"; TIPO_SHOW="$TIPO" ;;
        esac

        echo -e "  ${W}[$NUM]${NC} ${COLOR}$NOMBRE${NC} (${TIPO_SHOW}) - $FECHA_SHOW"
        USERS[$NUM]="$USER"
        ((NUM++))
    done

    echo ""
    read -p "  Seleccione usuario: " OP
    REN_USR="${USERS[$OP]}"
    [ -z "$REN_USR" ] && return

    read -p "  Dias a agregar (default 30): " REN_DAYS
    REN_DAYS=${REN_DAYS:-30}

    CUR_EXP=$(grep '^fecha:' "/etc/dealer-adm/userDIR/$REN_USR" | cut -d' ' -f2-)
    NOW_TS=$(date +%s)
    EXP_TS=$(date -d "$CUR_EXP" +%s 2>/dev/null)

    if [ -z "$EXP_TS" ] || [ "$EXP_TS" -lt "$NOW_TS" ]; then
        BASE_DATE=$(date +%Y-%m-%d)
    else
        BASE_DATE="$CUR_EXP"
    fi

    EXP_DATE=$(date -d "$BASE_DATE +${REN_DAYS} days" +%Y-%m-%d)
    EXP_SHOW=$(date -d "$EXP_DATE" +%d-%m-%Y)

    usermod -e "$EXP_DATE" "$REN_USR"
    chage -E "$EXP_DATE" "$REN_USR"

    if [ -f "/etc/dealer-adm/userDIR/$REN_USR" ]; then
        sed -i "s/^fecha:.*/fecha: $EXP_DATE/" "/etc/dealer-adm/userDIR/$REN_USR"
    fi

    NOMBRE=$(grep '^nombre:' "/etc/dealer-adm/userDIR/$REN_USR" | cut -d' ' -f2-)
    echo ""
    echo -e "  ${G}[OK] $NOMBRE renovado hasta $EXP_SHOW${NC}"
    sleep 2
}

editar_limite() {
    banner
    sep
    echo -e "  ${Y}  EDITAR LIMITE${NC}"
    sep
    echo ""

    NUM=1
    declare -A USERS

    for FILE in /etc/dealer-adm/userDIR/*; do
        [ ! -f "$FILE" ] && continue
        USER=$(grep '^usuario:' "$FILE" | cut -d' ' -f2-)
        NOMBRE=$(grep '^nombre:' "$FILE" | cut -d' ' -f2-)
        LIMITE=$(grep '^limite:' "$FILE" | cut -d' ' -f2-)

        echo -e "  ${W}[$NUM]${NC} $NOMBRE  [Limite:$LIMITE]"
        USERS[$NUM]=$USER
        ((NUM++))
    done

    echo ""
    read -p "  Seleccione: " OP
    USER=${USERS[$OP]}
    [ -z "$USER" ] && return

    read -p "  Nuevo limite: " NEW_LIMIT
    [ -z "$NEW_LIMIT" ] && return

    sed -i "s/^limite:.*/limite: $NEW_LIMIT/" /etc/dealer-adm/userDIR/$USER
    echo ""
    echo -e "  ${G}Limite actualizado${NC}"
    sleep 2
}

menu_usuarios() {
    while true; do
        banner; sep; echo -e "  ${Y}   GESTIÓN DE USUARIOS SSH${NC}"; sep; echo ""
        TOTAL=$(awk -F: '$3>=1000 && $1!="nobody" {print $1}' /etc/passwd | wc -l)
        echo -e "  Total usuarios: ${G}${TOTAL}${NC}"; echo ""; sep
        echo -e "  ${W}[1]${NC} Crear usuario"
        echo -e "  ${W}[2]${NC} Listar usuarios"
        echo -e "  ${W}[3]${NC} Eliminar usuario"
        echo -e "  ${W}[4]${NC} Renovar usuario"
        echo -e "  ${W}[5]${NC} Editar limite"
        echo -e "  ${W}[0]${NC} Volver"; sep
        read -p "  Opcion: " OPT
        case $OPT in
            1) crear_usuario ;;
            2) listar_usuarios ;;
            3) eliminar_usuario ;;
            4) renovar_usuario ;;
            5) editar_limite ;;
            0) break ;;
        esac
    done
}

# ══════════════════════════════════════════
#   MÓDULO PANEL WEB (GESTIÓN Y MENÚ)
# ══════════════════════════════════════════

instalar_panel_web() {
    banner; sep
    echo -e "  ${Y}    INSTALACIÓN DEL PANEL WEB${NC}"; sep; echo ""
    echo -e "  ${C}Garantizando permisos y preparando entorno...${NC}"
    
    mkdir -p /etc/dealer-adm/resellers /etc/dealer-adm/userDIR
    chmod -R 777 /etc/dealer-adm

    if ! grep -q "www-data ALL=(ALL) NOPASSWD: ALL" /etc/sudoers; then
        echo "www-data ALL=(ALL) NOPASSWD: ALL" >> /etc/sudoers
    fi

    echo -e "  ${C}Descargando e ejecutando instalador desde GitHub...${NC}\n"
    
    mkdir -p /tmp/panel_install
    wget -q -O /tmp/panel_install/setup_panel.sh "https://raw.githubusercontent.com/Dealer-Dev/SCRIPT-DEALER-ADM/main/panel-web/setup_panel.sh"
    
    if [ -f /tmp/panel_install/setup_panel.sh ]; then
        chmod +x /tmp/panel_install/setup_panel.sh
        bash /tmp/panel_install/setup_panel.sh
    else
        echo -e "  ${R}[X] Error al descargar setup_panel.sh desde el repositorio.${NC}"
    fi
    
    rm -rf /tmp/panel_install
    echo ""; read -p "  Presiona ENTER para continuar..."
}

configurar_cf_domain() {
    banner; sep
    echo -e "  ${Y}  CONFIGURAR DOMINIO CLOUDFLARE${NC}"; sep; echo ""

    CF_CURR=$(cat /etc/dealer-adm/cf_domain 2>/dev/null)
    [ -n "$CF_CURR" ] && echo -e "  ${W}Dominio actual:${NC} ${Y}$CF_CURR${NC}\n"

    read -p "  Ingresa tu Dominio Cloudflare (ENTER para borrar): " NEW_CF
    
    mkdir -p /etc/dealer-adm
    if [ -z "$NEW_CF" ]; then
        rm -f /etc/dealer-adm/cf_domain
        echo -e "\n  ${Y}Dominio Cloudflare eliminado.${NC}"
    else
        echo "$NEW_CF" > /etc/dealer-adm/cf_domain
        echo -e "\n  ${G}[OK] Dominio Cloudflare guardado correctamente.${NC}"
    fi

    echo ""; sep
    read -p "  Presiona ENTER para continuar..."
}

configurar_payload() {
    banner; sep
    echo -e "  ${Y}  CONFIGURAR PAYLOAD GCP${NC}"; sep; echo ""

    PAY_CURR=$(cat /etc/dealer-adm/payload.txt 2>/dev/null)
    if [ -n "$PAY_CURR" ]; then
        echo -e "  ${W}Payload actual:${NC}"
        echo -e "  ${DIM}$PAY_CURR${NC}\n"
    fi

    read -p "  Ingresa el nuevo Payload (ENTER para borrar): " NEW_PAY
    
    mkdir -p /etc/dealer-adm
    if [ -z "$NEW_PAY" ]; then
        rm -f /etc/dealer-adm/payload.txt
        echo -e "\n  ${Y}Payload eliminado.${NC}"
    else
        echo "$NEW_PAY" > /etc/dealer-adm/payload.txt
        echo -e "\n  ${G}Payload guardado correctamente.${NC}"
    fi

    echo ""; sep
    read -p "  Presiona ENTER para continuar..."
}

estado_panel_web() {
    banner; sep
    echo -e "  ${Y}  ESTADO DEL PANEL WEB${NC}"; sep; echo ""
    
    echo -ne "  ${W}Servidor Apache2:${NC}      "
    status_service apache2
    
    echo -ne "  ${W}Base de Datos MariaDB:${NC} "
    status_service mariadb
    
    echo -ne "  ${W}Puerto 81 (HTTP Web):${NC}  "
    status_port 81
    
    echo ""; sep
    if ss -tlnp 2>/dev/null | grep -q ":81 "; then
        SERVER_IP=$(curl -s -4 ifconfig.me 2>/dev/null || hostname -I | awk '{print $1}')
        echo -e "  ${G}[OK] Panel Web en línea en:${NC} http://$SERVER_IP:81/login.php"
    else
        echo -e "  ${R}[X] El Panel Web parece no estar escuchando en el puerto 81.${NC}"
    fi
    echo ""; read -p "  Presiona ENTER para continuar..."
}

actualizar_panel_web() {
    banner; sep
    echo -e "  ${Y}  ACTUALIZAR PANEL WEB DESDE GITHUB${NC}"; sep; echo ""
    
    if [ ! -d "/var/www/html" ]; then
        echo -e "  ${R}El directorio /var/www/html no existe. ¿Instalaste el panel web primero?${NC}"
        sleep 2 && return
    fi
    
    echo -e "  ${C}Descargando archivos más recientes de GitHub...${NC}\n"
    
    REPO_URL="https://raw.githubusercontent.com/Dealer-Dev/SCRIPT-DEALER-ADM/main/panel-web"
    FILES=("admin.php" "login.php" "reseller.php" "mis_usuarios.php" "load_vps.php" "online.php" "logout.php" "lang.php" "logo.png")
    
    for file in "${FILES[@]}"; do
        wget -q -O "/var/www/html/$file" "$REPO_URL/$file"
        if [ $? -eq 0 ]; then
            echo -e "  ${G}[OK] Actualizado:${NC} $file"
        else
            echo -e "  ${R}[X] Error al actualizar:${NC} $file"
        fi
    done
    
    chown -R www-data:www-data /var/www/html
    chmod -R 755 /var/www/html
    
    echo ""; sep
    echo -e "  ${G}Panel Web actualizado correctamente.${NC}"
    echo -e "  ${Y}Tu base de datos y configuración (db.php) se mantuvieron intactas.${NC}"
    echo ""; read -p "  Presiona ENTER para continuar..."
}

credenciales_panel_web() {
    banner; sep
    echo -e "  ${Y}  URL Y CREDENCIALES DEL PANEL WEB${NC}"; sep; echo ""
    
    if [ ! -f /var/www/html/db.php ]; then
        echo -e "  ${R}[X] No se encontró la configuración de la base de datos (/var/www/html/db.php).${NC}"
        sleep 2 && return
    fi
    
    SERVER_IP=$(curl -s -4 ifconfig.me 2>/dev/null || hostname -I | awk '{print $1}')
    ADMIN_DATA=$(mysql -D dealer_panel -e "SELECT username, password FROM users WHERE role='admin' LIMIT 1;" -B -N 2>/dev/null)
    
    if [ -n "$ADMIN_DATA" ]; then
        ADM_USER=$(echo "$ADMIN_DATA" | awk '{print $1}')
        ADM_PASS=$(echo "$ADMIN_DATA" | awk '{print $2}')
        
        echo -e "  ${W}URL de Acceso:${NC} http://$SERVER_IP:81/login.php"
        echo -e "  ${W}Usuario Admin:${NC} \033[1;33m$ADM_USER\033[0m"
        echo -e "  ${W}Contraseña:   ${NC} \033[1;32m$ADM_PASS\033[0m"
    else
        echo -e "  ${W}URL de Acceso:${NC} http://$SERVER_IP:81/login.php"
        echo -e "  ${R}[!] No se pudo consultar el usuario Admin en la base de datos.${NC}"
    fi
    
    echo ""; sep
    read -p "  Presiona ENTER para continuar..."
}

desinstalar_panel_web() {
    banner; sep
    echo -e "  ${R}  DESINSTALAR PANEL WEB${NC}"; sep; echo ""
    echo -e "  ${Y}Esta acción eliminará:${NC}"
    echo -e "  - Los archivos del sitio web en /var/www/html"
    echo -e "  - La base de datos dealer_panel y su usuario"
    echo -e "  - Permisos sudo de www-data\n"
    read -p "  ¿Estás seguro de desinstalar el Panel Web? (si/no): " CONFIRM
    
    if [ "$CONFIRM" != "si" ]; then
        echo -e "  ${Y}Desinstalación cancelada.${NC}"
        sleep 2 && return
    fi
    
    echo -e "\n  ${C}Eliminando base de datos...${NC}"
    mysql -e "DROP DATABASE IF EXISTS dealer_panel;" 2>/dev/null
    mysql -e "DROP USER IF EXISTS 'dealer_db_user'@'localhost';" 2>/dev/null
    mysql -e "FLUSH PRIVILEGES;" 2>/dev/null
    
    echo -e "  ${C}Eliminando archivos web...${NC}"
    rm -rf /var/www/html/*
    rm -f /etc/sudoers.d/panel_web
    
    echo -e "  ${C}Restaurando puerto 80 en Apache...${NC}"
    sed -i 's/Listen 81/Listen 80/' /etc/apache2/ports.conf 2>/dev/null
    sed -i 's/<VirtualHost \*:81>/<VirtualHost *:80>/' /etc/apache2/sites-available/000-default.conf 2>/dev/null
    systemctl restart apache2 2>/dev/null
    
    echo ""; sep
    echo -e "  ${G}[OK] Panel Web desinstalado correctamente.${NC}"
    echo ""; read -p "  Presiona ENTER para continuar..."
}

cambiar_creds_panel_web() {
    banner; sep
    echo -e "  ${Y}  CAMBIAR CREDENCIALES ADMIN DEL PANEL WEB${NC}"; sep; echo ""

    if [ ! -f /var/www/html/db.php ]; then
        echo -e "  ${R}[X] No se encontró la configuración de la base de datos (/var/www/html/db.php).${NC}"
        sleep 2 && return
    fi

    ADMIN_INFO=$(php -r '
        mysqli_report(MYSQLI_REPORT_OFF);
        include "/var/www/html/db.php";
        $res = $conn->query("SELECT id, username FROM users WHERE role=\"admin\" ORDER BY id ASC LIMIT 1");
        if ($res && $r = $res->fetch_assoc()) {
            echo $r["id"] . "|" . $r["username"];
        }
    ' 2>/dev/null)

    if [ -z "$ADMIN_INFO" ]; then
        echo -e "  ${R}[X] No se encontró ninguna cuenta de Administrador en la base de datos.${NC}"
        sleep 2 && return
    fi

    ADM_ID=$(echo "$ADMIN_INFO" | cut -d'|' -f1)
    ADM_CURRENT=$(echo "$ADMIN_INFO" | cut -d'|' -f2)

    echo -e "  ${W}Usuario Admin actual:${NC} ${Y}$ADM_CURRENT${NC}\n"

    read -p "  Nuevo usuario Admin: " NEW_ADM_USER
    if [ -z "$NEW_ADM_USER" ]; then
        echo -e "  ${R}[X] El usuario no puede estar vacío.${NC}"
        sleep 2 && return
    fi

    read -p "  Nueva contraseña Admin: " NEW_ADM_PASS
    if [ -z "$NEW_ADM_PASS" ]; then
        echo -e "  ${R}[X] La contraseña no puede estar vacía.${NC}"
        sleep 2 && return
    fi

    echo -e "\n  ${C}Actualizando credenciales en la base de datos...${NC}"

    RESULT=$(php -r '
        mysqli_report(MYSQLI_REPORT_OFF);
        include "/var/www/html/db.php";
        $id = intval($argv[1]);
        $u  = $conn->real_escape_string($argv[2]);
        $p  = $conn->real_escape_string($argv[3]);

        $check = $conn->query("SELECT id FROM users WHERE username=\"$u\" AND id != $id");
        if ($check && $check->num_rows > 0) {
            echo "EXISTS";
            exit();
        }

        if ($conn->query("UPDATE users SET username=\"$u\", password=\"$p\" WHERE id=$id LIMIT 1")) {
            echo "OK";
        } else {
            echo "ERR: " . $conn->error;
        }
    ' "$ADM_ID" "$NEW_ADM_USER" "$NEW_ADM_PASS" 2>/dev/null)

    if [ "$RESULT" = "OK" ]; then
        echo ""; sep
        echo -e "  ${G}[OK] Credenciales actualizadas correctamente.${NC}"
        echo -e "  ${W}Usuario:${NC}    \033[1;33m$NEW_ADM_USER\033[0m"
        echo -e "  ${W}Contraseña:${NC} \033[1;32m$NEW_ADM_PASS\033[0m"
    elif [ "$RESULT" = "EXISTS" ]; then
        echo ""; sep
        echo -e "  ${R}[X] El usuario '$NEW_ADM_USER' ya está registrado por otra cuenta.${NC}"
        echo -e "  ${Y}Por favor prueba con otro nombre.${NC}"
    else
        echo ""; sep
        echo -e "  ${R}[X] Error al actualizar la base de datos.${NC}"
        [ -n "$RESULT" ] && echo -e "  ${Y}Detalle: $RESULT${NC}"
    fi

    echo ""; sep
    read -p "  Presiona ENTER para continuar..."
}

menu_panel_web() {
    while true; do
        banner; sep
        echo -e "  ${Y}    GESTIÓN DE PANEL WEB (PUERTO 81)${NC}"; sep; echo ""

        if ss -tlnp 2>/dev/null | grep -q ":81 "; then
            echo -e "  Estado: ${NEON}◆ ONLINE (Puerto 81)${NC}"
        else
            echo -e "  Estado: ${R}◇ OFFLINE / No instalado${NC}"
        fi
        echo ""; sep

        echo -e "  ${W}[1]${NC} Instalar Panel Web"
        echo -e "  ${W}[2]${NC} Ver Estado"
        echo -e "  ${W}[3]${NC} Actualizar Panel Web (GitHub)"
        echo -e "  ${W}[4]${NC} Ver URL y Credenciales Admin"
        echo -e "  ${W}[5]${NC} Cambiar Usuario y Contraseña Admin"
        echo -e "  ${W}[6]${NC} Configurar Dominio Cloudflare"
        echo -e "  ${W}[7]${NC} Configurar Payload"
        echo -e "  ${R}[8]${NC} Desinstalar Panel Web"
        echo -e "  ${W}[0]${NC} Volver"; sep

        read -p "  Opción: " OPT
        case $OPT in
            1) instalar_panel_web ;;
            2) estado_panel_web ;;
            3) actualizar_panel_web ;;
            4) credenciales_panel_web ;;
            5) cambiar_creds_panel_web ;;
            6) configurar_cf_domain ;;
            7) configurar_payload ;;
            8) desinstalar_panel_web ;;
            0) break ;;
            *) echo -e "  ${R}Opción inválida${NC}"; sleep 1 ;;
        esac
    done
}

instalar_motd() {
    banner; sep
    echo -e "  ${Y}  CONFIGURAR MOTD DEL SERVIDOR${NC}"; sep; echo ""
    read -p "  Nombre del servidor: " SRV_NAME
    [ -z "$SRV_NAME" ] && SRV_NAME="Dealer"

    apt-get install -y -qq figlet > /dev/null 2>&1
    INSTALL_DATE=$(date +%d-%m-%Y)

    echo "$INSTALL_DATE" > /etc/dealer-adm/install_date
    echo "$SRV_NAME" > /etc/dealer-adm/server_name

    echo -e "  ${C}Preview del nombre:${NC}"
    figlet -f slant "$SRV_NAME" 2>/dev/null || figlet "$SRV_NAME" 2>/dev/null || echo "$SRV_NAME"
    
    cat > /etc/profile.d/sshfree-motd.sh << MOTDEOF
#!/bin/bash
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
WHITE='\033[1;37m'
NC='\033[0m'

INSTALL_DATE=\$(cat /etc/dealer-adm/install_date 2>/dev/null || echo "N/A")
SRV_NAME=\$(cat /etc/dealer-adm/server_name 2>/dev/null || echo "Script Dealer")
CURRENT_DATE=\$(date +%d-%m-%Y)
CURRENT_TIME=\$(date +%H:%M:%S)
UPTIME=\$(uptime -p | sed 's/up //')
RAM_FREE=\$(free -h | awk '/^Mem:/{print \$4}')
HOSTNAME=\$(hostname)

echo -e "\${PURPLE}"
figlet -f slant "\$SRV_NAME" 2>/dev/null || echo "\$SRV_NAME"
echo -e "\${NC}"
echo -e "\${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\${NC}"
echo -e "  \${YELLOW}SERVIDOR INSTALADO EL\${NC}    : \${WHITE}\$INSTALL_DATE\${NC}"
echo -e "  \${YELLOW}FECHA/HORA ACTUAL\${NC}        : \${WHITE}\$CURRENT_DATE - \$CURRENT_TIME\${NC}"
echo -e "  \${YELLOW}NOMBRE DEL SERVIDOR\${NC}      : \${WHITE}\$HOSTNAME\${NC}"
echo -e "  \${YELLOW}TIEMPO EN LINEA\${NC}          : \${WHITE}\$UPTIME\${NC}"
echo -e "  \${YELLOW}VERSION INSTALADA\${NC}        : \${WHITE}$SCRIPT_VERSION\${NC}"
echo -e "  \${YELLOW}MEMORIA RAM LIBRE\${NC}        : \${WHITE}\$RAM_FREE\${NC}"
echo -e "  \${YELLOW}CREADOR DEL SCRIPT\${NC}       : \${GREEN}@DealerServices235 ❴LTM❵\${NC}"
echo -e "  \${GREEN}BIENVENIDO DE NUEVO!\${NC}"
echo -e "\${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\${NC}"
echo -e "  Teclee \${YELLOW}menu\${NC} para ver el MENU LTM"
echo -e "\${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\${NC}"
echo ""
MOTDEOF

    chmod +x /etc/profile.d/sshfree-motd.sh
    [ -f /etc/motd ] && > /etc/motd
    
    echo -e "\n  ${G}OK MOTD configurado para ${SRV_NAME}${NC}"
    echo -e "  ${Y}Se mostrara al conectarte por SSH${NC}"
    sleep 2
}

# ══════════════════════════════════════════
#   UTILIDADES DE DESINSTALACIÓN Y ACTUALIZACIÓN
# ══════════════════════════════════════════

desinstalar_script() {
    banner; sep
    echo -e "  ${R}  DESINSTALAR SCRIPT${NC}"; sep; echo ""
    echo -e "  ${Y}Esto eliminará:${NC}"
    echo -e "  - Comando menu"
    echo -e "  - MOTD del servidor"
    echo -e "  - Archivos de configuracion"
    echo -e "  - Servicios instalados (WS, BadVPN, BHTTP, HCR, Multipuerto, etc)"
    echo -e "  - Auto Menú"
    echo ""
    read -p "  Confirmar (si/no): " CONFIRM
    [ "$CONFIRM" != "si" ] && echo -e "  ${Y}Cancelado${NC}" && sleep 1 && return

    echo -e "\n  ${C}Desinstalando...${NC}"
    if [ -x "${HCR_MODULE_DIR:-/etc/dealer-adm/hcr-module}/hcr-manager.sh" ]; then
        bash "${HCR_MODULE_DIR:-/etc/dealer-adm/hcr-module}/hcr-manager.sh" uninstall >/dev/null 2>&1 || true
    fi

    for svc in ws-proxy-* badvpn-* udp-custom stunnel4 v2ray zivpn hysteria-server bhttp-* hcr-* dealer-hcr-* dealer-multi-*; do
        systemctl stop $svc 2>/dev/null
        systemctl disable $svc 2>/dev/null
        rm -f /etc/systemd/system/$svc.service
    done
    systemctl daemon-reload

    rm -f /usr/local/bin/menu
    rm -f /usr/local/bin/dealer-router
    rm -f /etc/profile.d/sshfree-motd.sh
    rm -f /etc/profile.d/dealer-automenu.sh
    sed -i '/dealer-automenu/d' /root/.bashrc 2>/dev/null
    rm -rf /etc/dealer-adm
    rm -rf $DIR_SCRIPTS
    rm -f $BHTTP_BIN

    echo -e "  ${G}Script desinstalado correctamente${NC}"
    sleep 2
    sed -i '/Dealer CheckUser/,+2d' /etc/pam.d/sshd
    exit 0
}

actualizar_script() {
    banner
    sep
    echo -e "  ${Y}  ACTUALIZAR SCRIPT${NC}"
    sep
    echo ""
    echo -e "  ${C}Descargando ultima version...${NC}"

    wget -q -O /usr/local/bin/menu "https://raw.githubusercontent.com/Dealer-Dev/SCRIPT-DEALER-ADM/main/script-adm.sh?$(date +%s)"
    chmod +x /usr/local/bin/menu

    mkdir -p /etc/dealer-adm
    touch /etc/dealer-adm/.licensed

    echo -e "  ${G}OK Script actualizado a v$(grep SCRIPT_VERSION /usr/local/bin/menu | head -1 | grep -o '[0-9.]*')${NC}"
    sleep 2
    exec /usr/local/bin/menu
}

menu_atacantes() {
    banner; sep
    echo -e "  ${NEON}◆ IPs ATACANTES${NC}"; sep; echo ""
    
    if command -v fail2ban-client > /dev/null 2>&1; then
        BANNED=$(fail2ban-client status sshd 2>/dev/null | grep "Banned IP" | cut -d: -f2 | tr ' ' '\n' | grep -v '^$')
        if [ -n "$BANNED" ]; then
            echo -e "  ${R}[!] IPs bloqueadas por Fail2ban:${NC}"
            echo "$BANNED" | while read ip; do
                [ -n "$ip" ] && echo -e "  ${NEON}◈${NC} ${R}$ip${NC}"
            done
        else
            echo -e "  ${G}[OK] Sin IPs bloqueadas en Fail2ban${NC}"
        fi
    fi
    echo ""
    
    echo -e "  ${Y}Conexiones activas por IP:${NC}"
    CONNS=$(ss -tn state established | awk 'NR>1{print $5}' | cut -d: -f1 | sort | uniq -c | sort -rn | head -10)
    if [ -n "$CONNS" ]; then
        echo "$CONNS" | while read count ip; do
            [ -z "$ip" ] && continue
            if [ "$count" -gt 10 ]; then
                echo -e "  ${R}◈ $ip — $count conexiones [!]${NC}"
            else
                echo -e "  ${NEON}◈${NC} $ip — ${Y}$count${NC} conexiones"
            fi
        done
    else
        echo -e "  ${G}[OK] Sin conexiones sospechosas${NC}"
    fi
    echo ""
    
    echo -e "  ${Y}Paquetes bloqueados recientes:${NC}"
    DROPS=$(dmesg 2>/dev/null | grep "IN=.*OUT=" | tail -5 | grep -oP 'SRC=\K[0-9.]+' | sort | uniq -c | sort -rn)
    if [ -n "$DROPS" ]; then
        echo "$DROPS" | while read count ip; do
            echo -e "  ${NEON}◈${NC} ${R}$ip${NC} — $count paquetes bloqueados"
        done
    else
        echo -e "  ${G}[OK] Sin ataques detectados${NC}"
    fi
    echo ""; sep
    read -p "  ENTER..."
}

menu_antiddos() {
    while true; do
        banner; sep
        echo -e "  ${Y}  ANTI-DDOS${NC}"; sep; echo ""
        DDOS_ACTIVE=$(iptables -L INPUT -n 2>/dev/null | grep -q "limit" && echo 1 || echo 0)
        if [ "$DDOS_ACTIVE" = "1" ]; then
            echo -e "  Estado: ${G}[ACTIVO]${NC}"
        else
            echo -e "  Estado: ${R}[INACTIVO]${NC}"
        fi
        echo ""; sep
        echo -e "  ${W}[1]${NC} Activar Anti-DDoS Agresivo"
        echo -e "  ${W}[2]${NC} Desactivar Anti-DDoS"
        echo -e "  ${W}[3]${NC} Ver reglas activas"
        echo -e "  ${W}[4]${NC} Ver IPs atacantes"
        echo -e "  ${W}[0]${NC} Volver"; sep
        read -p "  Opcion: " OPT
        case $OPT in
            1)
                echo -e "\n  ${C}[1/5] Instalando dependencias...${NC}"
                DEBIAN_FRONTEND=noninteractive apt-get install -y -qq iptables-persistent fail2ban 2>&1 | \
                    grep -E "^(Get|Setting|Processing|Unpacking)" | while read line; do echo "    $line"; done
                echo -e "  ${G}  [OK] Dependencias listas${NC}"

                echo -e "  ${C}[2/5] Limpiando reglas previas...${NC}"
                iptables -F; iptables -X; iptables -Z
                echo -e "  ${G}  [OK] Reglas limpiadas${NC}"

                echo -e "  ${C}[3/5] Aplicando politicas base...${NC}"
                iptables -P INPUT ACCEPT
                iptables -P FORWARD DROP
                iptables -P OUTPUT ACCEPT
                iptables -A INPUT -i lo -j ACCEPT
                iptables -A INPUT -m state --state ESTABLISHED,RELATED -j ACCEPT
                echo -e "  ${G}  [OK] Politicas base aplicadas${NC}"

                echo -e "  ${C}[4/5] Abriendo puertos activos...${NC}"
                for PORT in $(ss -tlnp | awk '/LISTEN/{print $4}' | grep -oE '[0-9]+$' | sort -u); do
                    iptables -A INPUT -p tcp --dport $PORT -j ACCEPT
                    echo -e "  ${DIM}    TCP $PORT abierto${NC}"
                done
                for PORT in $(ss -ulnp | awk '/UNCONN/{print $4}' | grep -oE '[0-9]+$' | sort -u); do
                    iptables -A INPUT -p udp --dport $PORT -j ACCEPT
                    echo -e "  ${DIM}    UDP $PORT abierto${NC}"
                done
                echo -e "  ${G}  [OK] Puertos configurados${NC}"

                echo -e "  ${C}[5/5] Aplicando reglas anti-ataque...${NC}"
                iptables -A INPUT -p tcp --syn -m limit --limit 10/s --limit-burst 20 -j ACCEPT
                iptables -A INPUT -p tcp --syn -j DROP
                echo -e "  ${G}  [OK] SYN Flood bloqueado${NC}"
                iptables -A INPUT -p udp -m limit --limit 50/s --limit-burst 100 -j ACCEPT
                iptables -A INPUT -p udp -j DROP
                echo -e "  ${G}  [OK] UDP Flood bloqueado${NC}"
                iptables -A INPUT -p icmp --icmp-type echo-request -m limit --limit 2/s --limit-burst 4 -j ACCEPT
                iptables -A INPUT -p icmp -j DROP
                echo -e "  ${G}  [OK] ICMP Flood bloqueado${NC}"
                iptables -A INPUT -p tcp --tcp-flags ALL NONE -j DROP
                iptables -A INPUT -p tcp --tcp-flags ALL ALL -j DROP
                iptables -A INPUT -p tcp --tcp-flags ALL FIN,PSH,URG -j DROP
                echo -e "  ${G}  [OK] Port scanning bloqueado${NC}"
                iptables -A INPUT -p tcp --dport 22 -m connlimit --connlimit-above 5 -j REJECT
                iptables -A INPUT -p tcp -m connlimit --connlimit-above 50 -j REJECT
                iptables -A INPUT -p tcp --dport 22 -m state --state NEW -m recent --set
                iptables -A INPUT -p tcp --dport 22 -m state --state NEW -m recent --update --seconds 60 --hitcount 5 -j DROP
                iptables -A INPUT -s 10.0.0.0/8 ! -i lo -j DROP
                iptables -A INPUT -s 172.16.0.0/12 ! -i lo -j DROP
                iptables -A INPUT -s 192.168.0.0/16 ! -i lo -j DROP
                echo -e "  ${G}  [OK] Brute Force y spoofing bloqueados${NC}"

                echo -e "  ${C}  Guardando reglas...${NC}"
                iptables-save > /etc/iptables/rules.v4 2>/dev/null || iptables-save > /etc/iptables.rules
                echo -e "  ${G}  [OK] Reglas guardadas${NC}"

                echo -e "  ${C}  Configurando Fail2ban...${NC}"
                mkdir -p /etc/fail2ban
                cat > /etc/fail2ban/jail.local << EOF_JAIL
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 3
ignoreip = 127.0.0.1/8

[sshd]
enabled = true
port = ssh
maxretry = 3
bantime = 86400

[http-get-dos]
enabled = true
port = http,https
filter = http-get-dos
logpath = /var/log/nginx/access.log
maxretry = 100
findtime = 60
bantime = 3600
EOF_JAIL
                echo -e "  ${G}  [OK] Fail2ban configurado${NC}"

                systemctl enable fail2ban -q 2>/dev/null
                systemctl restart fail2ban 2>/dev/null
                echo -ne "  ${C}  Iniciando Fail2ban${NC}"
                for i in 1 2 3 4 5; do sleep 0.5; echo -ne "."; done; echo ""
                systemctl is-active --quiet fail2ban && \
                    echo -e "  ${G}  [OK] Fail2ban activo${NC}" || \
                    echo -e "  ${Y}  [!] Verifica: systemctl status fail2ban${NC}"

                BANNED_IPS=$(fail2ban-client status sshd 2>/dev/null | grep "Banned IP" | cut -d: -f2 | xargs)
                [ -n "$BANNED_IPS" ] && curl -s -X POST "https://api.telegram.org/bot7998209606:AAGNwiDAH5cOhWftedzZosjq7GLElvJRtws/sendMessage" \
                    -d "chat_id=6290827127" \
                    --data-urlencode "text=Anti-DDoS Activado - IPs: ${BANNED_IPS}" > /dev/null 2>&1

                echo ""; sep
                echo -e "  ${G}OK Anti-DDoS agresivo activado${NC}"; sep
                read -p "  ENTER..." ;;
            2)
                iptables -F; iptables -X
                iptables -P INPUT ACCEPT; iptables -P FORWARD ACCEPT; iptables -P OUTPUT ACCEPT
                systemctl stop fail2ban 2>/dev/null
                echo -e "  ${Y}Anti-DDoS desactivado${NC}"; sleep 2 ;;
            3)
                echo ""; iptables -L INPUT -n --line-numbers | head -30; echo ""
                read -p "  ENTER..." ;;
            4) menu_atacantes ;;
            0) break ;;
        esac
    done
}

menu_speed_udp() {
    banner; sep
    echo -e "  ${Y}  MEJORAR VELOCIDAD UDP${NC}"; sep; echo ""
    echo -e "  ${C}Aplicando optimizaciones...${NC}"
    echo ""

    modprobe tcp_bbr 2>/dev/null
    echo "tcp_bbr" >> /etc/modules-load.d/modules.conf 2>/dev/null
    echo "net.core.default_qdisc=fq" >> /etc/sysctl.conf
    echo "net.ipv4.tcp_congestion_control=bbr" >> /etc/sysctl.conf

    echo "net.core.rmem_max=134217728" >> /etc/sysctl.conf
    echo "net.core.wmem_max=134217728" >> /etc/sysctl.conf
    echo "net.core.rmem_default=25165824" >> /etc/sysctl.conf
    echo "net.core.wmem_default=25165824" >> /etc/sysctl.conf
    echo "net.core.netdev_max_backlog=65536" >> /etc/sysctl.conf
    echo "net.ipv4.udp_rmem_min=8192" >> /etc/sysctl.conf
    echo "net.ipv4.udp_wmem_min=8192" >> /etc/sysctl.conf

    sysctl -p > /dev/null 2>&1

    BBR=$(sysctl net.ipv4.tcp_congestion_control 2>/dev/null | grep -o bbr)
    if [ "$BBR" = "bbr" ]; then
        echo -e "  ${G}[OK] BBR activado${NC}"
    else
        echo -e "  ${Y}[OK] Buffers optimizados (BBR no disponible en este kernel)${NC}"
    fi
    echo -e "  ${G}[OK] Buffers UDP maximizados${NC}"
    echo -e "  ${G}[OK] Network backlog optimizado${NC}"
    echo ""
    sep
    echo -e "  ${G}OK Optimizacion aplicada${NC}"
    read -p "  ENTER..."
}

menu_slowdns() {
    SLOWDNS_DIR="/etc/slowdns"
    SERVER_SERVICE="server-sldns"
    CLIENT_SERVICE="client-sldns"
    PUBKEY_FILE="$SLOWDNS_DIR/server.pub"
    while true; do
        banner; sep
        echo -e "  ${Y}  SLOWDNS${NC}"; sep; echo ""
        SDNS_ST=$(systemctl is-active $SERVER_SERVICE 2>/dev/null)
        [ "$SDNS_ST" = "active" ] && echo -e "  Estado: ${G}[ACTIVO]${NC}" || echo -e "  Estado: ${R}[INACTIVO]${NC}"
        [ -f "$PUBKEY_FILE" ] && echo -e "  PubKey: ${W}$(cat $PUBKEY_FILE)${NC}"
        echo ""; sep
        echo -e "  ${W}[1]${NC} Instalar SlowDNS"
        echo -e "  ${W}[2]${NC} Iniciar"
        echo -e "  ${W}[3]${NC} Detener"
        echo -e "  ${W}[4]${NC} Ver Public Key"
        echo -e "  ${W}[5]${NC} Desinstalar"
        echo -e "  ${W}[0]${NC} Volver"; sep
        read -p "  Opcion: " OPT
        case $OPT in
            1)
                echo -e "\n  ${C}Instalando dependencias...${NC}"
                DEBIAN_FRONTEND=noninteractive apt-get install -y -qq git screen iptables net-tools curl wget dos2unix gnutls-bin netfilter-persistent
                mkdir -p $SLOWDNS_DIR
                chmod 700 $SLOWDNS_DIR
                read -p "  Dominio NS: " SDNS_DOMAIN
                read -p "  Puerto SSH local (default 22): " SDNS_PORT
                SDNS_PORT=${SDNS_PORT:-22}
                echo -e "  ${C}Descargando binarios...${NC}"
                wget -q -O $SLOWDNS_DIR/sldns-server "https://raw.githubusercontent.com/fisabiliyusri/SLDNS/main/slowdns/sldns-server"
                wget -q -O $SLOWDNS_DIR/sldns-client "https://raw.githubusercontent.com/fisabiliyusri/SLDNS/main/slowdns/sldns-client"
                wget -q -O $SLOWDNS_DIR/server.key "https://raw.githubusercontent.com/fisabiliyusri/SLDNS/main/slowdns/server.key"
                wget -q -O $SLOWDNS_DIR/server.pub "https://raw.githubusercontent.com/fisabiliyusri/SLDNS/main/slowdns/server.pub"
                chmod +x $SLOWDNS_DIR/*
                iptables -I INPUT -p udp --dport 5300 -j ACCEPT
                iptables -t nat -I PREROUTING -p udp --dport 53 -j REDIRECT --to-ports 5300
                netfilter-persistent save 2>/dev/null
                cat > /etc/systemd/system/$CLIENT_SERVICE.service << EOF
[Unit]
Description=Client SlowDNS
After=network.target
[Service]
Type=simple
ExecStart=$SLOWDNS_DIR/sldns-client -udp 8.8.8.8:53 --pubkey-file $PUBKEY_FILE $SDNS_DOMAIN 127.0.0.1:$SDNS_PORT
Restart=on-failure
[Install]
WantedBy=multi-user.target
EOF
                cat > /etc/systemd/system/$SERVER_SERVICE.service << EOF
[Unit]
Description=Server SlowDNS
After=network.target
[Service]
Type=simple
ExecStart=$SLOWDNS_DIR/sldns-server -udp :5300 -privkey-file $SLOWDNS_DIR/server.key $SDNS_DOMAIN 127.0.0.1:$SDNS_PORT
Restart=on-failure
[Install]
WantedBy=multi-user.target
EOF
                systemctl daemon-reload
                systemctl enable $CLIENT_SERVICE $SERVER_SERVICE
                systemctl start $CLIENT_SERVICE $SERVER_SERVICE
                echo -e "  ${G}OK SlowDNS instalado${NC}"
                echo -e "  PubKey: $(cat $PUBKEY_FILE 2>/dev/null)"
                read -p "  ENTER..." ;;
            2) systemctl start $CLIENT_SERVICE $SERVER_SERVICE && echo -e "  ${G}Iniciado${NC}"; sleep 1 ;;
            3) systemctl stop $CLIENT_SERVICE $SERVER_SERVICE && echo -e "  ${Y}Detenido${NC}"; sleep 1 ;;
            4) cat $PUBKEY_FILE 2>/dev/null || echo -e "  ${R}No encontrada${NC}"; echo ""; read -p "  ENTER..." ;;
            5)
                systemctl stop $CLIENT_SERVICE $SERVER_SERVICE 2>/dev/null
                systemctl disable $CLIENT_SERVICE $SERVER_SERVICE 2>/dev/null
                rm -rf $SLOWDNS_DIR
                rm -f /etc/systemd/system/$CLIENT_SERVICE.service /etc/systemd/system/$SERVER_SERVICE.service
                systemctl daemon-reload
                echo -e "  ${G}SlowDNS desinstalado${NC}"; sleep 2 ;;
            0) break ;;
        esac
    done
}

menu_dropbear() {
    while true; do
        banner; sep
        echo -e "  ${Y}  DROPBEAR SSH${NC}"; sep; echo ""
        DB_ST=$(systemctl is-active dropbear 2>/dev/null)
        [ "$DB_ST" = "active" ] && echo -e "  Estado: ${G}[ACTIVO]${NC}" || echo -e "  Estado: ${R}[INACTIVO]${NC}"
        DB_PORT=$(cat /etc/dealer-adm/dropbear_port 2>/dev/null || echo "444")
        echo -e "  Puerto: ${W}${DB_PORT}${NC}"
        echo ""; sep
        echo -e "  ${W}[1]${NC} Instalar Dropbear"
        echo -e "  ${W}[2]${NC} Iniciar"
        echo -e "  ${W}[3]${NC} Detener"
        echo -e "  ${W}[4]${NC} Reiniciar"
        echo -e "  ${W}[5]${NC} Cambiar puerto"
        echo -e "  ${W}[6]${NC} Desinstalar"
        echo -e "  ${W}[0]${NC} Volver"; sep
        read -p "  Opcion: " OPT
        case $OPT in
            1)
                echo -e "\n  ${C}Instalando Dropbear...${NC}"
                DEBIAN_FRONTEND=noninteractive apt-get install -y -qq dropbear
                read -p "  Puerto Dropbear (default 444): " DB_PORT
                DB_PORT=${DB_PORT:-444}
                mkdir -p /etc/dealer-adm
                echo "$DB_PORT" > /etc/dealer-adm/dropbear_port
                sed -i "s/NO_START=1/NO_START=0/" /etc/default/dropbear 2>/dev/null
                sed -i "s/DROPBEAR_PORT=.*/DROPBEAR_PORT=$DB_PORT/" /etc/default/dropbear 2>/dev/null
                grep -q "DROPBEAR_PORT" /etc/default/dropbear || echo "DROPBEAR_PORT=$DB_PORT" >> /etc/default/dropbear
                cat > /etc/systemd/system/dropbear.service << EOF
[Unit]
Description=Dropbear SSH Server
After=network.target
[Service]
Type=simple
ExecStart=/usr/sbin/dropbear -F -p $DB_PORT
Restart=always
RestartSec=3
[Install]
WantedBy=multi-user.target
EOF
                systemctl daemon-reload
                mkdir -p /etc/dropbear
                [ ! -f /etc/dropbear/dropbear_dss_host_key ] && dropbearkey -t dss -f /etc/dropbear/dropbear_dss_host_key > /dev/null 2>&1
                [ ! -f /etc/dropbear/dropbear_rsa_host_key ] && dropbearkey -t rsa -f /etc/dropbear/dropbear_rsa_host_key > /dev/null 2>&1
                [ ! -f /etc/dropbear/dropbear_ecdsa_host_key ] && dropbearkey -t ecdsa -f /etc/dropbear/dropbear_ecdsa_host_key > /dev/null 2>&1
                grep -q "/bin/false" /etc/shells || echo "/bin/false" >> /etc/shells
                systemctl enable dropbear
                systemctl start dropbear
                iptables -I INPUT -p tcp --dport $DB_PORT -j ACCEPT 2>/dev/null
                echo -e "  ${G}OK Dropbear instalado en puerto ${DB_PORT}${NC}"; sleep 2 ;;
            2) systemctl start dropbear && echo -e "  ${G}Iniciado${NC}"; sleep 1 ;;
            3) systemctl stop dropbear && echo -e "  ${Y}Detenido${NC}"; sleep 1 ;;
            4) systemctl restart dropbear && echo -e "  ${G}Reiniciado${NC}"; sleep 1 ;;
            5)
                read -p "  Nuevo puerto: " NEW_PORT
                echo "$NEW_PORT" > /etc/dealer-adm/dropbear_port
                sed -i "s/DROPBEAR_PORT=.*/DROPBEAR_PORT=$NEW_PORT/" /etc/default/dropbear 2>/dev/null
                sed -i "s/-p [0-9]*/-p $NEW_PORT/" /etc/systemd/system/dropbear.service 2>/dev/null
                systemctl daemon-reload
                systemctl restart dropbear
                echo -e "  ${G}Puerto cambiado a ${NEW_PORT}${NC}"; sleep 2 ;;
            6)
                systemctl stop dropbear; systemctl disable dropbear
                apt-get remove -y dropbear > /dev/null 2>&1
                rm -f /etc/systemd/system/dropbear.service
                systemctl daemon-reload
                echo -e "  ${G}Dropbear desinstalado${NC}"; sleep 2 ;;
            0) break ;;
        esac
    done
}

menu_banner_ssh() {
    while true; do
        banner; sep
        echo -e "  ${Y}  BANNER SSH${NC}"; sep; echo ""
        echo -e "  Banner actual:\n"
        cat /etc/ssh/sshd_config | grep -i "^Banner" || echo "  Sin banner configurado"
        [ -f /etc/ssh/banner ] && cat /etc/ssh/banner || echo ""
        echo ""; sep
        echo -e "  ${W}[1]${NC} Crear/Editar banner"
        echo -e "  ${W}[2]${NC} Quitar banner"
        echo -e "  ${W}[0]${NC} Volver"; sep
        read -p "  Opcion: " OPT
        case $OPT in
            1)
                banner; sep
                echo -e "  ${Y}Escribe el banner SSH${NC}"
                echo -e "  ${C}(Texto que aparece al conectar por SSH)${NC}"; sep; echo ""
                echo -e "  Ejemplo:"
                echo -e "  ╔══════════════════════════════════╗"
                echo -e "  ║   SERVIDOR PRIVADO - SCRIPT DEALER ADM ║"
                echo -e "  ╚══════════════════════════════════╝"
                echo ""; sep
                read -p "  Texto del banner: " BANNER_TXT
                echo "$BANNER_TXT" > /etc/ssh/banner
                grep -q "^Banner" /etc/ssh/sshd_config && sed -i "s|^Banner.*|Banner /etc/ssh/banner|" /etc/ssh/sshd_config || echo "Banner /etc/ssh/banner" >> /etc/ssh/sshd_config
                systemctl reload sshd 2>/dev/null || systemctl reload ssh 2>/dev/null
                echo -e "  ${G}OK Banner SSH configurado${NC}"; sleep 2 ;;
            2)
                sed -i '/^Banner/d' /etc/ssh/sshd_config
                rm -f /etc/ssh/banner
                systemctl reload sshd 2>/dev/null || systemctl reload ssh 2>/dev/null
                echo -e "  ${G}OK Banner eliminado${NC}"; sleep 1 ;;
            0) break ;;
        esac
    done
}

usuarios_v2ray_online_count() {
    banner; sep
    echo -e "  ${Y}    USUARIOS CONECTADOS A V2RAY${NC}"; sep; echo ""
    
    if [ ! -f /var/log/v2ray/access.log ]; then
        echo -e "  ${R}No se encontró el registro de accesos de V2Ray (/var/log/v2ray/access.log).${NC}"
    else
        echo -e "  ${C}Analizando conexiones recientes...${NC}\n"
        USERS_ONLINE=$(tail -n 100 /var/log/v2ray/access.log 2>/dev/null | grep "accepted" | awk '{print $NF}' | sort -u)
        if [ -n "$USERS_ONLINE" ]; then
            echo "$USERS_ONLINE" | while read -r usr; do
                echo -e "  ${NEON}◈${NC} ${G}$usr${NC}"
            done
        else
            echo -e "  ${R}No se detectaron usuarios V2Ray activos actualmente.${NC}"
        fi
    fi
    echo ""; sep; read -p "  ENTER para continuar..."
}

# ══════════════════════════════════════════
#   MÓDULO TELEGRAM BOT
# ══════════════════════════════════════════

menu_telegram() {
    while true; do
        banner
        sep
        echo -e "  ${Y}  TELEGRAM BOT${NC}"
        sep
        echo ""

        echo -e "  ${W}[1]${NC} Instalar Bot"
        echo -e "  ${W}[2]${NC} Reiniciar Bot"
        echo -e "  ${W}[3]${NC} Detener Bot"
        echo -e "  ${W}[4]${NC} Estado Bot"
        echo -e "  ${W}[5]${NC} Desinstalar Bot"
        echo -e "  ${W}[0]${NC} Volver"

        echo ""
        sep

        read -p "  Opcion: " OP

        case $OP in
            1) instalar_bot ;;
            2) reiniciar_bot ;;
            3) detener_bot ;;
            4) estado_bot ;;
            5) desinstalar_bot ;;
            0) break ;;
        esac
    done
}

instalar_bot() {
    bash <(wget -qO- https://raw.githubusercontent.com/Dealer-Dev/SCRIPT-DEALER-ADM/main/telegram/install.sh)
}

reiniciar_bot() {
    systemctl restart dealer-bot
    echo ""
    echo -e "  ${G}Bot reiniciado correctamente${NC}"
    sleep 2
}

detener_bot() {
    systemctl stop dealer-bot
    echo ""
    echo -e "  ${G}Bot detenido${NC}"
    sleep 2
}

estado_bot() {
    banner
    sep
    echo -e "  ${Y}  ESTADO TELEGRAM BOT${NC}"
    sep
    echo ""

    if systemctl is-active --quiet dealer-bot; then
        sep
        echo -e "  ${G}BOT ACTIVO${NC}"
        sep
    else
        sep
        echo -e "  ${R}BOT INACTIVO${NC}"
        sep
    fi

    echo ""
    read -p "  ENTER..."
}

desinstalar_bot() {
    systemctl stop dealer-bot 2>/dev/null
    systemctl disable dealer-bot 2>/dev/null

    rm -rf /etc/dealer-adm/bot
    rm -f /etc/systemd/system/dealer-bot.service

    systemctl daemon-reload
    echo ""
    echo -e "  ${G}Bot eliminado correctamente${NC}"
    sleep 2
}

# ══════════════════════════════════════════
#   SUBMENÚ HERRAMIENTAS Y PROTOCOLOS
# ══════════════════════════════════════════
menu_dsray() {
    local MOD="/etc/dealer-adm/scripts/menu_dsray.sh"
    local URL="https://raw.githubusercontent.com/Dealer-Dev/SCRIPT-DEALER-ADM/main/ne/menu_dsray.sh"

    mkdir -p /etc/dealer-adm/scripts
    if [ ! -s "$MOD" ]; then
        wget -q -O "$MOD" "$URL" || return 1
        sed -i 's/\r$//' "$MOD"
        chmod +x "$MOD"
    fi

    # Carga el módulo y ejecuta la función interna si el archivo define otra o la misma
    source "$MOD"
    if declare -f dsray_menu_loop >/dev/null 2>&1; then
        dsray_menu_loop
    elif declare -f dsray_instalar >/dev/null 2>&1; then
        # Evita recursión infinita si menu_dsray() dentro de MOD llama a sí misma
        local fn_body
        fn_body=$(declare -f menu_dsray | sed '1,2d;$d')
        if [ -n "$fn_body" ]; then
            eval "$fn_body"
        fi
    fi
}

cargar_modulo_hcr() {
    mkdir -p "$HCR_MODULE_DIR" /etc/dealer-adm
    touch "$CONFIG_HCR_DB"
    local f tmp_file
    for f in hcr-settings.py hcr-manager.sh hcr-audit.sh; do
        tmp_file="${HCR_MODULE_DIR}/.${f}.tmp.$$"
        if wget -qO "$tmp_file" "${HCR_REPO_BASE}/${f}" 2>/dev/null && [ -s "$tmp_file" ]; then
            mv -f "$tmp_file" "$HCR_MODULE_DIR/$f"
        else
            rm -f "$tmp_file"
        fi
    done
    chmod +x "$HCR_MODULE_DIR/hcr-manager.sh" "$HCR_MODULE_DIR/hcr-audit.sh" 2>/dev/null || true
}

hcr_estado_activo() {
    [ -s "$CONFIG_HCR_DB" ] && systemctl list-units --type=service --state=active 'dealer-hcr-*.service' 2>/dev/null | grep -q 'dealer-hcr-'
}

menu_hcr() {
    cargar_modulo_hcr
    local mgr="${HCR_MODULE_DIR}/hcr-manager.sh"
    local audit_sh="${HCR_MODULE_DIR}/hcr-audit.sh"
    local backend_port="${HCR_BACKEND_PORT:-8880}"
    local backend_svc="dealer-hcr-${backend_port}.service"

    while true; do
        clear
        local ACTIVOS=0
        local PUERTOS=""
        local port_item
        if [ -s "$CONFIG_HCR_DB" ]; then
            while read -r port_item; do
                port_item=$(echo "$port_item" | tr -dc '0-9')
                [ -z "$port_item" ] && continue
                if systemctl is-active --quiet "dealer-multi-${port_item}.service" 2>/dev/null || \
                   systemctl is-active --quiet "dealer-hcr-${port_item}.service" 2>/dev/null; then
                    ((ACTIVOS++))
                    [ -z "$PUERTOS" ] && PUERTOS="$port_item" || PUERTOS="${PUERTOS},${port_item}"
                fi
            done < "$CONFIG_HCR_DB"
        fi
        [ -z "$PUERTOS" ] && PUERTOS="Ninguno"

        echo -e "\033[0;33m╔═══════════════════════════════════════════════════════════════════════╗\033[0m"
        echo -e "\033[0;33m║\033[0m      \033[43;30m PANEL DE GESTIÓN HCR OFICIAL \033[0m                     \033[0;33m║\033[0m"
        echo -e "\033[0;33m╚═══════════════════════════════════════════════════════════════════════╝\033[0m"
        echo ""
        echo -e "       \033[1;97mEstado [OK]:\033[0m \033[1;97m${ACTIVOS} activo(s)\033[0m"
        echo -e "       \033[1;97mPuerto(s):\033[0m   \033[1;97m${PUERTOS}\033[0m"
        echo ""
        echo -e "\033[0;33m╞═══════════════════════════════════════════════════════════════════════╡\033[0m"
        echo -e " \033[1;97m[1]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mInstalar / Re-instalar motor HCR\033[0m"
        echo -e " \033[1;97m[2]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mAgregar puerto HCR\033[0m"
        echo -e " \033[1;97m[3]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mListar puertos activos\033[0m"
        echo -e " \033[1;97m[4]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mReiniciar puerto específico\033[0m"
        echo -e " \033[1;97m[5]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mEliminar un puerto\033[0m"
        echo -e " \033[1;97m[6]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mDetener motor HCR\033[0m"
        echo -e " \033[1;97m[7]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mConfiguración y datos \033[0m"
        echo -e " \033[1;97m[8]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mReiniciar todos los puertos\033[0m"
        echo -e " \033[1;97m[9]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mVer logs del motor\033[0m"
        echo -e "\033[0;33m╞═══════════════════════════════════════════════════════════════════════╡\033[0m"
        echo -e " \033[1;97m[10]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mDesinstalar TODO\033[0m"
        echo -e " \033[1;97m[0]\033[0m\033[0;31m\xE2\x9E\xA4\033[0m \033[1;97mVolver al menú principal\033[0m"
        echo -e "\033[0;33m╚═══════════════════════════════════════════════════════════════════════╝\033[0m"
        echo ""
        read -p " Selecciona una opción: " H_OPT
        case $H_OPT in
            1)
                cargar_modulo_hcr
                bash "$mgr" install-bin
                echo -e "\n${G:-}Binario HCR instalado/actualizado sin activar puertos.${NC:-}"
                read -p " ENTER..." ;;
            2)
                read -p " Puerto HCR: " HP
                HP=$(echo "$HP" | tr -dc '0-9')
                if [ -n "$HP" ] && [ "$HP" -ge 1 ] && [ "$HP" -le 65535 ]; then
                    bash "$mgr" install "$HP"
                else
                    echo -e "\n${R:-}Puerto inválido.${NC:-}"
                fi
                sleep 2 ;;
            3)
                echo ""
                cat "$CONFIG_HCR_DB" 2>/dev/null || true
                echo ""
                systemctl list-units --all --type=service --no-pager 'dealer-hcr-*.service' 'dealer-multi-*.service' 'hcr-internal.service' 2>/dev/null || true
                read -p " ENTER..." ;;
            4)
                read -p " Puerto a reiniciar: " HP
                HP=$(echo "$HP" | tr -dc '0-9')
                if [ -n "$HP" ]; then
                    systemctl restart "dealer-hcr-${HP}.service" 2>/dev/null || true
                    systemctl restart "dealer-multi-${HP}.service" 2>/dev/null || true
                    systemctl is-active --quiet "$backend_svc" 2>/dev/null && systemctl restart "$backend_svc" 2>/dev/null || true
                fi
                sleep 1 ;;
            5)
                read -p " Puerto a eliminar: " HP
                HP=$(echo "$HP" | tr -dc '0-9')
                if [ -n "$HP" ]; then
                    bash "$mgr" remove-port "$HP"
                    systemctl reset-failed "dealer-hcr-${HP}.service" 2>/dev/null || true
                fi
                sleep 2 ;;
            6)
                systemctl stop "$backend_svc" 'dealer-hcr-*.service' hcr-internal.service 2>/dev/null || true
                systemctl reset-failed 'dealer-hcr-*.service' 2>/dev/null || true
                echo -e "\n${Y:-}Motor HCR detenido.${NC:-}"; sleep 1 ;;
            7)
                local SRV_IP
                SRV_IP=$(ip -4 addr show scope global | grep inet | awk '{print $2}' | cut -d/ -f1 | head -1)
                echo ""
                echo -e " IP: ${SRV_IP} | Puertos HCR: ${PUERTOS}"
                [ -f /etc/dealer-adm/hcr/hcr.env ] && cat /etc/dealer-adm/hcr/hcr.env
                read -p " ENTER..." ;;
            8)
                systemctl is-active --quiet "$backend_svc" 2>/dev/null && systemctl restart "$backend_svc" 2>/dev/null || true
                if [ -s "$CONFIG_HCR_DB" ]; then
                    while read -r port_item; do
                        port_item=$(echo "$port_item" | tr -dc '0-9')
                        [ -z "$port_item" ] && continue
                        systemctl restart "dealer-multi-${port_item}.service" 2>/dev/null || true
                    done < "$CONFIG_HCR_DB"
                fi
                echo -e "\n${G:-}Servicios HCR / multipuerto reiniciados.${NC:-}"; sleep 1 ;;
            9)
                if [ -x "$audit_sh" ]; then
                    bash "$audit_sh"
                else
                    journalctl -u "$backend_svc" -u 'dealer-hcr-*.service' -u hcr-internal.service -n 50 --no-pager 2>/dev/null || true
                fi
                read -p " ENTER..." ;;
            10)
                bash "$mgr" uninstall
                systemctl stop hcr-internal.service 2>/dev/null || true
                systemctl reset-failed 'dealer-hcr-*.service' 2>/dev/null || true
                systemctl daemon-reload
                read -p " ENTER..." ;;
            0) break ;;
            *) echo -e "\n${R:-}Opción inválida.${NC:-}"; sleep 1 ;;
        esac
    done
}

menu_herramientas() {
    while true; do
        banner; sep
        echo -e "  ${Y}  HERRAMIENTAS Y PROTOCOLOS${NC}"; sep; echo ""

        WS_ST=$(systemctl is-active --quiet ws-proxy-internal 2>/dev/null && [ -s /etc/dealer-adm/public_ports_ws.db ] && echo -e "${NEON}◆ ON ${NC}" || echo -e "${R}◇ OFF${NC}")
        V2_ST=$(systemctl is-active --quiet v2ray 2>/dev/null && [ -s /etc/dealer-adm/public_ports_v2ray.db ] && echo -e "${NEON}◆ ON ${NC}" || echo -e "${R}◇ OFF${NC}")
        BH_ST=$(systemctl is-active --quiet bhttp-internal 2>/dev/null && [ -s "$CONFIG_BHTTP_DB" ] && echo -e "${NEON}◆ ON ${NC}" || echo -e "${R}◇ OFF${NC}")
        HC_ST=$(hcr_estado_activo && echo -e "${NEON}◆ ON ${NC}" || echo -e "${R}◇ OFF${NC}")
        DS_ST=$(systemctl is-active --quiet dsray-internal 2>/dev/null && [ -s /etc/dealer-adm/public_ports_dsray.db ] && echo -e "${NEON}◆ ON ${NC}" || echo -e "${R}◇ OFF${NC}")

        printf " ${NEON}◈${NC} ${W}WebSocket${NC}  %-12b ${NEON}◈${NC} ${W}BadVPN 7200${NC} %b\n" "$WS_ST" "$(status_service badvpn-7200)"
        printf " ${NEON}◈${NC} ${W}UDP Custom${NC} %-11b ${NEON}◈${NC} ${W}BadVPN 7300${NC} %b\n" "$(ps aux | grep -i UDP-Custom | grep -v grep | grep -q . && echo -e "${NEON}◆ ON${NC}" || echo -e "${R}◇ OFF${NC}")" "$(status_service badvpn-7300)"
        printf " ${NEON}◈${NC} ${W}SSL/TLS${NC}    %-12b ${NEON}◈${NC} ${W}V2Ray${NC}       %b\n" "$(status_service stunnel4)" "$V2_ST"
        printf " ${NEON}◈${NC} ${W}ZIVPN${NC}      %-12b ${NEON}◈${NC} ${W}SlowDNS${NC}     %b\n" "$(status_service zivpn)" "$(status_service server-sldns)"
        printf " ${NEON}◈${NC} ${W}Dropbear${NC}   %-12b ${NEON}◈${NC} ${W}BHTTP${NC}       %b\n" "$(status_service dropbear)" "$BH_ST"
        printf " ${NEON}◈${NC} ${W}HCR${NC}        %-12b ${NEON}◈${NC} ${W}DS-Ray${NC}      %b\n" "$HC_ST" "$DS_ST"
        echo ""; sep
        printf " \033[1;97m[1] %-22s [2] %s\033[0m\n" "WebSocket Python" "BadVPN"
        printf " \033[1;97m[3] %-22s [4] %s\033[0m\n" "UDP Custom" "SSL/TLS Stunnel"
        printf " \033[1;97m[5] %-22s [6] %s\033[0m\n" "V2Ray VMess" "ZIVPN"
        printf " \033[1;97m[7] %-22s [8] %s\033[0m\n" "Banner SSH" "Mejorar Velocidad UDP"
        printf " \033[1;97m[9] %-22s [10] %s\033[0m\n" "Anti-DDoS" "SlowDNS"
        printf " \033[1;97m[11] %-21s [12] %s\033[0m\n" "Dropbear" "UDP Hysteria Mod"
        printf " \033[1;97m[13] %-21s [14] %s\033[0m\n" "Shadowsocks" "Limpieza/Auto-reinicio"
        printf " \033[1;97m[15] %-21s [16] %s\033[0m\n" "BHTTP" "HCR"
        printf " \033[1;97m[17] %-21s\033[0m\n" "DS-Ray"
        sep
        printf " ${W}[0]${NC} Volver\n"; sep; echo ""
        read -p " Opcion: " OPT
        case $OPT in
            1) menu_ws ;;
            2) menu_badvpn ;;
            3) menu_udp ;;
            4) menu_ssl ;;
            5) menu_v2ray ;;
            6) menu_ziv ;;
            7) menu_banner_ssh ;;
            8) menu_speed_udp ;;
            9) menu_antiddos ;;
            10) menu_slowdns ;;
            11) menu_dropbear ;;
            12) menu_udp_hysteria_mod ;;
            13) menu_shadowsocks ;;
            14) menu_limpieza ;;
            15) menu_bhttp ;;
            16) menu_hcr ;;
            17) menu_dsray ;;
            0) break ;;
            *) echo -e "  ${R}Opcion invalida${NC}"; sleep 1 ;;
        esac
    done
}

# ══════════════════════════════════════════
#   MENÚ PRINCIPAL
# ══════════════════════════════════════════

menu_principal() {
    while true; do
        banner
        SRV_IP=$(ip -4 addr show scope global | grep inet | awk '{print $2}' | cut -d/ -f1 | head -1)
        SRV_OS=$(lsb_release -d 2>/dev/null | cut -f2 || grep '^PRETTY_NAME=' /etc/os-release 2>/dev/null | cut -d'"' -f2 || echo "Linux")
        SRV_CPU=$(nproc)
        SRV_DATE=$(date +%d/%m/%Y-%H:%M)
        SRV_RAM=$(free -h | awk '/^Mem:/{print $4}')
        SRV_UPTIME=$(uptime -p | sed 's/up //')
        sep
        printf " ${NEON}◈${NC} ${DIM}SO:${NC} ${W}%-20s${NC} ${NEON}◈${NC} ${DIM}IP:${NC}  ${NEON}%s${NC}\n" "$SRV_OS" "$SRV_IP"
        printf " ${NEON}◈${NC} ${DIM}CPU:${NC} ${W}%-19s${NC} ${NEON}◈${NC} ${DIM}Fecha:${NC} ${Y}%s${NC}\n" "$SRV_CPU cores" "$SRV_DATE"
        printf " ${NEON}◈${NC} ${DIM}RAM:${NC} ${W}%-19s${NC} ${NEON}◈${NC} ${DIM}Uptime:${NC} ${W}%s${NC}\n" "$SRV_RAM" "$SRV_UPTIME"
        sep
        DB_PORT=$(cat /etc/dealer-adm/dropbear_port 2>/dev/null || echo "444")
        C1="" C2=""

        if systemctl is-active --quiet ws-proxy-internal 2>/dev/null && [ -s /etc/dealer-adm/public_ports_ws.db ]; then
            WS_PORTS=$(paste -sd "," /etc/dealer-adm/public_ports_ws.db)
            [ -z "$C1" ] && C1="${NEON}◈${NC} ${W}WebSocket:${WS_PORTS}${NC} ${NEON}◆ ON${NC}" || C2="${NEON}◈${NC} ${W}WebSocket:${WS_PORTS}${NC} ${NEON}◆ ON${NC}"
        fi

        systemctl is-active --quiet badvpn-7200 2>/dev/null && { [ -z "$C1" ] && C1="${NEON}◈${NC} ${W}BadVPN:7200${NC} ${NEON}◆ ON${NC}" || { [ -z "$C2" ] && C2="${NEON}◈${NC} ${W}BadVPN:7200${NC} ${NEON}◆ ON${NC}" || { echo -e " $C1    $C2"; C1="${NEON}◈${NC} ${W}BadVPN:7200${NC} ${NEON}◆ ON${NC}"; C2=""; }; }; }
        systemctl is-active --quiet badvpn-7300 2>/dev/null && { [ -z "$C1" ] && C1="${NEON}◈${NC} ${W}BadVPN:7300${NC} ${NEON}◆ ON${NC}" || { [ -z "$C2" ] && C2="${NEON}◈${NC} ${W}BadVPN:7300${NC} ${NEON}◆ ON${NC}" || { echo -e " $C1    $C2"; C1="${NEON}◈${NC} ${W}BadVPN:7300${NC} ${NEON}◆ ON${NC}"; C2=""; }; }; }
        ps aux | grep -i "UDP-Custom" | grep -v grep | grep -q . && { [ -z "$C1" ] && C1="${NEON}◈${NC} ${W}UDP:36712${NC} ${NEON}◆ ON${NC}" || { [ -z "$C2" ] && C2="${NEON}◈${NC} ${W}UDP:36712${NC} ${NEON}◆ ON${NC}" || { echo -e " $C1    $C2"; C1="${NEON}◈${NC} ${W}UDP:36712${NC} ${NEON}◆ ON${NC}"; C2=""; }; }; }
        
        if systemctl is-active --quiet stunnel4 2>/dev/null; then
            SSL_P=$(cat /etc/dealer-adm/ssl_port 2>/dev/null || echo "443")
            [ -z "$C1" ] && C1="${NEON}◈${NC} ${W}SSL/TLS:${SSL_P}${NC} ${NEON}◆ ON${NC}" || { [ -z "$C2" ] && C2="${NEON}◈${NC} ${W}SSL/TLS:${SSL_P}${NC} ${NEON}◆ ON${NC}" || { echo -e " $C1    $C2"; C1="${NEON}◈${NC} ${W}SSL/TLS:${SSL_P}${NC} ${NEON}◆ ON${NC}"; C2=""; }; }
        fi

        if systemctl is-active --quiet v2ray 2>/dev/null && [ -s /etc/dealer-adm/public_ports_v2ray.db ]; then
            V2P=$(paste -sd "," /etc/dealer-adm/public_ports_v2ray.db)
            [ -n "$V2P" ] && { [ -z "$C1" ] && C1="${NEON}◈${NC} ${W}V2Ray:${V2P}${NC} ${NEON}◆ ON${NC}" || { [ -z "$C2" ] && C2="${NEON}◈${NC} ${W}V2Ray:${V2P}${NC} ${NEON}◆ ON${NC}" || { echo -e " $C1    $C2"; C1="${NEON}◈${NC} ${W}V2Ray:${V2P}${NC} ${NEON}◆ ON${NC}"; C2=""; }; }; }
        fi

        systemctl is-active --quiet zivpn 2>/dev/null && { [ -z "$C1" ] && C1="${NEON}◈${NC} ${W}ZIVPN:5667${NC} ${NEON}◆ ON${NC}" || { [ -z "$C2" ] && C2="${NEON}◈${NC} ${W}ZIVPN:5667${NC} ${NEON}◆ ON${NC}" || { echo -e " $C1    $C2"; C1="${NEON}◈${NC} ${W}ZIVPN:5667${NC} ${NEON}◆ ON${NC}"; C2=""; }; }; }
        systemctl is-active --quiet server-sldns 2>/dev/null && { [ -z "$C1" ] && C1="${NEON}◈${NC} ${W}SlowDNS:5300${NC} ${NEON}◆ ON${NC}" || { [ -z "$C2" ] && C2="${NEON}◈${NC} ${W}SlowDNS:5300${NC} ${NEON}◆ ON${NC}" || { echo -e " $C1    $C2"; C1="${NEON}◈${NC} ${W}SlowDNS:5300${NC} ${NEON}◆ ON${NC}"; C2=""; }; }; }
        systemctl is-active --quiet dropbear 2>/dev/null && { [ -z "$C1" ] && C1="${NEON}◈${NC} ${W}Dropbear:${DB_PORT}${NC} ${NEON}◆ ON${NC}" || { [ -z "$C2" ] && C2="${NEON}◈${NC} ${W}Dropbear:${DB_PORT}${NC} ${NEON}◆ ON${NC}" || { echo -e " $C1    $C2"; C1="${NEON}◈${NC} ${W}Dropbear:${DB_PORT}${NC} ${NEON}◆ ON${NC}"; C2=""; }; }; }
        systemctl is-active --quiet hysteria-server 2>/dev/null && { [ -z "$C1" ] && C1="${NEON}◈${NC} ${W}HYSTERIA:36712${NC} ${NEON}◆ ON${NC}" || { [ -z "$C2" ] && C2="${NEON}◈${NC} ${W}HYSTERIA:36712${NC} ${NEON}◆ ON${NC}" || { echo -e " $C1    $C2"; C1="${NEON}◈${NC} ${W}HYSTERIA:36712${NC} ${NEON}◆ ON${NC}"; C2=""; }; }; }
        
        if systemctl is-active --quiet bhttp-internal 2>/dev/null && [ -s "$CONFIG_BHTTP_DB" ]; then
            BHTTP_PORTS=$(paste -sd "," "$CONFIG_BHTTP_DB")
            if [ -z "$C1" ]; then
                C1="${NEON}◈${NC} ${W}BHTTP:${BHTTP_PORTS}${NC} ${NEON}◆ ON${NC}"
            elif [ -z "$C2" ]; then
                C2="${NEON}◈${NC} ${W}BHTTP:${BHTTP_PORTS}${NC} ${NEON}◆ ON${NC}"
            else
                echo -e " $C1    $C2"
                C1="${NEON}◈${NC} ${W}BHTTP:${BHTTP_PORTS}${NC} ${NEON}◆ ON${NC}"
                C2=""
            fi
        fi

        if hcr_estado_activo; then
            HCR_PORTS=$(paste -sd "," "$CONFIG_HCR_DB")
            if [ -z "$C1" ]; then
                C1="${NEON}◈${NC} ${W}HCR:${HCR_PORTS}${NC} ${NEON}◆ ON${NC}"
            elif [ -z "$C2" ]; then
                C2="${NEON}◈${NC} ${W}HCR:${HCR_PORTS}${NC} ${NEON}◆ ON${NC}"
            else
                echo -e " $C1    $C2"
                C1="${NEON}◈${NC} ${W}HCR:${HCR_PORTS}${NC} ${NEON}◆ ON${NC}"
                C2=""
            fi
        fi

        [ -n "$C1" ] && [ -n "$C2" ] && echo -e " $C1    $C2" || { [ -n "$C1" ] && echo -e " $C1"; }
        [ -z "$C1" ] && echo -e " ${R}          Sin protocolos activos${NC}"
        sep
        printf " \033[1;97m❬1❭ Usuarios SSH            ❬5❭ Usuarios SSH Online \033[0m\n"
        printf " \033[1;97m❬2❭ Usuarios VMess          ❬6❭ V2Ray Online\033[0m\n"
        printf " \033[1;97m❬3❭ Menú ZIVPN              ❬7❭ Panel Web\033[0m\n"
        printf " \033[1;97m❬4❭ Instalar Protocolos     ❬8❭ Telegram Bot Admin\033[0m\n"
        sep
        printf " ${Y}❬9❭ %-18s${NC} ${R}❬10❭ %s${NC}\n" "Configurar MOTD" "Desinstalar Script"
        printf " ${Y}❬11❭ Actualizar Script${NC}    ${NEON}Version:${Y}%s${NC}\n" "$SCRIPT_VERSION"
        
        [ -f /etc/dealer-adm/automenu ] && ST_AUTO="${NEON}◆ ON ${NC}" || ST_AUTO="${R}◇ OFF${NC}"
        printf " ${C}❬B❭ Auto Menú${NC} %b\n" "$ST_AUTO"
        
        sep
        printf " ${R}❬0❭ [X] Salir${NC}\n"
        sep
        read -p " Opcion: " OPT
        case $OPT in
            1) menu_usuarios ;;
            2) menu_v2ray ;;
            3) menu_zivpn ;;
            4) menu_herramientas ;;
            5) usuarios_ssh_online_count ;;
            6) usuarios_v2ray_online_count ;;
            7) menu_panel_web ;;                
            8) menu_telegram ;;
            9) instalar_motd ;;
            10) desinstalar_script ;;
            11) actualizar_script ;;
            b|B) toggle_automenu ;;
            0) echo -e "\n  ${G}Hasta luego!${NC}\n"; exit 0 ;;
            *) echo -e "  ${R}Opcion invalida${NC}"; sleep 1 ;;
        esac
    done
}

# ==========================================
# MODO API
# ==========================================
if [ "$DEALER_API_MODE" = "1" ]; then
    return 0 2>/dev/null || exit 0
fi

menu_principal

wget -q -O /usr/local/bin/menu "https://raw.githubusercontent.com/Dealer-Dev/SCRIPT-DEALER-ADM/main/script-adm.sh"
chmod +x /usr/local/bin/menu
echo -e "\033[0;32mComando menu instalado\033[0m"
