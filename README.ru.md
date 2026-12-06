# Omaglass

[English](README.md) · заметки для сопровождения на русском.

Сборка для Omarchy 4: macOS-образный интерфейс со стеклом поверх стокового Omarchy. Три независимых слоя
(какой путь к какому слою относится — в `manifest`):

| слой | что это | у друга / на новом ПК |
|---|---|---|
| **Omaglass** (`ui`) | стеклянный ободок окон, Liquid Glass в шелле, пружинные анимации, SF Pro, иконки MacTahoe, курсор macOS, звуки Ocean, клоны виджетов `user.*` (бар, меню, док, уведомления, OSD…), превью скриншота, поиск файлов в меню, авто-смена светлой/тёмной темы | ставится всегда |
| **Темы** (`theme`) | Omaglass / Omaglass Night (по умолчанию), Firewatch / Firewatch Night; обои качает `wallpapers.sh` | любая тема Omarchy тоже работает: стекло берёт цвета из её `colors.toml` |
| **Приложения** (`apps`) | Punto Switcher, калькулятор (F4), Gmail (F3), Claude, Nautilus, JetBrains, печать, приложения по умолчанию; их правила окон и сочетания — в `~/.config/hypr/apps.lua` | `--no-apps` |
| **Машина** (`machine`) | монитор, ввод, защита памяти UI, A4, город погоды | `--no-machine` |

Это не тема Omarchy в его понимании: тема из репозитория (`omarchy theme install`) — только палитра и обои,
Omarchy вырезает из неё `*.lua` и не ставит пакеты, плагины и сервисы. Поэтому Omaglass — репозиторий с установщиком;
папки `themes/omaglass*` внутри — обычные темы Omarchy.

## Установка на чистый Omarchy

```bash
./install.sh                          # всё: Omaglass + темы + приложения + машина, тема omaglass
./install.sh --no-apps --no-machine   # другу: только Omaglass и темы
./install.sh --theme firewatch        # другая тема; --theme none — оставить текущую
```

Опции:
- `--extra-wallpapers` — ещё ≈25 семейств обоев сверх основных 16;
- `--no-root` — без sudo-шагов (обёртка slurp; с приложениями/машиной — папка политик Chrome, защита памяти UI, локаль en_GB/A4);
- `--no-glass` — без сборки плагина hyprglass (останется обычный блюр);
- `--no-punto` — без Punto Switcher (иначе он ставится вместе с приложениями; один раз нужен sudo — правило uinput и группа `input`).

Скрипт идемпотентен. Всё, что перезаписывает, сначала кладёт в `~/.local/state/omaglass/backup-*.tgz`.
После установки — один раз перелогиниться (курсор, шрифты, env, группа `input` для Punto).

## Обои

`omarchy background` (или меню → Style → Background) показывает обои **текущей** темы: в Omaglass — светлые,
в Omaglass Night — тёмные. Обои живут **семействами**: у семейства одно имя в обеих темах (`03-silk.jpg`),
и при смене светлой ↔ тёмной (вручную или по закату) остаётся та же картинка в другом варианте
(хук `hooks/theme-set.d/wallpaper-family.sh` → `polish-bin/wallpaper-family`).

**Динамические** семейства (`02-golden-gate`, `16-tahoe-beach`) меняют кадр в течение дня: рассвет, день, закат, ночь
(кадры в `~/.local/share/omaglass/dynamic/<семейство>/`, кадр выбирает `auto-appearance` по солнцу).

Список — `wallpapers.list`: официальные обои macOS (Tahoe, Golden Gate, Sequoia, Sonoma, Ventura, Monterey, Big Sur…)
и подборка с wallhaven. В репозитории их нет (права Apple и авторов): `wallpapers.sh` скачивает их в
`~/.config/omarchy/backgrounds/omaglass{,-night}/` и сжимает до JPEG ≤3840 px. Свои обои — туда же, одним именем
в обеих папках, если нужна пара.

