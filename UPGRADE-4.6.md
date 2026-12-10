# Upgrade 4.5.0 → 4.6.0 (2026-12-05)

Before: tag `pre-4.6` (repo), snapper #19 (root). After the fixes: tag `post-4.6-fixed`.
Hyprland 0.56 → 0.57.2, 208 new migrations.

## What broke and why

| What | Symptom | Cause | Fix |
|---|---|---|---|
| `user.bar` | the bar doesn't respond, our patches are gone | the clone referred to `ScreenMoveRemap`, which 4.6 no longer has → the shell fell back to `omarchy.bar` | 3-way merge of the clone onto 4.6 stock |
| `user.dock` | no dock and no app grid (Super+Alt+Space) | `DockWindow` rewritten in 4.6 | merge; our "all apps" square and `appIconSource` kept |
| `user.menu` | Super+Space / Super+K don't open, the shell at 99% CPU | infinite recursion after upstream changes; then `opened` became read-only | merge (14 conflicts), `opened` → `isOpen` |
| other clones | import warnings | 4.6 moved types (`DesktopEntries`, `IpcHandler`, tailscale) | imports fixed, `Link.js` in notifications |
| hyprglass | no glass (Super+Space etc.) | built for Hyprland 0.56 | tag v1.2.0 (supports 0.57); our stale-glass patch not needed (fixed upstream #98), only the outline throttle kept |
| icons | Papercraft instead of MacTahoe in the dock/menu, Adwaita in GTK/Qt | 4.6: app icon sets; `omarchy-theme-set-gnome/-qt` set Adwaita | `omarchy icons set original`; `gtk-tokens.sh` runs after them and sets the theme's icons in gsettings and `qtengine` |
| GTK close button | no close button in GTK windows | migration 1795967957: `button-layout ':'` | put back `'appmenu:close'` |
| Nautilus | "Open with Claude / VS Code / Print" gone | Nautilus, nautilus-python, sushi removed (migration 1794330979), Folio instead | Folio plugin `~/.local/share/folio/plugins/firewatch` |
| imv | `imv/config` not needed | imv removed, images and video now Omaview | dropped from the snapshot; images still Loupe |
| toasts | a toast didn't slide in from the right (`ReferenceError: cardWidth`) | 4.6 replaced `cardWidth` with a dynamic width; the merge was clean, the error only at runtime | `card.targetWidth`; caught by `check.sh` after `ref.sh` |
| Folio transparency | Folio opaque in the light theme | the rule was on `org.gnome.Nautilus` | rule `(org\.gnome\.Nautilus|folio)` |

Not ours: the `claude-light.svg` warning in agents; 4.6 stock lacks that file too.

## Checked live (real input + screenshots, both themes)

Super+Space (file search with preview), Super+K, Super+Space over Super+K, Super+Alt+Space, every bar panel,
a double click on a widget (doesn't change the bar background), keyboard layout, tray menu, OSD, toasts, popover-dismiss, lift-carry
(Super+Shift+digit), Folio and its menu, the file chooser (Folio), F4 calculator, lock preview, switching themes
firewatch ↔ firewatch-night (GTK, Qt, icons), UI memory protection under greetd, default apps.
Reference: `ref/4.6.0/` (`./ref.sh`). `./check.sh`: all green.

## Decisions on what's new in 4.6

- **Files:** Nautilus (+ sushi, nautilus-python); Folio removed, Super+Shift+F → Nautilus (`hypr/apps.lua`).
  The open-file dialog is GTK with fast previews (`portal-fastpreview`, now in firewatch).
- **Video:** Showtime (GNOME Video Player) for every video format; Omaview removed 12-06 (disliked),
  `~/.local/bin/omaview` is a wrapper for the "Open" buttons in screen-recording and download notifications (→ xdg-open).
  mpv stays only as a dependency of owe (and opens the rare .pls playlist). Celluloid removed 12-07.
  Music: Amberol for every audio file and m3u playlists; Decibels and cliamp removed 12-07. Images: Loupe.
- **App icons:** Original (MacTahoe). Papercraft/Arcade were tried and work; with them the theme's icons are Adwaita.
- **Dock:** `first-app` (visible on an empty workspace), 21 pinned apps by importance.
- **Toasts** are muted only during fullscreen *video* (our logic); stock mutes them for any fullscreen window.
- **Tray**: 4.6 speed (200/135 ms). **Qt** through qtengine (our icons and the SF font).
- **greetd** instead of SDDM (sddm removed). Touchpad gestures, Super+L, window titles, Chrome: as in 4.6 stock.
- **The agents panel** starts Claude with `bypassPermissions` (`~/.local/lib/agent-bypass/claude`).
- **Menu:** the 4.6 "back" arrow in submenus sits where the magnifier is.
- Cleanup 12-05: old backups (1.3 GB), snapper snapshots 10–18, `@home-pre-4.5`; kept #19 (before 4.6) and #20.

## What was added to firewatch

- `manifest`: every path with a class `look`/`apps`/`keep` (collect.sh, check.sh and firewatch read it).
- `firewatch off|on|status`: stock ↔ firewatch, checked in a fake HOME and with a live cycle (files and dconf byte for byte).
- `~/.config/hypr/apps.lua`: app bindings moved out of `bindings.lua`, so they also live in stock.
- `clones.sh` + `bases/`: map of the clones, status, 3-way merge, the base for the next update.
- `check.sh` (+ `--against` for the preflight check), `ref.sh`, `UPDATE.md`.

## 4.6.1 (2026-12-10)

Kernel 7.3.6-17, Hyprland 0.57.2 rebuilt (same version, hyprglass works without a rebuild). Clean merge of two clones:
`user.menu/MenuModel.js` (new `important` menu field) and `user.notifications/Service.qml` (`dismissBySummary`).
The 9 new migrations are hardware-specific (ASUS/HP/Snapdragon/T2), none apply here. Stock template changes
(lid on gpio-keys, game cursor hiding, AMD GFX6-8 env) need nothing from us.
