#!/usr/bin/env bash
#
# Shorten (or restore) Plasma's wallpaper crossfade.
#
# Plasma hardcodes the fade in its org.kde.image wallpaper package:
#   ImageStackView.qml:  duration: Math.round(Kirigami.Units.veryLongDuration * 2.5)
# which is ~1000ms, plus a 500ms hold on the outgoing image -- about 1.5s in
# all. The old "TransitionAnimationDuration" setting that used to control this
# was removed upstream, so there is no supported way to change it.
#
# This takes Plasma's own package, copies it to ~/.local/share (which takes
# precedence), and edits that one number. Nothing under /usr is touched, so a
# Plasma update replaces the original cleanly and this copy can be thrown away
# at any time.
#
#   ./set-wallpaper-fade.sh 300     fade over 300ms
#   ./set-wallpaper-fade.sh --restore
#
# CAVEAT: the copy shadows Plasma's own package, so after a Plasma update it is
# a stale fork. Re-run this script after updates -- it always re-copies from
# /usr first. `kde-spaces doctor` warns when the versions have drifted apart.
set -euo pipefail

SRC=/usr/share/plasma/wallpapers/org.kde.image
DEST="$HOME/.local/share/plasma/wallpapers/org.kde.image"
STAMP="$DEST/.patched-against"
QML="contents/ui/ImageStackView.qml"

restart_plasma() {
    echo "==> restarting plasmashell so it picks the change up"
    if command -v kquitapp6 >/dev/null 2>&1; then
        kquitapp6 plasmashell >/dev/null 2>&1 || true
        sleep 2
    fi
    if ! pgrep -x plasmashell >/dev/null; then
        (setsid plasmashell >/dev/null 2>&1 &)
        sleep 4
    fi
}

if [ "${1:-}" = "--restore" ]; then
    if [ -d "$DEST" ]; then
        rm -rf "$DEST"
        echo "removed the local copy; Plasma's own wallpaper package is in use again"
        restart_plasma
    else
        echo "nothing to restore -- no local copy present"
    fi
    exit 0
fi

MS="${1:-300}"
case "$MS" in
    ''|*[!0-9]*) echo "usage: $0 <milliseconds> | --restore" >&2; exit 2 ;;
esac
if [ "$MS" -lt 0 ] || [ "$MS" -gt 5000 ]; then
    echo "pick something between 0 and 5000 ms" >&2
    exit 2
fi

[ -d "$SRC" ] || { echo "cannot find $SRC" >&2; exit 1; }

echo "==> copying Plasma's wallpaper package to ~/.local/share"
rm -rf "$DEST"
mkdir -p "$(dirname "$DEST")"
cp -a "$SRC" "$DEST"

echo "==> setting the crossfade to ${MS}ms"
python3 - "$DEST/$QML" "$MS" <<'PY'
import re, sys
path, ms = sys.argv[1], int(sys.argv[2])
src = open(path).read()

fade = re.search(r"duration: Math\.round\(Kirigami\.Units\.veryLongDuration \* 2\.5\)", src)
if not fade:
    sys.exit("could not find the fade duration -- Plasma's package has changed; "
             "run with --restore and report this")
src = src[:fade.start()] + "duration: %d" % ms + src[fade.end():]

# the outgoing image is held for the fade plus 500ms; scale that down too
hold = max(80, min(500, ms // 2))
src = src.replace("duration: replaceEnterOpacityAnimator.duration + 500",
                  "duration: replaceEnterOpacityAnimator.duration + %d" % hold)
open(path, "w").write(src)
print("    fade %dms, outgoing image held a further %dms" % (ms, hold))
PY

pacman -Q plasma-workspace 2>/dev/null > "$STAMP" || echo "unknown" > "$STAMP"
echo "    patched against: $(cat "$STAMP")"

restart_plasma
echo
echo "Done. Swipe between desktops to see it. To undo: $0 --restore"
