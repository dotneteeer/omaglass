// Notification card. Pure presentational — no service, Notification, or
// ListModel references. The popup container drives lifetime; the history
// panel drives static rendering. Both use the same component.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../NotificationLogic.js" as NotificationLogic

BorderSurface {
  id: root

  property string app: ""
  property string appIcon: ""
  property string summary: ""
  property string body: ""
  property string image: ""
  // Nerd Font glyph rendered in the icon slot when no real icon is set.
  // Used by omarchy-notification-send so user-action toasts (`Silenced
  // notifications` etc.) show their bell/lock/etc. glyph without leaking
  // into the summary text.
  property string glyph: ""
  // NotificationUrgency: Low=0, Normal=1, Critical=2 (upstream).
  property int urgency: 1
  property double timestamp: 0
  property int cornerRadius: 0

  // System monospace font injected by the container.
  property string fontFamily: ""

  readonly property bool hovered: hoverTracker.hovered

  signal closeRequested()
  signal cardClicked()
  // Prefer per-notification media/avatar data, then fall back to the app icon.
  // The `check` flag avoids Qt's missing-texture placeholder for unknown names.
  // Candidates in order: per-notification image, the app icon name, then the icon
  // of the app's desktop entry (apps like Claude send no icon or one the theme lacks).
  // A failed load moves on to the next one instead of hiding the slot for good.
  readonly property var iconCandidates: {
    var entry = app ? DesktopEntries.heuristicLookup(app) : null
    if (!entry && app) {
      var apps = DesktopEntries.applications.values
      for (var i = 0; i < apps.length && !entry; i++)
        if (String(apps[i].name).toLowerCase() === app.toLowerCase()) entry = apps[i]
    }
    // `notify-send -i name` arrives as image = "image://icon/name", so it is a name too.
    // Claude attaches its own grainy logo as image data; the themed app icon is cleaner.
    var img = String(app).toLowerCase() === "claude" && image.indexOf("image://icon/") !== 0 ? "" : image
    var names = [img, appIcon, entry ? entry.icon : "", app ? app.toLowerCase() : ""]
    var list = [img.indexOf("image://icon/") === 0 ? "" : img]
    // Every file before any themed lookup: after a theme switch the icon provider
    // hands back a blank image with status Ready, so the fallback never fires.
    for (var n = 0; n < names.length; n++) list.push(indexedIcon(names[n]))
    for (n = 0; n < names.length; n++) list.push(iconSource(names[n]))
    return list.filter(function(v, i) { return v.length > 0 && list.indexOf(v) === i })
  }
  property int iconAttempt: 0
  onIconCandidatesChanged: iconAttempt = 0
  readonly property string smallIconSource: iconCandidates[iconAttempt] || ""
  readonly property bool hasGlyph: glyph.length > 0
  readonly property bool compactGlyph: NotificationLogic.shouldRenderCompactGlyph(glyph, smallIconSource, singleLineToast)
  readonly property bool hasSmallIcon: smallIconSource.length > 0
  readonly property bool summaryStartsWithGlyph: NotificationLogic.summaryStartsWithGlyph(summary)
  readonly property bool singleLineToast: sanitizedBody.length === 0
  readonly property bool collapseRedundantIcon: singleLineToast && !hasGlyph && summaryStartsWithGlyph
  readonly property string sanitizedBody: sanitizeBody(body)
  readonly property string styledBody: NotificationLogic.styledBody(body, app, appIcon)

  // macOS hierarchy: one text color, quieter by alpha instead of darkening
  // (Qt.darker reads wrong on dark themes).
  readonly property color dimColor: Util.alpha(Commons.Color.notifications.text, 0.5)
  readonly property color bodyColor: Util.alpha(Commons.Color.notifications.text, 0.78)
  readonly property color accentColor: urgency === 2 ? Commons.Color.urgent : (urgency === 0 ? dimColor : Commons.Color.notifications.countdown)
  readonly property var cardBorderSpec: Border.surfaceSpec("notifications", "border", Commons.Color.notifications.border, 1)

  function sanitizeBody(s) {
    return NotificationLogic.sanitizeBody(s, app, appIcon)
  }

  // Name -> file map from the notification service (see Service.qml).
  property var iconIndex: ({})
  function indexedIcon(name) {
    // Quickshell hands app icons over as "image://icon/<name>"; look up the bare name.
    var key = String(name || "").replace(/^image:\/\/icon\//, "")
    var path = key ? iconIndex[key] : ""
    return path ? Util.fileUrl(path) : ""
  }

  function iconSource(icon) {
    var value = String(icon || "")
    if (value.length === 0) return ""
    if (value.indexOf("file://") === 0 || value.indexOf("image://") === 0) return value
    if (value.charAt(0) === "/") return Util.fileUrl(value)
    // iconPath(…, true) still hands back a URL for unknown names, which renders
    // Qt's checkerboard placeholder; skip names the icon theme doesn't have.
    return Quickshell.hasThemeIcon(value) ? Quickshell.iconPath(value) : ""
  }

  // Relative time like macOS ("now", "5m"); refreshed while the card exists.
  property double now: Date.now()
  readonly property string ageText: {
    if (timestamp <= 0) return ""
    var m = Math.floor((now - timestamp) / 60000)
    if (m < 1) return "now"
    if (m < 60) return m + "m"
    return Qt.formatTime(new Date(timestamp), "HH:mm")
  }
  Timer { interval: 30000; repeat: true; running: root.visible; onTriggered: root.now = Date.now() }

  implicitWidth: Style.space(360)
  // Add vertical border insets so mainColumn (inset by border on top/left/right)
  // doesn't push content under the bottom edge.
  implicitHeight: mainColumn.implicitHeight + borderTop + borderBottom
  // Larger than the popup radius, like macOS notification banners.
  radius: Style.space(18)
  color: Commons.Color.notifications.background
  borderSpec: cardBorderSpec
  clip: true

  HoverHandler { id: hoverTracker }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onClicked: function(mouse) {
      if (mouse.button === Qt.RightButton) {
        root.closeRequested()
      } else {
        root.cardClicked()
      }
    }
  }

  ColumnLayout {
    id: mainColumn
    // Inset by the card border so the content doesn't paint over the card's
    // outer border.
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.topMargin: root.borderTop
    anchors.leftMargin: root.borderLeft
    anchors.rightMargin: root.borderRight
    spacing: 0

    // Text content.
    RowLayout {
      Layout.fillWidth: true
      Layout.leftMargin: Style.space(14)
      Layout.rightMargin: Style.space(14)
      Layout.topMargin: Style.space(12)
      Layout.bottomMargin: Style.space(12)
      spacing: root.collapseRedundantIcon ? 0 : (root.compactGlyph ? Style.space(8) : Style.space(11))

      Item {
        id: smallIconSlot
        Layout.preferredWidth: visible ? Style.space(32) : 0
        Layout.preferredHeight: visible ? Style.space(32) : 0
        Layout.alignment: Qt.AlignVCenter
        // Hide the slot when the icon failed to resolve (themed-icon name
        // not in the user's icon theme) AND we don't have a glyph fallback
        // — prevents rendering Qt's pink broken-image placeholder.
        visible: !root.collapseRedundantIcon && !root.compactGlyph && (root.hasSmallIcon || root.hasGlyph) && (root.hasGlyph || smallIconImage.status !== Image.Error)

        // Rounded clip so screenshot thumbnails and avatars read as tiles.
        ClippingRectangle {
          anchors.fill: parent
          radius: Style.space(7)
          color: "transparent"
          // Not bound to smallIconImage.visible: that is the child's effective
          // visibility, so one hidden frame hid both for good.
          visible: !root.hasGlyph || smallIconImage.status === Image.Ready

        Image {
          id: smallIconImage
          anchors.fill: parent
          source: root.smallIconSource
          // Fixed decode size: binding it to the slot asked for 0–2 px before layout,
          // the load failed, the slot hid itself and the icon never came back.
          sourceSize.width: Style.space(32) * Screen.devicePixelRatio
          sourceSize.height: Style.space(32) * Screen.devicePixelRatio
          fillMode: Image.PreserveAspectFit
          asynchronous: true
          smooth: true
          onStatusChanged: if (status === Image.Error && root.iconAttempt < root.iconCandidates.length - 1) root.iconAttempt++
        }
        }

        // Glyph fallback (Nerd Font character) when no image icon is
        // available. Used by omarchy-notification-send's `-g` flag.
        Text {
          textFormat: Text.PlainText
          anchors.centerIn: parent
          visible: root.hasGlyph && smallIconImage.status !== Image.Ready
          text: root.glyph
          color: Commons.Color.notifications.text
          font.family: root.fontFamily
          font.pixelSize: Style.space(22)
        }
      }

      Text {
        textFormat: Text.PlainText
        Layout.alignment: Qt.AlignVCenter
        visible: root.compactGlyph
        text: root.glyph
        color: Commons.Color.notifications.text
        font.family: root.fontFamily
        font.pixelSize: Style.font.icon
      }

      ColumnLayout {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        spacing: Style.space(2)

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(8)

        Text {
          // The spec defines the summary as a single line of plain text, so
          // AutoText could only ever promote a hostile string to rich text.
          // The body below is StyledText on purpose — see Service.qml's
          // bodyMarkupSupported — and is stripped in NotificationLogic.
          textFormat: Text.PlainText
          Layout.fillWidth: true
          visible: root.summary.length > 0
          text: root.summary
          font.family: "SF Pro Text"
          color: Commons.Color.notifications.text
          font.pixelSize: Style.space(13)
          font.weight: Font.DemiBold
          wrapMode: Text.WordWrap
          elide: Text.ElideRight
          maximumLineCount: 2
        }

        Text {
          textFormat: Text.PlainText
          Layout.alignment: Qt.AlignTop | Qt.AlignRight
          visible: root.ageText.length > 0 && root.summary.length > 0
          text: root.ageText
          font.family: "SF Pro Text"
          font.pixelSize: Style.space(11)
          color: root.dimColor
        }
        }

        Text {
          Layout.fillWidth: true
          Layout.topMargin: Style.space(1)
          visible: root.sanitizedBody.length > 0
          text: root.styledBody
          textFormat: Text.StyledText
          font.family: "SF Pro Text"
          color: root.bodyColor
          font.pixelSize: Style.space(13)
          lineHeight: 1.1
          wrapMode: Text.WordWrap
          elide: Text.ElideRight
          maximumLineCount: 3
        }
      }
    }
  }

}
