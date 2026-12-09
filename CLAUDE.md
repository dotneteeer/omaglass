# Omaglass

## README screenshots

Every screenshot in `docs/screenshots/` shows the same neutral menu bar and dock, never the owner's own setup.
A new one must match them:

- **Dock:** exactly these pins, nothing else running that the dock would show (close other apps first):
  `org.gnome.Nautilus google-chrome foot com.microsoft.VSCode org.gnome.TextEditor org.gnome.Loupe
  org.gnome.Showtime io.bassi.Amberol org.gnome.Papers org.omarchy.Calculator`.
- **Menu bar:** the owner's layout without the `user.agents` widget; keyboard layout EN (`fcitx5-remote -s keyboard-us`).
- Shoot on an empty workspace (e.g. 9: `hyprctl dispatch 'hl.dsp.focus({ workspace = "9" })'`), with `grim -o HDMI-A-1`,
  light shots in Omaglass and dark ones in Omaglass Night.

How: back up `~/.config/omarchy/shell.json`, set `dock.pinned` and drop `user.agents` from `bar.layout.right`, run
`omarchy-restart-shell` (the bar can vanish after a shell.json edit until then), shoot, then restore the backup,
restart the shell again and put back the owner's theme, wallpaper and workspace.
