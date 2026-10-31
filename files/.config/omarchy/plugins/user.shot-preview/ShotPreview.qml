import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick.Effects
import qs.Commons
import qs.Ui

// macOS-style screenshot thumbnail: slides in at the bottom-right after a capture,
// click opens the editor, drag drops the file into another app, right-click dismisses.
// Hover pauses the timeout. Fed by polish-bin/screenshot-feedback over IPC.
Item {
  id: root

  property string path: ""
  property bool opened: false
  readonly property string fileUrl: path === "" ? "" : "file://" + path
  readonly property int thumbWidth: Style.space(220)
  readonly property int margin: Style.space(20)

  function show(p) {
    path = p
    opened = true
    hideTimer.restart()
  }

  function edit() {
    if (path === "") return
    Quickshell.execDetached(["tensaku-edit", path])
    opened = false
  }

  Timer {
    id: hideTimer
    interval: 5000
    running: root.opened && !mouse.containsMouse && !mouse.drag.active
    onTriggered: root.opened = false
  }

  IpcHandler {
    target: "shot-preview"
    function show(path: string): string { root.show(path); return "ok" }
    function close(): string { root.opened = false; return "ok" }
    function ping(): string { return "ok" }
  }

  PanelWindow {
    id: panel
    // 0 = off-screen right, 1 = in place. Kept mapped until the slide-out ends.
    property real shown: root.opened ? 1 : 0
    Behavior on shown { NumberAnimation { duration: root.opened ? 380 : 240; easing.type: root.opened ? Easing.OutBack : Easing.InCubic; easing.overshoot: 0.8 } }

    visible: root.opened || shown > 0.001
    anchors { bottom: true; right: true }
    implicitWidth: root.thumbWidth + root.margin * 2
    implicitHeight: card.height + root.margin * 2
    color: "transparent"
    WlrLayershell.namespace: "omarchy-shot-preview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    mask: Region { item: card }

    Item {
      id: card
      width: root.thumbWidth
      height: Math.round(root.thumbWidth * Math.max(0.3, Math.min(1.2, img.implicitHeight / Math.max(1, img.implicitWidth))))
      y: root.margin
      x: root.margin + (1 - panel.shown) * (root.thumbWidth + root.margin * 2)
      opacity: Math.min(1, panel.shown * 1.5)

      // Layer surfaces get no compositor shadow; keep ≤0.08 (liquid-glass mask threshold).
      RectangularShadow {
        anchors.fill: frame
        radius: frame.radius
        offset.y: Style.space(6)
        blur: Style.space(24)
        color: Qt.rgba(0, 0, 0, 0.08)
      }

      BorderSurface {
        id: frame
        anchors.fill: parent
        color: Color.popups.background
        borderSpec: Border.surfaceSpec("popups", "border", Color.popups.border, 1)
        radius: Style.space(12)

        Image {
          id: img
          anchors.fill: parent
          anchors.margins: Style.space(4)
          source: root.fileUrl
          sourceSize.width: root.thumbWidth * 2
          fillMode: Image.PreserveAspectCrop
          cache: false
          asynchronous: true
          layer.enabled: true
          layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: imgMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
          }
        }

        Rectangle {
          id: imgMask
          anchors.fill: img
          radius: frame.radius - Style.space(4)
          visible: false
          layer.enabled: true
        }
      }

      // Invisible drag proxy: Drag.Automatic hands a real file drag to the target app.
      Item {
        id: dragProxy
        width: card.width
        height: card.height
        Drag.active: mouse.drag.active
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.mimeData: ({ "text/uri-list": root.fileUrl + "\r\n" })
        Drag.onDragFinished: function(action) {
          dragProxy.x = 0
          dragProxy.y = 0
          if (action !== Qt.IgnoreAction) root.opened = false
        }
      }

      MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        drag.target: dragProxy
        drag.threshold: 6
        onPressed: function(ev) {
          if (ev.button === Qt.LeftButton)
            img.grabToImage(function(r) { dragProxy.Drag.imageSource = r.url }, Qt.size(card.width / 2, card.height / 2))
        }
        onClicked: function(ev) {
          if (ev.button === Qt.RightButton) root.opened = false
          else root.edit()
        }
      }
    }
  }
}
