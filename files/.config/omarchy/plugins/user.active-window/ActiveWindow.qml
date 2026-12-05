import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "omarchy.active-window"


  readonly property var toplevel: ToplevelManager.activeToplevel
  readonly property string fullTitle: toplevel ? (toplevel.title || toplevel.appId || "") : ""
  // App name from the .desktop entry (e.g. "Google Chrome"), falls back to window title.
  // PWA windows have appId "chrome-<host>_<path with / as _>-<profile>"; match the launcher by its URL.
  function pwaEntry(appId) {
    const m = /^chrome-(.+?)-[^-]+$/.exec(appId)
    if (!m) return null
    let hostOnly = null
    for (const e of DesktopEntries.applications.values) {
      const u = /omarchy-launch-webapp\s+"?https?:\/\/([^\/"\s?#]+)([^"\s?#]*)/.exec(e.execString || "")
      if (!u) continue
      const key = u[1] + "_" + (u[2] || "/").replace(/\//g, "_")
      if (key === m[1]) return e
      if (!hostOnly && m[1].startsWith(u[1] + "_")) hostOnly = e
    }
    return hostOnly
  }
  readonly property var desktopEntry: toplevel && toplevel.appId ? (pwaEntry(toplevel.appId) || DesktopEntries.heuristicLookup(toplevel.appId)) : null
  readonly property var nameOverrides: ({ "org.omarchy.agent": "Claude Code" })
  // Never show the window title: .desktop name, else override, else capitalised last appId segment.
  readonly property string appTitle: {
    if (!toplevel) return ""
    if (desktopEntry && desktopEntry.name) return desktopEntry.name
    const id = toplevel.appId || ""
    if (nameOverrides[id]) return nameOverrides[id]
    const last = id.split(".").pop()
    return last ? last.charAt(0).toUpperCase() + last.slice(1) : fullTitle
  }
  // A file dialog from the desktop portal is its own window ("Portal"); it belongs to the
  // app that asked for it, so the bar keeps that app's name.
  function isPortal() { return /^xdg-desktop-portal/.test(toplevel ? (toplevel.appId || "") : "") }
  property string ownerTitle: ""
  onAppTitleChanged: if (appTitle && !isPortal()) ownerTitle = appTitle
  readonly property string title: appTitle && ownerTitle && isPortal() ? ownerTitle : appTitle
  // On a floating workspace the window's own titlebar names the app, so the bar
  // leaves it out. Titlebars follow the omarchy-floating-workspace tag; Hyprland
  // sends no tag event, but the mode floats or tiles the window right after tagging.
  // Hyprland.activeToplevel stays null here; find the Hyprland window behind the Wayland one.
  readonly property var hyprToplevel: {
    var all = Hyprland.toplevels.values
    for (var i = 0; i < all.length; i++) if (toplevel && all[i].wayland === toplevel) return all[i]
    return null
  }
  readonly property var ipcTags: hyprToplevel && hyprToplevel.lastIpcObject ? (hyprToplevel.lastIpcObject.tags || []) : []
  readonly property bool titlebarShown: ipcTags.some(function(t) { return String(t).replace(/\*$/, "") === "omarchy-floating-workspace" })
  function checkTitlebar() { Hyprland.refreshToplevels() }
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var n = event ? String(event.name) : ""
      if (["activewindowv2", "changefloatingmode", "movewindowv2", "workspacev2", "closewindow", "openwindow", "configreloaded", "fullscreen"].indexOf(n) !== -1)
        Qt.callLater(root.checkTitlebar)
    }
  }
  Component.onCompleted: checkTitlebar()
  readonly property int maxLabelWidth: Number(setting("maxWidth", 280))
  readonly property bool tooltipHovered: visible && opacity > 0 && mouseArea.containsMouse

  // The width comes from nothing the bar's layout feeds back into (binding loop on
  // implicitWidth): not `visible`, which also follows the parent, and not the label's own
  // implicitWidth, which an eliding Text recomputes from the width it is given.
  readonly property bool wanted: title !== "" && !vertical && !titlebarShown
  visible: wanted
  TextMetrics { id: labelMetrics; text: root.title; font: labelText.font }
  implicitWidth: wanted ? Math.min(maxLabelWidth, Math.ceil(labelMetrics.advanceWidth) + 1) + Style.spacing.controlPaddingX * 2 : 0
  implicitHeight: barSize

  Behavior on implicitWidth {
    NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic }
  }

  Item {
    anchors.fill: parent
    anchors.leftMargin: Style.space(8)
    anchors.rightMargin: Style.space(8)
    clip: true

    Text {
      id: labelText
      textFormat: Text.PlainText
      anchors.verticalCenter: parent.verticalCenter
      anchors.left: parent.left
      width: parent.width
      text: root.title
      color: root.bar ? root.bar.barForeground : Color.foreground
      font.family: root.bar ? root.bar.fontFamily : Style.font.family
      font.pixelSize: Style.font.body
      font.weight: Font.Bold
      elide: Text.ElideRight
      opacity: 0.85
    }
  }

  MouseArea {
    id: mouseArea
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor

    onClicked: function(mouse) {
      if (!root.toplevel) return
      if (mouse.button === Qt.MiddleButton) {
        root.toplevel.close()
      } else if (mouse.button === Qt.RightButton) {
        root.toplevel.close()
      } else {
        root.toplevel.activate()
      }
    }
    onEntered: if (root.bar) root.bar.showTooltip(root, root.fullTitle)
    onExited: if (root.bar) root.bar.hideTooltip(root)
  }
}
