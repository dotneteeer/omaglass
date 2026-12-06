# Omaglass

A macOS-style glass layer for [Omarchy](https://omarchy.org) 4: Liquid Glass panels, a Tahoe-like
menu bar and dock, SF Pro, MacTahoe icons, spring animations, and light/dark wallpapers that follow the sun.
It sits on top of stock Omarchy and comes off again with one command.

![Omaglass, light](docs/screenshots/light.jpg)
![Omaglass Night, dark](docs/screenshots/dark.jpg)

## What you get

- **Liquid Glass** on the bar, dock, menus, notifications and OSD (via the [hyprglass](https://github.com/hyprnux/hyprglass) Hyprland plugin), plus a glass rim on windows.
- **Menu bar** in the macOS style: clear over the wallpaper, text color picked per wallpaper so it always reads, SF Symbols for weather.
- **Dock**: frosted shelf, macOS-sized icons on one squircle grid, dots under open apps, a divider before unpinned ones, name tips on hover, a bounce on launch. The apps grid rises out of the dock.
- **Accent colors** like System Settings → Appearance: blue, purple, pink, red, orange, yellow, green, graphite. Pick one in Super+Space → Appearance → Accent Color, or `omaglass accent purple`. Folders follow it.
- **Light and dark** switch by themselves at sunrise and sunset.
- **SF Pro / SF Mono** (downloaded from Apple), the **MacTahoe** icon theme, the macOS cursor and the Ocean sound theme.
- **Themes**: Omaglass and Omaglass Night (Apple's system colors). Any Omarchy theme works too: the glass takes its colors from the theme's `colors.toml`.

| Super+Space menu | Accent colors |
|---|---|
| ![Menu](docs/screenshots/menu.jpg) | ![Accent colors](docs/screenshots/accent.jpg) |

![Apps grid](docs/screenshots/apps.jpg)

![Dock](docs/screenshots/dock.jpg)

## Wallpapers

Wallpapers come in **families**: one name in both themes, so switching light ↔ dark (by hand or at sunset)
keeps the same picture in its other variant. **Dynamic** families change through the day
(dawn, day, dusk, night), as macOS does:

![Golden Gate through the day](docs/screenshots/golden-gate-day.jpg)

The set is macOS wallpapers (Tahoe, Golden Gate, Sequoia, Sonoma, Ventura, Monterey, Big Sur…) and a selection from
wallhaven. None of them are in this repository: `wallpapers.sh` downloads them from their sources at install time.
Your own wallpapers go in `~/.config/omarchy/backgrounds/omaglass{,-night}/`, with the same file name in both
folders to make a pair.

## Install

On Omarchy 4.6 (Hyprland 0.57):

```bash
git clone https://github.com/dotneteeer/omaglass && cd omaglass
./install.sh --no-apps --no-machine    # Omaglass and its themes only
./install.sh --no-apps --no-machine --extra-wallpapers   # plus ~25 more wallpaper families
```

Then log out and back in once (cursor, fonts, environment). The installer is idempotent and backs up everything it
replaces to `~/.local/state/omaglass/backup-*.tgz`. It builds hyprglass from source; `--no-glass` skips it and leaves
plain blur. `--theme <name>` picks the theme to apply (default `omaglass`, `none` keeps yours).

`--no-apps` and `--no-machine` leave out the author's own apps, keybindings and hardware settings
(see [README.ru.md](README.ru.md) for what they contain).

## Commands

```bash
omaglass off              # back to the stock Omarchy look; themes, wallpapers and apps stay
omaglass on               # exactly the state `off` saved
omaglass status
omaglass accent [color]   # print or set the accent color; `omaglass accent list` for the choices
```

## Credits

Built on [Omarchy](https://github.com/basecamp/omarchy) (MIT): the shell plugins in `files/.config/omarchy/plugins/user.*`
are modified copies of Omarchy's own. Glass by [hyprglass](https://github.com/hyprnux/hyprglass), icons by
[MacTahoe](https://github.com/vinceliuice/MacTahoe-icon-theme), cursor by
[apple_cursor](https://github.com/ful1e5/apple_cursor). SF fonts and macOS wallpapers are Apple's and are downloaded,
not redistributed; the other wallpapers belong to their authors on wallhaven.
