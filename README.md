# kde-desktop-switcher

macOS **Spaces** on KDE Plasma 6 (Wayland): every KWin Virtual Desktop gets its
own wallpaper, its own set of desktop shortcuts and its own icon arrangement —
inside a **single Activity**, with your existing widgets, panels and settings
left exactly as they are.

Built and tested on Arch Linux, Plasma 6.8.3 / KWin 6.8.3, Wayland.

## What you get

| Virtual Desktop | Wallpaper | Shortcuts |
| --- | --- | --- |
| Personal | your own | `~/Desktops/Personal` |
| Study    | your own | `~/Desktops/Study` |
| Work     | your own | `~/Desktops/Work` |

Widgets (clock, disk usage, …) stay shared across all desktops, by design.

## How it works

Plasma has exactly one desktop containment per screen, so the trick is to
re-dress that containment the instant KWin reports a desktop switch.

1. **Shortcuts.** `~/Desktop` becomes a symlink pointing at one real folder per
   space (`~/Desktops/<Name>`). The Folder View keeps its URL at `desktop:/` —
   the only value for which Plasma renders `.desktop` files with their proper
   name and icon (`parseDesktopFiles` is hardcoded to that URL upstream).
   On a switch the symlink is re-pointed atomically and KIO is told to re-list
   `desktop:/` via an `org.kde.KDirNotify` signal.
2. **Wallpaper and icon layout.** Set through Plasma's own scripting API
   (`org.kde.PlasmaShell.evaluateScript`) — the same API
   `plasma-apply-wallpaperimage` uses. Only three config keys are ever written:
   `Wallpaper/<plugin>/General/Image`, `General/positions`, `General/sortMode`.
3. **State.** Everything is keyed by the Virtual Desktop's stable **UUID**
   (`[Desktops] Id_N` in `kwinrc`), so adding or deleting a desktop can never
   corrupt another one's configuration.

The daemon listens for `org.kde.KWin.VirtualDesktopManager.currentChanged`
over D-Bus. No polling, no new dependencies — it uses GLib/GIO, which is
already installed with Plasma.

## Gestures and Show Desktop

KWin 6.8 hardcodes its touchpad gestures — finger counts live in C++ and there
is no setting for them. What ships with Plasma 6.8 on Wayland:

| Gesture | Action |
| --- | --- |
| three fingers left / right | previous / next Virtual Desktop |
| four fingers up | Overview — all windows on this desktop (Mission Control) |
| four fingers down | Grid View — all Virtual Desktops at once |
| three fingers up / down | unused |

This project changes two things around that:

* **The Overview hot corner is off.** `[Effect-overview] BorderActivate=9`
  and `BorderActivateAll=9` in `kwinrc` (9 = `ElectricNone`), plus their
  `TouchBorderActivate*` equivalents. Every other screen edge is untouched.
* **A real Show Desktop on `Meta+Shift+D`.** KWin's own bundled `minimizeall`
  script is enabled (`[Plugins] minimizeallEnabled=true`). It minimizes every
  window on the current desktop and restores exactly those on a second press —
  unlike `Meta+D`, which is only a peek. The *Minimize All Windows* widget in
  the panel does the same thing.

### Optional: three-finger up / down

`bin/kde-gestures` claims the two finger counts KWin leaves unused, by reading
libinput's own swipe events and firing an existing KDE global shortcut over
D-Bus. It never injects input, so the built-in gestures keep working.

    three fingers up   ->  Overview
    three fingers down ->  Show Desktop (MinimizeAll)

It is **not installed by `install.sh`**, because it needs two privileged steps:

```sh
./setup-gestures.sh     # installs libinput-tools, adds you to the "input" group
```

Being in the `input` group lets any program you run read raw events from every
input device, keyboard included. Decide whether that trade is worth it before
running the script.

## Faster wallpaper fade (optional)

Plasma crossfades the wallpaper over about 1.5s — 1000ms of fade plus a 500ms
hold on the outgoing image — while the icons swap instantly, so a desktop
switch reads as two separate changes. The duration is hardcoded in Plasma's
`org.kde.image` package and the old `TransitionAnimationDuration` setting that
used to control it was removed upstream, so there is no supported way to
change it.

