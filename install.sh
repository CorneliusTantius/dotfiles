#!/bin/sh
# Install dotfiles: copies .bashrc and everything in .config/ into $HOME.
#
# Any file or folder it is about to overwrite is backed up to
# $HOME/.dotfiles-backup. Only the latest backup is kept: each run
# replaces the previous backup.
#
# It also sets up the desktop: installs the apps the configs use that are
# missing (Arch/CachyOS, Debian/Ubuntu, Fedora), enables the bluetooth and
# NetworkManager services, adds you to the video group, and starts mango on tty login
# (via ~/.bash_profile). Every step is idempotent, so running it again
# on an existing install just updates the dotfiles and fills in what is
# missing. Set NO_DEPS=1 to skip the system setup (packages, services,
# groups).
#
# Run from a checkout:   sh install.sh
# Run from the web:      curl -fsSL https://raw.githubusercontent.com/CorneliusTantius/dotfiles/main/install.sh | sh

set -eu

if [ "$(id -u)" -eq 0 ]; then
    echo "Do not run as root or with sudo: the dotfiles would go to $HOME instead of your user's home." >&2
    echo "Run as your normal user; the script calls sudo itself when needed." >&2
    exit 1
fi

REPO_URL="https://github.com/CorneliusTantius/dotfiles.git"
BACKUP_DIR="$HOME/.dotfiles-backup"
# Files that did not exist before this run; restore.sh removes them.
NEW_FILES="$HOME/.dotfiles-backup.new"
TMP=""

cleanup() {
    if [ -n "$TMP" ]; then
        rm -rf "$TMP"
    fi
}
trap cleanup EXIT

# Use the checkout this script lives in. When piped into sh there is no
# script file, so clone the repo instead.
SRC=""
if [ -f "$0" ]; then
    script_dir=$(cd "$(dirname "$0")" && pwd)
    if [ -f "$script_dir/install.sh" ] && [ -f "$script_dir/.bashrc" ] && [ -d "$script_dir/.config" ]; then
        SRC="$script_dir"
    fi
fi
if [ -z "$SRC" ]; then
    echo "Downloading dotfiles..."
    if ! command -v git >/dev/null 2>&1; then
        # Blank installs have no git. Needs root or sudo.
        [ "$(id -u)" -eq 0 ] && S="" || S="sudo"
        if command -v pacman >/dev/null 2>&1; then $S pacman -S --needed --noconfirm git
        elif command -v apt-get >/dev/null 2>&1; then $S apt-get update && $S apt-get install -y git
        elif command -v dnf >/dev/null 2>&1; then $S dnf install -y git
        fi
    fi
    TMP=$(mktemp -d)
    git clone --depth 1 -q "$REPO_URL" "$TMP/dotfiles"
    SRC="$TMP/dotfiles"
fi

