function clamp(value, min, max) {
  return Math.max(min, Math.min(max, value))
}

// SF Symbols live in SF Pro's private-use area (U+100000+); `isSymbol` tells the
// view to draw those with "SF Pro". Keys without a symbol keep their Nerd Font glyph.
function sf(cp) { return String.fromCodePoint(0x100000 + cp) }

// The widest glyph `iconFor` can return. The progress OSD sizes its icon
// column to it so the bar keeps its place as the icon changes.
var widestIcon = sf(0x2A9)

function isSymbol(icon) {
  return String(icon || "").codePointAt(0) >= 0x100000
}

function iconFor(name, percent) {
  var n = String(name || "").toLowerCase()
  if (n === "volume-muted" || n === "volume-mute" || n === "muted" || n === "mute") return sf(0x2A3)
  // Omarchy always sends "volume-high"; like macOS, the waves follow the level.
  if (n === "volume" || n.indexOf("volume-") === 0) {
    if (percent < 0) return sf(n === "volume-low" ? 0x2A5 : n === "volume-medium" ? 0x2A7 : 0x2A9)
    if (percent === 0) return sf(0x2A3)
    return sf(percent <= 33 ? 0x2A5 : percent <= 66 ? 0x2A7 : 0x2A9)
  }
  if (n === "microphone-muted" || n === "microphone-off" || n === "mic-muted" || n === "mic-off") return sf(0x2B3)
  if (n === "microphone" || n === "mic") return sf(0x2B1)
  if (n === "keyboard") return sf(0x1F3)
  if (n === "brightness" || n === "display") return sf(0x1AE)
  if (n === "touchpad") return "󰟸"
  if (n === "touch" || n === "touchscreen") return "󰝁"
  if (n === "reboot" || n === "restart") return "󰜉"
  if (n === "shutdown" || n === "power" || n === "poweroff") return sf(0x1A8)
  if (n === "logout" || n === "sign-out" || n === "leave") return "󰍃"
  if (n === "media" || n === "player") return "󰝚"
  if (n === "media-source" || n === "player-source") return "󰝚"
  if (n === "media-play" || n === "player-play") return sf(0x284)
  if (n === "media-pause" || n === "player-pause") return sf(0x286)
  if (n === "media-next" || n === "player-next") return sf(0x290)
  if (n === "media-previous" || n === "player-previous") return sf(0x28E)
  if (n.length > 0) return name
  if (percent <= 0) return sf(0x2A3)
  if (percent <= 33) return sf(0x2A5)
  if (percent <= 66) return sf(0x2A7)
  return sf(0x2A9)
}

function stateForShow(iconName, rawMessage, rawValue, rawMax, rawProgressText, rawDuration) {
  var maxValue = Math.max(1, parseInt(rawMax || "100", 10))
  var parsedValue = parseInt(rawValue || "0", 10)
  var hasProgress = rawValue !== "" && !isNaN(parsedValue) && rawMessage === ""
  var value = hasProgress ? clamp(parsedValue, 0, maxValue) : 0
  var percent = hasProgress ? Math.round(value * 100 / maxValue) : -1
  var parsedDuration = parseInt(rawDuration || "1200", 10)

  return {
    iconKey: String(iconName || "").toLowerCase(),
    maxValue: maxValue,
    hasProgress: hasProgress,
    value: value,
    message: String(rawMessage || (hasProgress ? (rawProgressText || percent + "%") : "")),
    icon: iconFor(iconName, percent),
    duration: isNaN(parsedDuration) ? 1200 : Math.max(0, parsedDuration)
  }
}

if (typeof module !== "undefined") {
  module.exports = {
    widestIcon: widestIcon,
    isSymbol: isSymbol,
    iconFor: iconFor,
    stateForShow: stateForShow
  }
}
