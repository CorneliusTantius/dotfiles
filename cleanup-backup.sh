#!/bin/sh
# Delete the backup made by install.sh ($HOME/.dotfiles-backup, and the list of
# new files next to it).
# After this, restore.sh has nothing to restore.
#
# Usage: sh cleanup-backup.sh

set -eu

BACKUP_DIR="$HOME/.dotfiles-backup"
NEW_FILES="$HOME/.dotfiles-backup.new"

if [ ! -d "$BACKUP_DIR" ] && [ ! -f "$NEW_FILES" ]; then
    echo "No backup found at $BACKUP_DIR."
    exit 0
fi

rm -rf "$BACKUP_DIR" "$NEW_FILES"
echo "Removed $BACKUP_DIR."
