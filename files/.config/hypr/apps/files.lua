-- Omaglass app group "files" (install.sh --apps): loaded by ~/.config/hypr/apps.lua.

-- Nautilus is the file manager (Omarchy 4.6 hardcodes Folio in omarchy-launch-files*).
hl.unbind("SUPER + SHIFT + F")
hl.unbind("SUPER + ALT + SHIFT + F")
o.bind("SUPER + SHIFT + F", "File manager", "uwsm-app -- nautilus --new-window")
o.bind("SUPER + ALT + SHIFT + F", "File manager (cwd)", 'uwsm-app -- nautilus --new-window "$(omarchy-cmd-terminal-cwd)"')