## Omaglass ↔ сток

```bash
omaglass off               # стоковый интерфейс Omarchy; тема, обои и приложения остаются (или: omaglass off tokyo-night)
omaglass on                # вернуть ровно то, что было перед off
omaglass status
omaglass accent purple      # акцентный цвет macOS (или Super+Space → Appearance → Accent Color)
omaglass off --root        # + снять обёртку slurp (sudo); обратно: omaglass on --root
```

`off` сохраняет все пути слоя `ui` из `manifest` (+ dconf GNOME, набор иконок) в `~/.local/state/omaglass/stash-*.tgz`
и кладёт на их место стоковые файлы из `$OMARCHY_PATH/config` (или удаляет): клоны шелла, хуки тем, hyprglass,
шрифты/иконки/курсор, auto-appearance, download-notify. Темы, приложения и машина не трогаются: `apps.lua`
подключается и к стоковому `hyprland.lua`.

## После обновления Omarchy

Ранбук — `UPDATE.md`: предполётная проверка до обновления (`./check.sh --against <пакеты>`), после — `./check.sh`,
`./clones.sh merge` для клонов шелла, визуальная проверка по эталону `ref/<версия>/`.

## Обновить снимок после изменений

```bash
./collect.sh               # конфиги → ./files (зеркало $HOME) и ./extra
./collect.sh --with-fonts  # + шрифты Apple (~310 МБ); без них install.sh скачает их с apple.com
```

Новый постоянный файл — добавить путь в `manifest` со слоем: `ui` (вид/поведение, `omaglass off` его снимает),
`theme`, `apps` (приложения) или `machine` (железо и личное). Правила окон и сочетания для приложений — в `hypr/apps.lua`,
не в `hyprland.lua`/`bindings.lua`.

## Что ставится

### Omaglass
- **Пакеты:** `adw-gtk-theme ocean-sound-theme 7zip poppler python swayidle inotify-tools imagemagick`; AUR: `mactahoe-icon-theme-git apple_cursor`.
- **Конфиги** (`files/` = зеркало `$HOME`): `~/.config/hypr/{hyprland,autostart,bindings,looknfeel,liquidglass}.lua`,
  `~/.config/omarchy/{shell.json,plugins/user.*,hooks,polish-bin,sf-icons}`, `fontconfig/conf.d`, `gtk-4.0/gtk.css`,
  `qtengine/config.json`, user-юниты (auto-appearance — пара тем по восходу/закату по городу погоды или geo.omarchy.org;
  download-notify), иконки/плитки, шрифт `Omarchy SF Icons`, курсор по умолчанию.
- **Шрифты:** SF Pro / SF Mono — из бандла (`--with-fonts`) или скачиваются с apple.com в `~/.local/share/fonts/apple`.
- **Настройки GNOME:** курсор `macOS`, хинтинг off + grayscale, звуковая тема `ocean`, кнопка закрытия в GTK
  (`button-layout 'appmenu:close'`; 4.6 её прячет), набор иконок приложений `original` = MacTahoe; остальное
  (GTK-тема, шрифты UI, иконки MacTahoe в GTK и Qt) выставляют хуки при `omarchy theme set`.
- **hyprglass** собирается из `github.com/hyprnux/hyprglass` на закреплённом теге (`extra/hyprglass.rev`, сейчас v1.2.0
  под Hyprland из `extra/versions`) с фиксом из `extra/hyprglass.patch` (контур при открытии меню).
  После обновления Hyprland: `make -C ~/.local/share/hyprglass/src`.
- **Загрузки:** `download-notify.service` шлёт уведомление «Downloaded» с кнопкой «Show in Files».
- **Claude Desktop** берёт цвета темы (хук `claude-desktop.sh`), если установлен.
- **sudo:** обёртка `/usr/local/bin/slurp` (выделение скриншота без квадратной рамки).

