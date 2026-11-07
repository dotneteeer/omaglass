-- Learn how to configure Hyprland: https://wiki.hypr.land/Configuring/Start/

-- Omarchy's bootstrap keeps path setup out of this user config.
dofile((os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/default/hypr/bootstrap.lua")

-- Disable all Omarchy default bindings. Add your own in hypr/bindings.lua.
-- omarchy_default_bindings = false
--
-- Or disable only bindings for Omarchy's preinstalled apps/web apps while
-- keeping core window-manager bindings:
-- omarchy_preinstalled_bindings = false

-- Load Omarchy defaults.
require("default.hypr.omarchy")

-- Put your personal overrides in these files. They're loaded after Omarchy's
-- defaults so package updates can improve the defaults without rewriting your
-- ~/.config/hypr files.
require("hypr.monitors")
require("hypr.input")
require("hypr.bindings")
require("hypr.looknfeel")
require("hypr.autostart")

-- Toggle config flags dynamically.
require("default.hypr.toggles")

-- Personal Hyprland configuration below.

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
hl.config({ misc = { size_limits_tiled = true } })

-- Re-enable focus-follows-mouse for JetBrains (Omarchy disables it by default).
o.window("^(jetbrains-.*)$", { no_follow_mouse = false })

-- Bar popups hold a focus grab: the screensaver opens unfocused and not
-- fullscreen, then quits (it exits when unfocused). Close the panels, then
-- focus and fullscreen it.
hl.on("window.open", function(w)
  if w.class ~= "org.omarchy.screensaver" then return end
  hl.exec_cmd([[bash -c 'omarchy menu close; qs ipc -n -p "$OMARCHY_PATH/shell" show | awk "/^target/{t=\$2} /function close\\(\\): void/{print t}" | while read -r t; do omarchy shell -q "$t" close; done']])
  hl.timer(function()
    local sel = "class:org.omarchy.screensaver"
    hl.dispatch(hl.dsp.focus({ window = sel }))
    hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "set", window = sel }))
  end, { timeout = 250, type = "oneshot" })
end)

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

-- Telegram mini-apps (class "Telegram"; main window is "TelegramDesktop") draw their own
-- shadow in a transparent margin. Tiled, that margin showed as a see-through frame —
-- float them at native size; the rule below then strips Hyprland's decorations.
o.window({ class = "^Telegram$", xwayland = true }, { float = true, center = true })

-- Telegram under XWayland: context menus are separate floating windows, so they got
-- the window border, shadow, blur, rounding, dim, translucency and popin animation.
-- Telegram draws its own rounded menu with shadow — let it look like a normal menu.
-- Its modal dialogs re-activate themselves when focus follows the mouse away; with
-- focus_on_activate that refocused them and warped the cursor back in.
-- maximize is repeated because this overrides Omarchy's global suppress_event rule.
o.window({ class = "^(TelegramDesktop|Telegram)$", xwayland = true, float = true }, {
  tag = "-default-opacity",
  opacity = "1 1",
  no_anim = true,
  no_shadow = true,
  no_blur = true,
  no_dim = true,
  border_size = 0,
  rounding = 0,
  suppress_event = "maximize activatefocus",
})

-- Loupe (default image viewer): photos fully opaque.
o.window("^org.gnome.Loupe$", { tag = "-default-opacity", opacity = "1 1" })

-- Floating-workspace titlebars (omarchy-hyprland-titlebars): round hover behind the
-- buttons instead of Omarchy's square (button_rounding = -1 → circle), title in system font (SF Pro Text). Set after
-- workspace-layouts; the plugin reloads the config when it loads, so this runs again.
if hl.plugin.hyprbars then
  hl.config({ plugin = { hyprbars = { button_rounding = -1, bar_text_font = "SF Pro Text" } } })
end
