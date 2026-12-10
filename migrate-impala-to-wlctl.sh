#!/bin/sh
# Move Wi-Fi from iwd + impala to NetworkManager + wlctl (Arch/CachyOS).
#
# 1. installs networkmanager (pacman) and wlctl-bin (AUR, via paru or yay;
#    yay is set up first if neither is installed);
# 2. copies the Wi-Fi networks saved in iwd into NetworkManager, so you do
#    not have to type the passwords again;
# 3. stops and disables iwd, then starts NetworkManager;
# 4. once Wi-Fi is connected through NetworkManager: removes iwd and impala, /etc/iwd and
#    /var/lib/iwd (the saved iwd networks). If it does not connect,
#    iwd's files are kept so you can switch back;
# 5. installs this repo's waybar config and reloads waybar.
#
# Run as your normal user (it calls sudo itself):  sh migrate-impala-to-wlctl.sh
# Safe to re-run.

set -eu

IWD_DIR=${IWD_DIR:-/var/lib/iwd}
NM_DIR=${NM_DIR:-/etc/NetworkManager/system-connections}
REPO=$(cd "$(dirname "$0")" && pwd)

# Write one iwd network file ($1) as a NetworkManager keyfile in $NM_DIR.
# shortcut: saved WPA3-only (SAE) and 802.1X/enterprise networks are not
# converted (.8021x is skipped, .psk becomes wpa-psk); reconnect those in wlctl.
import_network() {
    f=$1
    name=$(basename "$f")
    ext=${name##*.}
    name=${name%.*}
    # iwd hex-encodes names with special characters as "=<hex>".
    case $name in
        =*) ssid=$(printf "$(printf '%s' "${name#=}" | sed 's/../\\x&/g')") ;;
        *)  ssid=$name ;;
    esac

    # Already imported (or saved in NetworkManager before): keep it.
    if grep -qsxF "ssid=$ssid" "$NM_DIR"/*.nmconnection; then
        echo "  $ssid: already in NetworkManager"
        return 0
    fi

    hidden=false
    grep -qsx 'Hidden=true' "$f" && hidden=true
    pass=$(sed -n 's/^Passphrase=//p' "$f" | head -n 1)
    [ -n "$pass" ] || pass=$(sed -n 's/^PreSharedKey=//p' "$f" | head -n 1)
    if [ "$ext" = psk ] && [ -z "$pass" ]; then
        echo "  $ssid: no password saved, skipped"
        return 0
    fi

    out="$NM_DIR/iwd-$(printf '%s' "$ssid" | tr -c 'A-Za-z0-9_.-' '_').nmconnection"
    umask 077
    {
        printf '[connection]\nid=%s\ntype=wifi\n\n' "$ssid"
        printf '[wifi]\nmode=infrastructure\nssid=%s\nhidden=%s\n\n' "$ssid" "$hidden"
        [ "$ext" = psk ] && printf '[wifi-security]\nkey-mgmt=wpa-psk\npsk=%s\n\n' "$pass"
        printf '[ipv4]\nmethod=auto\n\n[ipv6]\nmethod=auto\n'
    } >"$out"
    echo "  $ssid: imported"
}

# Called as "sh migrate-impala-to-wlctl.sh --import" (as root) to do step 2.
if [ "${1:-}" = --import ]; then
    mkdir -p "$NM_DIR"
    for f in "$IWD_DIR"/*.psk "$IWD_DIR"/*.open; do
        [ -e "$f" ] && import_network "$f"
    done
    for f in "$IWD_DIR"/*.8021x; do
        [ -e "$f" ] && echo "  $(basename "$f"): enterprise network, reconnect it in wlctl"
    done
    exit 0
fi

if [ "$(id -u)" -eq 0 ]; then
    echo "Run this as your normal user, not root (the AUR helper refuses root)."
    exit 1
fi
command -v pacman >/dev/null 2>&1 || { echo "pacman not found: this script is for Arch/CachyOS."; exit 1; }
aur=$(command -v paru || command -v yay || true)
if [ -z "$aur" ] && ! command -v wlctl >/dev/null 2>&1; then
    echo "==> Installing yay (AUR helper) for wlctl"
    sudo pacman -S --needed --noconfirm git base-devel
    build=$(mktemp -d)
    git clone --depth 1 -q https://aur.archlinux.org/yay-bin.git "$build/yay-bin"
    (cd "$build/yay-bin" && makepkg -si --noconfirm)
    rm -rf "$build"
    aur=$(command -v yay)
fi

echo "==> Installing NetworkManager and wlctl"
sudo pacman -S --needed --noconfirm networkmanager
command -v wlctl >/dev/null 2>&1 || "$aur" -S --needed --noconfirm wlctl-bin

echo "==> Copying saved Wi-Fi networks from iwd"
if sudo test -d "$IWD_DIR"; then
    sudo IWD_DIR="$IWD_DIR" NM_DIR="$NM_DIR" sh "$REPO/migrate-impala-to-wlctl.sh" --import
fi

echo "==> Switching from iwd to NetworkManager (Wi-Fi drops for a moment)"
# NetworkManager set to use iwd as its Wi-Fi backend would bring iwd back.
for c in /etc/NetworkManager/NetworkManager.conf /etc/NetworkManager/conf.d/*.conf; do
    if [ -e "$c" ] && grep -qs '^wifi.backend=iwd' "$c"; then
        sudo sed -i 's/^wifi.backend=iwd/#&/' "$c"
        echo "  commented out wifi.backend=iwd in $c"
    fi
done
sudo systemctl disable --now iwd.service 2>/dev/null || true
sudo systemctl enable NetworkManager.service
sudo systemctl restart NetworkManager.service
sudo nmcli connection reload

printf "  waiting for Wi-Fi to connect"
online=false
i=0
while [ $i -lt 60 ]; do
    # Check the Wi-Fi device itself: the overall state can stay "connected (site only)"
    # when VPNs like Tailscale or WireGuard are up.
    if nmcli -t -f TYPE,STATE device 2>/dev/null | grep -qx "wifi:connected"; then online=true; break; fi
    printf .
    sleep 1
    i=$((i + 1))
done
echo

if $online; then
    echo "==> Online. Removing iwd and impala"
    pkgs=""
    for p in impala iwd; do pacman -Qq "$p" >/dev/null 2>&1 && pkgs="$pkgs $p"; done
    # shellcheck disable=SC2086
    [ -z "$pkgs" ] || sudo pacman -Rns --noconfirm $pkgs || echo "  could not remove$pkgs (another package needs it); iwd stays disabled."
    sudo rm -rf /etc/iwd "$IWD_DIR"
else
    echo "==> Wi-Fi not connected after 60s. iwd is disabled but its files are kept."
    echo "    Connect with: wlctl   (or nmtui)"
    echo "    To go back:   sudo systemctl enable --now iwd && sudo systemctl restart NetworkManager"
fi

echo "==> Installing waybar config"
mkdir -p "$HOME/.config/waybar"
cp "$REPO/.config/waybar/config.jsonc" "$HOME/.config/waybar/config.jsonc"
pkill -SIGUSR2 -x waybar 2>/dev/null || true

echo "Done. Click Wi-Fi in waybar, or run wlctl."
