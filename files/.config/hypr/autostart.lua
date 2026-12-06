-- macOS-style popovers: bar panels close when a window opens, focus/workspace changes
-- or the launcher appears (polish-34).
o.exec_on_start("omarchy-popover-dismiss")

-- Any key/mouse input closes the terminal screensaver (swayidle watcher, one per session).
o.launch_on_start(os.getenv("HOME") .. "/.config/omarchy/polish-bin/screensaver-wake")
