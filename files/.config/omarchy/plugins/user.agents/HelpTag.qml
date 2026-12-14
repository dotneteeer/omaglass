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

  // For a wide control (a limit row): set to the pointer in the parent, and the tag
  // shows under the cursor where it came to rest, as macOS help tags do, not mid-row.
  property point pointer: Qt.point(NaN, NaN)
  property point restAt: Qt.point(NaN, NaN)
  onVisibleChanged: if (visible) restAt = pointer
  readonly property bool atPointer: !isNaN(restAt.x)

  // Below the control, or above it when below would leave the card.
  y: {
    var p = parent
    if (!p) return 0
    if (atPointer) {
      var cc = card()
      var below = restAt.y + 20
      if (!cc || cc === p) return below
      var pat = p.mapToItem(cc, 0, 0)
      return pat.y + below + height <= cc.height - inset ? below : restAt.y - height - 6
    }
    var c = card()
    if (!c || c === p) return p.height + 4
    var at = p.mapToItem(c, 0, 0)
    return at.y + p.height + 4 + height <= c.height - inset ? p.height + 4 : -height - 4
  }
  x: {
    var p = parent
    if (!p) return 0
    var centered = atPointer ? restAt.x - 4 : (p.width - width) / 2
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
