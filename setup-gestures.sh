#!/usr/bin/env bash
# Enable the three-finger up/down gestures.
#
# KWin 6.8 hardcodes its touchpad gestures, so the extra ones come from a small
# userspace listener.  It needs the libinput debug tool and read access to the
# touchpad, which means being in the "input" group.
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if ! command -v libinput >/dev/null 2>&1; then
    echo "==> installing libinput-tools"
    sudo pacman -S --needed --noconfirm libinput-tools
fi

if ! id -nG | tr ' ' '\n' | grep -qx input; then
    echo "==> adding $USER to the 'input' group"
    sudo gpasswd -a "$USER" input
    echo
    echo "Log out and back in (or reboot), then run this script again."
    exit 0
fi

echo "==> enabling KWin's built-in Show Desktop script"
kwriteconfig6 --file kwinrc --group Plugins --key minimizeallEnabled true
qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure || true

echo "==> installing autostart entry"
mkdir -p "$HOME/.config/autostart"
sed "s|%INSTALL_DIR%|$DIR|g" "$DIR/share/kde-gestures.desktop" \
    > "$HOME/.config/autostart/kde-gestures.desktop"

echo "==> (re)starting the gesture listener"
pkill -f "bin/kde-gestures" 2>/dev/null || true
sleep 1
nohup "$DIR/bin/kde-gestures" >/dev/null 2>&1 &
sleep 2

echo
"$DIR/bin/kde-gestures" check
