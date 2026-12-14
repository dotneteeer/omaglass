import QtQuick
import qs.Commons
import qs.Commons as Commons

// user: a macOS alert (Golden Gate): app icon, bold centred title, two capsule buttons with the
// destructive one red. Same API as Ui/ConfirmDialog (opened, message, selectedIndex,
// handleKey, canceled/confirmed), so the apps grid and the menu swap it in place.
Item {
  id: root

  property bool opened: false
  property string message: ""
  property string iconSource: ""
  property string cancelText: Commons.I18n.t("common.cancel")
  property string confirmText: Commons.I18n.t("common.confirm")
  property int selectedIndex: 1
  property string fontFamily: Style.font.family

  signal canceled()
  signal confirmed()

  // The theme colors are see-through for the glass: the alert is opaque, as on macOS.
  readonly property color fg: Commons.Color.foreground
  readonly property bool dark: Commons.Color.background.hslLightness < 0.5
  readonly property color cardColor: dark ? "#2c2c2e" : "#f2f2f4"
  readonly property color red: dark ? "#ff453a" : "#ff3b30"

  function handleKey(event) {
    if (!root.opened) return false
    if (event.key === Qt.Key_Escape) {
      root.canceled()
      return true
    } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right || event.text === "h" || event.text === "l" || event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
      root.selectedIndex = root.selectedIndex === 0 ? 1 : 0
      return true
    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      if (root.selectedIndex === 0) root.canceled()
      else root.confirmed()
      return true
    }
    return false
  }

  visible: opened || card.opacity > 0

  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(0, 0, 0, root.dark ? 0.35 : 0.18)
    radius: Style.cornerRadius
    opacity: root.opened ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
    MouseArea { anchors.fill: parent; onClicked: root.canceled() }
  }

  Rectangle {
    id: card
    width: 260
    height: column.implicitHeight + 40
    anchors.centerIn: parent
    radius: 26
    color: root.cardColor
    border.width: 1
    border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, root.dark ? 0.14 : 0.08)
    opacity: root.opened ? 1 : 0
    scale: root.opened ? 1 : 1.06
    Behavior on opacity { NumberAnimation { duration: Style.duration(root.opened ? 160 : 110); easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }

    MouseArea { anchors.fill: parent }

    Column {
      id: column
      anchors.centerIn: parent
      width: parent.width - 40
      spacing: 14

      Image {
        anchors.horizontalCenter: parent.horizontalCenter
        visible: root.iconSource !== ""
        source: root.iconSource
        width: 64
        height: 64
        sourceSize: Qt.size(128, 128)
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
      }

      Text {
        width: parent.width
        text: root.message
        color: root.fg
        font.family: root.fontFamily
        font.pixelSize: 13
        font.weight: Font.Bold
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
      }

      Row {
        width: parent.width
        spacing: 8
        topPadding: 4

        Repeater {
          model: 2
          delegate: Rectangle {
            id: button
            required property int index
            readonly property bool destructive: index === 1
            readonly property bool selected: root.selectedIndex === index
            width: (parent.width - 8) / 2
            height: 30
            radius: 15
            color: destructive ? root.red
              : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, mouse.pressed ? 0.2 : (root.dark ? 0.12 : 0.08))
            // Keyboard focus ring, as macOS draws it around the button in focus.
            border.width: selected && !destructive ? 2 : 0
            border.color: Commons.Color.accent
            opacity: destructive && mouse.pressed ? 0.8 : 1

            Text {
              anchors.centerIn: parent
              text: button.destructive ? root.confirmText : root.cancelText
              color: button.destructive ? "#ffffff" : root.fg
              font.family: root.fontFamily
              font.pixelSize: 13
              font.weight: Font.Medium
            }

            MouseArea {
              id: mouse
              anchors.fill: parent
              hoverEnabled: true
              onEntered: root.selectedIndex = button.index
              onClicked: button.destructive ? root.confirmed() : root.canceled()
            }
          }
        }
      }
    }
  }
}
