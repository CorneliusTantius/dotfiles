#!/bin/sh
# Give the text login screen the quiet look. Not part of install.sh: run it
# yourself; it asks for your password. You see it after the next restart.
#
# Only the first console changes. Ctrl+Alt+F2 keeps the normal login, so there
# is always a way in.
#
# Usage: sh login-theme-install.sh        install it
#        sh login-theme-install.sh undo   back to the normal login screen
set -eu
here=$(cd "$(dirname "$0")" && pwd)/login
program=/usr/local/bin/quiet-login
setting=/etc/systemd/system/getty@tty1.service.d/quiet.conf

if [ "${1:-}" = undo ]; then
    sudo rm -f "$setting"
    sudo systemctl daemon-reload
    sudo rm -f "$program"
    echo "Back to the normal login screen, from the next restart."
    exit 0
fi

[ -x /usr/bin/agetty ] || { echo "No /usr/bin/agetty here: nothing changed." >&2; exit 1; }
# The program first: the setting must never point to something missing.
sudo install -m 755 "$here/quiet-login" "$program"
sudo install -D -m 644 "$here/getty.conf" "$setting"
# Not restarted here: that would close the desktop you are in.
sudo systemctl daemon-reload
echo "Login screen installed. You see it after the next restart."