### Темы
- **Omaglass / Omaglass Night** — системные цвета macOS (серое окно / почти чёрное, акцент system blue), иконки MacTahoe.
- **Firewatch / Firewatch Night** — палитры, подобранные руками под обои Firewatch.

### Приложения (`--no-apps` пропускает)
- **Пакеты:** `nautilus nautilus-python sushi showtime decibels celluloid amberol loupe papers gnome-text-editor file-roller`;
  для калькулятора `base-devel meson vala blueprint-compiler gettext git gtk4 libadwaita gtksourceview5 libsoup3 mpfr libmpc`;
  для Punto `wl-clipboard`; AUR: `google-chrome visual-studio-code-bin`. Folio и Omaview удаляются.
- **Правила и сочетания** — `~/.config/hypr/apps.lua`: калькулятор (F4), Gmail (F3), Claude (Super+Shift+A), агент
  (Super+Shift+Ctrl+A), Punto (Pause …), универсальный буфер по кейкодам, Nautilus (Super+Shift+F), правила JetBrains/Rider,
  калькулятора и Loupe, автозапуск (прогрев Chrome, Seafile).
- **Скрипты в `~/.local/bin`:** `agent-bypass`, `print-file` (печать из Nautilus), `omaview` (шим → Showtime).
- **Тёмный Google** (Gmail/Maps/Translate): расширение `~/.local/share/omarchy-google-dark`;
  один раз `chrome://extensions` → Developer mode → Load unpacked. В Chrome один раз выключить
  `chrome://settings/downloads` → «Show downloads when they're done».
- **VS Code:** плавная прокрутка — в `settings.json` вручную: `editor.smoothScrolling`, `workbench.list.smoothScrolling`,
  `terminal.integrated.smoothScrolling` = true, `editor.cursorSmoothCaretAnimation` = "on", `editor.cursorBlinking` = "smooth".
- **Nautilus** вместо Folio: «Open in Terminal», «Open with Claude», «Open with VS Code», «Print…». Диалог открытия файлов —
  GTK с быстрым превью из кэша миниатюр и Space → sushi (`~/.local/lib/portal-fastpreview`).
- **Punto Switcher** (Pause / Shift+Pause / Alt+Pause / Alt+Scroll_Lock) — собирается из `extra/punto`.
- **Omarchy Calculator** (F4) — собирается из `extra/calculator` в `~/.local`.
- **Gmail PWA** (F3) — `.desktop` (второй аккаунт) и иконка.
- **Приложения по умолчанию:** Loupe — картинки, Papers — PDF, Text Editor — текст/markdown/логи,
  VS Code — код и неизвестные файлы, File Roller — архивы, Showtime — видео, Decibels — музыка, Chrome — браузер.
- **Rider:** `-Dawt.toolkit.name=XToolkit -Dsun.java2d.opengl=true` во всех `~/.config/JetBrains/Rider*/rider64.vmoptions`.
- **sudo:** `/etc/opt/chrome/policies/managed`.

### Машина (`--no-machine` пропускает)
`monitors.lua` (HDMI-A-1, 1920×1080@165), `input.lua`, `MemoryLow` для user-слайсов (sudo), локаль en_GB и
`/etc/papersize` = a4 (sudo; A4 и миллиметры в диалогах печати), город погоды из `extra/weather.json`.

## Архив

`archive/telegram-desktop/` — снятые фиксы Telegram Desktop (приложение удалено 2026-11-10); install.sh их не ставит.

## Версии

Сделано на Omarchy и Hyprland из `extra/versions` (сейчас 4.6.0 / 0.57.2; переходы — UPGRADE-4.5.md, UPGRADE-4.6.md).
Клоны шелла `user.*` смержены на стоковые плагины этой версии; `bases/` — сток, на который они смержены (для `clones.sh merge`).
На другой версии install.sh предупредит.
