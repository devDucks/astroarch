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

# Desktop RDP: the 3.0.0 image made it follow the client window (krdp RemoteAccess, #302).
# The default is now the shared HDMI screen: several clients at once, lower latency. Only the
# link the image made (desktop.conf) is removed: following the window chosen in the Control
# Center is a link named follow-window.conf, which stays. krdp is not restarted here, not to
# cut an update run over RDP: the shared screen comes at the next login or reboot
KRDP_DROPIN=$HOME/.config/systemd/user/app-org.kde.krdpserver.service.d/desktop.conf
if [[ -L $KRDP_DROPIN && $(readlink "$KRDP_DROPIN") == */.astroarch/configs/krdpserver-desktop.conf ]]; then
    rm -f "$KRDP_DROPIN"
    systemctl --user daemon-reload 2> /dev/null || true
fi
