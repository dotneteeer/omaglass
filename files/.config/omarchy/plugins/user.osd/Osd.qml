import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick.Effects
import qs.Commons
import qs.Ui
import "OsdModel.js" as OsdModel

Item {
  id: root

  property bool opened: false
  property string icon: ""
  property string message: ""
  property string iconKey: ""
  property int value: 0
  property int maxValue: 100
  property bool hasProgress: true
  property int duration: 1200

  readonly property bool mediaOsd: iconKey.indexOf("media") === 0 || iconKey.indexOf("player") === 0

  // macOS-style HUD: a compact glass capsule with an SF Symbol, a pill track
  // and a quiet readout. Columns are fixed so nothing shifts while the value
  // changes; messages grow with their text up to `maxMessageWidth`.
  readonly property int cardHeight: Style.space(44)
  readonly property int padX: Style.space(18)
  readonly property int gap: Style.space(12)
  readonly property int barWidth: Style.space(160)
  readonly property int trackHeight: Style.space(6)
  readonly property int maxMessageWidth: root.mediaOsd ? Style.space(325) : Style.space(220)
  readonly property bool symbol: OsdModel.isSymbol(root.icon)
  readonly property bool lightTheme: Color.background.hslLightness > 0.5

  // Where the HUD sits: "bottom" (default, centred above the dock) or "top-right"
  // (macOS Sonoma and later, under the menu bar). Set by `omaglass osd <where>`,
  // kept as "position" on the user.osd entry in shell.json.
  property string position: "bottom"
  FileView {
    path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/omarchy/shell.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      var where = "bottom"
      try {
        var plugins = JSON.parse(text()).plugins || []
        for (var i = 0; i < plugins.length; i++)
          if (plugins[i] && plugins[i].id === "user.osd" && plugins[i].position) where = String(plugins[i].position)
      } catch (e) {}
      root.position = where
    }
  }

  readonly property int iconWidth: Math.ceil(widestIconMetrics.advanceWidth)
  readonly property int valueWidth: Math.ceil(valueMetrics.advanceWidth)
  readonly property int messageWidth: Math.min(Math.ceil(messageMetrics.advanceWidth), root.maxMessageWidth)
  readonly property int contentWidth: root.hasProgress
    ? root.iconWidth + root.gap + root.barWidth + root.gap + root.valueWidth
    : (root.message === "" ? root.iconWidth : root.iconWidth + root.gap + root.messageWidth)

  function iconFor(name, percent) {
    return OsdModel.iconFor(name, percent)
  }

  function show(iconName, rawMessage, rawValue, rawMax, rawProgressText, rawDuration) {
    var next = OsdModel.stateForShow(iconName, rawMessage, rawValue, rawMax, rawProgressText, rawDuration)
    // Update before opening so a fresh OSD starts at its new value; only
    // subsequent updates while it remains open animate the progress bar.
    iconKey = next.iconKey
    maxValue = next.maxValue
    hasProgress = next.hasProgress
    value = next.value
    message = next.message
    icon = next.icon
    duration = next.duration
    opened = true
    if (duration > 0) hideTimer.restart()
    else hideTimer.stop()
  }

  function open(payloadJson) {
    try {
      var p = JSON.parse(payloadJson || "{}")
      show(p.icon || "", p.message || "", p.value === undefined ? "" : String(p.value), p.max === undefined ? "100" : String(p.max), p.progressText || "", p.duration === undefined ? "1200" : String(p.duration))
    } catch (e) {}
  }

  function close() { opened = false }

  Timer {
    id: hideTimer
    interval: root.duration
    onTriggered: root.opened = false
  }

  TextMetrics {
    id: messageMetrics
    font.family: "SF Pro Text"
    font.weight: Font.Medium
    font.pixelSize: Style.space(13)
    font.features: { "tnum": 1 }
    text: root.message
  }

  TextMetrics {
    id: valueMetrics
    font: messageMetrics.font
    text: "100%"
  }

  TextMetrics {
    id: widestIconMetrics
    font.family: "SF Pro"
    font.pixelSize: Style.space(17)
    text: OsdModel.widestIcon
  }

  IpcHandler {
    target: "osd"
    function show(payloadJson: string): string {
      root.open(payloadJson)
      return "ok"
    }
    function close(): string { root.close(); return "ok" }
    function state(): string { return root.opened ? "open" : "closed" }
    function ping(): string { return "ok" }
  }

  PanelWindow {
    id: panel
    // Hiding used to unmap the layer at once (the HUD vanished in one frame while it
    // appears with a fade + settle): keep it mapped while the HUD fades out (200ms, layersOut).
    property real shown: 0
    NumberAnimation { id: fadeOut; target: panel; property: "shown"; to: 0; duration: Style.duration(200); easing.type: Easing.OutCubic }
    Connections {
      target: root
      function onOpenedChanged() {
        if (root.opened) { fadeOut.stop(); panel.shown = 1 } else fadeOut.start()
      }
    }
    visible: root.opened || shown > 0
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "omarchy-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    // Visual-only surface: keep the layer-shell input region empty so the OSD
    // never blocks clicks to the desktop below it.
    mask: Region {}

    Item {
      id: hud
      width: card.borderLeft + root.padX + root.contentWidth + root.padX + card.borderRight
      height: root.cardHeight
      x: root.position === "top-right" ? parent.width - width - Style.space(10) : Math.round((parent.width - width) / 2)
      y: root.position === "top-right" ? Style.space(40) : parent.height - height - Style.space(72)
      transformOrigin: root.position === "top-right" ? Item.TopRight : Item.Center
      // The glass card stays whole while the contents fade (hyprglass drops the glass as soon as
      // the card's alpha falls under its mask threshold); card and glass then leave together.
      scale: root.opened ? 1 : 0.96
      Behavior on scale { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutBack; easing.overshoot: 1.2 } }

      // Layer surfaces get no compositor shadow, so the HUD draws its own.
      RectangularShadow {
        anchors.fill: card
        radius: card.radius
        offset.y: Style.space(8)
        blur: Style.space(28)
        spread: -Style.space(2)
        color: Qt.rgba(0, 0, 0, 0.08) // under the liquid-glass mask threshold (0.12, hypr/liquidglass.lua); was 0.18 : 0.45
      }

      BorderSurface {
        id: card
        anchors.fill: parent
        color: Color.popups.background
        borderSpec: Border.surfaceSpec("popups", "border", Color.popups.border, 1)
        radius: height / 2

        Row {
          anchors.centerIn: parent
          spacing: root.gap
          opacity: panel.shown

          Text {
            textFormat: Text.PlainText
            width: root.iconWidth
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignLeft
            text: root.icon
            font.family: root.symbol ? "SF Pro" : Style.font.family
            font.pixelSize: Style.space(17)
            color: Color.popups.text
          }

          Rectangle {
            visible: root.hasProgress
            width: root.barWidth
            height: root.trackHeight
            radius: height / 2
            anchors.verticalCenter: parent.verticalCenter
            color: Util.alpha(Color.popups.text, 0.14)

            Rectangle {
              height: parent.height
              radius: parent.radius
              width: Math.max(parent.height, parent.width * (root.hasProgress ? root.value / root.maxValue : 0))
              visible: root.value > 0
              color: Util.alpha(Color.popups.text, 0.85)

              Behavior on width {
                enabled: root.opened
                NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic }
              }
            }
          }

          Text {
            textFormat: Text.PlainText
            visible: root.message !== ""
            width: root.hasProgress ? root.valueWidth : root.messageWidth
            horizontalAlignment: root.hasProgress ? Text.AlignRight : Text.AlignLeft
            anchors.verticalCenter: parent.verticalCenter
            text: root.message
            font: messageMetrics.font
            color: Util.alpha(Color.popups.text, root.hasProgress ? 0.7 : 1)
            elide: Text.ElideRight
            maximumLineCount: 1
          }
        }
      }
    }
  }
}
