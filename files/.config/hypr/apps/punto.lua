-- Omaglass app group "punto" (install.sh --apps): loaded by ~/.config/hypr/apps.lua.

-- Punto Switcher (installed by punto/install.sh), only when it is installed.
local punto = io.open(os.getenv("HOME") .. "/.local/bin/punto")
if punto then
  punto:close()
  o.bind("Pause", "Punto: convert last word", "punto convert-word")
  o.bind("SHIFT + Pause", "Punto: convert selection", "punto convert-selection")
  o.bind("ALT + Pause", "Punto: swap case of selection", "punto case")
  o.bind("ALT + Scroll_Lock", "Punto: transliterate selection", "punto translit")
end
