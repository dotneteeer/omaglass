-- Warm page cache so the first browser launch after login isn't slow.
-- Reads the Chrome/Chromium binaries once at low CPU/IO priority, then exits.
-- Measured: first window ~2.0s cold -> ~1.1s with this (~0.8s fully warm).
-- Deliberately skips the profile and /opt/google/chrome resources: ~0.1s gain
-- each, not worth reading up to 1.2GB on every login.
o.exec_on_start("nice -n 19 ionice -c3 cat /opt/google/chrome/chrome /usr/lib/chromium/chromium > /dev/null 2>&1")

-- Seafile tray applet if installed (starts its own daemon, no window).
o.exec_on_start("command -v seafile-applet >/dev/null && exec seafile-applet")

-- macOS-style popovers: bar panels close when a window opens, focus/workspace changes
-- or the launcher appears (polish-34).
o.exec_on_start("omarchy-popover-dismiss")

-- Any key/mouse input closes the terminal screensaver (swayidle watcher, one per session).
o.launch_on_start(os.getenv("HOME") .. "/.config/omarchy/polish-bin/screensaver-wake")
