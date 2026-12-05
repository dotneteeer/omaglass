# omarchy-firewatch

Превращает стоковый Omarchy 4 в мою систему: темы **Firewatch** и **Firewatch Night** + macOS-образный вид
(стеклянный ободок окон, Liquid Glass в шелле, пружинные анимации, SF Pro, иконки MacTahoe, курсор macOS,
звуки Ocean, клоны виджетов `user.*`, превью скриншота, поиск файлов в меню, авто-смена светлой/тёмной темы),
фиксы приложений (JetBrains, Claude Desktop) и мои инструменты (Punto Switcher, калькулятор, Gmail, печать).

## Установка на чистый Omarchy

```bash
./install.sh                          # тема firewatch
./install.sh --theme firewatch-night  # сразу ночная
```

Опции:
- `--no-root` — без sudo-шагов (обёртка slurp, защита памяти UI, папка политик Chrome, локаль en_GB/A4);
- `--no-glass` — без сборки плагина hyprglass (останется обычный блюр);
- `--no-punto` — без Punto Switcher (иначе он ставится всегда; один раз нужен sudo — правило uinput и группа `input`).

Скрипт идемпотентен. Всё, что перезаписывает, сначала кладёт в `~/.local/state/omarchy-firewatch/backup-*.tgz`.
После установки — один раз перелогиниться (курсор, шрифты, env, группа `input` для Punto).

## Сток ↔ firewatch

```bash
firewatch off               # стоковый Omarchy (тема по умолчанию; или: firewatch off tokyo-night)
firewatch on                # вернуть ровно то, что было перед off
firewatch status
firewatch off --root        # + снять обёртку slurp (sudo); обратно: firewatch on --root
```

`off` сохраняет все пути класса `look` из `manifest` (+ dconf GNOME, тему, набор иконок) в
`~/.local/state/omarchy-firewatch/stash-*.tgz` и кладёт на их место стоковые файлы из `$OMARCHY_PATH/config`
(или удаляет): клоны шелла, хуки тем, hyprglass, шрифты/иконки/курсор, auto-appearance, download-notify.
Остаются приложения и личное (`apps`/`keep`): Punto, F3 Gmail, F4 калькулятор, Claude, печать, приложения по умолчанию,
`monitors.lua`, `input.lua`, защита памяти UI. Их сочетания клавиш живут в `~/.config/hypr/apps.lua`, который
подключается и к стоковому `bindings.lua`.

## После обновления Omarchy

Ранбук — `UPDATE.md`: предполётная проверка до обновления (`./check.sh --against <пакеты>`), после — `./check.sh`,
`./clones.sh merge` для клонов шелла, визуальная проверка по эталону `ref/<версия>/`.

## Обновить снимок после изменений

```bash
./collect.sh               # конфиги → ./files (~8 МБ, зеркало $HOME) и ./extra
./collect.sh --with-fonts  # + шрифты Apple (~310 МБ); без них install.sh скачает их с apple.com
```

Новый постоянный файл — добавить путь в `manifest` с классом: `look` (вид/поведение, `firewatch off` его снимает),
`apps` (приложения, остаются всегда) или `keep` (железо и личное).

## Что ставится

- **Пакеты:** `adw-gtk-theme ocean-sound-theme 7zip poppler python swayidle loupe papers gnome-text-editor file-roller`;
  для сборки калькулятора `base-devel meson vala blueprint-compiler gettext git gtk4 libadwaita gtksourceview5 libsoup3 mpfr libmpc`;
  для Punto `wl-clipboard`; AUR: `mactahoe-icon-theme-git apple_cursor google-chrome visual-studio-code-bin`.
- **Конфиги** (`files/` = зеркало `$HOME`): `~/.config/hypr/*.lua`, `~/.config/omarchy/{shell.json,plugins/user.*,hooks,polish-bin,sf-icons,themes/firewatch*}`,
  `fontconfig/conf.d`, `gtk-3.0`/`gtk-4.0` (`settings.ini`, `gtk.css`), `qtengine/config.json`, user-юниты
  (приоритет UI, auto-appearance — пара тем по восходу/закату по городу погоды), иконки/плитки,
  шрифт `Omarchy SF Icons`, курсор по умолчанию.
- **Шрифты:** SF Pro / SF Mono — из бандла (`--with-fonts`) или скачиваются с apple.com в `~/.local/share/fonts/apple`.
- **Настройки GNOME:** курсор `macOS`, хинтинг off + grayscale, звуковая тема `ocean`, кнопка закрытия в GTK
  (`button-layout 'appmenu:close'`; 4.6 её прячет), набор иконок приложений `original` = MacTahoe (Papercraft/Arcade из 4.6 тоже работают — тогда иконки темы Adwaita); остальное
  (GTK-тема, шрифты UI, иконки MacTahoe в GTK и Qt) выставляют хуки при `omarchy theme set`. Город погоды берётся из `extra/weather.json`, если ещё не задан.
