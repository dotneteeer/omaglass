import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Ui

// user: a macOS help tag. The stock PanelToolTip is a capsule at the card
// radius and can hang past the card's edge, where hyprglass merges it into
// the card's outline and bends the rim. This one is a small-radius box kept
// inside the card, just below the hovered control.
PanelToolTip {
  id: tag

  // The card: the outermost ancestor narrower than the full-screen layer.
  function card() {
    var p = parent
    while (p && p.parent && p.parent.width < p.Window.width - 1) p = p.parent
    return p
  }

  y: parent ? parent.height + 4 : 0
  x: {
    var p = parent
    if (!p) return 0
    var centered = (p.width - width) / 2
    var c = card()
    if (!c || c === p) return centered
    var at = p.mapToItem(c, 0, 0)
    return Math.max(-at.x, Math.min(centered, c.width - width - at.x))
  }

  background: BorderSurface {
    color: tag.panelBackground
    borderSpec: tag.panelBorderSpec
    radius: 6
  }
}
