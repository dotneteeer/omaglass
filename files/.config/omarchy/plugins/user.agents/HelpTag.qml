import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import qs.Commons
import qs.Ui

// user: a macOS help tag. The stock PanelToolTip is a capsule at the card
// radius and can hang past the card's edge, where hyprglass merges it into
// the card's outline and bends the rim. This one is a small-radius box kept
// inside the card, below (or above) the hovered control.
PanelToolTip {
  id: tag

  // The card: the outermost ancestor narrower than the full-screen layer.
  function card() {
    var p = parent
    while (p && p.parent && p.parent.width < p.Window.width - 1) p = p.parent
    return p
  }

  // Room kept from the card item's edge, which also holds its shadow margin.
  readonly property real inset: Style.space(12)

  // Below the control, or above it when below would leave the card.
  y: {
    var p = parent
    if (!p) return 0
    var c = card()
    if (!c || c === p) return p.height + 4
    var at = p.mapToItem(c, 0, 0)
    return at.y + p.height + 4 + height <= c.height - inset ? p.height + 4 : -height - 4
  }
  x: {
    var p = parent
    if (!p) return 0
    var centered = (p.width - width) / 2
    var c = card()
    if (!c || c === p) return centered
    var at = p.mapToItem(c, 0, 0)
    return Math.max(inset - at.x, Math.min(centered, c.width - inset - width - at.x))
  }

  // Safari's tags: ~4px corners and a soft shadow under a hairline.
  background: BorderSurface {
    color: tag.panelBackground
    borderSpec: tag.panelBorderSpec
    radius: 4
    layer.enabled: true
    layer.effect: MultiEffect {
      shadowEnabled: true
      shadowColor: "#33000000"
      shadowBlur: 0.35
      shadowVerticalOffset: 1
    }
  }
}
