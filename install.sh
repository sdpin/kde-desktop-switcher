#!/usr/bin/env bash
# Install kde-spaces: back up KDE config, set up folders, enable autostart.
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AUTOSTART="$HOME/.config/autostart"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="$DIR/backups/$STAMP"

echo "==> backing up KDE configuration to $BACKUP"
mkdir -p "$BACKUP"
for f in kwinrc plasma-org.kde.plasma.desktop-appletsrc plasmashellrc \
         kglobalshortcutsrc kactivitymanagerdrc; do
    [ -f "$HOME/.config/$f" ] && cp -a "$HOME/.config/$f" "$BACKUP/"
done
if [ -e "$HOME/Desktop" ]; then
    ls -la "$HOME/Desktop" > "$BACKUP/Desktop.listing" 2>/dev/null || true
fi
echo "$BACKUP" > "$DIR/backups/LATEST"

echo "==> creating one folder per Virtual Desktop"
"$DIR/bin/kde-spaces" init "${1:-$HOME/Desktops}"

echo "==> installing autostart entry"
mkdir -p "$AUTOSTART"
sed "s|%INSTALL_DIR%|$DIR|g" "$DIR/share/kde-spaces.desktop" \
    > "$AUTOSTART/kde-spaces.desktop"

echo "==> (re)starting the daemon"
pkill -f "kde-spaces daemon" 2>/dev/null || true
sleep 1
nohup "$DIR/bin/kde-spaces" daemon >/dev/null 2>&1 &
sleep 3

echo
"$DIR/bin/kde-spaces" doctor
echo
echo "Done. Drop launchers into the folders under ${1:-$HOME/Desktops}/ and"
echo "set each desktop's wallpaper the normal way -- it is remembered per desktop."
