import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import qs.Commons
import qs.Commons as Commons

// Omaglass: Omarchy's PanelToolTip as a macOS help tag (Safari's tags:
// ~4px corners, hairline, soft shadow), below the hovered control and kept
// inside its card, so hyprglass's contour mask never merges it into the
// card's outline and bends the rim. Same properties as the stock file.
// Installed over the stock one by extra/stock-tooltips/apply (pacman hook).
ToolTip {
  id: root

  property color panelForeground: Commons.Color.tooltip.text
  property color panelBackground: Commons.Color.tooltip.background
  property color panelBorder: Commons.Color.tooltip.border
  property string fontFamily: Style.font.family
  property real fontSize: Style.font.bodySmall

  readonly property var panelBorderSpec: Border.localOrSurfaceSpec("tooltip", "border", panelBorder, Commons.Color.tooltip.border, Style.normalBorderWidth)
  // Room kept from the card item's edge, which also holds its shadow margin.
  readonly property real inset: Style.space(12)

  // The card: the outermost ancestor narrower than the full-screen layer.
  function card() {
    var p = parent
    while (p && p.parent && p.parent.width < p.Window.width - 1) p = p.parent
    return p
  }

  delay: 400
  padding: 0

  x: {
    var p = parent
    if (!p) return 0
    var centered = (p.width - width) / 2
    var c = card()
    if (!c || c === p) return centered
    var at = p.mapToItem(c, 0, 0)
    return Math.max(inset - at.x, Math.min(centered, c.width - inset - width - at.x))
  }
  // Below the control, or above it when below would leave the card.
  y: {
    var p = parent
    if (!p) return 0
    var c = card()
    if (!c || c === p) return p.height + 4
    var at = p.mapToItem(c, 0, 0)
    return at.y + p.height + 4 + height <= c.height - inset ? p.height + 4 : -height - 4
  }

  background: BorderSurface {
    color: root.panelBackground
    borderSpec: root.panelBorderSpec
    radius: 4
    layer.enabled: true
    layer.effect: MultiEffect {
      shadowEnabled: true
      shadowColor: "#33000000"
      shadowBlur: 0.35
      shadowVerticalOffset: 1
    }
  }

  contentItem: Text {
    textFormat: Text.PlainText
    text: root.text
    color: root.panelForeground
    font.family: root.fontFamily
    font.pixelSize: root.fontSize
    // Wraps only once an instance caps the tooltip's width.
    wrapMode: Text.WordWrap
    leftPadding: Border.left(root.panelBorderSpec) + Style.spacing.controlPaddingX
    rightPadding: Border.right(root.panelBorderSpec) + Style.spacing.controlPaddingX
    topPadding: Border.top(root.panelBorderSpec) + Style.spacing.controlPaddingY
    bottomPadding: Border.bottom(root.panelBorderSpec) + Style.spacing.controlPaddingY
  }
}
