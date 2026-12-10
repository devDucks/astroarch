#!/usr/bin/env bash

# Run once by astroarch-updates, like every script here, and written so that it can run
# again without harm.
# Cleanup for systems updated from 2.0.x: the 3.0 image no longer has these (#321, #322).

# The Calamares onboarding: the AstroArch Control Center replaced it. Its launchers need
# X11 and no longer start on Wayland, and its package installs two polkit rules
# (49-nopasswd-calamares-vnc/xrdp) that let any program become root without a password.
if pacman -Qq astroarch-onboarding > /dev/null 2>&1; then
    sudo pacman -Rns --noconfirm astroarch-onboarding
fi
rm -f "$HOME/Desktop/AstroArch-onboarding"

# Root login over SSH with a password, left by the base image of the image build
if [ -f /etc/ssh/sshd_config.d/10-root-password.conf ]; then
    sudo rm -f /etc/ssh/sshd_config.d/10-root-password.conf
    sudo systemctl try-reload-or-restart sshd.service
fi

# xgps and xgpsspeed (gpsd's GUI frontends, in the menu and the kiosk) exit at once without
# python-cairo, an optional dependency of gpsd that the 3.0 image does not install
if pacman -Qq gpsd > /dev/null 2>&1 && ! pacman -Qq python-cairo > /dev/null 2>&1; then
    sudo pacman -S --needed --noconfirm python-cairo
fi

# The GPS as a time source for chrony (refclock SHM 0 in /etc/chrony.conf, fed by gpsd). Without -n gpsd
# opens the GPS only when a program asks for it and never links the shared memory that chrony reads
# (https://gitlab.com/gpsd/gpsd/-/issues/430), so chrony never got the GPS time.
if [ -f /etc/default/gpsd ] && grep -q '^GPSD_OPTIONS=""' /etc/default/gpsd; then
    sudo sed -i 's/^GPSD_OPTIONS=""/GPSD_OPTIONS="-n"/' /etc/default/gpsd
    if systemctl -q is-active gpsd.service; then
        sudo systemctl restart gpsd.service
        # A restarted gpsd forgets the receivers udev handed it when they were plugged in: hand them over again
        for unit in $(systemctl list-units --plain --no-legend --state=active 'gpsdctl@*.service' | awk '{print $1}'); do
            sudo systemctl restart "$unit"
        done
    fi
fi

# chronyd keeps the clock right. INDI GPS drivers (libindi before 2.2.6-2) switched it off to set the
# time from the GPS (timedate1 SetNTP false, which also disables it at boot) and back on only when the
# GPS disconnected cleanly: after a KStars crash or a power cut it stayed off for good, and a Pi without
# RTC battery then booted with a wrong date.
if [ "$(systemctl is-enabled chronyd.service 2>/dev/null)" = disabled ]; then
    sudo systemctl enable --now chronyd.service
fi
