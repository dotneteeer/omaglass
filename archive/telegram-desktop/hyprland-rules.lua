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

