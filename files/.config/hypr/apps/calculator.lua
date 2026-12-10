-- Omaglass app group "calculator" (install.sh --apps): loaded by ~/.config/hypr/apps.lua.

-- F4 opens the calculator
o.bind("F4", "Calculator", { launch = "omarchy-calculator" })

-- Omarchy Calculator (a gnome-calculator fork, built from extra/calculator):
-- floating, centered; height follows the keypad toggle.
o.window({ class = "^org.omarchy.Calculator$" }, {
  float = true,
  center = true,
  size = "760 616",
})
