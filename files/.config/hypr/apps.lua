-- Apps: the owner's keybindings, window rules and autostart (install.sh --owner). Not part of Omaglass:
-- `omaglass off` keeps this file and requires it from Omarchy's stock hyprland.lua. Loaded last by hyprland.lua.

-- Omaglass app groups chosen at install (`./install.sh --apps`), one file each in ~/.config/hypr/apps/.
for _, g in ipairs({ "files", "viewers", "calculator", "punto", "chrome", "clipboard" }) do
  local f = io.open(os.getenv("HOME") .. "/.config/hypr/apps/" .. g .. ".lua")
  if f then f:close(); require("hypr.apps." .. g) end
end

local function send_plain_key(key)
  return function()
    hl.dispatch(hl.dsp.send_key_state({ mods = "", key = key, state = "down" }))
    hl.timer(function()
      hl.dispatch(hl.dsp.send_key_state({ mods = "", key = key, state = "up" }))
    end, { timeout = 50, type = "oneshot" })
  end
end

-- SUPER+SHIFT+CTRL+A launches the default agent with bypass permissions
hl.unbind("SUPER + SHIFT + CTRL + A")
o.bind("SUPER + SHIFT + CTRL + A", "Agent (bypass permissions)", "agent-bypass")

-- SUPER+SHIFT+A: disable Omarchy default (ChatGPT), Claude desktop app is used instead
hl.unbind("SUPER + SHIFT + A")
o.bind("SUPER + SHIFT + A", "Claude", { launch = "gtk-launch com.anthropic.Claude" })

-- F3 opens Gmail PWA; Fn+F3 (XF86Mail) sends real F3
o.bind("F3", "Gmail", { launch = "gtk-launch Gmail" })
hl.unbind("XF86Mail")
o.bind("XF86Mail", "Real F3", send_plain_key("F3"))

-- Window rules -------------------------------------------------------------------

-- Rider welcome window: floating, centered, native size.
o.window({ class = "^jetbrains-rider$", title = "^Welcome to JetBrains Rider$" }, {
  float = true,
  center = true,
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

-- Autostart --------------------------------------------------------------------

-- Seafile tray applet if installed (starts its own daemon, no window).
o.exec_on_start("command -v seafile-applet >/dev/null && exec seafile-applet")

-- Obsidian is not installed: free its key.
hl.unbind("SUPER + SHIFT + O")
