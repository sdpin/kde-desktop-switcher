#!/usr/bin/env bash
# Remove kde-spaces and put ~/Desktop back the way it was.
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "==> stopping the daemon"
pkill -f "kde-spaces daemon" 2>/dev/null || true

echo "==> removing autostart entry"
rm -f "$HOME/.config/autostart/kde-spaces.desktop"

echo "==> restoring ~/Desktop as a real directory"
if [ -L "$HOME/Desktop" ]; then
    TARGET="$(readlink -f "$HOME/Desktop")"
    rm "$HOME/Desktop"
    mkdir -p "$HOME/Desktop"
    if [ -d "$TARGET" ]; then
        shopt -s dotglob nullglob
        for f in "$TARGET"/*; do mv -n "$f" "$HOME/Desktop/"; done
        shopt -u dotglob nullglob
        rmdir "$TARGET" 2>/dev/null || true
    fi
    echo "    ~/Desktop now holds the contents of $TARGET"
    echo "    other spaces' folders were left alone; delete them yourself if you want"
fi

echo "==> removing kde-spaces state"
rm -rf "$HOME/.config/kde-spaces" "$HOME/.local/state/kde-spaces"

cat <<MSG

Uninstalled.

The KDE config files this project touched were backed up on install under
  $DIR/backups/
To go all the way back, log out, restore the files from the newest backup
directory into ~/.config/ and log in again.
MSG
