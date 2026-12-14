<p align="center"><img src="docs/brand/logo.png" width="128" alt="Omaglass"></p>

# Omaglass

macOS Golden Gate's look for [Omarchy](https://omarchy.org) 4: Liquid Glass panels, a macOS menu bar and dock, SF Pro,
MacTahoe icons, accent colors, and light/dark themes and wallpapers that follow the sun.

Omaglass restyles Omarchy's own bar, dock, menus, panels, notifications and OSD; it adds no new apps or panels and
keeps Omarchy's keys. `omaglass off` puts the stock look back.

![Omaglass: the dock and apps grid, a player opening, Now Playing in the menu bar (cover, scrubbing, skip, pause), the Super+Space menu and accent colors, file search, the volume OSD, moving a window between workspaces, menu bar panels, a notification, the wallpaper picker and the switch from light to dark](docs/demo.avif)

[Full-quality video (MP4)](docs/demo.mp4)

![Omaglass, light](docs/screenshots/light.jpg)
![Omaglass Night, dark](docs/screenshots/dark.jpg)

## What you get

- **Liquid Glass** on the bar, dock, menus, notifications and OSD ([hyprglass](https://github.com/hyprnux/hyprglass)),
  a glass rim on windows.
- **Menu bar** clear over the wallpaper, with panels styled as Control Center modules.
- **Dock** with macOS-sized icons, magnification and a bounce on launch; the apps grid rises out of it.
- **Spotlight-like search** in the Super+Space menu: menu items and files, with a preview.
- **Notifications** as macOS banners.
- **Now Playing** in the menu bar while music plays.
- **Accent colors**, a **Liquid Glass** level slider from clear to tinted, and **light/dark** switching at sunrise and sunset, wallpaper included.
- **SF Pro**, **MacTahoe** icons, the macOS cursor and sounds; apps MacTahoe lacks get a Mac-style tile.
- **Themes** Omaglass and Omaglass Night; any other Omarchy theme works too.

### Menu and apps

| Super+Space menu | Accent colors |
|---|---|
| ![Menu](docs/screenshots/menu.jpg) | ![Accent colors](docs/screenshots/accent.jpg) |

![Apps grid](docs/screenshots/apps.jpg)

![Dock, light and dark](docs/screenshots/dock.jpg)

### Menu bar panels

![Sound, display and calendar panels](docs/screenshots/panels-light.jpg)
![Network, Bluetooth and sound panels in the dark theme](docs/screenshots/panels-dark.jpg)

![Now Playing, light and dark](docs/screenshots/now-playing.jpg)

Now Playing works with any MPRIS player (Spotify, Amberol, a browser tab). The cover opens the player; with several
playing, the card lists them. On the icon: right click plays/pauses, middle click or the wheel skips; in the card,
← → skip and Space plays/pauses. It leaves the menu bar a minute after you pause.

### Notifications and OSD

![Notifications, light and dark](docs/screenshots/notifications.jpg)

![Volume OSD, light and dark](docs/screenshots/osd.jpg)

### Pickers

![Emoji picker, light and dark](docs/screenshots/emoji.jpg)

## Wallpapers

Each wallpaper has a light and a dark version under one name, so switching light ↔ dark keeps the picture.
**Dynamic** wallpapers also change through the day (dawn, day, dusk, night), as in macOS:

![Golden Gate through the day](docs/screenshots/golden-gate-day.jpg)

Some are real photos of one place through the day: New York, Los Angeles, the Alps, the Matterhorn, Rayong, and
Apple's Catalina and Mojave dynamic desktops:

![Midtown New York at dawn, day, dusk and night](docs/screenshots/new-york-day.webp)

![Catalina, the Alps and Rayong in light; Los Angeles, the Matterhorn and Mojave in dark](docs/screenshots/photos.webp)

![Tahoe, Sonoma, Monterey and Sequoia in light; Sequoia and Golden Gate in dark](docs/screenshots/desktops.webp)

![Wallpaper picker](docs/screenshots/wallpapers.jpg)

The set: macOS wallpapers (Tahoe, Golden Gate, Sequoia, Sonoma, Ventura, Monterey, Big Sur…), photo sets from
dynamicwallpaper.club and a selection from wallhaven. None are stored here: `wallpapers.sh` downloads them from
their sources.

## Install

On Omarchy 4.6 (Hyprland 0.57):

```bash
git clone https://github.com/dotneteeer/omaglass && cd omaglass
./install.sh
```

Then log out and back in once.

Options:

| Option | Effect |
|---|---|
| `--apps` | also pick [app groups](#apps) from a list: a file manager, viewers, a calculator… |
| `--apps=files,viewers` | the same without the list (groups: `files viewers calculator punto chrome vscode clipboard`) |
| `--extra-wallpapers` | ~25 more wallpaper families |
| `--theme <name>` | the theme to apply: `omaglass` (default), `omaglass-night`, any installed one, or `none` to keep yours |
| `--no-root` | skip the steps that need sudo (see below) |
| `--no-glass` | don't build hyprglass: plain blur instead of Liquid Glass |

**Update:** Omaglass updates itself with Omarchy: **Update → Omarchy** (or `omarchy update`) runs `omaglass update`
right after, in the same terminal. By hand: `omaglass update` (a `git pull`, then the installer with the options you
used). Running it again keeps your theme and wallpaper, dock pins, lock timings and menu bar (widgets you added or
removed, the clock format), and backs up every
file it replaces to `~/.local/state/omaglass/backup-*.tgz`. After an Omarchy update to a version Omaglass wasn't
made for, a notification says so; if the bar or dock break, `omaglass off` brings the stock look back.

### What happens, and how long

Rough times on a fresh Omarchy 4.6.1 with a home connection. A first install takes about 20 minutes,
mostly unattended; keep the terminal in sight, as sudo asks for your password a few times (packages, system files).
Running it again (`omaglass update`) takes about a minute: nothing is downloaded or built twice.

| Step | What it does | First install |
|---|---|---|
| Backing up | the files it will replace go to `~/.local/state/omaglass/backup-*.tgz` | seconds |
| Packages | repo and AUR packages; the MacTahoe icons and the macOS cursor are built from the AUR | ~7 min |
| Config files | the shell plugins, Hyprland, theme and hook files | seconds |
| Wallpapers | downloads the originals and makes the light/dark pairs and dynamic families (~130 MB) | ~12 min |
| SF fonts | from Apple's dmg | under a minute |
| App icons | Mac tiles for the apps you have | seconds |
| hyprglass | builds the Liquid Glass plugin | about a minute |
| System files | sudo: the panel restyle in `/usr/share/omarchy`, the slurp wrapper | seconds |
| Services, theme | user services, app settings, then Omaglass (Omaglass Night after sunset) | under a minute |
| App groups | only with `--apps`: the apps (with all groups ~70 packages, Chrome and VS Code among them), then the calculator and Punto are built | 1–2 min |

### Requirements

- **Omarchy 4.6, Hyprland 0.57.** Other versions get a warning: the shell plugins are modified copies of that
  version's stock ones.
- **sudo**, for two things: the macOS restyle of Omarchy's own panels (files in `/usr/share/omarchy`, re-applied by a
  pacman hook after each Omarchy update) and the `/usr/local/bin/slurp` wrapper (screenshot selection without the frame).
- **Packages** from the repos and the AUR, listed in [What it installs](#what-it-installs).
- **`base-devel`** to build hyprglass. If the build fails, you get plain blur.
- **Internet**: the SF fonts come from apple.com, the wallpapers from their sources (many are 6K originals).

## Settings

| What | How |
|---|---|
| Light or dark | Pick Omaglass or Omaglass Night in Omarchy's theme picker (Super+Space → Appearance → Theme), or right double-click the desktop. |
| Automatic light/dark | On after install: switches at sunrise and sunset for your location (Omarchy's weather location, else your IP's). A manual switch holds until the next sunrise or sunset. Turn off: `systemctl --user disable --now auto-appearance.timer`. |
| Wallpaper | Double-click the desktop. Your own: put a file in `~/.config/omarchy/backgrounds/omaglass/` and one with the same name in `omaglass-night/` to make a light/dark pair. |
| More wallpapers | `./wallpapers.sh --extra` in the repo folder. |
| Accent color | Super+Space → Appearance → Accent Color, or `omaglass accent <color>` (`omaglass accent list`). |
| Now Playing in the menu bar | `omaglass now-playing off` (and `on`); updates keep your choice. The track title instead of the icon: `{"id": "user.media", "showTitle": true}` in `bar.layout` in `~/.config/omarchy/shell.json`. |
| Volume/brightness position | `omaglass osd top-right` (under the menu bar, as in macOS) or `omaglass osd bottom` (default, above the dock). |
| Dock | Omarchy's own settings: Super+Space → Appearance → Dock, or `omarchy dock` (position, visibility, pins). Right-click an icon to pin or unpin it. |
| Liquid Glass off | Delete the `require("hypr.liquidglass")` line in `~/.config/hypr/looknfeel.lua`. |
| Everything off | `omaglass off` (below). |

## Removing it

```bash
omaglass off --root   # the stock Omarchy look, panel restyle and slurp wrapper included
omaglass off          # the same without sudo: the panel restyle and the wrapper stay
omaglass on           # back to exactly what `off` saved (add --root if you used it)
omaglass status
```

`off` takes away the Omaglass layer only. Themes, wallpapers, fonts and packages stay: switch to another theme with
`omarchy theme set <name>` and remove the packages with `pacman` if you don't want them.

## Layers

Every installed path belongs to one layer, listed in `manifest`:

| Layer | What it is | Installed |
|---|---|---|
| **Omaglass** (`ui`) | window glass rim, Liquid Glass in the shell, spring animations, SF Pro, MacTahoe icons, macOS cursor, Ocean sounds, the `user.*` shell plugins (bar, menu, dock, notifications, OSD…), screenshot preview, file search in the menu, automatic light/dark | always; `omaglass off` removes only this layer |
| **Themes** (`theme`) | Omaglass / Omaglass Night (default); wallpapers come from `wallpapers.sh` | always |
| **App groups** (`apps:<group>`) | apps you pick (see [Apps](#apps)); each group's keybindings and window rules are `~/.config/hypr/apps/<group>.lua` | with `--apps` |
| **Owner's apps** (`apps`) | my own: Gmail (F3), Claude, Yandex Weather, JetBrains rules, hidden launcher entries, my dock pins; `~/.config/hypr/apps.lua` | only with `--owner` |
| **Machine** (`machine`) | monitor, input, UI memory protection, A4 paper, weather city | only with `--owner` |

Omaglass is not an Omarchy theme: a theme installed from a repo (`omarchy theme install`) is a palette and
wallpapers, and Omarchy strips any `*.lua` from it and installs no packages, plugins or services. Hence a repository
with an installer; the `themes/omaglass*` folders inside are ordinary Omarchy themes.

## What it installs

### Omaglass
- **Packages:** `adw-gtk-theme ocean-sound-theme 7zip poppler python swayidle inotify-tools imagemagick`; AUR `mactahoe-icon-theme-git apple_cursor`.
- **Config** (`files/` mirrors `$HOME`): `~/.config/hypr/{hyprland,autostart,bindings,looknfeel,liquidglass}.lua`,
  `~/.config/omarchy/{shell.json,plugins/user.*,hooks,polish-bin,sf-icons,extensions/omarchy-menu.jsonc}`,
  `fontconfig/conf.d`, `gtk-4.0/gtk.css`, `qtengine/config.json`, user units (auto-appearance: the light/dark pair
  by sunrise and sunset for the weather city or geo.omarchy.org; download-notify; icon tiles for apps MacTahoe lacks, `polish-bin/icon-tiles`; a warning after Omarchy updates), the `Omarchy SF Icons`
  font, the default cursor.
- **Stock-shell macOS patch (sudo):** `stock-ui/` restyles Omarchy's own panels (root-owned files): macOS help-tag
  tooltips, blue switches with a white knob, capsule sliders, an accent circle on the current device instead of a grey
  row, sentence-case headings ("Output", not "OUTPUT"), grey secondary text in light themes too, notches under sliders, the calendar's red "today" circle and ‹ • › header, and segmented
  controls (DNS, scale, resolution, refresh rate). A pacman hook re-applies it after each `omarchy` update; a part that
  no longer fits a new version is skipped and left stock. Undo: `sudo stock-ui/install-root.sh remove`.
- **Fonts:** SF Pro / SF Mono, bundled (`collect.sh --with-fonts`) or downloaded from apple.com into `~/.local/share/fonts/apple`.
- **GNOME settings:** `macOS` cursor, hinting off with grayscale antialiasing, `ocean` sound theme, the GTK close button
  (`button-layout 'appmenu:close'`, which 4.6 hides), the `original` app icon set (MacTahoe). GTK theme, UI fonts and
  icons in GTK and Qt are set by hooks on `omarchy theme set`.
- **hyprglass** is built from `github.com/hyprnux/hyprglass` at the tag pinned in `extra/hyprglass.rev` (v1.2.0 for the
  Hyprland in `extra/versions`) with `extra/hyprglass.patch`. After a Hyprland update: `make -C ~/.local/share/hyprglass/src`.
- **Downloads:** `download-notify.service` shows "Downloaded" with a "Show in Files" button.
- **sudo:** the `/usr/local/bin/slurp` wrapper (screenshot selection without the square frame).

### Themes
- **Omaglass / Omaglass Night:** macOS system colors (gray window / near-black, system blue accent), MacTahoe icons.

### Apps

Apps I use with Omaglass, with their settings and keys. They are not restyled for macOS: Omaglass changes only
Omarchy's own UI.

`./install.sh --apps` shows a list to tick (`x` ticks, Enter installs); `--apps=files,viewers` picks without it.
`omaglass update` and a plain re-run keep your choice; run `--apps` again to change it (a group you untick loses its
keys and rules, its apps stay installed).

| Group | What you get | Packages |
|---|---|---|
| `files` | Nautilus as the file manager (Super+Shift+F) with a preview on Space (sushi), "Open in Terminal" and "Print…"; the file chooser previews from the thumbnail cache. Replaces Folio | `nautilus nautilus-python sushi python-gobject poppler-glib` |
| `viewers` | default apps: Loupe for images, Papers for PDF (and print preview), Text Editor for text, Showtime for video, Amberol for music, File Roller for archives. Replaces Omaview | `loupe papers gnome-text-editor showtime amberol file-roller` |
| `calculator` | Omarchy Calculator on F4: a gnome-calculator fork with Google-style input and exact fractions, built from `extra/calculator` | build tools: `base-devel meson vala blueprint-compiler…` |
| `punto` | Punto Switcher: Pause retypes the last word in the other layout (EN/RU), Shift+Pause the selection; built from `extra/punto`, sudo once; needs the us and ru keyboard layouts | `wl-clipboard` |
| `chrome` | Google Chrome as the default browser, following the theme color (sudo), quicker to open after login | AUR `google-chrome` |
| `vscode` | VS Code for code files, "Open with VS Code" in Nautilus | AUR `visual-studio-code-bin` |
| `clipboard` | Super+C / V / X / A copy, paste, cut and select all in every app, terminals included, in any layout | — |

**With `--owner` only** (my own setup): all the groups above plus Gmail (F3, second account), Claude
(Super+Shift+A), agent with bypassed permissions (Super+Shift+Ctrl+A), Yandex Weather, my personal icon tiles, dark
Google pages (`~/.local/share/omarchy-google-dark`, load once in `chrome://extensions` → Developer mode → Load
unpacked), JetBrains/Rider rules and `-Dawt.toolkit.name=XToolkit -Dsun.java2d.opengl=true` in `rider64.vmoptions`,
Seafile at login, hidden launcher entries, my dock pins.
VS Code smooth scrolling is by hand in `settings.json`: `editor.smoothScrolling`, `workbench.list.smoothScrolling`,
`terminal.integrated.smoothScrolling` = true, `editor.cursorSmoothCaretAnimation` = "on", `editor.cursorBlinking` = "smooth".

### Machine (only with `--owner`)
`monitors.lua` (HDMI-A-1, 1920×1080@165), `input.lua` (US+RU on Alt+Shift; F10/F11/F12 = mute/volume, Fn+F10–F12 = real F keys), `MemoryLow` for user slices (sudo), the en_GB locale and
`/etc/papersize` = a4 (sudo; A4 and millimetres in print dialogs), the weather city from `extra/weather.json`.

## Maintaining

- **`omaglass off`** saves every `ui` path of `manifest` (plus GNOME dconf and the icon set) to
  `~/.local/state/omaglass/stash-*.tgz` and puts Omarchy's stock files from `$OMARCHY_PATH/config` in their place
  (or removes them). Themes, apps and machine stay; `apps.lua` is required by the stock `hyprland.lua` too.
- **After an Omarchy update** follow `UPDATE.md`: a pre-flight check before updating (`./check.sh --against <packages>`),
  `./check.sh` after, `./clones.sh merge` for the shell plugin clones, and a visual check against `ref/<version>/`.
- **After changing the live config:** `./collect.sh` copies it into `files/` and `extra/` (`--with-fonts` also bundles the
  Apple fonts, ~310 MB). A new persistent file goes into `manifest` with its layer: `ui` (look and behaviour, removed by
  `omaglass off`), `theme`, `apps:<group>` (an app group anyone can pick), `apps` (only mine) or `machine` (hardware
  and personal). App window rules and keybindings belong in `hypr/apps/<group>.lua` or `hypr/apps.lua`, not
  `hyprland.lua` or `bindings.lua`.
- **Versions:** made on the Omarchy and Hyprland in `extra/versions` (4.6.0 / 0.57.2; the moves are in `UPGRADE-4.5.md`,
  `UPGRADE-4.6.md`). The `user.*` clones are merged onto that version's stock plugins; `bases/` holds that stock for
  `clones.sh merge`. On another version `install.sh` warns.
- `archive/telegram-desktop/` keeps retired Telegram Desktop fixes (the app was removed); `install.sh` does not install them.

## Credits

Built on [Omarchy](https://github.com/basecamp/omarchy) (MIT): the shell plugins in `files/.config/omarchy/plugins/user.*`
are modified copies of Omarchy's own. Glass by [hyprglass](https://github.com/hyprnux/hyprglass), icons by
[MacTahoe](https://github.com/vinceliuice/MacTahoe-icon-theme), cursor by
[apple_cursor](https://github.com/ful1e5/apple_cursor). SF fonts and macOS wallpapers are Apple's and are downloaded,
not redistributed; the other wallpapers belong to their authors on
wallhaven and dynamicwallpaper.club.

## License

[MIT](LICENSE), except parts that keep their own license: the calculator in `extra/calculator`
(a fork of GNOME Calculator, GPL-3.0-or-later) and the app icon tiles in `files/.local/share/icons`
(the apps' logos belong to their makers).