```sh
./set-wallpaper-fade.sh 300      # fade over 300ms
./set-wallpaper-fade.sh --restore
```

This copies Plasma's own wallpaper package to `~/.local/share`, which takes
precedence, and edits that one number. Nothing under `/usr` is touched.

The copy shadows Plasma's package, so after a Plasma update it is a stale
fork: re-run the script (it always re-copies from `/usr` first). `kde-spaces
doctor` warns once the versions have drifted apart.

`"folder_delay_ms"` in `~/.config/kde-spaces/config.json` controls when the
icons swap: `0` is instant, a value in milliseconds holds them back so they
land with the fade rather than ahead of it. The daemon picks up edits to that
file while it is running — no restart needed.

## Install

```sh
git clone https://github.com/sdpin/kde-desktop-switcher.git
cd kde-desktop-switcher
./install.sh            # or: ./install.sh ~/SomeOtherFolder
```

`install.sh` backs up your KDE config files into `backups/<timestamp>/` first,
moves whatever is already on your desktop into the current desktop's folder,
creates a folder for each Virtual Desktop, and installs an autostart entry.

## Daily use

* **Change a wallpaper** — right-click → *Configure Desktop and Wallpaper* on
  the desktop you want and pick an image, then stay there a few seconds. It is
  saved as that desktop's own.
  One limitation: an image that is **already another desktop's wallpaper** is
  not picked up automatically (see below). To give two desktops the same
  wallpaper on purpose, set it and run `kde-spaces capture`.
* **Change the shortcuts** — put files or `.desktop` launchers into
  `~/Desktops/<Name>/`. Dragging onto the desktop also works: it lands in the
  current space's folder.
* **Rearrange icons** — just drag them, then pause a moment as above. Each
  space keeps its own layout.

### Why a wallpaper is only picked up when it is new

Plasma has one desktop containment, and this re-dresses it on every switch.
Reading it back to learn what the user changed means telling two things apart:
*the user picked this*, and *Plasma has not caught up with the space we just
applied*. Timing guards are not enough — settle windows, re-reads and
stability checks all still let a neighbour's wallpaper be laundered into the
current space, and because each bad save was then treated as the truth, the
desktops steadily collapsed onto two or three shared wallpapers.

The rule that holds is not about timing: a wallpaper is saved only if it is
one never written for *any* space. Plasma lagging can only ever show some
other space's wallpaper, so it can never pass the test, no matter how the
timing falls. The cost is the limitation above, and `kde-spaces capture`
covers it.

Switching itself only ever *writes*, and writes the config before swapping the
folder, since the Folder View reads `positions` when it lists. There is no
`reloadConfig()`: it reparses the containment from the config file, which
plasmashell flushes only every few seconds, so it could resurrect stale values
and hand the same wallpaper to two desktops.

Icon layouts are not captured automatically at all; `kde-spaces capture` saves
the current arrangement when you want it kept.

## Starting on a particular desktop

KWin comes back on whichever desktop the session left off on, and has no
setting for this. Add to `~/.config/kde-spaces/config.json`:

```json
"startup_desktop": "first"
```

`"first"` means the leftmost desktop; a desktop UUID (as `kde-spaces status`
prints them) pins it to that one. Leave the key out to keep KWin's behaviour.
A UUID that no longer exists is ignored rather than guessed at.

## Commands

```
kde-spaces status     what each desktop is configured with
kde-spaces apply      re-apply the current desktop's space now
kde-spaces capture    save the current look into the current space
kde-spaces doctor     check the installation
kde-spaces init [DIR] create folders and seed the config
kde-spaces daemon     the switcher itself (autostarted)

kde-gestures check    show the touchpad gesture setup (optional component)
```

Log: `~/.local/state/kde-spaces/kde-spaces.log`
Config: `~/.config/kde-spaces/config.json`

## Uninstall

```sh
./uninstall.sh
```

Turns `~/Desktop` back into a real directory holding the current space's files,
removes the autostart entry and the config. Your other space folders are left
in place. The KDE config backups under `backups/` let you roll the rest back by
hand if you ever need to.
