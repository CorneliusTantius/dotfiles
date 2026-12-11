#!/usr/bin/env bash
# CachyOS headless server setup. Run as your normal user (uses sudo).
set -uo pipefail

[ "$EUID" -eq 0 ] && { echo "Run as a normal user, not root (sudo is used where needed)."; exit 1; }

# Ask for sudo once up front, then keep it alive until the script exits.
sudo -v || { echo "sudo is required."; exit 1; }
while kill -0 "$$" 2>/dev/null; do sudo -n true; sleep 60; done 2>/dev/null &

pkg() { sudo pacman -S --needed --noconfirm "$@"; }
pause() { read -rp "Press Enter to continue..." _; }

show_status() {
    local dev ssid= ip ssh last
    echo "Kernel:    $(uname -r)"
    last=$(grep 'starting full system upgrade' /var/log/pacman.log 2>/dev/null | tail -n1 | cut -c2-25)
    if [ -n "$last" ]; then
        echo "Updated:   $(date -d "$last" '+%F %H:%M') ($(( ($(date +%s) - $(date -d "$last" +%s)) / 86400 )) days ago)"
    else
        echo "Updated:   never"
    fi
    dev=$(basename "$(dirname "$(ls -d /sys/class/net/*/wireless 2>/dev/null | head -n1)")")
    if [ "$dev" = "." ] || [ -z "$dev" ]; then
        ssid="no WiFi adapter"
    elif command -v nmcli >/dev/null; then
        ssid=$(nmcli -t -f GENERAL.CONNECTION device show "$dev" 2>/dev/null | cut -d: -f2-)
    elif command -v iwctl >/dev/null; then
        ssid=$(iwctl station "$dev" show 2>/dev/null | sed -E 's/\x1b\[[0-9;]*m//g' \
            | sed -nE 's/^ *Connected network +(.*[^ ]) *$/\1/p')
    fi
    [ "$ssid" = "--" ] && ssid=  # nmcli prints -- when disconnected on some versions
    echo "WiFi:      ${ssid:-not connected}"

    if ! command -v tailscale >/dev/null; then
        echo "Tailscale: not installed"
    elif ip=$(tailscale ip -4 2>/dev/null) && [ -n "$ip" ]; then
        tailscale debug prefs 2>/dev/null | grep -q '"RunSSH": true' && ssh=on || ssh=off
        echo "Tailscale: connected ($ip), SSH $ssh"
    else
        echo "Tailscale: not connected"
    fi

    if ! command -v gh >/dev/null; then
        echo "GitHub:    gh not installed"
    elif gh auth token >/dev/null 2>&1; then
        echo "GitHub:    logged in as $(gh config get -h github.com user 2>/dev/null)"
    else
        echo "GitHub:    not logged in"
    fi

    # Live logind values; empty ExternalPower means "same as HandleLidSwitch".
    local lid ext
    read -r _ lid _ ext < <(busctl get-property org.freedesktop.login1 /org/freedesktop/login1 \
        org.freedesktop.login1.Manager HandleLidSwitch HandleLidSwitchExternalPower 2>/dev/null | tr -d '"' | tr '\n' ' ')
    [ -z "$ext" ] && ext=$lid
    if [ -z "$lid" ]; then
        echo "Lid close: unknown"
    elif [ "$lid" = ignore ] && [ "$ext" = ignore ]; then
        echo "Lid close: ignored (server stays on)"
    else
        echo "Lid close: $lid (server sleeps when closed)"
    fi
}

tailscale_setup() {
    pkg tailscale || return 1
    sudo systemctl enable --now tailscaled
    read -rp "Auth key (empty to log in via URL): " key
    args=(--ssh)  # Tailscale SSH always on
    [ -n "$key" ] && args+=(--auth-key "$key")
    sudo tailscale up "${args[@]}"
    tailscale ip -4
}

github_setup() {
    pkg github-cli git || return 1
    echo "Log in with:"
    echo "  1) Device code (enter a code at github.com/login/device on another device)"
    echo "  2) Token"
    read -rp "> " how
    case "$how" in
        1) gh auth login --hostname github.com --git-protocol https --web --scopes workflow || return 1 ;;
        2)
            echo "Create a token at https://github.com/settings/tokens (scopes: repo, read:org, workflow)."
            read -rsp "GitHub token: " token; echo
            [ -z "$token" ] && { echo "No token given."; return 1; }
            printf '%s' "$token" | gh auth login --with-token || return 1
            unset token ;;
        *) echo "Invalid choice."; return 1 ;;
    esac
    gh auth setup-git
    name=$(gh api user --jq '.name // .login')
    email=$(gh api user --jq '.email // empty')
    [ -z "$email" ] && email="$(gh api user --jq '"\(.id)+\(.login)@users.noreply.github.com"')"
    git config --global user.name "$name"
    git config --global user.email "$email"
    gh auth status
}

lid_ignore() {
    sudo mkdir -p /etc/systemd/logind.conf.d
    printf '[Login]\nHandleLidSwitch=ignore\nHandleLidSwitchExternalPower=ignore\nHandleLidSwitchDocked=ignore\n' \
        | sudo tee /etc/systemd/logind.conf.d/lid-ignore.conf >/dev/null
    # HUP reloads logind config without killing sessions (restart could drop your SSH session).
    sudo systemctl kill -s HUP systemd-logind
    echo "Lid close is now ignored (on battery, AC and docked)."
}

dev_tools() {
    echo "Select tools (space-separated numbers, e.g. '1 3 4'):"
    echo "  1) rust (rustup)   2) nvm + node LTS   3) python + pip   4) curl   5) base-devel   6) all"
    read -rp "> " picks
    [[ " $picks " == *" 6 "* ]] && picks="1 2 3 4 5"
    for p in $picks; do
        case "$p" in
            1) pkg rustup && rustup default stable ;;
            2) # PROFILE makes the installer add its loader to ~/.bashrc even when the file doesn't exist yet.
               touch "$HOME/.bashrc"
               pkg curl || continue
               nvm_tag=$(curl -fsSL https://api.github.com/repos/nvm-sh/nvm/releases/latest | sed -nE 's/.*"tag_name": *"([^"]+)".*/\1/p')
               [ -z "$nvm_tag" ] && { echo "Could not find the latest nvm release."; continue; }
               echo "Installing nvm $nvm_tag"
               curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/$nvm_tag/install.sh" | NVM_DIR="$HOME/.nvm" PROFILE="$HOME/.bashrc" bash \
                 && export NVM_DIR="$HOME/.nvm" && . "$NVM_DIR/nvm.sh" && nvm install --lts \
                 && echo "nvm added to ~/.bashrc. Run 'source ~/.bashrc' (or log in again) to use node in this shell." ;;
            3) pkg python python-pip ;;
            4) pkg curl ;;
            5) pkg base-devel ;;
            *) echo "Unknown option: $p" ;;
        esac
    done
}

