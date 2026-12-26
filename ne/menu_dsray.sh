#!/bin/bash

REPO_RAW_NE="https://raw.githubusercontent.com/Dealer-Dev/SCRIPT-DEALER-ADM/main/ne"
DB_DSRAY="/etc/dealer-adm/public_ports_dsray.db"
mkdir -p /etc/dealer-adm
touch "$DB_DSRAY"

dsray_instalar() {
    clear
    echo -e "${Y}INSTALAR MOTOR DS-RAY (ne/)${NC}\n"
    read -p "Puerto público para DS-Ray (ej. 80, 8080, ENTER para solo interno): " P
    P=$(echo "$P" | tr -dc '0-9')
    bash <(curl -fsSL "${REPO_RAW_NE}/install.sh") "$P" "127.0.0.1" "22" "10085"
    read -p "ENTER para continuar..."
}

dsray_agregar_puerto() {
    clear
    read -p "Nuevo puerto público DS-Ray: " P
    P=$(echo "$P" | tr -dc '0-9')
    [ -z "$P" ] && return
    grep -qx "$P" "$DB_DSRAY" || echo "$P" >> "$DB_DSRAY"
    if declare -f activar_puerto_compartido >/dev/null 2>&1; then
        activar_puerto_compartido "dsray" "$P"
    fi
    echo -e "${G}[OK] Puerto ${P} registrado.${NC}"
    sleep 1.5
}

dsray_eliminar_puerto() {
    clear
    read -p "Puerto público DS-Ray a eliminar: " P
    P=$(echo "$P" | tr -dc '0-9')
    [ -z "$P" ] && return
    if declare -f eliminar_puerto_compartido >/dev/null 2>&1; then
        eliminar_puerto_compartido "dsray" "$P"
    else
        grep -vx "$P" "$DB_DSRAY" > "${DB_DSRAY}.tmp" && mv "${DB_DSRAY}.tmp" "$DB_DSRAY"
    fi
    echo -e "${G}[OK] Puerto ${P} eliminado.${NC}"
    sleep 1.5
}

dsray_desinstalar() {
    clear
    read -p "¿Desinstalar DS-Ray? (si/no): " C
    [ "$C" != "si" ] && return
    if [ -s "$DB_DSRAY" ] && declare -f eliminar_puerto_compartido >/dev/null 2>&1; then
        while read -r P; do
            [ -n "$P" ] && eliminar_puerto_compartido "dsray" "$P"
        done < "$DB_DSRAY"
    fi
    systemctl stop dsray-internal 2>/dev/null || true
    systemctl disable dsray-internal 2>/dev/null || true
    rm -f /etc/systemd/system/dsray-internal.service /usr/local/bin/dsray-server
    : > "$DB_DSRAY"
    systemctl daemon-reload
    echo -e "${G}[OK] DS-Ray desinstalado.${NC}"
    sleep 1.5
}

menu_dsray() {
    while true; do
        clear
        ST=$(systemctl is-active --quiet dsray-internal 2>/dev/null && echo -e "${NEON}◆ ON${NC}" || echo -e "${R}◇ OFF${NC}")
        PORTS=$(paste -sd "," "$DB_DSRAY" 2>/dev/null)
        echo -e "${Y}PANEL DS-RAY${NC} | Estado: $ST | Puertos: ${PORTS:-Ninguno}"
        echo "[1] Instalar / Reinstalar"
        echo "[2] Agregar puerto público"
        echo "[3] Eliminar puerto público"
        echo "[4] Reiniciar motor"
        echo "[5] Ver logs"
        echo "[9] Desinstalar"
        echo "[0] Volver"
        read -p "Opción: " OPT
        case "$OPT" in
            1) dsray_instalar ;;
            2) dsray_agregar_puerto ;;
            3) dsray_eliminar_puerto ;;
            4) systemctl restart dsray-internal 2>/dev/null; sleep 1 ;;
            5) journalctl -u dsray-internal -n 40 --no-pager; read -p "ENTER..." ;;
            9) dsray_desinstalar ;;
            0) break ;;
        esac
    done
}
