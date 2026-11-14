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

## Обновить снимок после изменений

```bash
./collect.sh               # конфиги → ./files (~8 МБ, зеркало $HOME) и ./extra
./collect.sh --with-fonts  # + шрифты Apple (~310 МБ); без них install.sh скачает их с apple.com
```

Новый постоянный файл вида/поведения — добавить его путь в `paths` в `collect.sh`.

## Что ставится

- **Пакеты:** `adw-gtk-theme ocean-sound-theme 7zip poppler python swayidle loupe papers gnome-text-editor file-roller`;
  для сборки калькулятора `base-devel meson vala blueprint-compiler gettext git gtk4 libadwaita gtksourceview5 libsoup3 mpfr libmpc`;
  для Punto `wl-clipboard`; AUR: `mactahoe-icon-theme-git apple_cursor google-chrome visual-studio-code-bin`.
- **Конфиги** (`files/` = зеркало `$HOME`): `~/.config/hypr/*.lua`, `~/.config/omarchy/{shell.json,plugins/user.*,hooks,polish-bin,sf-icons,themes/firewatch*}`,
  `fontconfig/conf.d`, `gtk-3.0`/`gtk-4.0` (`settings.ini`, `gtk.css`), `imv/config`, user-юниты
  (приоритет UI, auto-appearance — пара тем по восходу/закату по городу погоды), иконки/плитки,
  шрифт `Omarchy SF Icons`, курсор по умолчанию.
- **Шрифты:** SF Pro / SF Mono — из бандла (`--with-fonts`) или скачиваются с apple.com в `~/.local/share/fonts/apple`.
- **Настройки GNOME:** курсор `macOS`, хинтинг off + grayscale, звуковая тема `ocean`; остальное (GTK-тема, шрифты UI,
  иконки) выставляют хуки при `omarchy theme set`. Город погоды берётся из `extra/weather.json`, если ещё не задан.
- **Скрипты в `~/.local/bin`:** `omarchy-popover-dismiss` (закрытие панелей бара),
  `agent-bypass` (Super+Shift+Ctrl+A), `print-file` (печать из Nautilus/imv).
- **Тёмный Google** (Gmail/Maps/Translate без своего авто-режима): расширение `~/.local/share/omarchy-google-dark`;
  фирменный Chrome не грузит его флагом — один раз `chrome://extensions` → Developer mode → Load unpacked.
- **Загрузки:** юнит `download-notify.service` (inotify, `polish-bin/download-notify`) шлёт уведомление «Downloaded» с кнопкой
  «Show in Files». В Chrome один раз выключить `chrome://settings/downloads` → «Show downloads when they're done»:
  в окнах веб-приложений эта плашка открывается за краем окна.
- **VS Code:** плавная прокрутка — в `settings.json` вручную: `editor.smoothScrolling`, `workbench.list.smoothScrolling`,
  `terminal.integrated.smoothScrolling` = true, `editor.cursorSmoothCaretAnimation` = "on", `editor.cursorBlinking` = "smooth".
- **mpv:** окно по размеру видео (правило в `hyprland.lua` + `autofit-larger` в `~/.config/mpv/mpv.conf`).
- **Nautilus:** пункты «Open in Terminal», «Open with Claude», «Open with VS Code», «Print…».
- **Punto Switcher** (Pause / Shift+Pause / Alt+Pause / Alt+Scroll_Lock) — собирается из `extra/punto` вместе с моим конфигом и исключениями.
- **Omarchy Calculator** (F4) — собирается из `extra/calculator` в `~/.local`.
- **Gmail PWA** (F3) — `.desktop` (открывает `mail.google.com/mail/u/1/`, второй аккаунт) и иконка.
- **Приложения по умолчанию:** Loupe — картинки, Papers — PDF, Text Editor — текст/markdown/логи,
  VS Code — код (yaml, json, python, js/ts, css, toml, xml, C/C++ …) и неизвестные файлы, File Roller — архивы, Chrome — браузер (ссылки через `omarchy-browser`).
- **Печать:** A4 и миллиметры в диалогах печати
  (`LC_PAPER`/`LC_MEASUREMENT=en_GB` в `~/.config/uwsm/env`, `/etc/papersize`).
- **hyprglass** собирается из `github.com/hyprnux/hyprglass` на закреплённом коммите (`extra/hyprglass.rev`, Hyprland 0.56)
  с моими фиксами из `extra/hyprglass.patch` (стекло не залипает после закрытия окна, контур при открытии меню).
  После обновления Hyprland: `make -C ~/.local/share/hyprglass/src`.
- **Приложения:** Rider (правила попапов + `-Dawt.toolkit.name=XToolkit -Dsun.java2d.opengl=true` во всех `~/.config/JetBrains/Rider*/rider64.vmoptions`;
  если Rider ещё не запускался — в `Rider2026.2`), Claude Desktop (цвета темы, если установлен).
- **sudo-часть:** обёртка `/usr/local/bin/slurp`, `MemoryLow` для user-слайсов, `/etc/opt/chrome/policies/managed`, локаль en_GB, `/etc/papersize` = a4.

## Архив

`archive/telegram-desktop/` — снятые фиксы Telegram Desktop (приложение удалено 2026-11-10); install.sh их не ставит.

## Не входит

Сами приложения (Rider, Chrome, Claude Desktop, Seafile) и их данные — правила и хуки для них просто
не срабатывают, пока приложений нет. `monitors.lua` рассчитан на мой монитор (HDMI-A-1, 1920×1080@165).
Сделано на Omarchy 4.5.0 (переход с 4.0.6 — см. UPGRADE-4.5.md). Из клонов оболочки активны только `user.menu`
(Spotlight-поиск файлов) и `user.osd`; остальное — стандартные плагины 4.5. На другой версии скрипт предупредит.
