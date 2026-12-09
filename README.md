<p align="center"><img src="docs/brand/logo.png" width="128" alt="Omaglass"></p>

# Omaglass

A macOS-style glass layer for [Omarchy](https://omarchy.org) 4: Liquid Glass panels, a Tahoe-like
menu bar and dock, SF Pro, MacTahoe icons, spring animations, and light/dark wallpapers that follow the sun.
It sits on top of stock Omarchy and comes off again with one command.

![Omaglass, light](docs/screenshots/light.jpg)
![Omaglass Night, dark](docs/screenshots/dark.jpg)

## What you get

- **Liquid Glass** on the bar, dock, menus, notifications and OSD (via the [hyprglass](https://github.com/hyprnux/hyprglass) Hyprland plugin), plus a glass rim on windows.
- **Menu bar** in the macOS style: clear over the wallpaper, text color picked per wallpaper so it always reads, SF Symbols for weather.
  Its panels (sound, network, display, Bluetooth, calendar) look like Control Center modules: blue switches with a
  white knob, capsule sliders, segmented controls, grey secondary text and the red "today" circle.
- **Dock**: frosted shelf, macOS-sized icons on one squircle grid, dots under open apps, a divider before unpinned ones,
  name tips on hover, a bounce on launch. The apps grid rises out of the dock; the selected app gets a soft rounded tile.
- **Notifications** as macOS banners: an app icon on every card (the system one when the sender has none), a one-line
  title, actions that appear on hover.
- **Accent colors** like System Settings → Appearance: blue, purple, pink, red, orange, yellow, green, graphite. Pick one in Super+Space → Appearance → Accent Color, or `omaglass accent purple`. Folders follow it.
- **Light and dark** switch by themselves at sunrise and sunset.
- **SF Pro / SF Mono** (downloaded from Apple), the **MacTahoe** icon theme, the macOS cursor and the Ocean sound theme.
- **Themes**: Omaglass and Omaglass Night (Apple's system colors). Any Omarchy theme works too: the glass takes its colors from the theme's `colors.toml`.

### Menu and apps

| Super+Space menu | Accent colors |
|---|---|
| ![Menu](docs/screenshots/menu.jpg) | ![Accent colors](docs/screenshots/accent.jpg) |

![Apps grid](docs/screenshots/apps.jpg)

![Dock, light and dark](docs/screenshots/dock.jpg)

### Menu bar panels

![Sound, display and calendar panels](docs/screenshots/panels-light.jpg)
![Network, Bluetooth and sound panels in the dark theme](docs/screenshots/panels-dark.jpg)

### Notifications and OSD

![Notifications, light and dark](docs/screenshots/notifications.jpg)

![Volume OSD, light and dark](docs/screenshots/osd.jpg)

### Pickers

![Emoji picker, light and dark](docs/screenshots/emoji.jpg)

## Wallpapers

Wallpapers come in **families**: one name in both themes, so switching light ↔ dark (by hand or at sunset)
keeps the same picture in its other variant. **Dynamic** families change through the day
(dawn, day, dusk, night), as macOS does:

![Golden Gate through the day](docs/screenshots/golden-gate-day.jpg)

Some dynamic families are real photos of one place through the day: New York from above, downtown Los Angeles,
the Alps, the Matterhorn and the sea at Rayong, and Apple's own Catalina and Mojave dynamic desktops:

![Midtown New York at dawn, day, dusk and night](docs/screenshots/new-york-day.webp)

![Catalina, the Alps and Rayong in light; Los Angeles, the Matterhorn and Mojave in dark](docs/screenshots/photos.webp)

![Tahoe, Sonoma, Monterey and Sequoia in light; Sequoia and Golden Gate in dark](docs/screenshots/desktops.webp)

Double-click the desktop to open the wallpaper picker (a right double-click opens the theme picker):

![Wallpaper picker](docs/screenshots/wallpapers.jpg)

The set is macOS wallpapers (Tahoe, Golden Gate, Sequoia, Sonoma, Ventura, Monterey, Big Sur…), photo sets from
dynamicwallpaper.club and a selection from wallhaven. None of them are in this repository: `wallpapers.sh` downloads them from their sources at install time.
Your own wallpapers go in `~/.config/omarchy/backgrounds/omaglass{,-night}/`, with the same file name in both
folders to make a pair.

## Install

On Omarchy 4.6 (Hyprland 0.57):

```bash
git clone https://github.com/dotneteeer/omaglass && cd omaglass
./install.sh --no-apps --no-machine    # Omaglass and its themes only
./install.sh --no-apps --no-machine --extra-wallpapers   # plus ~20 more wallpaper families
```

Then log out and back in once (cursor, fonts, environment). The installer is idempotent and backs up everything it
replaces to `~/.local/state/omaglass/backup-*.tgz`. It builds hyprglass from source; `--no-glass` skips it and leaves
plain blur. `--theme <name>` picks the theme to apply (default `omaglass`, `none` keeps yours).

`--no-apps` and `--no-machine` leave out the author's own apps, keybindings and hardware settings
(see [Layers](#layers)). Other options: `--no-root` skips the steps that need sudo, `--no-punto` skips Punto Switcher.

## Commands

```bash
omaglass off              # back to the stock Omarchy look; themes, wallpapers and apps stay
omaglass on               # exactly the state `off` saved
omaglass status
omaglass off --root       # also remove the slurp wrapper (sudo); back with `omaglass on --root`
omaglass accent [color]   # print or set the accent color; `omaglass accent list` for the choices
```

## Layers

Every installed path belongs to one layer, listed in `manifest`:

| Layer | What it is | Installed |
|---|---|---|
| **Omaglass** (`ui`) | window glass rim, Liquid Glass in the shell, spring animations, SF Pro, MacTahoe icons, macOS cursor, Ocean sounds, the `user.*` shell plugins (bar, menu, dock, notifications, OSD…), screenshot preview, file search in the menu, automatic light/dark | always; `omaglass off` removes only this layer |
| **Themes** (`theme`) | Omaglass / Omaglass Night (default); wallpapers come from `wallpapers.sh` | always |
| **Apps** (`apps`) | the author's apps: Punto Switcher, Omarchy Calculator (F4), Gmail (F3), Claude, Nautilus, JetBrains rules, printing, default apps; their window rules and keybindings live in `~/.config/hypr/apps.lua` | skip with `--no-apps` |
| **Machine** (`machine`) | monitor, input, UI memory protection, A4 paper, weather city | skip with `--no-machine` |

Omaglass is not an Omarchy theme: a theme installed from a repo (`omarchy theme install`) is a palette and
wallpapers, and Omarchy strips any `*.lua` from it and installs no packages, plugins or services. Hence a repository
with an installer; the `themes/omaglass*` folders inside are ordinary Omarchy themes.

## What it installs

### Omaglass
- **Packages:** `adw-gtk-theme ocean-sound-theme 7zip poppler python swayidle inotify-tools imagemagick`; AUR `mactahoe-icon-theme-git apple_cursor`.
- **Config** (`files/` mirrors `$HOME`): `~/.config/hypr/{hyprland,autostart,bindings,looknfeel,liquidglass}.lua`,
  `~/.config/omarchy/{shell.json,plugins/user.*,hooks,polish-bin,sf-icons,extensions/omarchy-menu.jsonc}`,
  `fontconfig/conf.d`, `gtk-4.0/gtk.css`, `qtengine/config.json`, user units (auto-appearance: the light/dark pair
  by sunrise and sunset for the weather city or geo.omarchy.org; download-notify), icon tiles, the `Omarchy SF Icons`
  font, the default cursor.
- **Stock-shell macOS patch (sudo):** `stock-ui/` restyles Omarchy's own panels (root-owned files): macOS help-tag
  tooltips, blue switches with a white knob, capsule sliders, an accent circle on the current device instead of a grey
  row, sentence-case headings ("Output", not "OUTPUT"), grey secondary text in light themes too, notches under sliders, the calendar's red "today" circle and ‹ • › header, and segmented
  controls (DNS, scale, resolution, refresh rate). A pacman hook re-applies it after each `omarchy` update; a part that
  no longer fits a new version is skipped and left stock. Undo: `sudo stock-ui/install-root.sh remove`.
- **OSD position:** `omaglass osd top-right` puts volume/brightness under the menu bar as in macOS; `omaglass osd bottom`
  (default) centres it above the dock.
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

### Apps (`--no-apps` skips)
- **Packages:** `nautilus nautilus-python sushi showtime amberol loupe papers gnome-text-editor file-roller`;
  for the calculator `base-devel meson vala blueprint-compiler gettext git gtk4 libadwaita gtksourceview5 libsoup3 mpfr libmpc`;
  for Punto `wl-clipboard`; AUR `google-chrome visual-studio-code-bin`. Folio and Omaview are removed.
- **Rules and keys** in `~/.config/hypr/apps.lua`: calculator (F4), Gmail (F3), Claude (Super+Shift+A), agent
  (Super+Shift+Ctrl+A), Punto (Pause…), a universal clipboard by keycode, Nautilus (Super+Shift+F), JetBrains/Rider,
  calculator and Loupe window rules, autostart (Chrome warm-up, Seafile).
- **Scripts in `~/.local/bin`:** `agent-bypass`, `print-file` (printing from Nautilus), `omaview` (shim to Showtime).
- **Dark Google** (Gmail/Maps/Translate): the extension in `~/.local/share/omarchy-google-dark`; load it once in
  `chrome://extensions` → Developer mode → Load unpacked. In Chrome, turn off `chrome://settings/downloads` →
  "Show downloads when they're done" once.
- **VS Code** smooth scrolling, by hand in `settings.json`: `editor.smoothScrolling`, `workbench.list.smoothScrolling`,
  `terminal.integrated.smoothScrolling` = true, `editor.cursorSmoothCaretAnimation` = "on", `editor.cursorBlinking` = "smooth".
- **Nautilus** instead of Folio: "Open in Terminal", "Open with Claude", "Open with VS Code", "Print…". The file chooser is
  GTK's, with a fast preview from the thumbnail cache and Space → sushi (`~/.local/lib/portal-fastpreview`).
- **Punto Switcher** (Pause / Shift+Pause / Alt+Pause / Alt+Scroll_Lock), built from `extra/punto`.
- **Omarchy Calculator** (F4), built from `extra/calculator` into `~/.local`.
- **Gmail PWA** (F3): a `.desktop` file (second account) and its icon.
- **Default apps:** Loupe for images, Papers for PDF, Text Editor for text/markdown/logs, VS Code for code and unknown
  files, File Roller for archives, Showtime for video, Amberol for music, Chrome as the browser.
- **Rider:** `-Dawt.toolkit.name=XToolkit -Dsun.java2d.opengl=true` in every `~/.config/JetBrains/Rider*/rider64.vmoptions`.
- **sudo:** `/etc/opt/chrome/policies/managed`.

### Machine (`--no-machine` skips)
`monitors.lua` (HDMI-A-1, 1920×1080@165), `input.lua`, `MemoryLow` for user slices (sudo), the en_GB locale and
`/etc/papersize` = a4 (sudo; A4 and millimetres in print dialogs), the weather city from `extra/weather.json`.

## Maintaining

- **`omaglass off`** saves every `ui` path of `manifest` (plus GNOME dconf and the icon set) to
  `~/.local/state/omaglass/stash-*.tgz` and puts Omarchy's stock files from `$OMARCHY_PATH/config` in their place
  (or removes them). Themes, apps and machine stay; `apps.lua` is required by the stock `hyprland.lua` too.
- **After an Omarchy update** follow `UPDATE.md`: a pre-flight check before updating (`./check.sh --against <packages>`),
  `./check.sh` after, `./clones.sh merge` for the shell plugin clones, and a visual check against `ref/<version>/`.
- **After changing the live config:** `./collect.sh` copies it into `files/` and `extra/` (`--with-fonts` also bundles the
  Apple fonts, ~310 MB). A new persistent file goes into `manifest` with its layer: `ui` (look and behaviour, removed by
  `omaglass off`), `theme`, `apps` or `machine` (hardware and personal). App window rules and keybindings belong in
  `hypr/apps.lua`, not `hyprland.lua` or `bindings.lua`.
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
(a fork of GNOME Calculator, GPL-3.0-or-later) and the icons in `files/.local/share/icons/MacTahoe-*`
(based on MacTahoe, GPL-3.0).
