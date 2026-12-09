-- Apps: keybindings, window rules and autostart for the apps on this machine. Not part of Omaglass:
-- `omaglass off` keeps this file and requires it from Omarchy's stock hyprland.lua. Loaded last by hyprland.lua.

local function send_plain_key(key)
  return function()
    hl.dispatch(hl.dsp.send_key_state({ mods = "", key = key, state = "down" }))
    hl.timer(function()
      hl.dispatch(hl.dsp.send_key_state({ mods = "", key = key, state = "up" }))
    end, { timeout = 50, type = "oneshot" })
  end
end

-- Universal clipboard (Omarchy clipboard.lua) by keycode: key names like "V" are looked
-- up in the active layout and fail with "key not found" when RU is active.
local function send_chord(mods, key)
  hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
  hl.timer(function()
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
  end, { timeout = 50, type = "oneshot" })
end

local function is_terminal()
  local w = hl.get_active_window()
  for _, tag in ipairs(w and w.tags or {}) do
    if tag:gsub("%*$", "") == "terminal" then return true end
  end
  return false
end

local function clip(code, term_aware)
  return function()
    send_chord((term_aware and is_terminal()) and "CTRL SHIFT" or "CTRL", code)
  end
end

for _, k in ipairs({ "A", "C", "V", "X" }) do hl.unbind("SUPER + " .. k) end
o.bind("SUPER + A", "Select all", clip("code:38"))
o.bind("SUPER + C", "Universal copy", clip("code:54", true))
o.bind("SUPER + V", "Universal paste", clip("code:55", true))
o.bind("SUPER + X", "Universal cut", clip("code:53"))

-- F4 opens the calculator
o.bind("F4", "Calculator", { launch = "omarchy-calculator" })

-- SUPER+SHIFT+CTRL+A launches the default agent with bypass permissions
hl.unbind("SUPER + SHIFT + CTRL + A")
o.bind("SUPER + SHIFT + CTRL + A", "Agent (bypass permissions)", "agent-bypass")

-- Punto Switcher (installed by punto/install.sh), only when it is installed.
local punto = io.open(os.getenv("HOME") .. "/.local/bin/punto")
if punto then
  punto:close()
  o.bind("Pause", "Punto: convert last word", "punto convert-word")
  o.bind("SHIFT + Pause", "Punto: convert selection", "punto convert-selection")
  o.bind("ALT + Pause", "Punto: swap case of selection", "punto case")
  o.bind("ALT + Scroll_Lock", "Punto: transliterate selection", "punto translit")
end

-- SUPER+SHIFT+A: disable Omarchy default (ChatGPT), Claude desktop app is used instead
hl.unbind("SUPER + SHIFT + A")
o.bind("SUPER + SHIFT + A", "Claude", { launch = "gtk-launch com.anthropic.Claude" })

-- F3 opens Gmail PWA; Fn+F3 (XF86Mail) sends real F3
o.bind("F3", "Gmail", { launch = "gtk-launch Gmail" })
hl.unbind("XF86Mail")
o.bind("XF86Mail", "Real F3", send_plain_key("F3"))

-- Nautilus is the file manager (Omarchy 4.6 hardcodes Folio in omarchy-launch-files*).
hl.unbind("SUPER + SHIFT + F")
hl.unbind("SUPER + ALT + SHIFT + F")
o.bind("SUPER + SHIFT + F", "File manager", "uwsm-app -- nautilus --new-window")
o.bind("SUPER + ALT + SHIFT + F", "File manager (cwd)", 'uwsm-app -- nautilus --new-window "$(omarchy-cmd-terminal-cwd)"')

-- Window rules -------------------------------------------------------------------

-- Rider welcome window: floating, centered, native size.
o.window({ class = "^jetbrains-rider$", title = "^Welcome to JetBrains Rider$" }, {
  float = true,
  center = true,
})

-- Omarchy Calculator (gnome-calculator fork, ~/Work/ClaudeProjects/Omarchy Calculator):
-- floating, centered; height follows the keypad toggle.
o.window({ class = "^org.omarchy.Calculator$" }, {
  float = true,
  center = true,
  size = "760 616",
})

-- Re-enable focus-follows-mouse for JetBrains (Omarchy disables it by default).
o.window("^(jetbrains-.*)$", { no_follow_mouse = false })

-- JetBrains popups (tooltips, hover previews) are titled "winNN" under XWayland:
-- don't animate them or let them steal focus (focus flip animates the main window).
o.window({ class = "^jetbrains-.*$", title = "^win\\d+$" }, {
  no_anim = true,
  no_initial_focus = true,
  no_shadow = true,
  border_size = 0,
  -- Swing draws its own square 1px border; rounding clipped its corners.
  rounding = 0,
  -- Popups never get focus, so they were dimmed as inactive.
  no_dim = true,
  no_blur = true,
  -- Hovering a popup (focus follows mouse) moved focus into it: the editor looked
  -- inactive and lost keyboard focus. Clicking still focuses it (Search Everywhere).
  no_follow_mouse = true,
  -- With the OpenGL pipeline a new popup is black until Swing's first paint:
  -- keep it invisible for a moment (the window.open handler below reveals it).
  opacity = "0 override 0 override",
})
local JB_REVEAL_MS = 50
hl.on("window.open", function(w)
  if not (w.class or ""):match("^jetbrains%-") or not (w.title or ""):match("^win%d+$") then return end
  local sel = "address:" .. w.address
  hl.timer(function()
    for _, prop in ipairs({ "opacity", "opacity_inactive" }) do
      hl.dispatch(hl.dsp.window.set_prop({ window = sel, prop = prop, value = "1 override" }))
    end
  end, { timeout = JB_REVEAL_MS, type = "oneshot" })
end)

-- No titlebar over JetBrains "winNN" popups: always frameless and frequent, matched statically
-- (Omaglass tags other frameless X11 windows by their hints).
hl.window_rule({ match = { class = "^jetbrains-.*$", title = "^win\\d+$" }, ["hyprbars:no_bar"] = true })

-- Loupe (default image viewer): photos fully opaque.
o.window("^org.gnome.Loupe$", { tag = "-default-opacity", opacity = "1 1" })

-- Autostart --------------------------------------------------------------------

-- Warm page cache so the first browser launch after login isn't slow.
-- Reads the Chrome binary once at low CPU/IO priority, then exits.
-- Measured: first window ~2.0s cold -> ~1.1s with this (~0.8s fully warm).
-- Deliberately skips the profile and /opt/google/chrome resources: ~0.1s gain
-- each, not worth reading up to 1.2GB on every login.
o.exec_on_start("nice -n 19 ionice -c3 cat /opt/google/chrome/chrome > /dev/null 2>&1")

-- Seafile tray applet if installed (starts its own daemon, no window).
o.exec_on_start("command -v seafile-applet >/dev/null && exec seafile-applet")

-- Document Viewer (Papers): Omarchy 4.6 floats it at 875x600 (apps/system.lua); here it tiles
-- like any other app, filling an empty workspace.
hl.window_rule({ match = { class = "^org.gnome.Papers$" }, tag = "-floating-window" })
hl.window_rule({ match = { class = "^org.gnome.Papers$" }, float = false })

-- Obsidian is not installed: free its key.
hl.unbind("SUPER + SHIFT + O")
