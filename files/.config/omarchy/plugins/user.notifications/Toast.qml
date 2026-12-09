// One notification card. Layout.js decides where it goes and the scene animates
// it there; the card owns only what happens inside its own edges.

import QtQuick
import QtQuick.Effects
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

import "Security.js" as Security
import "Delivery.js" as Delivery
import "Store.js" as Store
import "Icons.js" as Icons

Item {
  id: card

  property var row: ({})
  property var place: ({ y: 0, scale: 1, opacity: 1, z: 1, front: true, hidden: false })
  property var scene: null                   // owns the clock; without it the card stands still
  property bool expanded: false
  property bool sole: false                  // the only card on screen
  property bool paused: false
  property bool hovered: false
  property bool selected: false              // the keyboard's card
  property double now: Date.now()
  property real baseWidth: Style.space(380)
  property real minWidth: Style.space(160)
  property real maxWidth: Style.space(560)
  property var actions: []                   // what the sender put on the wire

  // The pointer in the deck's coordinates: the deck owns hover, so cards and
  // their buttons work out what is under it themselves.
  property real hoverX: -1
  property real hoverY: -1
  readonly property real localHoverX: hoverX - x
  readonly property real localHoverY: hoverY - y

  function pointerOver(item) {
    if (!hovered) return false
    var origin = item.mapToItem(card, 0, 0)
    return localHoverX >= origin.x && localHoverX <= origin.x + item.width
        && localHoverY >= origin.y && localHoverY <= origin.y + item.height
  }

  // Nothing while it is fresh, then minutes, then the clock time, then
  // "yesterday", then the day.
  function ago() {
    var t = Number(row.ts || 0) * 1000
    if (!t) return ""
    var s = Math.max(0, (now - t) / 1000)
    if (s < 300) return ""
    if (s < 3600) return I18n.t("notifications.minutesAgo").arg(I18n.formatNumber(Math.round(s / 60)))
    var then = new Date(t)
    var locale = Qt.locale(I18n.formatLocale)
    var sameDay = new Date(now).toDateString() === then.toDateString()
    if (sameDay) return locale.toString(then, "HH:mm")
    var yest = new Date(now - 86400000).toDateString() === then.toDateString()
    if (yest) return I18n.t("notifications.yesterday")
    return locale.toString(then, "ddd")
  }

  // The card's only duration: crossfades inside its own edges.
  readonly property int fade: Style.duration(150)

  signal expired()
  signal activated()
  signal dismissed()
  signal codeCopied(string code)
  signal actionInvoked(string identifier)
  signal execInvoked(int index)
  signal linkOpened()

  readonly property bool critical: row.urgency === 2
  readonly property color dimColor: Qt.alpha(Commons.Color.notifications.text, 0.55)
  readonly property color bodyColor: Qt.alpha(Commons.Color.notifications.text, 0.85)
  readonly property color accentColor: critical ? Commons.Color.urgent
                                               : (row.urgency === 0 ? dimColor : Commons.Color.notifications.countdown)
  readonly property bool hasBody: String(row.body || "").length > 0
  readonly property string ageText: ago()
  readonly property bool redacted: Store.redacted(row)
  // Omarchy's own toasts and bare notify-send calls name no source worth a
  // letter, and a summary that opens with its own glyph already has its mark.
  readonly property bool anonymous: row.app === "omarchy-action" || row.app === "notify-send"
  readonly property bool glyphLed: Delivery.summaryStartsWithGlyph(row.summary)
  readonly property real contentPaddingY: hasBody ? Style.space(10) : Style.space(7)
  // A card behind the front of a collapsed deck is a shape: the cards are
  // translucent, so its text would read through the one in front. The text
  // fades as the deck moves (opening, closing, a card arriving over it or
  // leaving it the front) and jumps with it when a keypress skips the move.
  // It goes out in half the time it comes in, so a card arriving over this one
  // doesn't show both texts at once.
  property real contentOpacity: (leavingNow ? place.textShown === true : (expanded || place.front)) ? 1 : 0
  Behavior on contentOpacity {
    id: contentFade
    enabled: !(card.scene && card.scene.jumping)
    NumberAnimation {
      duration: contentFade.targetValue > 0 ? card.fade : card.fade / 2
      easing.type: Easing.OutCubic
    }
  }

  // The body opens in an open deck, or on hover when nothing else is on
  // screen. Never in a collapsed stack: every card there is drawn at the front
  // one's height, so a tall one would hang out of it.
  readonly property bool bodyOpen: expanded || (hovered && sole)
  readonly property int bodyLines: bodyOpen ? 8 : 2

  // Every code the body carried; two or more have to say which they copy.
  readonly property var foundCodes: {
    var all = String(row.codes || row.code || "").split(" ")
    var out = []
    for (var i = 0; i < all.length; i++) if (all[i]) out.push(all[i])
    return out
  }

  // Buttons an Omarchy sender asked for (--action), as commands the shell runs.
  readonly property var execActions: Security.parseExecActions(row.execActions) || []

  // Every button, in Delivery.deeds' order, with the code labels translated.
  readonly property var allDeeds: {
    var out = Delivery.deeds(row, actions)
    for (var i = 0; i < out.length; i++)
      if (out[i].kind === "code")
        out[i].label = foundCodes.length > 1 ? I18n.t("notifications.copyThisCode").arg(out[i].value)
                                             : I18n.t("notifications.copyCode")
    return out
  }

  // Marks on the headline. Buttons say for themselves that a card can be
  // acted on; a verification code is marked even where they are hidden.
  readonly property var marks: {
    var out = []
    if (String(row.code || "")) out.push("\u{f0306}")
    return out
  }

  function doDeed(deed) {
    var kind = String(deed.kind || "")
    if (kind === "action") { actionInvoked(String(deed.value)); return }
    if (kind === "exec") { execInvoked(Number(deed.value)); return }
    codeCopied(String(deed.value))
    copiedCode = String(deed.value)
    tick.restart()
  }

  // The code last copied, ticked for a moment: copying is silent.
  property string copiedCode: ""
  Timer { id: tick; interval: 1400; onTriggered: card.copiedCode = "" }

  // Pausing holds the remaining time rather than restarting it.
  // An update (replaces_id) rewrites the row in place with a new arrival
  // time, and gets a fresh display period of its own duration. Its picture
  // may be new at the same path, so the image is read again too.
  property real remaining: Number(row.duration || 0)
  readonly property bool ticking: Number(row.duration || 0) > 0 && !paused
  readonly property string arrival: String(row.ts) + ":" + String(row.duration)
  property bool reloading: false
  onArrivalChanged: {
    remaining = Number(row.duration || 0)
    thumb.failed = 0
    reloading = true
    Qt.callLater(function() { card.reloading = false })
  }

  // Coarse: nothing draws the time left, only the expiry needs it.
  Timer {
    interval: 500
    repeat: true
    running: card.ticking && card.remaining > 0
    onTriggered: {
      card.remaining -= interval
      if (card.remaining <= 0) card.expired()
    }
  }

  // Single-line toasts without action buttons hug their text (within
  // [minWidth, maxWidth]); body and button cards keep the standard column.
  // At rest, single-line toasts omit the right-side stamp/close slot so left
  // and right padding stay even, expanding smoothly on hover for the close mark.
  // user.notifications: every card full width, as macOS banners (stock fitted one-line toasts to their words).
  readonly property bool dynamicWidth: false
  readonly property bool rightSideReserved: !dynamicWidth || hovered || ageText.length > 0
  readonly property real naturalWidth: Math.ceil(
    plate.contentLeftInset + plate.contentRightInset
    + Style.space(12) * 2
    + (thumb.visible ? thumb.width + layout.spacing : 0)
    + titleProbe.implicitWidth + 1
    + (titleMarks.visible ? titleMarks.width + Style.space(7) : 0)
    + (rightSideReserved ? rightSide.width + Style.space(8) : 0)
  )
  readonly property real targetWidth: dynamicWidth
      ? Math.min(maxWidth, Math.max(minWidth, naturalWidth))
      : baseWidth
  property real drawnWidth: targetWidth

  width: drawnWidth > 0 ? drawnWidth : targetWidth
  height: body.height

  LayoutMirroring.enabled: Commons.I18n.rightToLeft
  LayoutMirroring.childrenInherit: true

  // ---------------------------------------------------- what the scene reads
  //
  // Summed explicitly rather than taken from the laid-out height minus the
  // action area: that area's height derives from the card's, so subtracting it
  // back out is a binding loop. hasBody, not bodyBox.visible: Item.visible
  // includes ancestors, and an inactive output must not shrink the measurement.
  readonly property real textBlock:
      headline.height + (hasBody ? column.spacing + bodyBox.height : 0)

  // The same block at its two-line height: the icon is centred on this so a
  // body opening on hover does not walk it down the card.
  readonly property real restingBlock:
      headline.height + (hasBody ? column.spacing + bodyBox.restHeight : 0)

  // A block shorter than the mark is centred against it, measured at rest.
  readonly property real textOffset: Math.max(0, (thumb.height - restingBlock) / 2)

  readonly property real fixedHeight: plate.borderTop + plate.borderBottom
      + contentPaddingY * 2 + Math.max(thumb.height, textOffset + textBlock)

  // The height this card's *state* implies, a step function the deck lays out
  // from. Feeding a mid-animation height back into the layout stalls the stack.
  readonly property real targetHeight: fixedHeight + deedArea.wanted

  // The height the scene says it is right now, on the way there.
  property real drawnHeight: targetHeight


  // user.notifications: a leaving card slides off the right edge at full opacity (in a deck:
  // from under the cards closing in, its text gone first, as in stock). The stock
  // rise-and-fade fell under the glass thresholds (blur 0.5, rim 0.12) within two frames,
  // so the card simply vanished.
  readonly property bool leavingNow: place.leaving === true && !place.hidden
  property real exitX: 0
  onLeavingNowChanged: {
    if (leavingNow && !(scene && scene.jumping) && Style.duration(180) > 0) {
      swipeBack.stop(); enterSlide.stop()
      exitSlide.from = exitX   // a swipe hands over where the pointer left the card
      exitSlide.easing.type = exitX > 0 ? Easing.OutQuad : Easing.InQuad
      exitSlide.restart()
    } else if (!leavingNow) { exitSlide.stop(); exitX = 0 }
  }
  NumberAnimation {
    id: exitSlide
    target: card; property: "exitX"; to: card.width + Style.space(48)
    duration: Style.duration(180); easing.type: Easing.InQuad
  }
  // Swipe right to dismiss: the card follows the pointer; past a third of its width it
  // leaves, short of that it comes back.
  DragHandler {
    target: null
    yAxis.enabled: false
    enabled: !card.leavingNow && !card.place.hidden
    // Scene coordinates: the card moves under the pointer, so the handler's own (local)
    // translation would count only half the way.
    onCentroidChanged: if (active) {
      swipeBack.stop()
      card.exitX = Math.max(0, centroid.scenePosition.x - centroid.scenePressPosition.x)
    }
    onActiveChanged: {
      if (active) return
      if (card.exitX > card.width / 3) card.dismissed()
      else if (card.exitX > 0) swipeBack.restart()
    }
  }
  NumberAnimation {
    id: swipeBack
    target: card; property: "exitX"; to: 0
    duration: Style.duration(200); easing.type: Easing.OutCubic
  }
  transform: Translate { x: card.exitX }
  // Arrival: in from the right edge, the same way a swiped card leaves.
  Component.onCompleted: {
    if (scene && scene.arriving === String(row.key) && !scene.jumping && Style.duration(300) > 0) {
      exitX = Math.max(card.width, card.targetWidth) + Style.space(48)  // user: 4.6 renamed cardWidth
      enterSlide.start()
    }
  }
  NumberAnimation {
    id: enterSlide
    target: card; property: "exitX"; to: 0
    duration: Style.duration(320); easing.type: Easing.OutCubic
  }

  y: leavingNow && scene ? place.y + scene.travel : (scene ? scene.at(row.key, "y") : 0)
  z: place.z
  scale: scene ? scene.at(row.key, "scale") : 1
  opacity: place.hidden ? 0 : (leavingNow && exitSlide.running ? (place.fromOpacity !== undefined ? place.fromOpacity : 1) : (scene ? scene.at(row.key, "opacity") : 1))
  transformOrigin: Item.Top

  // `visible` is deliberately unbound: anything derived from layout output
  // (opacity, place.hidden) closes a binding loop through `heights`. A hidden
  // card is at opacity 0 and costs no drawing; `enabled` refuses the pointer.
  enabled: !place.hidden && !place.leaving

  // BorderSurface keeps gradients and per-side border widths; content below is
  // inset by those exact widths.
  BorderSurface {
    id: plate
    width: body.width
    height: body.height
    radius: Style.cornerRadius
    color: Commons.Color.notifications.background
    borderSpec: Border.surfaceSpec("notifications", "border", Commons.Color.notifications.border,
                                   Math.max(1, Style.space(2)))
  }

  // The keyboard's card is tinted with the theme's hover fill, buttons and all.
  Rectangle {
    anchors.fill: plate
    anchors { leftMargin: plate.borderLeft; rightMargin: plate.borderRight
              topMargin: plate.borderTop; bottomMargin: plate.borderBottom }
    visible: card.selected
    color: Style.hoverFillFor(Commons.Color.notifications.text, Commons.Color.accent)
  }

  Item {
    id: body
    width: parent.width
    height: card.drawnHeight
    clip: true

    Row {
      id: layout
      // Top-anchored: centred content would slide up as the card grows.
      // Always measure at targetWidth so cards collapsed behind a wider or
      // narrower front card keep a stable wrapped height across deck motion.
      anchors { left: parent.left; top: parent.top
                leftMargin: plate.contentLeftInset + Style.space(12)
                topMargin: plate.contentTopInset + card.contentPaddingY }
      width: Math.max(1, card.targetWidth
             - plate.contentLeftInset - plate.contentRightInset - Style.space(12) * 2)
      spacing: thumb.compact ? Style.space(8) : Style.space(12)

      // The sender's image, else the icon resolved for its source, else the
      // glyph an Omarchy sender asked for, else the first letter of the source.
      Item {
        id: thumb
        readonly property bool pictured: picture.status === Image.Ready && best !== ""
        readonly property bool glyphed: !pictured && String(card.row.glyph || "").length > 0
        readonly property bool lettered: !pictured && !glyphed && !card.anonymous && !card.glyphLed
        // A one-line toast keeps its glyph at text size beside the line.
        // user.notifications: always the full icon slot, as macOS (stock shrank a one-line
        // toast's glyph to text size).
        readonly property bool compact: false
        readonly property real slot: Style.space(40)
        // A picture (screenshot, cover art) keeps its shape: as wide as its aspect allows
        // (up to 16:9), at the slot's height, instead of a centre crop squeezed into a square.
        readonly property real aspect: picture.implicitHeight > 0 ? picture.implicitWidth / picture.implicitHeight : 1
        readonly property real photoWidth: Math.round(slot * Math.min(1.8, Math.max(0.75, aspect)))
        width: pictured ? (photo ? photoWidth : slot) : lettered ? slot : glyphed ? (compact ? glyphText.implicitWidth : slot) : 0
        height: width > 0 ? (compact ? glyphText.implicitHeight : slot) : 0
        visible: width > 0
        y: Math.max(0, (card.restingBlock - height) / 2)
        opacity: card.contentOpacity

        function entryIcon(icon) {
          var value = String(icon || "")
          if (value.charAt(0) === "/") return Util.fileUrl(value)
          if (!value) return ""
          var library = card.scene && card.scene.shell ? card.scene.shell.appLibrary : null
          var indexed = library && library.iconIndex && Object.prototype.hasOwnProperty.call(library.iconIndex, value)
            ? library.iconIndex[value] : ""
          // User icon sets (Papercraft/Arcade) override Qt's cached themed lookup
          // and carry ?theme= so they redraw live on theme switches.
          if (indexed && library.userIconsPath && indexed.indexOf(library.userIconsPath) === 0)
            return library.iconSource(value)
          var themed = Quickshell.iconPath(value, true)
          if (themed) return themed
          // Qt can keep missing an installed icon; the app library's index
          // refreshes on app changes and keeps these icons available live.
          return indexed ? library.iconSource(value) : ""
        }

        // Only what the sender handed over and what is installed for its source:
        // Quickshell.iconPath answers "" for a missing icon when asked to check,
        // where a bare image://icon/ URL would draw a checkerboard.
        readonly property string sent: /^image:\/\/qsimage\/[0-9]+\/[0-9]+$/.test(String(card.row.image || ""))
                                       ? String(card.row.image) : Security.localImageUrl(card.row.image)

        // Best first: the sender's picture, then the icon theme, then a
        // desktop entry's icon (Icons.candidates has the names). A file that will not load gives way to the next.
        function firstOf(names, look) {
          for (var i = 0; i < names.length; i++) {
            var found = look(names[i])
            if (found) return found
          }
          return ""
        }
        readonly property var sources: {
          var appsRevision = DesktopEntries.applications.values.length
          var want = Icons.candidates(card.row)
          var found = [sent,
            firstOf(want.themed, function(name) { return thumb.entryIcon(name) }),
            firstOf(want.entries, function(name) {
              var entry = DesktopEntries.heuristicLookup(name)
              return entry ? thumb.entryIcon(entry.icon) : ""
            }),
            // user.notifications: macOS gives every banner an icon; a notification with no
            // icon of its own (scripts, apps without one) gets the system one, not a letter.
            !card.glyphLed && !String(card.row.glyph || "")
              ? thumb.entryIcon("preferences-system-notifications") : ""]
          return found.filter(function(url, i) { return url && found.indexOf(url) === i })
        }
        readonly property string sourcesKey: sources.join("\n")
        property int failed: 0
        onSourcesKeyChanged: failed = 0
        readonly property string best: sources[failed] || ""
        readonly property bool photo: best !== "" && best === sent
        readonly property bool mono: !photo && Icons.isSymbolic(best)

        Rectangle {
          anchors.fill: parent
          visible: thumb.lettered
          radius: Style.cornerRadius
          // user.notifications: a critical card is told apart at a glance — a solid plate in
          // the theme's red and a red title (stock tinted the plate too faintly to notice).
          color: card.critical ? Commons.Color.urgent
                               : Style.normalFillFor(Commons.Color.notifications.text, card.accentColor, Commons.Color.urgent)

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: String(card.row.source || card.row.app || "?").substring(0, 1).toUpperCase()
            color: card.critical ? Commons.Color.background : card.dimColor
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            font.weight: Font.DemiBold
          }
        }

        Text {
          id: glyphText
          textFormat: Text.PlainText
          anchors.centerIn: parent
          visible: thumb.glyphed
          text: String(card.row.glyph || "")
          color: Commons.Color.notifications.text
          font.family: Delivery.omarchyGlyph(card.row.glyph) ? "omarchy" : Style.font.family
          font.pixelSize: (thumb.compact ? Style.font.icon : Style.font.displayLarge)
        }

        Image {
          id: picture
          anchors.fill: parent
          visible: thumb.pictured
          source: card.reloading ? "" : thumb.best
          onStatusChanged: if (status === Image.Error && thumb.failed < thumb.sources.length) thumb.failed += 1
          // A photo fills its square; an app icon keeps its own shape.
          fillMode: thumb.photo ? Image.PreserveAspectCrop : Image.PreserveAspectFit
          // Constant, so the slot resizing never reloads the image.
          // Decoded at twice the slot and scaled down smoothly: a 40px decode of a full-screen
          // shot came out blocky.
          // A square for an app icon: the theme's icon provider centres the icon on the canvas
          // it is asked for, and a 16:9 one shrank it to half the slot.
          sourceSize.width: thumb.slot * (thumb.photo ? 1.8 : 1) * 2 * Screen.devicePixelRatio
          sourceSize.height: thumb.slot * 2 * Screen.devicePixelRatio
          smooth: true
          mipmap: true
          asynchronous: true
          // A sender may write each picture to the same path (cover art, say).
          cache: !(thumb.photo && thumb.best.indexOf("file:") === 0)
          // A one-colour icon is brightened to a silhouette and tinted with the
          // theme's text colour, keeping its anti-aliased edge. A photo is
          // rounded like the card, only when the theme rounds at all.
          readonly property bool rounded: thumb.photo && Style.cornerRadius > 0
          opacity: thumb.mono ? 0.85 : 1
          layer.enabled: visible && (thumb.mono || rounded)
          layer.smooth: true
          layer.effect: MultiEffect {
            maskEnabled: picture.rounded
            // Anti-aliased mask edge.
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
            maskSource: mask
            brightness: thumb.mono ? 1.0 : 0.0
            colorization: thumb.mono ? 1.0 : 0.0
            colorizationColor: Commons.Color.notifications.text
          }
        }

        Rectangle {
          id: mask
          anchors.fill: parent
          visible: false
          layer.enabled: true
          layer.smooth: true
          // A thumbnail gets a small radius; the card's 18px turned a 40px picture into a blob.
          radius: Math.min(Style.cornerRadius, Style.space(8))
          color: "black"
        }
      }

      Column {
        id: column
        y: card.textOffset
        width: layout.width - (thumb.visible ? thumb.width + layout.spacing : 0)
        spacing: Style.space(3)

        // Title, marks, and when it arrived.
        Item {
          id: headline
          width: parent.width
          height: Math.max(title.implicitHeight, rightSide.height)
          opacity: card.contentOpacity

          Text {
            textFormat: Text.PlainText
            id: title
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(1, parent.width
                   - (card.rightSideReserved ? rightSide.width + Style.space(8) : 0)
                   - (titleMarks.visible ? titleMarks.width + Style.space(7) : 0))
            text: card.redacted ? I18n.t("notifications.redactedSummary") : String(card.row.summary || "")
            color: card.critical ? Commons.Color.urgent : Commons.Color.notifications.text
            font.family: "Liberation Sans"
            font.pixelSize: Style.font.title
            font.bold: true
            // user.notifications: one line, cut with an ellipsis, as macOS (stock wrapped to 3).
            wrapMode: Text.Wrap
            maximumLineCount: card.bodyOpen ? 8 : 1
            elide: Text.ElideRight
          }

          // Unwrapped measure of the headline so a single-line card can size
          // itself to its words without feeding back into title.width. Text
          // (not TextMetrics) shapes fallback glyphs like Nerd Font arrows at
          // their real advance.
          Text {
            id: titleProbe
            visible: false
            textFormat: Text.PlainText
            text: title.text
            font: title.font
          }

          Row {
            id: titleMarks
            visible: card.marks.length > 0
            anchors.verticalCenter: title.verticalCenter
            // Placed by arithmetic, so it follows a right-to-left card itself.
            readonly property real titleInk: Math.min(title.implicitWidth, title.width)
            x: card.LayoutMirroring.enabled
               ? title.x + title.width - titleInk - Style.space(7) - width
               : title.x + titleInk + Style.space(7)
            spacing: Style.space(5)

            Repeater {
              model: card.marks
              Text {
                textFormat: Text.PlainText
                required property var modelData
                text: modelData
                color: Commons.Color.notifications.text
                opacity: 0.9
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }
            }
          }

          Row {
            id: rightSide
            anchors.right: parent.right
            anchors.verticalCenter: title.verticalCenter
            spacing: Style.space(5)

            // The time and the hover close mark share one square and
            // crossfade, so nothing in the headline moves.
            Item {
              width: Math.max(stamp.implicitWidth, shut.implicitWidth)
              height: Math.max(stamp.implicitHeight, shut.implicitHeight)
              anchors.verticalCenter: parent.verticalCenter

              Text {
                textFormat: Text.PlainText
                id: stamp
                anchors.centerIn: parent
                text: card.ageText
                color: card.dimColor
                opacity: card.hovered ? 0 : 1
                visible: opacity > 0.01
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                Behavior on opacity { NumberAnimation { duration: card.fade; easing.type: Easing.InOutQuad } }
              }

              Item {
                id: shut
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: closeMark.implicitWidth + Style.space(6)
                implicitHeight: closeMark.implicitHeight
                enabled: card.hovered
                opacity: card.hovered ? 1 : 0
                visible: opacity > 0.01
                readonly property bool hot: card.pointerOver(shut)
                Behavior on opacity { NumberAnimation { duration: card.fade; easing.type: Easing.InOutQuad } }

                // Round hover plate behind the mark, like the titlebar buttons.
                Rectangle {
                  anchors.centerIn: parent
                  width: Math.max(closeMark.implicitWidth, closeMark.implicitHeight) + Style.space(6)
                  height: width
                  radius: width / 2
                  readonly property color ink: Commons.Color.notifications.text
                  color: Qt.rgba(ink.r, ink.g, ink.b, shut.hot ? 0.12 : 0)
                  Behavior on color { ColorAnimation { duration: card.fade } }
                }

                Text {
                  id: closeMark
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: "✕"
                  color: shut.hot ? Commons.Color.notifications.text : card.dimColor
                  font.pixelSize: Math.round(Style.font.caption * 1.44)
                }

                MouseArea {
                  anchors.fill: parent
                  anchors.margins: -Style.space(3)
                  cursorShape: Qt.PointingHandCursor
                  onClicked: card.dismissed()
                }
              }
            }
          }
        }

        FontMetrics {
          id: metrics
          font.family: "Liberation Sans"
          font.pixelSize: Style.font.title
        }

        // StyledText, not RichText: it covers the tags Markup lets through,
        // keeps links clickable, and can still end a long body in an ellipsis.
        Text {
          id: bodyBox
          width: parent.width
          // The closed height, read only by the icon so it does not move.
          readonly property real restHeight: Math.ceil(Math.max(1, metrics.height) * Math.min(2, lineCount))
          visible: card.hasBody
          opacity: card.contentOpacity

          textFormat: Text.StyledText
          text: card.redacted ? I18n.t("notifications.redactedBody") : String(card.row.bodyRich || "")
          color: card.bodyColor
          linkColor: Commons.Color.notifications.countdown
          font.family: "Liberation Sans"
          font.pixelSize: Style.font.title
          wrapMode: Text.Wrap
          maximumLineCount: card.bodyLines
          elide: Text.ElideRight
          // Second gate: Markup already drops anchors it will not vouch for.
          onLinkActivated: function(url) { card.linkOpened(); Security.openExternalUrl(url) }
        }
      }
    }

    // The buttons, as a bar along the card's bottom edge: a hairline above,
    // equal segments split by hairlines, three to a line, and a short last line
    // stretched across. Drawn in the card because the surface is clipped. In
    // an open deck only the card under the pointer, or the keyboard, has them;
    // otherwise the front card of each deck does.
    Item {
      id: deedArea
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                leftMargin: plate.borderLeft; rightMargin: plate.borderRight
                bottomMargin: plate.borderBottom }

      // user.notifications: as macOS, the buttons come with the pointer (or the keyboard) and
      // go with it; a card at rest shows only its text.
      readonly property bool shown: card.allDeeds.length > 0 && (card.hovered || card.selected)
      readonly property int columns: Math.max(1, Math.min(3, card.allDeeds.length))
      readonly property int rows: Math.ceil(card.allDeeds.length / columns)
      readonly property real rule: 1
      readonly property color ruleColor: Qt.rgba(card.dimColor.r, card.dimColor.g, card.dimColor.b, 0.35)
      readonly property real segmentHeight: Style.spacing.controlHeight + Style.space(6)
      readonly property real barHeight: rows * (rule + segmentHeight)
      // What the state asks for; the drawn height is whatever slack the
      // scene has given the card so far.
      readonly property real wanted: shown ? barHeight : 0
      height: Math.max(0, card.drawnHeight - card.fixedHeight)
      visible: height > 0
      clip: true

      Item {
        id: deedRow
        anchors.bottom: parent.bottom
        width: parent.width
        height: deedArea.barHeight
        opacity: deedArea.shown ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: card.fade; easing.type: Easing.InOutQuad } }

        Repeater {
          model: card.allDeeds
          DeedButton {
            required property var modelData
            required property int index
            readonly property int line: Math.floor(index / deedArea.columns)
            readonly property int slot: index % deedArea.columns
            readonly property int perLine: line < deedArea.rows - 1 ? deedArea.columns
                                           : card.allDeeds.length - line * deedArea.columns
            // Where the segment starts in reading order; the first action
            // sits on the right in a right-to-left language.
            readonly property real start: Math.round(slot * deedRow.width / perLine)
            deed: modelData
            toast: card
            hint: card.selected && index < 9 ? String(index + 1) : ""
            rule: deedArea.rule
            ruleColor: deedArea.ruleColor
            leftRule: slot > 0
            readonly property real innerRadius: Math.max(0, Style.cornerRadius - plate.borderBottom)
            bottomLeftRadius: line === deedArea.rows - 1 && slot === 0 ? innerRadius : 0
            bottomRightRadius: line === deedArea.rows - 1 && slot === perLine - 1 ? innerRadius : 0
            width: Math.round((slot + 1) * deedRow.width / perLine) - start
            x: card.LayoutMirroring.enabled ? deedRow.width - start - width : start
            y: line * (deedArea.rule + deedArea.segmentHeight)
            height: deedArea.rule + deedArea.segmentHeight
          }
        }
      }
    }

    // Under the content (z: -1) so buttons get their clicks first; anything
    // that does not accept a click falls through to here.
    MouseArea {
      anchors.fill: parent
      z: -1
      // Not hoverEnabled: a card taking hover would starve the deck's region.
      hoverEnabled: false
      acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
      cursorShape: Qt.PointingHandCursor

      onClicked: function(mouse) {
        if (mouse.button === Qt.LeftButton) card.activated()
        else card.dismissed()
      }
    }
  }
}
