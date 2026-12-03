#!/bin/bash
# KALI (complemento de la fase 2): tarjeta de la red Externa (203.0.113.0/24, hace de internet)
# con IP fija y los nombres publicos de la empresa. Lo lanza Vagrant:
#   vagrant provision KALI --provision-with red-externa
# Argumentos: MAC de la tarjeta, IP de KALI, IP de FW01 en la Externa, nombres.
# Sin puerta de enlace por esta tarjeta: desde "internet" no hay ruta a las
# redes internas del lab, solo a lo que FW01 publica en su IP Externa.
set -eu
MAC="$1"; IP="$2"; FW="$3"; NOMBRES="$4"

IF=$(ip -o link | grep -i "$MAC" | awk -F': ' '{print $2}' | cut -d@ -f1)
[ -n "$IF" ] || { echo "No hay ninguna tarjeta con la MAC $MAC"; exit 1; }

if systemctl is-active --quiet NetworkManager; then
    nmcli -t -f NAME con show | grep -qx externa && nmcli con delete externa >/dev/null
    nmcli con add type ethernet ifname "$IF" con-name externa \
        ipv4.method manual ipv4.addresses "$IP/24" ipv4.never-default yes \
        ipv6.method disabled >/dev/null
    nmcli con up externa >/dev/null
elif command -v ifup >/dev/null; then
    printf 'auto %s\niface %s inet static\n    address %s/24\n' "$IF" "$IF" "$IP" > /etc/network/interfaces.d/externa
    ifdown "$IF" 2>/dev/null || true
    ifup "$IF"
else
    printf '[Match]\nMACAddress=%s\n\n[Network]\nAddress=%s/24\n' "$MAC" "$IP" > /etc/systemd/network/50-externa.network
    systemctl restart systemd-networkd
fi

# En internet, estos nombres los daria el DNS publico de la empresa
sed -i '/# lab-publico$/d' /etc/hosts
echo "$FW $NOMBRES # lab-publico" >> /etc/hosts

ip -br addr show "$IF"