# Call $1 with the path (relative to $HOME) of every item to install.
for_each_item() {
    "$1" ".bashrc"
    "$1" ".bash_profile"
    "$1" ".gtkrc-2.0"
    for entry in "$SRC"/.local/share/applications/*.desktop; do
        "$1" ".local/share/applications/$(basename "$entry")"
    done
    "$1" ".local/bin/appimage-register"
    # Only the theme: ~/.config/ardia is the whole browser profile, too big to back up.
    "$1" ".config/ardia/config/themes/quiet.json"
    for entry in "$SRC"/.config/*; do
        [ "$(basename "$entry")" = ardia ] && continue
        "$1" ".config/$(basename "$entry")"
    done
}

backup_item() {
    rel=$1
    dst="$HOME/$rel"
    if [ -e "$dst" ] || [ -L "$dst" ]; then
        mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
        cp -a "$dst" "$BACKUP_DIR/$rel"
        backed_up=1
    fi
    (cd "$SRC" && find "$rel" -type f) | while IFS= read -r file; do
        [ -e "$HOME/$file" ] || printf '%s\n' "$file" >> "$NEW_FILES"
    done
}

# The same for one file ($1, relative to $HOME) that is changed in place.
backup_file() {
    if [ -e "$HOME/$1" ]; then
        mkdir -p "$BACKUP_DIR/$(dirname "$1")"
        cp -a "$HOME/$1" "$BACKUP_DIR/$1"
        backed_up=1
    else
        printf '%s\n' "$1" >> "$NEW_FILES"
    fi
}

# Move lines that tools added to ~/.bashrc (nvm, conda, ...) into
# ~/.bashrc.local, which our .bashrc sources, so overwriting keeps them.
# They move as one block, so repeated lines (a second "fi") survive; a block
# already in .bashrc.local is not added again.
# shortcut: drops lines that also appear in our .bashrc, so keep multi-line if/for blocks out of that file.
keep_bashrc_additions() {
    [ -f "$HOME/.bashrc" ] || return 0
    # -e: the prompt and ls lines of older versions of our .bashrc, not additions.
    additions=$(grep -Fxv -f "$SRC/.bashrc" -e "PS1='[\u@\h \W]\\$ '" -e "alias ls='ls --color=auto'" "$HOME/.bashrc") || return 0
    touch "$HOME/.bashrc.local"
    case $(cat "$HOME/.bashrc.local") in
        *"$additions"*) ;;
        *) printf '%s\n' "$additions" >> "$HOME/.bashrc.local" ;;
    esac
}

install_item() {
    rel=$1
    src="$SRC/$rel"
    dst="$HOME/$rel"
    [ "$rel" = .bashrc ] && keep_bashrc_additions
    if [ -d "$src" ]; then
        mkdir -p "$dst"
        cp -a "$src/." "$dst/"
    else
        mkdir -p "$(dirname "$dst")"
        cp -a "$src" "$dst"
    fi
}

# Theme every Firefox profile. Only adds lines to its user.js, userChrome.css
# and userContent.css, so your own ones stay.
theme_firefox() {
    for prefs in "$HOME"/.mozilla/firefox/*/prefs.js \
        "$HOME"/.config/mozilla/firefox/*/prefs.js \
        "$HOME"/.var/app/org.mozilla.firefox/.mozilla/firefox/*/prefs.js \
        "$HOME"/.var/app/org.mozilla.firefox/config/mozilla/firefox/*/prefs.js \
        "$HOME"/snap/firefox/common/.mozilla/firefox/*/prefs.js; do
        [ -f "$prefs" ] || continue
        profile=$(dirname "$prefs")
        for file in chrome/quiet.css chrome/userChrome.css chrome/userContent.css user.js; do
            backup_file "${profile#"$HOME"/}/$file"
        done
        mkdir -p "$profile/chrome"
        cp "$SRC/firefox/quiet.css" "$profile/chrome/quiet.css"
        # An @import only counts at the top of the file.
        for css in "$profile/chrome/userChrome.css" "$profile/chrome/userContent.css"; do
            touch "$css"
            grep -qF 'quiet.css' "$css" && continue
            old=$(cat "$css")
            printf '@import "quiet.css";\n%s\n' "$old" > "$css"
        done
        # Firefox ignores these files without this setting. The blank line is
        # for a user.js that does not end in a newline.
        pref='user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);'
        grep -qxF "$pref" "$profile/user.js" 2>/dev/null || printf '\n%s\n' "$pref" >> "$profile/user.js"
        echo "Firefox themed: restart it to see the new look."
    done
}

# Switch Zed to the quiet theme. Changes only the theme in your settings.json.
theme_zed() {
    { command -v zeditor || command -v zed; } >/dev/null 2>&1 || return 0
    backup_file .config/zed/settings.json
    python3 - "$HOME/.config/zed/settings.json" <<'PY' || echo "Warning: could not switch Zed to the Quiet theme."
import os, re, sys
path = sys.argv[1]
text = open(path).read() if os.path.exists(path) else "{\n}\n"
new, n = re.subn(r'(?m)^(\s*"theme"\s*:\s*\{[^}]*?"dark"\s*:\s*)"[^"]*"', r'\1"Quiet"', text, count=1)
if not n:
    new, n = re.subn(r'(?m)^(\s*"theme"\s*:\s*)"[^"]*"', r'\1"Quiet"', text, count=1)
if not n and not re.search(r'(?m)^\s*"theme"\s*:', text):
    new, n = re.subn(r'(?m)^\{', '{\n  "theme": "Quiet",', text, count=1)
if not n:
    sys.exit(1)
if new != text:
    open(path, "w").write(new)
PY
}

