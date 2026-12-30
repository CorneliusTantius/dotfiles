#!/bin/sh
# Undo the last run of install.sh.
#
# Copies everything in $HOME/.dotfiles-backup back into $HOME, overwriting the
# files that install.sh put there, and removes the files that did not exist
# before (listed in $HOME/.dotfiles-backup.new). Changes made to those files
# since then are lost. Installed or removed packages, system services, and the
# themes set in Ardia and gsettings stay as they are.
#
# Usage: sh restore.sh

set -eu

BACKUP_DIR="$HOME/.dotfiles-backup"
NEW_FILES="$HOME/.dotfiles-backup.new"

if [ ! -d "$BACKUP_DIR" ] && [ ! -f "$NEW_FILES" ]; then
    echo "No backup found at $BACKUP_DIR." >&2
    exit 1
fi

[ ! -d "$BACKUP_DIR" ] || cp -a "$BACKUP_DIR/." "$HOME/"

if [ -f "$NEW_FILES" ]; then
    cd "$HOME"
    while IFS= read -r file; do
        rm -f "$file"
        # Folders that are empty now go too.
        rmdir -p "$(dirname "$file")" 2>/dev/null || true
    done < "$NEW_FILES"
fi

# ~/.gitconfig keeps your name and logins, so only our line comes out of it.
if [ ! -f "$HOME/.config/git/quiet.conf" ] && command -v git >/dev/null 2>&1; then
    git config --global --fixed-value --unset-all include.path '~/.config/git/quiet.conf' 2>/dev/null || true
fi

# The speaker tuning, unless other filters use the same service.
if [ ! -d "$HOME/.config/pipewire/filter-chain.conf.d" ] && command -v systemctl >/dev/null 2>&1; then
    systemctl --user disable -q --now filter-chain 2>/dev/null || true
fi

# The ~/Applications watcher. Its launcher entries stay, and so do the AppImages.
if [ ! -f "$HOME/.config/systemd/user/appimage-register.path" ] && command -v systemctl >/dev/null 2>&1; then
    systemctl --user stop appimage-register.path 2>/dev/null || true
    rm -f "$HOME/.config/systemd/user/default.target.wants/appimage-register.path"
    systemctl --user daemon-reload 2>/dev/null || true
fi

echo "Undid the last install. Log out and in again to see it everywhere."
