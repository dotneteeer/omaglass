# Telegram Desktop: archived fixes

The native Telegram Desktop was removed 2026-11-10; everything below was taken off the system and out of `install.sh`/`collect.sh`.
The web app (`~/.local/share/applications/Telegram.desktop`, web.telegram.org) is untouched.

To bring it back on a reinstall:

| File | Where |
|---|---|
| `org.telegram.desktop.desktop` | `~/.local/share/applications/`: `QT_QPA_PLATFORM=xcb` + `WEBKIT_DMABUF_RENDERER_FORCE_SHM=1` |
| `org.telegram.desktop.service` | `~/.local/share/dbus-1/services/`: the same for D-Bus activation (DBusActivatable ignores Exec from the .desktop) |
| `telegram-autostart-fix.{path,service}` | `~/.config/systemd/user/`, then `systemctl --user enable --now telegram-autostart-fix.path`: fixes Exec in the autostart entry, which Telegram overwrites |
| `hyprland-rules.lua` | paste into `~/.config/hypr/hyprland.lua` before the Loupe rule: XWayland menus/dialogs without borders/shadows/animations, no focus stealing |

`~/.config/hypr/looknfeel.lua`, in `app_family()` after the jetbrains line (windows under an open menu don't dim):

```lua
  if class == "TelegramDesktop" or class == "Telegram" then return "telegram" end
```

`~/.config/omarchy/shell.json` → `dock.pinned`: `"org.telegram"`.
