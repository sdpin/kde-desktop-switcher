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
  the desktop you want, then **stay on that desktop for a few seconds**. The
  daemon saves a change into the current space once the desktop has been quiet
  for a moment; swiping away immediately just leaves the space as it was.
* **Change the shortcuts** — put files or `.desktop` launchers into
  `~/Desktops/<Name>/`. Dragging onto the desktop also works: it lands in the
  current space's folder.
* **Rearrange icons** — just drag them, then pause a moment as above. Each
  space keeps its own layout.

### Why capture is delayed

Reading the containment at the moment of a switch does not work: Plasma is
already part-way through loading the space being entered, so what you read is
a mixture of both and gets filed under the wrong desktop. The first version of
this did exactly that, and after a few swipes every space held a neighbour's
wallpaper and icon layout.

So switching only ever *writes*. A separate check saves changes back, and only
when all of these hold: no switch happened recently, the desktop did not move
while the values were being read, and the same values turned up twice in a row.
A saved icon layout is additionally rejected if it names files the space's own
folder does not contain — the signature of a half-finished switch.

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