# Folders open in Nautilus; pictures, PDFs and videos in your default browser.
# Only where nothing (or kitty) opens them now, so your own choices stay.
open_files() {
    command -v xdg-mime >/dev/null 2>&1 || return 0
    backup_file .config/mimeapps.list
    browser=$(xdg-mime query default text/html)
    for type in inode/directory application/pdf \
        image/png image/jpeg image/gif image/webp image/svg+xml image/avif image/bmp \
        video/mp4 video/webm; do
        case $(xdg-mime query default "$type") in ""|kitty-open.desktop) ;; *) continue ;; esac
        app=$browser
        [ "$type" = inode/directory ] && app=org.gnome.Nautilus.desktop
        [ -z "$app" ] || xdg-mime default "$app" "$type" || echo "Warning: could not set what opens $type."
    done
}

# --- Dependencies -----------------------------------------------------------
# Entries are "command=package" (a full path works for anything outside PATH).
# The pseudo-command "font" checks for JetBrains Mono via fc-list, "icons" for
# any font with the icons of the bar.
DEPS_ARCH="mango=mangowm pipewire=pipewire pipewire-pulse=pipewire-pulse bluetoothctl=bluez nmtui=networkmanager pkexec=polkit powerprofilesctl=power-profiles-daemon waybar=waybar mako=mako udiskie=udiskie swaybg=swaybg nautilus=nautilus fuzzel=fuzzel kitty=kitty fastfetch=fastfetch btop=btop lazygit=lazygit bat=bat nano=nano fzf=fzf eza=eza grim=grim slurp=slurp wf-recorder=wf-recorder wl-copy=wl-clipboard wlr-randr=wlr-randr brightnessctl=brightnessctl wpctl=wireplumber bluetui=bluetui wiremix=wiremix /usr/lib/xdg-desktop-portal-wlr=xdg-desktop-portal-wlr /usr/share/icons/Vimix-cursors/index.theme=vimix-cursors /usr/share/icons/Tela-circle-grey/index.theme=tela-circle-icon-theme-grey /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1=polkit-gnome /usr/lib/libfuse.so.2=fuse2 font=ttf-jetbrains-mono icons=ttf-nerd-fonts-symbols"
DEPS_DEBIAN="nmtui=network-manager waybar=waybar mako=mako-notifier udiskie=udiskie swaybg=swaybg nautilus=nautilus fuzzel=fuzzel kitty=kitty fastfetch=fastfetch btop=btop lazygit=lazygit batcat=bat nano=nano fzf=fzf eza=eza grim=grim slurp=slurp wf-recorder=wf-recorder wl-copy=wl-clipboard wlr-randr=wlr-randr brightnessctl=brightnessctl wpctl=wireplumber /usr/libexec/xdg-desktop-portal-wlr=xdg-desktop-portal-wlr /usr/lib/x86_64-linux-gnu/libfuse.so.2=libfuse2 font=fonts-jetbrains-mono"
DEPS_FEDORA="nmtui=NetworkManager-tui waybar=waybar mako=mako udiskie=udiskie swaybg=swaybg nautilus=nautilus fuzzel=fuzzel kitty=kitty fastfetch=fastfetch btop=btop lazygit=lazygit bat=bat nano=nano fzf=fzf eza=eza grim=grim slurp=slurp wf-recorder=wf-recorder wl-copy=wl-clipboard wlr-randr=wlr-randr brightnessctl=brightnessctl wpctl=wireplumber /usr/libexec/xdg-desktop-portal-wlr=xdg-desktop-portal-wlr /usr/lib64/libfuse.so.2=fuse-libs font=jetbrains-mono-fonts"

have() {
    if [ "$1" = font ]; then
        command -v fc-list >/dev/null 2>&1 && fc-list | grep -qi "JetBrains Mono"
    elif [ "$1" = icons ]; then
        command -v fc-list >/dev/null 2>&1 && fc-list :charset=f057e | grep -q .
    else
        command -v "$1" >/dev/null 2>&1 || { [ "${1#/}" != "$1" ] && [ -e "$1" ]; }
    fi
}

