-- Omaglass app group "viewers" (install.sh --apps): loaded by ~/.config/hypr/apps.lua.

-- Loupe (default image viewer): photos fully opaque.
o.window("^org.gnome.Loupe$", { tag = "-default-opacity", opacity = "1 1" })

-- Document Viewer (Papers): Omarchy 4.6 floats it at 875x600 (apps/system.lua); here it tiles
-- like any other app, filling an empty workspace.
hl.window_rule({ match = { class = "^org.gnome.Papers$" }, tag = "-floating-window" })
hl.window_rule({ match = { class = "^org.gnome.Papers$" }, float = false })