- **Скрипты в `~/.local/bin`:** `omarchy-popover-dismiss` (закрытие панелей бара),
  `agent-bypass` (Super+Shift+Ctrl+A; а всё, что запускает панель агентов, идёт через `~/.local/lib/agent-bypass/claude` → `bypassPermissions`), `print-file` (печать из Nautilus), `firewatch` (ссылка на скрипт из репо).
- **Тёмный Google** (Gmail/Maps/Translate без своего авто-режима): расширение `~/.local/share/omarchy-google-dark`;
  фирменный Chrome не грузит его флагом — один раз `chrome://extensions` → Developer mode → Load unpacked.
- **Загрузки:** юнит `download-notify.service` (inotify, `polish-bin/download-notify`) шлёт уведомление «Downloaded» с кнопкой
  «Show in Files». В Chrome один раз выключить `chrome://settings/downloads` → «Show downloads when they're done»:
  в окнах веб-приложений эта плашка открывается за краем окна.
- **VS Code:** плавная прокрутка — в `settings.json` вручную: `editor.smoothScrolling`, `workbench.list.smoothScrolling`,
  `terminal.integrated.smoothScrolling` = true, `editor.cursorSmoothCaretAnimation` = "on", `editor.cursorBlinking` = "smooth".
- **mpv:** окно по размеру видео (правило в `hyprland.lua` + `autofit-larger` в `~/.config/mpv/mpv.conf`).
- **Nautilus** вместо Folio из 4.6 (Folio удаляется; Super+Shift+F → Nautilus в `hypr/apps.lua`): пункты «Open in Terminal»,
  «Open with Claude», «Open with VS Code», «Print…». Диалог открытия файлов — GTK с быстрым превью из кэша миниатюр
  и Space → sushi (`~/.local/lib/portal-fastpreview`, собирается install.sh).
- **Punto Switcher** (Pause / Shift+Pause / Alt+Pause / Alt+Scroll_Lock) — собирается из `extra/punto` вместе с моим конфигом и исключениями.
- **Omarchy Calculator** (F4) — собирается из `extra/calculator` в `~/.local`.
- **Gmail PWA** (F3) — `.desktop` (открывает `mail.google.com/mail/u/1/`, второй аккаунт) и иконка.
- **Приложения по умолчанию:** Loupe — картинки, Papers — PDF, Text Editor — текст/markdown/логи,
  VS Code — код (yaml, json, python, js/ts, css, toml, xml, C/C++ …) и неизвестные файлы, File Roller — архивы, Omaview — видео, cliamp — музыка, Chrome — браузер (ссылки через `omarchy-browser`).
- **Печать:** A4 и миллиметры в диалогах печати
  (`LC_PAPER`/`LC_MEASUREMENT=en_GB` в `~/.config/uwsm/env`, `/etc/papersize`).
- **hyprglass** собирается из `github.com/hyprnux/hyprglass` на закреплённом теге (`extra/hyprglass.rev`, сейчас v1.2.0
  под Hyprland из `extra/versions`) с моим фиксом из `extra/hyprglass.patch` (контур при открытии меню).
  После обновления Hyprland: `make -C ~/.local/share/hyprglass/src`.
- **Приложения:** Rider (правила попапов + `-Dawt.toolkit.name=XToolkit -Dsun.java2d.opengl=true` во всех `~/.config/JetBrains/Rider*/rider64.vmoptions`;
  если Rider ещё не запускался — в `Rider2026.2`), Claude Desktop (цвета темы, если установлен).
- **sudo-часть:** обёртка `/usr/local/bin/slurp`, `MemoryLow` для user-слайсов, `/etc/opt/chrome/policies/managed`, локаль en_GB, `/etc/papersize` = a4.

## Архив

`archive/telegram-desktop/` — снятые фиксы Telegram Desktop (приложение удалено 2026-11-10); install.sh их не ставит.

## Не входит

Сами приложения (Rider, Chrome, Claude Desktop, Seafile) и их данные — правила и хуки для них просто
не срабатывают, пока приложений нет. `monitors.lua` рассчитан на мой монитор (HDMI-A-1, 1920×1080@165).
Сделано на Omarchy и Hyprland из `extra/versions` (сейчас 4.6.0 / 0.57.2; переходы — UPGRADE-4.5.md, UPGRADE-4.6.md).
Клоны шелла `user.*` (бар, меню, док, трей, уведомления, OSD, agents, clipboard, workspaces, active-window, раскладка,
погода) смержены на стоковые плагины этой версии; `bases/` — сток, на который они смержены (для `clones.sh merge`).
На другой версии install.sh предупредит.