install_deps() {
    [ "${NO_DEPS:-0}" = 1 ] && return 0

    # Detect by package manager: works for any derivative (CachyOS,
    # Mint...) and does not depend on /etc/os-release or the kernel name.
    family=""
    if command -v pacman >/dev/null 2>&1; then family=arch
    elif command -v apt-get >/dev/null 2>&1; then family=debian
    elif command -v dnf >/dev/null 2>&1; then family=fedora
    fi

    case $family in
        arch)   deps=$DEPS_ARCH ;;
        debian) deps=$DEPS_DEBIAN ;;
        fedora) deps=$DEPS_FEDORA ;;
        *) echo "No pacman/apt-get/dnf found: skipping dependency install."; return 0 ;;
    esac

    missing=""
    for entry in $deps; do
        have "${entry%%=*}" || missing="$missing ${entry#*=}"
    done
    [ "$family" = arch ] || have mango || echo "Note: mango is only packaged for Arch; install it yourself."

    if [ "$(id -u)" -eq 0 ]; then SUDO=""; else SUDO="sudo"; fi
    if [ -n "$SUDO" ] && ! command -v sudo >/dev/null 2>&1; then
        echo "sudo not found: skipping system setup. Re-run as root."
        return 0
    fi

    if [ -z "$missing" ]; then
        echo "All dependencies already installed."
    else
        echo "Installing missing packages:$missing"
        # No -Sy on Arch: a partial upgrade breaks systems. If a package is
        # not found, run "sudo pacman -Syu" and re-run this script.
        # One package at a time so an unavailable name does not abort the rest.
        case $family in
            arch)   cmd="$SUDO pacman -S --needed --noconfirm" ;;
            debian) $SUDO apt-get update || true; cmd="$SUDO apt-get install -y" ;;
            fedora) cmd="$SUDO dnf install -y" ;;
        esac
        for pkg in $missing; do
            $cmd "$pkg" || echo "Warning: could not install $pkg."
        done
    fi

    # Apps a clean CachyOS brings that are not wanted here. pacman refuses, and
    # nothing changes, if another package needs one. Their settings in ~ stay.
    if [ "$family" = arch ]; then
        for pkg in shelly-flatpak-backend shelly micro alacritty meld; do
            pacman -Qq "$pkg" >/dev/null 2>&1 || continue
            [ "$pkg" = alacritty ] && ! have kitty && continue
            echo "Removing $pkg"
            $SUDO pacman -Rns --noconfirm "$pkg" || echo "Warning: could not remove $pkg."
        done
    fi

    # Arch: yay (AUR helper), then wlctl (Wi-Fi TUI, AUR only).
    # makepkg and yay refuse to run as root, so this needs a normal user.
    if [ "$family" = arch ]; then
        if [ "$(id -u)" -eq 0 ]; then
            echo "Note: running as root, skipping yay and wlctl (nmtui is used for Wi-Fi)."
        else
            if ! have yay; then
                echo "Installing yay (AUR helper)"
                $SUDO pacman -S --needed --noconfirm git base-devel || true
                build=$(mktemp -d)
                git clone --depth 1 -q https://aur.archlinux.org/yay-bin.git "$build/yay-bin" \
                    && (cd "$build/yay-bin" && makepkg -si --noconfirm) \
                    || echo "Warning: could not install yay."
                rm -rf "$build"
            fi
            if ! have wlctl; then
                if have yay; then
                    yay -S --needed --noconfirm wlctl-bin || echo "Warning: could not install wlctl-bin."
                else
                    echo "Note: wlctl not installed (nmtui is used for Wi-Fi until then)."
                fi
            fi
        fi
    fi

    setup_system
}

# Enable services and group membership. Safe to re-run.
setup_system() {
    command -v systemctl >/dev/null 2>&1 || return 0

    # The waybar Wi-Fi click opens wlctl (or nmtui), which need NetworkManager.
    if command -v nmcli >/dev/null 2>&1; then
        $SUDO systemctl enable --now NetworkManager.service || echo "Warning: could not enable NetworkManager."
    fi
    # iwd and NetworkManager fight over Wi-Fi. Not disabled here: that would
    # drop the connection mid-install.
    if systemctl is-enabled iwd >/dev/null 2>&1; then
        echo "Note: iwd is enabled and conflicts with NetworkManager. To switch (Wi-Fi drops for a moment), run:"
        echo "  sudo systemctl disable --now iwd && sudo systemctl restart NetworkManager"
    fi
    if command -v bluetoothctl >/dev/null 2>&1; then
        $SUDO systemctl enable --now bluetooth.service || echo "Warning: could not enable bluetooth."
    fi

    # brightnessctl needs the video group (takes effect on next login).
    if getent group video >/dev/null 2>&1 && ! id -nG | tr ' ' '\n' | grep -qx video; then
        $SUDO usermod -aG video "$(id -un)" && echo "Added $(id -un) to group video: log out and in again."
    fi
}

