# Переход 4.5.0 → 4.6.0 (2026-12-05)

До: тег `pre-4.6` (репо), snapper #19 (корень). После починки: тег `post-4.6-fixed`.
Hyprland 0.56 → 0.57.2, 208 новых миграций.

## Что сломалось и почему

| Что | Симптом | Причина | Исправление |
|---|---|---|---|
| `user.bar` | бар не реагирует, наши патчи пропали | клон ссылался на `ScreenMoveRemap`, которого в 4.6 нет → шелл откатился на `omarchy.bar` | 3-way merge клона на сток 4.6 |
| `user.dock` | нет дока и app grid (Super+Alt+Space) | `DockWindow` в 4.6 переписан | merge; наш квадрат «все приложения» и `appIconSource` сохранены |
| `user.menu` | Super+Space / Super+K не открываются, шелл 99% CPU | бесконечная рекурсия после изменений upstream; затем `opened` стал read-only | merge (14 конфликтов), `opened` → `isOpen` |
| остальные клоны | предупреждения импорта | 4.6 перенёс типы (`DesktopEntries`, `IpcHandler`, tailscale) | импорты поправлены, `Link.js` в notifications |
| hyprglass | нет стекла (Super+Space и др.) | собран под Hyprland 0.56 | тег v1.2.0 (поддерживает 0.57); наш патч stale-glass не нужен (исправлен upstream #98), оставлен только throttle контура |
| иконки | Papercraft вместо MacTahoe в доке/меню, Adwaita в GTK/Qt | 4.6: наборы иконок приложений; `omarchy-theme-set-gnome/-qt` ставят Adwaita | `omarchy icons set original`; `gtk-tokens.sh` после них ставит иконки темы в gsettings и `qtengine` |
| кнопка закрытия GTK | нет крестика в GTK-окнах | миграция 1795967957: `button-layout ':'` | вернули `'appmenu:close'` |
| Nautilus | пропали «Open with Claude / VS Code / Print» | Nautilus, nautilus-python, sushi удалены (миграция 1794330979), теперь Folio | плагин Folio `~/.local/share/folio/plugins/firewatch` |
| imv | `imv/config` не нужен | imv удалён, картинки и видео — Omaview | убран из снимка; картинки по-прежнему Loupe |
| тосты | тост не выезжал справа (`ReferenceError: cardWidth`) | 4.6 заменил `cardWidth` на динамическую ширину; merge чистый, ошибка только в работе | `card.targetWidth`; поймал `check.sh` после `ref.sh` |
| прозрачность Folio | Folio непрозрачный в светлой теме | правило было на `org.gnome.Nautilus` | правило `(org\.gnome\.Nautilus|folio)` |

Не наше: предупреждение `claude-light.svg` в agents — в стоке 4.6 этого файла тоже нет.

## Проверено вживую (реальный ввод + скриншоты, обе темы)

Super+Space (поиск файлов с превью), Super+K, Super+Space поверх Super+K, Super+Alt+Space, все панели бара,
двойной клик по виджету (не меняет фон бара), раскладка, меню трея, OSD, тосты, popover-dismiss, lift-carry
(Super+Shift+цифра), Folio и его меню, диалог выбора файлов (Folio), F4 калькулятор, lock preview, смена темы
firewatch ↔ firewatch-night (GTK, Qt, иконки), защита памяти UI под greetd, приложения по умолчанию.
Эталон: `ref/4.6.0/` (`./ref.sh`). `./check.sh` — всё зелёное.

## Новое в 4.6, принятое как есть (спорное — решить самому)

- **Тосты** глушатся только при полноэкранном *видео* (наша логика); сток 4.6 глушит при любом полноэкранном окне.
- **Трей** раскрывается со скоростью 4.6 (200/135 мс; у нас было 260).
- **Док** `visibility: hidden` (появляется у нижнего края на любом воркспейсе; раньше — только на плавающих).
  Другие варианты: `omarchy dock visibility always|first-app|off`.
- **Qt** через `qtengine` (было `gtk3`): иконки и шрифт SF наши, остальное — стиль 4.6.
- **Folio** вместо Nautilus, **Omaview** для видео (mp4 → omaview; раньше mpv).
- **Диалог открытия/сохранения** — Folio. Наш GTK-диалог с быстрым превью (`portal-fastpreview`) теперь запасной;
  вернуть: в `~/.config/xdg-desktop-portal/hyprland-portals.conf` `FileChooser=gtk` + `omarchy pkg add sushi` (Space).
- **greetd** вместо SDDM — автозапуск, env uwsm и `session.slice` работают.
- Из release notes: жесты тачпада, Super+L, заголовки окон, Chrome — как в стоке 4.6.
- Системный `dotnet-runtime-9.0` удалён миграцией; Rider работает через mise (.NET 10/11), не задело.

## Что добавилось в firewatch

- `manifest` — все пути с классами `look`/`apps`/`keep` (collect.sh, check.sh и firewatch читают его).
- `firewatch off|on|status` — сток ↔ firewatch, проверено в fake HOME и живым циклом (файлы и dconf побайтно).
- `~/.config/hypr/apps.lua` — app-сочетания вынесены из `bindings.lua`, чтобы жить и в стоке.
- `clones.sh` + `bases/` — карта клонов, статус, 3-way merge, база для следующего обновления.
- `check.sh` (+ `--against` для предполётной проверки), `ref.sh`, `UPDATE.md`.
