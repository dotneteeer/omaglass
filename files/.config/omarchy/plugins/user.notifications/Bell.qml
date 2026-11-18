import QtQuick
import qs.Commons
import qs.Ui
import "Link.js" as Link

// Notification history in the bar. Until now it only had a shortcut (Super+Shift+Alt+,),
// and notifications silenced under full-screen video went to history unnoticed.
BarWidget {
  id: root
  moduleName: "omarchy.notifications"

  // This widget belongs to user.notifications, so it may reach its own service.
  // user: under user.bar the shell gives widgets no services, so take the one
  // Service.qml left in Link.js (re-read when it reloads).
  property var service: Link.service
  Timer { interval: 1000; repeat: true; running: !root.service; onTriggered: root.service = Link.service }
  readonly property int missed: service && service.missed !== undefined ? service.missed : 0

  // The shown history counts as this widget's popout: opening it closes another bar panel
  // (audio, network…), and opening one of those closes the history.
  function open() {
    if (root.bar && root.bar.requestPopout) root.bar.requestPopout(root)
    root.service.replayHistory()
  }
  function close() {
    if (root.service && root.service.shownCount > 0) root.service.clearAll("dismissed", false)
    if (root.bar && root.bar.releasePopout) root.bar.releasePopout(root)
  }
  Connections {
    target: root.service
    ignoreUnknownSignals: true
    function onShownCountChanged() {
      if (root.service.shownCount === 0 && root.bar && root.bar.releasePopout) root.bar.releasePopout(root)
    }
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "\u{f009a}"
    slotSize: Style.bar.statusSlot
    // No tooltip over the cards it has just opened.
    tooltipText: root.service && root.service.shownCount > 0 ? "" : (root.missed > 0 ? "Missed notifications: " + root.missed : "Recent notifications")
    onPressed: function(b) {
      if (!root.service) return
      if (b === Qt.RightButton) root.service.setDoNotDisturb(!root.service.doNotDisturb)
      // A second click closes what the first one opened (and any card still showing).
      else if (root.service.shownCount > 0) root.close()
      else root.open()
    }
  }

  // Missed: a small accent dot on the bell's shoulder.
  Rectangle {
    visible: root.missed > 0
    width: Style.space(6); height: width; radius: width / 2
    color: Color.accent
    x: Math.round(parent.width / 2 + Style.space(3))
    y: Math.round(parent.height / 2 - Style.space(8))
  }
}