install_deps

# Replace the previous backup with a fresh one.
rm -rf "$BACKUP_DIR" "$NEW_FILES"
backed_up=0
for_each_item backup_item

for_each_item install_item

# Wallpapers of older versions; the backup above still has them this once.
for old in 77701490013.jpg wallhaven-jel1jq.jpg wallhaven-l85dqy.png wallhaven-lydkg2.jpg wallhaven-yqwmod.jpg; do
    rm -f "$HOME/.config/wallpapers/$old"
done

# Launcher entries of older versions: now together under "Settings", and one for
# MControlCenter that kept restarting it.
for old in wallpaper monitor screenshot power mcontrolcenter; do
    old=.local/share/applications/$old.desktop
    [ ! -e "$HOME/$old" ] || { backup_file "$old"; rm -f "$HOME/$old"; }
done

# Git colours: only a line in ~/.gitconfig that points to our file.
if command -v git >/dev/null 2>&1; then
    git config --global --get-all include.path 2>/dev/null | grep -Fqx '~/.config/git/quiet.conf' ||
        git config --global --add include.path '~/.config/git/quiet.conf' || echo "Warning: could not add the git colours."
fi

# The speaker tuning fits one laptop; elsewhere its config just lies there unused.
if [ "$(cat /sys/class/dmi/id/product_version 2>/dev/null)" = "ThinkPad L14 Gen 5" ]; then
    { systemctl --user enable -q filter-chain && systemctl --user restart filter-chain; } || echo "Warning: could not start the speaker tuning."
fi

# AppImages dropped in ~/Applications show up in fuzzel.
mkdir -p "$HOME/Applications"
if command -v systemctl >/dev/null 2>&1; then
    { systemctl --user daemon-reload && systemctl --user enable -q appimage-register.path && systemctl --user restart appimage-register.path && systemctl --user start --no-block appimage-register.service; } || echo "Warning: could not start watching ~/Applications."
fi

# Dark mode for libadwaita (GTK4) apps, which ignore gtk-4.0/settings.ini.
if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface color-scheme prefer-dark 2>/dev/null || true
    # The built-in theme; gtk-3.0/settings.ini makes it dark. "Adwaita-dark" is a
    # package of its own, and without it GTK 3 and Qt apps come up light.
    gsettings set org.gnome.desktop.interface gtk-theme Adwaita 2>/dev/null || true
    [ -d /usr/share/icons/Vimix-cursors ] && gsettings set org.gnome.desktop.interface cursor-theme Vimix-cursors 2>/dev/null || true
    [ -d /usr/share/icons/Tela-circle-grey-dark ] && gsettings set org.gnome.desktop.interface icon-theme Tela-circle-grey-dark 2>/dev/null || true
fi

if command -v ardia >/dev/null 2>&1; then
    ardia theme use quiet >/dev/null || echo "Warning: could not switch Ardia to the quiet theme."
    # The whole interface slightly bigger (0.8 to 1.5, in steps of 0.05)
    ardia config set interfaceScale 1.1 >/dev/null || echo "Warning: could not set Ardia's interface size."
fi

theme_firefox
theme_zed
open_files

# If a mango session is running, apply the new configs now.
if [ -n "${WAYLAND_DISPLAY:-}" ]; then
    mmsg dispatch reload_config >/dev/null 2>&1 || true
    makoctl reload >/dev/null 2>&1 || true
    pkill -SIGUSR2 waybar >/dev/null 2>&1 || true
    sh "$HOME/.config/mango/wallpaper.sh" restore || true
fi

echo "Dotfiles installed from $SRC."
if ! command -v mango >/dev/null 2>&1; then
    echo "mango is not installed: the desktop will not start on login."
else
    echo "Log in on a tty to start the desktop."
fi
if [ "$backed_up" -eq 1 ]; then
    echo "Previous files backed up to $BACKUP_DIR."
fi
