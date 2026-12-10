# Updating Omarchy: runbook

The goal: find out what will break **before** the update, and after it get everything back "as it was" in minutes.

## 1. Before the update

```bash
cd ~/Work/omaglass
./collect.sh && git add -A && git commit -m "snapshot before X.Y" && git tag pre-X.Y && git push --tags
sudo snapper list | tail -1                       # root snapshot number: note it
sudo pacman -Sy && sudo pacman -Sw --noconfirm omarchy omarchy-settings hyprland   # download only
./check.sh --against /var/cache/pacman/pkg/omarchy-<new>-x86_64.pkg.tar.zst \
                     /var/cache/pacman/pkg/omarchy-settings-<new>-x86_64.pkg.tar.zst
```

`--against` shows, without changing anything:
- which `user.*` clones will fall behind stock (`UPSTREAM`), which stock files disappeared (`GONE`, like `ScreenMoveRemap`
  in 4.6: such a clone breaks at once) and which appeared (`NEW`);
- new migrations that touch paths from `manifest`, gsettings or default apps, or remove packages;
- which stock config templates changed (our files replace them, so anything new has to be carried over by hand).

Also read the release notes (omarchy.org/news) and `pacman -Si hyprland` (a new version → rebuild hyprglass).
If there are many `GONE`s or conflicts, the merge can be done in advance on the unpacked package (`./clones.sh merge <root>`),
but then the live clones break until the shell restarts on the new version; usually it's simpler afterwards.

## 2. The update

`omarchy update` (it runs `omaglass update` at the end: the post-update hook `omaglass-update.hook`). Don't log out
until step 3 is done (hyprglass is loaded from the config only at login).

## 3. After the update

```bash
./check.sh                       # whatever is red is what to fix
./clones.sh merge                # 3-way merge of the clones: base (bases/) → new stock
#   conflicts: <<<<<<< in the clone's files; our parts are marked // user:
omarchy restart shell            # if it hangs (recursion in a clone): kill -9 quickshell, hyprctl dispatch 'hl.dsp.exec_cmd("omarchy-launch-shell")'
journalctl --user _PID=$(pgrep -o -f "quickshell.*omarchy/shell") -o cat | grep -E "WARN|ERROR" | grep -v qmlscanner
```

hyprglass, if Hyprland was updated:
```bash
cd ~/.local/share/hyprglass/src && git fetch --tags && git stash && git checkout <new tag> && git stash pop && make
hyprctl plugin load ~/.local/share/hyprglass/src/hyprglass.so   # hyprctl reload won't pick it up
```

Then:
1. `./ref.sh /tmp/ref-new`, then `./check.sh`: green. The order matters: errors like "a property was renamed
   in stock" (`ReferenceError`, like `cardWidth` in the 4.6 toasts) are invisible to git merge; they show up in the shell
   log only once the surface has opened, and ref.sh opens them all.
2. By hand: Super+Space (file search, preview), Super+K, Super+Alt+Space, a click on every bar widget, a double click
   on a widget (the bar background doesn't change), the tray (menu, closing with a click outside), a toast, F10–F12 (OSD), F3, F4, Pause (Punto),
   PRINT, Super+Shift+digit (moving a window), Folio → right click → our items, `omarchy-shell lock preview`.
3. `./ref.sh /tmp/ref-new` in the other theme; compare both with `ref/<old version>/` by eye (glass, outlines, fonts, icons).
4. The migrations `--against` showed: decide for each, accept it (note it under open questions) or put back "as it was".
5. `./clones.sh rebase` (bases := new stock), `./collect.sh`, `./ref.sh` (new reference),
   `UPGRADE-X.Y.md` (what broke, why, the fixes, open questions), commit, tag `post-X.Y-fixed`, push.

Rollback if everything is bad: `sudo snapper rollback <number>` + reboot; for `$HOME`: `git checkout pre-X.Y && ./install.sh`.

## To break less

- **Clones: minimal diff.** Each of our changes is marked `// user:`; everything else is stock word for word.
  The fewer files a clone changes, the fewer conflicts. Files a clone doesn't touch merge by themselves.
- **A clone only where there is no setting.** Before a new clone check `omarchy <group> --help`, `shell.json`, the hooks:
  a setting survives an update, a clone doesn't.
- **The shell's internal types** (`ScreenMoveRemap`, `DockWindow`, `services/*`) are the main source of breakage: `--against`
  sees them disappear as `GONE`/`UPSTREAM`. Imports from stock go through `file:/usr/share/omarchy/shell/...`,
  not relative paths.
- **Defensive code in configs:** bindings for external programs only if the program is there (like Punto in `apps/punto.lua`);
  Hyprland plugins behind a check (`if hl.plugin.hyprglass`).
- **hyprglass: release tags only**, rebuilt in the same step as the Hyprland update.
- **Upstream.** What we keep clones for (a double click on a widget doesn't change the bar background, `clickTargets` for `user.*`
  panels, file search in the menu) could be proposed to Omarchy as a setting; then the clone is no longer needed.
