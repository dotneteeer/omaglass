import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Liquid Glass level card, as macOS Golden Gate's Appearance → Liquid Glass slider (Clear … Tinted).
// Opened by `polish-bin/glass panel` (menu: Appearance → Liquid Glass); every move applies live.
Item {
  id: root

  property var shell: null
  property var manifest: null
  property bool opened: false
  property int level: 50
  readonly property string glassBin: Quickshell.env("HOME") + "/.config/omarchy/polish-bin/glass"

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function open(payloadJson) {
    stateFile.reload()
    root.opened = true
    Qt.callLater(function() { keys.forceActiveFocus() })
  }
  function close() { root.opened = false }
  function dismiss() {
    root.opened = false
    if (root.shell && typeof root.shell.hide === "function") root.shell.hide("user.glass")
  }
  function toggle() { if (root.opened) root.dismiss(); else root.open("{}") }

  function setLevel(v) {
    v = Math.max(0, Math.min(100, Math.round(v)))
    if (v === root.level) return
    root.level = v
    applyTimer.restart()
  }

  FileView {
    id: stateFile
    path: Quickshell.env("HOME") + "/.local/state/omaglass/glass"
    printErrors: false
    onLoaded: {
      var t = text().trim()
      root.level = t === "tinted" ? 100 : (isNaN(parseInt(t)) ? 50 : parseInt(t))
    }
  }

  // Coalesce a drag into one apply per frame or so; each apply is a ~4ms hyprctl eval.
  Timer {
    id: applyTimer
    interval: 40
    onTriggered: Quickshell.execDetached([root.glassBin, String(root.level)])
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "omarchy-glass"

    Rectangle { anchors.fill: parent; color: Commons.Color.menu.scrim }
    MouseArea { anchors.fill: parent; onClicked: root.dismiss() }

    BorderSurface {
      id: card
      width: Math.min(Style.space(360), panel.width - Style.gapsOut * 2)
      height: content.implicitHeight + card.contentTopInset + card.contentBottomInset
      radius: Style.cornerRadius
      anchors.centerIn: parent
      color: Commons.Color.menu.background
      borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Math.max(1, Style.space(2)))
      padding: Style.spacing.panelPadding

      MouseArea { anchors.fill: parent; onClicked: {} }

      Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: function(event) {
          var k = Util.readingKey ? Util.readingKey(event) : event.key
          if (event.key === Qt.Key_Escape || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { root.dismiss(); event.accepted = true }
          else if (k === Qt.Key_Left || event.key === Qt.Key_Down) { root.setLevel(root.level - 5); event.accepted = true }
          else if (k === Qt.Key_Right || event.key === Qt.Key_Up) { root.setLevel(root.level + 5); event.accepted = true }
        }
      }

      Column {
        id: content
        x: card.contentLeftInset
        y: card.contentTopInset
        width: card.width - card.contentLeftInset - card.contentRightInset
        spacing: Style.space(8)

        Text {
          textFormat: Text.PlainText
          text: strings.t("title")
          color: Commons.Color.menu.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          wrapMode: Text.WordWrap
          text: strings.t("hint")
          color: Commons.Color.menu.text
          opacity: 0.6
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
        PanelSlider {
          id: slider
          width: parent.width
          minimum: 0
          maximum: 100
          step: 1
          integer: true
          tickCount: 3
          value: root.level
          onMoved: function(v) { root.setLevel(v) }
          onReleased: function(v) { root.setLevel(v) }
        }
        Item {
          width: parent.width
          height: clearLabel.implicitHeight
          Text {
            id: clearLabel
            anchors.left: parent.left
            textFormat: Text.PlainText
            text: strings.t("clear")
            color: Commons.Color.menu.text
            opacity: 0.6
            font.family: Style.font.family
            font.pixelSize: Style.font.caption || Style.font.body
          }
          Text {
            anchors.right: parent.right
            textFormat: Text.PlainText
            text: strings.t("tinted")
            color: Commons.Color.menu.text
            opacity: 0.6
            font.family: Style.font.family
            font.pixelSize: Style.font.caption || Style.font.body
          }
        }
      }
    }
  }
}
