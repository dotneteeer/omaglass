import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "user.workspaces"

  function workspaceById(id) {
    var values = Hyprland.workspaces.values
    for (var i = 0; i < values.length; i++) {
      if (values[i].id === id) return values[i]
    }

    return null
  }

  function workspaceIds() {
    var ids = [1, 2, 3, 4, 5]
    var values = Hyprland.workspaces.values

    for (var i = 0; i < values.length; i++) {
      var id = values[i].id
      if (id > 0 && id <= 10 && ids.indexOf(id) === -1) ids.push(id)
    }

    ids.sort(function(left, right) { return left - right })
    return ids
  }

  function focusWorkspace(id) {
    if (!root.bar) return
    root.bar.run("hyprctl dispatch " + Util.shellQuote("hl.dsp.focus({ workspace = \"" + id + "\" })"))
  }

  readonly property real trailingGap: root.vertical ? 0 : Style.spaceReal(1.5)
  readonly property color barForeground: root.bar ? root.bar.barForeground : Color.foreground
  readonly property real pillSize: Style.space(20)

  implicitWidth: grid.implicitWidth + trailingGap
  implicitHeight: grid.implicitHeight

  // macOS-style active marker: one capsule that springs to the focused
  // workspace instead of the active number swapping to a glyph in place.
  Rectangle {
    id: activePill
    property real targetX: 0
    property real targetY: 0
    property bool placed: false
    width: root.vertical ? root.pillSize : root.pillSize
    height: root.pillSize
    radius: height / 2
    color: Util.alpha(root.barForeground, 0.16)
    x: targetX
    y: targetY
    visible: placed
    Behavior on x { enabled: activePill.placed; SpringAnimation { spring: 5; damping: 0.42; epsilon: 0.25 } }
    Behavior on y { enabled: activePill.placed; SpringAnimation { spring: 5; damping: 0.42; epsilon: 0.25 } }
  }

  GridLayout {
    id: grid
    anchors.fill: parent
    anchors.rightMargin: root.trailingGap
    columns: root.vertical ? 1 : root.workspaceIds().length
    columnSpacing: root.vertical ? 0 : Style.space(1)
    rowSpacing: root.vertical ? Style.space(2) : 0

    Repeater {
      model: root.workspaceIds()

      WidgetButton {
        id: button
        required property int modelData

        readonly property var workspace: root.workspaceById(modelData)
        readonly property bool occupied: workspace !== null && workspace.toplevels.values.length > 0
        readonly property bool focused: Hyprland.focusedWorkspace !== null && Hyprland.focusedWorkspace.id === modelData

        bar: root.bar
        text: modelData === 10 ? "0" : String(modelData)
        opacity: occupied || focused ? 1 : 0.5
        horizontalMargin: 6
        verticalPadding: 6
        fixedWidth: root.vertical ? root.barSize : Style.space(20)
        fixedHeight: root.barSize
        onPressed: function() { root.focusWorkspace(modelData) }

        // Soft hover wash, fading in and out.
        Rectangle {
          z: -1
          anchors.centerIn: parent
          width: root.pillSize
          height: root.pillSize
          radius: height / 2
          color: Util.alpha(root.barForeground, 0.08)
          opacity: button.tooltipHovered && !button.focused ? 1 : 0
          Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }

        function placePill() {
          if (!button.focused) return
          var p = button.mapToItem(root, (button.width - root.pillSize) / 2, (button.height - root.pillSize) / 2)
          activePill.targetX = p.x
          activePill.targetY = p.y
          activePill.placed = true
        }
        onFocusedChanged: placePill()
        onXChanged: placePill()
        onYChanged: placePill()
        onWidthChanged: placePill()
        Component.onCompleted: Qt.callLater(placePill)
      }
    }
  }
}
