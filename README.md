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
  the desktop you want. It is captured automatically when you swipe away.
* **Change the shortcuts** — put files or `.desktop` launchers into
  `~/Desktops/<Name>/`. Dragging onto the desktop also works: it lands in the
  current space's folder.
* **Rearrange icons** — just drag them. Each space keeps its own layout.

## Commands

```
kde-spaces status     what each desktop is configured with
kde-spaces apply      re-apply the current desktop's space now
kde-spaces capture    save the current look into the current space
kde-spaces doctor     check the installation
kde-spaces init [DIR] create folders and seed the config
kde-spaces daemon     the switcher itself (autostarted)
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
