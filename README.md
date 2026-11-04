# omarchy-firewatch

Превращает стоковый Omarchy 4 в мою систему: темы **Firewatch** и **Firewatch Night** + macOS-образный вид
(стеклянный ободок окон, Liquid Glass в шелле, пружинные анимации, SF Pro, иконки MacTahoe, курсор macOS,
звуки Ocean, клоны виджетов `user.*`) и фиксы приложений (JetBrains, Telegram, Claude Desktop).

## Установка на чистый Omarchy

```bash
./install.sh                          # тема firewatch
./install.sh --theme firewatch-night  # сразу ночная
```

Опции: `--no-root` — без sudo-шагов (обёртка slurp, защита памяти UI, папка политик Chrome);
`--no-glass` — без сборки плагина hyprglass (останется обычный блюр);
`--punto` — ещё и Punto Switcher (исходники и твой конфиг лежат в `extra/punto`; один раз нужен sudo и перелогин ради группы `input`). Без него бинды Pause просто не регистрируются.

Скрипт идемпотентен. Всё, что перезаписывает, сначала кладёт в `~/.local/state/omarchy-firewatch/backup-*.tgz`.
После установки — один раз перелогиниться.

## Обновить снимок после изменений

```bash
./collect.sh               # конфиги → ./files (~8 МБ, зеркало $HOME) и ./extra
./collect.sh --with-fonts  # + шрифты Apple (~310 МБ); без них install.sh скачает их с apple.com
```

## Что ставится

- Пакеты: `adw-gtk-theme ocean-sound-theme 7zip poppler python tensaku`, сборка калькулятора: `meson vala blueprint-compiler gettext git gtk4 libadwaita gtksourceview5 libsoup3 mpfr libmpc`; AUR: `mactahoe-gtk-theme mactahoe-icon-theme-git apple_cursor`.
- `~/.config/hypr/*.lua`, `~/.config/omarchy/{shell.json,plugins,hooks,polish-bin,sf-icons,themes/firewatch*}`,
  `fontconfig`, `gtk-4.0/gtk.css`, город погоды (если ещё не задан), иконки/плитки, шрифт `Omarchy SF Icons`, user-юниты (Telegram, приоритет UI, auto-appearance — светлая/тёмная пара тем по восходу/закату).
- hyprglass собирается из `github.com/hyprnux/hyprglass` на закреплённом коммите (`extra/hyprglass.rev`, Hyprland 0.56).
  После обновления Hyprland: `make -C ~/.local/share/hyprglass/src`.
- Окна приложений: Telegram (меню и диалоги под XWayland, override `.desktop`/D-Bus, починка автозапуска) и Rider
  (правила попапов + `-Dawt.toolkit.name=XToolkit -Dsun.java2d.opengl=true` во всех `~/.config/JetBrains/Rider*/rider64.vmoptions`;
  если Rider ещё не запускался — в `Rider2026.2`).

## Не входит

Пароли/данные приложений, agent-bypass, PWA Gmail —
бинды на них просто ничего не делают, пока их нет. Клоны плагинов сделаны на Omarchy 4.0.6: на более новой версии
скрипт предупредит; `user.lock/Service.qml` всегда берётся из текущего Omarchy.
