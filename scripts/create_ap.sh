#!/bin/bash

RESET_BRCMFMAC="/home/astronaut/.astroarch/scripts/reset-brcmfmac.sh"
CONN_NAME=astroarch-hotspot
SSID=$(tr -dc A-Za-z0-9 </dev/urandom | head -c 8)

# The Wi-Fi interface: wlan0 on a Raspberry Pi (udev rule 99-brcmfmac.rules), wlp3s0 or similar
# on a PC. wlan0 first, so a Pi with a USB Wi-Fi adapter keeps the hotspot on its own Wi-Fi
WIFI_IF=$(nmcli -t -f DEVICE,TYPE device | awk -F: '$2 == "wifi" { print $1 }' | grep -x -m1 wlan0)
if [ -z "$WIFI_IF" ]; then
    WIFI_IF=$(nmcli -t -f DEVICE,TYPE device | awk -F: '$2 == "wifi" { print $1; exit }')
fi
if [ -z "$WIFI_IF" ]; then
    # A PC without Wi-Fi: no hotspot. On a Pi it may just not be listed yet: wlan0 as before
    [ "$(uname -m)" = "x86_64" ] && exit 0
    WIFI_IF=wlan0
fi

IS_ACTIVE=$(nmcli -t -f NAME,DEVICE,STATE connection show --active | grep "^${CONN_NAME}:${WIFI_IF}:activated$")

if [ -n "$IS_ACTIVE" ]; then
    exit 0
fi

sleep 3
nmcli device set "$WIFI_IF" managed no
sleep 1
nmcli connection add type wifi ifname "$WIFI_IF" con-name $CONN_NAME autoconnect yes ssid AstroArch-$SSID
nmcli connection modify $CONN_NAME connection.autoconnect-priority -100;
nmcli connection modify $CONN_NAME 802-11-wireless.mode ap ipv4.method shared
nmcli connection modify $CONN_NAME wifi-sec.key-mgmt wpa-psk;
nmcli connection modify $CONN_NAME wifi-sec.psk "astronomy"
nmcli connection modify $CONN_NAME ipv6.method "disabled"
nmcli device set "$WIFI_IF" managed yes
sleep 1
nmcli connection up $CONN_NAME

# Error -52 detected
if dmesg | grep "brcmf.*-52"; then
    /bin/zsh "$RESET_BRCMFMAC"
fi