# Desktop leftovers from a full CachyOS install. Nothing here is removed unless its group is picked.
# Never listed: base, kernels, limine/snapper, NetworkManager, tailscale, ufw, git/gh, yay.
strip_names=(
    "Wayland desktop"
    "Audio"
    "Bluetooth"
    "Media and codecs"
    "GUI apps"
    "Fonts"
    "GPU / 3D / video userspace"
    "Dev extras (cmake, nvm, lazygit)"
    "Extra filesystem tools"
    "Extra VPN / network tools"
    "Monitoring and misc"
    "Power and desktop session"
    "Kernel headers (only for building modules)"
)
strip_pkgs=(
    "mangowm waybar foot fuzzel mako swaybg grim slurp wl-clipboard wlr-randr wlctl-bin cachyos-drm-awaiter"
    "pipewire-alsa pipewire-pulse wireplumber wiremix pavucontrol alsa-utils alsa-plugins alsa-firmware sof-firmware"
    "bluez bluez-utils bluez-obex bluez-hid2hci bluetui"
    "vlc-plugins-all gst-libav gst-plugin-dav1d gst-plugin-pipewire gst-plugin-va gst-plugins-bad gst-plugins-ugly libdvdcss ffmpegthumbnailer"
    "nautilus btrfs-assistant udiskie poppler-glib libgsf libopenraw"
    "noto-fonts noto-fonts-cjk noto-fonts-emoji ttf-dejavu ttf-liberation ttf-bitstream-vera ttf-opensans ttf-jetbrains-mono ttf-meslo-nerd cantarell-fonts awesome-terminal-fonts"
    "lib32-mesa lib32-opencl-mesa lib32-vulkan-intel opencl-mesa vulkan-intel mesa-utils intel-media-driver intel-media-sdk"
    "cmake nvm lazygit"
    "jfsutils nilfs-utils f2fs-tools fsarchiver dmraid nfs-utils os-prober"
    "networkmanager-openvpn xl2tpd netctl modemmanager usb_modeswitch nss-mdns"
    "btop glances fastfetch duf pv hwinfo hwloc s-nail unrar"
    "power-profiles-daemon upower brightnessctl accountsservice xdg-user-dirs realtime-privileges"
    "linux-cachyos-headers linux-cachyos-lts-headers"
)
strip_extras=(
    "Disable bluetooth + avahi services"
    "Boot to text console (no graphical login)"
    "Remove orphaned packages"
    "Clean package cache (keep 1 version)"
    "Delete leftover configs (~/.config/waybar, yay, btop, ~/.cache/yay)"
)

