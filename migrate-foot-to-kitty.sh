#!/bin/sh
# Replace the foot terminal with kitty (Arch/CachyOS).
#
# 1. installs kitty and this repo's kitty.conf;
# 2. points mango (Super+Enter), waybar and fuzzel at kitty, changing only the
#    foot parts so your own edits stay, then reloads mango and waybar;
# 3. checks that kitty opens a window; if it does not, stops and keeps foot;
# 4. removes foot and moves ~/.config/foot to ~/.config/foot.bak.
#
# Run as your normal user, inside the desktop:  sh migrate-foot-to-kitty.sh
# Safe to re-run.

set -eu

REPO=$(cd "$(dirname "$0")" && pwd)
CONF="$HOME/.config"

if [ "$(id -u)" -eq 0 ]; then
    echo "Run this as your normal user, not root." >&2
    exit 1
fi
command -v pacman >/dev/null 2>&1 || { echo "pacman not found: this script is for Arch/CachyOS." >&2; exit 1; }
[ -n "${WAYLAND_DISPLAY:-}" ] || { echo "Run this inside the desktop, so kitty can be tested before foot is removed." >&2; exit 1; }

echo "==> Installing kitty"
sudo pacman -S --needed --noconfirm kitty
mkdir -p "$CONF/kitty"
cp "$REPO/.config/kitty/kitty.conf" "$CONF/kitty/kitty.conf"

echo "==> Checking that kitty opens"
kitty true || { echo "kitty could not open a window. Nothing else changed; foot is kept." >&2; exit 1; }

echo "==> Switching mango, waybar and fuzzel to kitty"
switch() {
    [ ! -f "$CONF/$1" ] || sed -i "$2" "$CONF/$1"
}
switch mango/config.conf 's/^\(bind=.*,spawn,\)foot$/\1kitty/'
switch waybar/config.jsonc 's/foot --app-id=/kitty --class=/'
switch fuzzel/fuzzel.ini 's/^terminal=foot$/terminal=kitty/'
mmsg dispatch reload_config >/dev/null 2>&1 || true
pkill -SIGUSR2 -x waybar 2>/dev/null || true

left=$(grep -nwH foot "$CONF/mango/config.conf" "$CONF/waybar/config.jsonc" "$CONF/fuzzel/fuzzel.ini" 2>/dev/null || true)
if [ -n "$left" ]; then
    echo "foot is still used here, so it is kept. Change these by hand and re-run:" >&2
    echo "$left" >&2
    exit 1
fi

echo "==> Removing foot"
if pacman -Qq foot >/dev/null 2>&1; then
    sudo pacman -Rns --noconfirm foot
fi
[ ! -d "$CONF/foot" ] || mv -T --backup=numbered "$CONF/foot" "$CONF/foot.bak"

echo "Done. Super+Enter opens kitty."
