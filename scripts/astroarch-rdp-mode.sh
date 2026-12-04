#!/usr/bin/env bash
# astroarch-rdp-mode: how the desktop RDP server (krdp, port 3389) shows the desktop.
# The back end of the "Desktop remote access (RDP)" row of the AstroArch Control Center
# (Network and remote access page). Runs as the desktop user, no root needed:
#
#   status   one line: shared | follow | none (no desktop RDP for this user: the kiosk
#            user, whose krdp is the AdditionalDisplay of configs/kiosk/krdpserver-kiosk.conf)
#   shared   the clients see the HDMI screen (krdp's default mode): several clients at
#            once, lower latency, the resolution of the HDMI output (video= in
#            /boot/cmdline.txt)
#   follow   the client gets a virtual screen sized to its window, which follows resizes
#            (krdp --mode RemoteAccess, configs/krdpserver-desktop.conf): one client at a
#            time; meanwhile the HDMI output shows the login screen and
#            astroarch-rdp-return.service gives it back on disconnect
#
# shared and follow restart krdp when it runs: connected clients are disconnected and
# connect again. The choice is the drop-in link follow-window.conf (follow) or its absence
# (shared); desktop.conf is the link the 3.0.0 image made, removed by the 3.0.1 migration.
#
# Exit codes: 0 done, 1 krdp could not be restarted, 2 wrong arguments, 3 not for this user

set -u

DROPINS=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/app-org.kde.krdpserver.service.d
UNIT=app-org.kde.krdpserver.service
FOLLOW_CONF=$(dirname "$(readlink -f "$0")")/../configs/krdpserver-desktop.conf

# The kiosk user has a krdp of its own on 3390, set by its kiosk.conf drop-in
desktop_user() {
    [[ $(id -un) != *-kiosk && ! -e $DROPINS/kiosk.conf ]]
}

mode() {
    local conf
    for conf in "$DROPINS"/*.conf; do
        grep -qs -- '--mode RemoteAccess' "$conf" && { echo follow; return; }
    done
    echo shared
}

apply() {
    systemctl --user daemon-reload || return 1
    systemctl --user try-restart "$UNIT"
}

case ${1:-} in
    status)
        if desktop_user; then mode; else echo none; fi ;;
    shared)
        desktop_user || { echo "Not for this user: the kiosk RDP is not changed here" >&2; exit 3; }
        rm -f "$DROPINS/follow-window.conf" "$DROPINS/desktop.conf"
        apply || exit 1 ;;
    follow)
        desktop_user || { echo "Not for this user: the kiosk RDP is not changed here" >&2; exit 3; }
        [[ -f $FOLLOW_CONF ]] || { echo "Missing $FOLLOW_CONF" >&2; exit 2; }
        mkdir -p "$DROPINS"
        ln -sfn "$(readlink -f "$FOLLOW_CONF")" "$DROPINS/follow-window.conf"
        rm -f "$DROPINS/desktop.conf"
        apply || exit 1 ;;
    *)
        echo "Usage: $0 status | shared | follow" >&2
        exit 2 ;;
esac
