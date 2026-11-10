# Telegram Desktop — архив фиксов

Нативный Telegram Desktop удалён 2026-11-10; всё ниже снято с системы и из `install.sh`/`collect.sh`.
Веб-приложение (`~/.local/share/applications/Telegram.desktop`, web.telegram.org) не затронуто.

Вернуть при переустановке:

| Файл | Куда |
|---|---|
| `org.telegram.desktop.desktop` | `~/.local/share/applications/` — `QT_QPA_PLATFORM=xcb` + `WEBKIT_DMABUF_RENDERER_FORCE_SHM=1` |
| `org.telegram.desktop.service` | `~/.local/share/dbus-1/services/` — то же для D-Bus-активации (DBusActivatable игнорирует Exec из .desktop) |
| `telegram-autostart-fix.{path,service}` | `~/.config/systemd/user/`, затем `systemctl --user enable --now telegram-autostart-fix.path` — правит Exec в автозапуске, который Telegram перезаписывает |
| `hyprland-rules.lua` | вставить в `~/.config/hypr/hyprland.lua` перед правилом Loupe — меню/диалоги под XWayland без рамок/теней/анимаций, без кражи фокуса |

`~/.config/hypr/looknfeel.lua`, в `app_family()` после строки jetbrains (окна под открытым меню не тускнеют):

```lua
  if class == "TelegramDesktop" or class == "Telegram" then return "telegram" end
```

`~/.config/omarchy/shell.json` → `dock.pinned`: `"org.telegram"`.
