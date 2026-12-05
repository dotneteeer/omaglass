# Обновление Omarchy: ранбук

Цель — узнать, что сломается, **до** обновления, и после него за минуты вернуть всё «как было».

## 1. До обновления

```bash
cd ~/Work/omarchy-firewatch
./collect.sh && git add -A && git commit -m "snapshot before X.Y" && git tag pre-X.Y && git push --tags
sudo snapper list | tail -1                       # номер снимка корня — запомнить
sudo pacman -Sy && sudo pacman -Sw --noconfirm omarchy omarchy-settings hyprland   # только скачать
./check.sh --against /var/cache/pacman/pkg/omarchy-<new>-x86_64.pkg.tar.zst \
                     /var/cache/pacman/pkg/omarchy-settings-<new>-x86_64.pkg.tar.zst
```

`--against` показывает, ничего не меняя:
- какие клоны `user.*` отстанут от стока (`UPSTREAM`), какие стоковые файлы исчезли (`GONE` — как `ScreenMoveRemap`
  в 4.6: такой клон сломается сразу) и какие появились (`NEW`);
- новые миграции, которые трогают пути из `manifest`, gsettings, приложения по умолчанию или удаляют пакеты;
- какие стоковые шаблоны конфигов поменялись (наши файлы их заменяют — новое придётся переносить руками).

Плюс прочитать release notes (omarchy.org/news) и `pacman -Si hyprland` (сменилась версия → пересобрать hyprglass).
Если `GONE`/конфликтов много — merge можно сделать заранее на распакованном пакете (`./clones.sh merge <root>`),
но живые клоны тогда сломаются до перезагрузки шелла на новой версии; обычно проще после.

## 2. Обновление

`omarchy update`. Не перелогиниваться, пока не прошёл шаг 3 (hyprglass грузится из конфига только при логине).

## 3. После обновления

```bash
./check.sh                       # что красное — то и чинить
./clones.sh merge                # 3-way merge клонов: base (bases/) → новый сток
#   конфликты: <<<<<<< в файлах клона; наши места помечены // user:
omarchy restart shell            # если завис (рекурсия в клоне): kill -9 quickshell, hyprctl dispatch 'hl.dsp.exec_cmd("omarchy-launch-shell")'
journalctl --user _PID=$(pgrep -o -f "quickshell.*omarchy/shell") -o cat | grep -E "WARN|ERROR" | grep -v qmlscanner
```

hyprglass, если Hyprland обновился:
```bash
cd ~/.local/share/hyprglass/src && git fetch --tags && git stash && git checkout <новый тег> && git stash pop && make
hyprctl plugin load ~/.local/share/hyprglass/src/hyprglass.so   # hyprctl reload его не подхватит
```

Затем:
1. `./ref.sh /tmp/ref-new`, потом `./check.sh` — зелёный. Порядок важен: ошибки вида «свойство переименовано
   в стоке» (`ReferenceError`, как `cardWidth` в тостах 4.6) git merge не видит, они появляются в логе шелла
   только когда поверхность открылась, а ref.sh открывает все.
2. Руками: Super+Space (поиск файла, превью), Super+K, Super+Alt+Space, клик по каждому виджету бара, двойной клик
   по виджету (фон бара не меняется), трей (меню, закрытие кликом мимо), тост, F10–F12 (OSD), F3, F4, Pause (Punto),
   PRINT, Super+Shift+цифра (перенос окна), Folio → правый клик → наши пункты, `omarchy-shell lock preview`.
3. `./ref.sh /tmp/ref-new` во второй теме; сравнить обе с `ref/<старая версия>/` глазами (стекло, контуры, шрифты, иконки).
4. Миграции, которые `--against` показал, — решить: принять (записать в спорное) или вернуть «как было».
5. `./clones.sh rebase` (bases := новый сток), `./collect.sh`, `./ref.sh` (новый эталон),
   `UPGRADE-X.Y.md` (что сломалось, почему, решения, спорное), commit, тег `post-X.Y-fixed`, push.

Откат, если всё плохо: `sudo snapper rollback <номер>` + перезагрузка; `$HOME` — `git checkout pre-X.Y && ./install.sh`.

## Чтобы ломалось меньше

- **Клоны — минимальный дифф.** Каждое наше изменение помечено `// user:`; всё остальное — дословно сток.
  Чем меньше файлов клон меняет, тем меньше конфликтов. Файлы, которые клон не трогает, в merge сливаются сами.
- **Клон только там, где нет настройки.** Перед новым клоном проверить `omarchy <group> --help`, `shell.json`, хуки:
  настройка переживает обновление, клон — нет.
- **Внутренние типы шелла** (`ScreenMoveRemap`, `DockWindow`, `services/*`) — главный источник поломок: `--against`
  видит их исчезновение как `GONE`/`UPSTREAM`. Импорты из стока — через `file:/usr/share/omarchy/shell/...`,
  не относительными путями.
- **Защитный код в конфигах:** сочетания для внешних программ — только если программа есть (как Punto в `apps.lua`);
  плагины Hyprland — через проверку (`if hl.plugin.hyprglass`).
- **hyprglass — только теги релизов**, и пересборка в том же шаге, что и обновление Hyprland.
- **Upstream.** То, ради чего держим клоны (двойной клик по виджету не меняет фон бара, `clickTargets` для `user.*`
  панелей, поиск файлов в меню), можно предложить в Omarchy как настройку — тогда клон станет не нужен.