cleanup() {
    local i n g=${#strip_names[@]} picks p pkgs=() installed=() orphans=()
    echo "Pick what to remove (space-separated numbers, e.g. '1 3 15'). Empty to cancel."
    for i in "${!strip_names[@]}"; do
        # shellcheck disable=SC2086  # package list is meant to split
        n=$(pacman -Qq ${strip_pkgs[i]} 2>/dev/null | wc -l)
        printf '  %2d) %-44s %2d installed\n' $((i + 1)) "${strip_names[i]}" "$n"
    done
    echo "  -- other cleanup --"
    for i in "${!strip_extras[@]}"; do printf '  %2d) %s\n' $((g + i + 1)) "${strip_extras[i]}"; done
    read -rp "> " picks
    [ -z "$picks" ] && return

    for p in $picks; do
        if ! [[ "$p" =~ ^[0-9]+$ ]] || [ "$p" -lt 1 ] || [ "$p" -gt $((g + ${#strip_extras[@]})) ]; then
            echo "Skipping unknown option: $p"
        elif [ "$p" -le "$g" ]; then
            # shellcheck disable=SC2206
            pkgs+=(${strip_pkgs[p - 1]})
        fi
    done

    if [ ${#pkgs[@]} -gt 0 ]; then
        mapfile -t installed < <(pacman -Qq "${pkgs[@]}" 2>/dev/null)
        if [ ${#installed[@]} -gt 0 ]; then
            sudo pacman -Rns "${installed[@]}"  # pacman lists everything it will remove and asks first
        else
            echo "Nothing from those groups is installed."
        fi
    fi

    # Extras run in this fixed order (orphans after removals, cache last), whatever order they were typed in.
    picked() { [[ " $picks " == *" $((g + $1)) "* ]]; }
    picked 1 && sudo systemctl disable --now bluetooth.service avahi-daemon.service avahi-daemon.socket 2>/dev/null
    picked 2 && sudo systemctl set-default multi-user.target
    if picked 3; then
        mapfile -t orphans < <(pacman -Qdtq 2>/dev/null)
        if [ ${#orphans[@]} -gt 0 ]; then sudo pacman -Rns "${orphans[@]}"; else echo "No orphaned packages."; fi
    fi
    if picked 4; then
        command -v paccache >/dev/null || pkg pacman-contrib
        sudo paccache -rk1 && sudo paccache -ruk0
    fi
    picked 5 && rm -rf ~/.config/waybar ~/.config/yay ~/.config/btop ~/.cache/yay && echo "Leftover configs deleted."
    picked 2 && echo "Reboot to land on the text console: sudo reboot"
    return 0
}

while true; do
    clear
    echo "=== CachyOS server setup ==="
    show_status
    echo
    echo "1) Tailscale setup"
    echo "2) GitHub CLI + login"
    echo "3) Development tools"
    echo "4) Update system (pacman -Syu)"
    echo "5) Ignore laptop lid close"
    echo "6) Remove desktop leftovers (pick what)"
    echo "q) Quit"
    read -rp "> " choice
    case "$choice" in
        1) tailscale_setup ;;
        2) github_setup ;;
        3) dev_tools ;;
        4) sudo pacman -Syu --noconfirm ;;
        5) lid_ignore ;;
        6) cleanup ;;
        q|Q) exit 0 ;;
        *) echo "Invalid choice." ;;
    esac
    pause
done
