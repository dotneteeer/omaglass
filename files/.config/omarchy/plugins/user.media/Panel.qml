import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// user.media: Omarchy's Now Playing (omarchy.media) with its card in a keyboard panel, the
// glass layer every other menu bar panel uses: the stock card is an xdg popup of the bar,
// which hyprglass can't reach, so it stood out as an opaque box. The card follows Control
// Center's Now Playing: cover, title and artist, progress, ⏮ ⏯ ⏭. The MPRIS service stays
// Omarchy's own (loaded below). In the menu bar it is an icon, as macOS's Now Playing item
// (the track shows on hover); {"id": "user.media", "showTitle": true} in bar.layout gives the
// title instead. Clicks: left opens the card; right plays/pauses, middle skips.
Panel {
  id: root
  moduleName: "user.media"
  ipcTarget: "user.media"

  // Omarchy's own MPRIS service, loaded here: the bar hands local plugins no shell services.
  // Without a shell it shows no OSD of its own (the stock service still runs for media keys).
  readonly property var mediaService: service.item
  Loader {
    id: service
    source: "file:///usr/share/omarchy/shell/plugins/services/media/Service.qml"
  }
  readonly property var activePlayer: mediaService ? mediaService.activePlayer : null
  // Players with a track: a browser keeps its MPRIS entry after its last media tab closes.
  readonly property var sourcePlayers: (mediaService ? mediaService.sourcePlayers : [])
    .filter(function(p) { return !!p && !!(p.trackTitle || p.trackArtist) })

  readonly property bool hasMedia: activePlayer !== null && (activePlayer.trackTitle || activePlayer.trackArtist)
  readonly property bool isPlaying: !!activePlayer && !!activePlayer.isPlaying
  readonly property string title: activePlayer ? (activePlayer.trackTitle || "") : ""
  readonly property string artist: activePlayer ? (activePlayer.trackArtist || "") : ""
  readonly property bool acceptsUnderFullscreen: true
  readonly property color fg: bar ? bar.foreground : Commons.Color.foreground
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  property real maxLabelWidth: 180
  readonly property bool showTitle: !!(settings && settings.showTitle)
  readonly property string trackLine: title + (artist ? " · " + artist : "")

  function barPress(button) {
    if (!root.activePlayer) return
    if (button === Qt.MiddleButton) root.action("next")
    else if (button === Qt.RightButton) root.action("playPause")
    else root.toggle()
  }

  function action(name) {
    if (root.mediaService) root.mediaService.runAction(name, false, root.mediaService.playerKey(root.activePlayer))
  }

  function clock(sec) {
    sec = Math.max(0, Math.floor(sec))
    var m = Math.floor(sec / 60), s = sec % 60
    return (m >= 60 ? Math.floor(m / 60) + ":" + String(m % 60).padStart(2, "0") : m) + ":" + String(s).padStart(2, "0")
  }

  // In the bar while music plays, and for a minute after a pause (time to resume from it); a
  // player paused in the background (Amberol after its window closes) leaves the bar then.
  property bool lingering: false
  readonly property bool shown: hasMedia && (isPlaying || lingering || opened)
  onIsPlayingChanged: { lingering = !isPlaying && hasMedia; if (lingering) linger.restart() }
  Timer { id: linger; interval: 60000; onTriggered: root.lingering = false }
  onShownChanged: if (!shown) close()
  visible: shown
  implicitWidth: !shown ? 0 : showTitle ? row.implicitWidth + Style.space(14) : button.implicitWidth
  implicitHeight: bar ? bar.barSize : 0

  // The shell's own icon slot: same size, spacing and press feedback as the icons beside it.
  BarIconButton {
    id: button
    visible: !root.showTitle
    anchors.fill: parent
    bar: root.bar
    text: root.isPlaying ? "󰏤" : "󰐊"
    // A filled triangle reads heavier than the outline icons beside it at the same size.
    iconSize: Math.round(Style.bar.iconSize * 0.85)
    tooltipText: root.opened ? "" : root.trackLine
    onPressed: function(btn) { root.barPress(btn) }
    onWheelMoved: function(delta) { if (root.activePlayer) root.action(delta > 0 ? "previous" : "next") }
  }

  Row {
    id: row
    visible: root.showTitle
    anchors.centerIn: parent
    spacing: Style.space(6)

    Text {
      id: glyph
      textFormat: Text.PlainText
      anchors.verticalCenter: parent.verticalCenter
      text: root.isPlaying ? "󰏤" : "󰐊"
      color: root.bar ? Qt.alpha(root.bar.barForeground, root.isPlaying ? 1 : 0.6) : "white"
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
    }

    // A long title runs as a marquee, macOS style: it rests at the start, then slides left
    // with a copy right behind it, so the item is never blank mid-run.
    Item {
      id: scrollClip
      readonly property real gap: Style.space(28)
      width: Math.min(root.maxLabelWidth, labelText.implicitWidth)
      height: glyph.height
      clip: true
      anchors.verticalCenter: parent.verticalCenter
      visible: root.bar && !root.bar.vertical && root.title !== ""
      // Soft edges while the title is cut, as macOS fades a marquee (no layer otherwise).
      layer.enabled: root.showTitle && labelText.needsScroll
      layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: fadeMask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
      }

      Row {
        id: marquee
        spacing: scrollClip.gap
        anchors.verticalCenter: parent.verticalCenter

        Text {
          id: labelText
          textFormat: Text.PlainText
          text: root.title + (root.artist ? "  ·  " + root.artist : "")
          color: root.bar ? root.bar.barForeground : "white"
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          property bool needsScroll: implicitWidth > root.maxLabelWidth
        }

        Text {
          visible: labelText.needsScroll
          textFormat: Text.PlainText
          text: labelText.text
          color: labelText.color
          font: labelText.font
        }
      }

      // Runs only while playing and the bar is on screen (each frame redraws the bar).
      SequentialAnimation {
        id: scrollAnim
        running: root.showTitle && labelText.needsScroll && root.isPlaying && root.visible && !!root.bar && !root.bar.barHidden && !root.bar.sessionLocked && !root.opened && !root.bar.vertical && !Style.reduceMotion
        onRunningChanged: if (!running) marquee.x = 0
        loops: Animation.Infinite
        PauseAnimation { duration: 2500 }
        NumberAnimation {
          target: marquee
          property: "x"
          from: 0
          to: -(labelText.implicitWidth + scrollClip.gap)
          duration: (labelText.implicitWidth + scrollClip.gap) * 25
          easing.type: Easing.Linear
        }
      }
    }
  }

  // The marquee's fade: the left edge fades only once the text has left its start.
  Item {
    id: fadeMask
    width: scrollClip.width
    height: scrollClip.height
    visible: false
    layer.enabled: root.showTitle && labelText.needsScroll
    readonly property real fade: Style.space(14) / Math.max(1, width)
    property real leftFade: marquee.x < 0 ? fade : 0
    Behavior on leftFade { NumberAnimation { duration: Style.duration(200) } }

    Rectangle {
      anchors.fill: parent
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: fadeMask.leftFade > 0 ? "transparent" : "black" }
        GradientStop { position: Math.max(0.001, fadeMask.leftFade); color: "black" }
        GradientStop { position: 1 - fadeMask.fade; color: "black" }
        GradientStop { position: 1; color: "transparent" }
      }
    }
  }

  MouseArea {
    anchors.fill: parent
    enabled: root.showTitle
    cursorShape: root.activePlayer ? Qt.PointingHandCursor : Qt.ArrowCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: function(mouse) { root.barPress(mouse.button) }
    onWheel: function(wheel) {
      if (!root.activePlayer) return
      root.action(wheel.angleDelta.y > 0 ? "previous" : "next")
    }
  }

  // A transport symbol as Control Center draws it: no plate, dimmed while pressed.
  component Transport: Text {
    id: t
    signal activated()
    property bool active: true
    textFormat: Text.PlainText
    color: root.fg
    opacity: !active ? 0.3 : (tap.pressed ? 0.5 : 1)
    font.family: root.fontFamily
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    width: Style.space(44)
    height: Style.space(36)
    MouseArea {
      id: tap
      anchors.fill: parent
      enabled: t.active
      cursorShape: Qt.PointingHandCursor
      onClicked: t.activated()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: root
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(300))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      implicitHeight: column.implicitHeight
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }
      onActivateRequested: root.action("playPause")
      onMoveRequested: function(dx, dy) {
        if (dx < 0) root.action("previous")
        else if (dx > 0) root.action("next")
      }
      onTextKey: function(t) { if (t === " ") root.action("playPause") }

      Column {
        id: column
        width: parent.width
        spacing: Style.space(12)

        readonly property var player: root.activePlayer
        readonly property real length: player && player.lengthSupported ? player.length : 0
        readonly property real position: player && player.positionSupported ? Math.min(player.position, length) : 0

        // MPRIS position only moves when asked: once a second while the card shows.
        Timer {
          running: root.opened && column.player && column.player.isPlaying
          interval: 1000
          repeat: true
          triggeredOnStart: true
          onTriggered: column.player.positionChanged()
        }

        Item {
          width: parent.width
          height: header.implicitHeight

          Row {
            id: header
            width: parent.width
            spacing: Style.space(12)

            ClippingRectangle {
              width: Style.space(56)
              height: Style.space(56)
              radius: Style.space(10)
              color: Qt.alpha(root.fg, 0.1)

              // Decoded at the drawn size; the card's content loads on first open.
              SizedImage {
                id: art
                anchors.fill: parent
                crop: true
                cache: false
                url: column.player && column.player.trackArtUrl ? column.player.trackArtUrl : ""
                visible: String(url) !== ""
              }

              // No cover at all (or a broken one): a note, as Control Center draws it.
              Text {
                anchors.centerIn: parent
                visible: String(art.url) === "" || art.status === Image.Error
                text: "♪"
                color: Qt.alpha(root.fg, 0.55)
                font.family: root.fontFamily
                font.pixelSize: Style.font.displayLarge
              }
            }

            Column {
              width: parent.width - Style.space(68)
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(2)

              Text {
                textFormat: Text.PlainText
                text: root.title || Commons.I18n.t("media.nothingPlaying")
                color: root.fg
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                width: parent.width
              }

              // Always two lines, so the card keeps its height from track to track.
              Text {
                textFormat: Text.PlainText
                text: root.artist || (column.player ? (column.player.trackAlbum || column.player.identity || "") : "")
                color: Qt.alpha(root.fg, 0.55)
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                elide: Text.ElideRight
                width: parent.width
              }
            }
          }

          // As in Control Center: the cover and title bring up the player.
          MouseArea {
            anchors.fill: parent
            enabled: !!column.player && column.player.canRaise
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: { column.player.raise(); root.close() }
          }
        }

        Column {
          width: parent.width
          spacing: Style.space(3)

          // Control Center's scrubber: a thin capsule in the text colour, no knob; it
          // thickens under the pointer. Click or drag to seek.
          Item {
            id: scrub
            width: parent.width
            height: Style.space(14)
            LayoutMirroring.enabled: false
            readonly property bool canSeek: !!column.player && column.player.canSeek && column.length > 0
            property bool dragging: false
            property real dragValue: 0
            readonly property real shown: dragging ? dragValue : column.position
            readonly property bool hot: canSeek && (seekArea.containsMouse || dragging)

            Rectangle {
              anchors.verticalCenter: parent.verticalCenter
              width: parent.width
              height: scrub.hot ? Style.space(9) : Style.space(5)
              radius: height / 2
              color: Qt.alpha(root.fg, 0.18)
              Behavior on height { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }

              Rectangle {
                height: parent.height
                radius: parent.radius
                width: column.length > 0 && scrub.shown > 0 ? Math.max(height, parent.width * Math.min(1, scrub.shown / column.length)) : 0
                color: Qt.alpha(root.fg, scrub.hot ? 0.95 : 0.7)
              }
            }

            MouseArea {
              id: seekArea
              anchors.fill: parent
              hoverEnabled: true
              enabled: scrub.canSeek
              preventStealing: true
              cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
              function at(x) { return column.length * Math.max(0, Math.min(1, x / width)) }
              onPressed: function(mouse) { scrub.dragValue = at(mouse.x); scrub.dragging = true }
              onPositionChanged: function(mouse) { if (scrub.dragging) scrub.dragValue = at(mouse.x) }
              onReleased: { column.player.position = scrub.dragValue; scrub.dragging = false }
              onCanceled: scrub.dragging = false
            }
          }

          Item {
            width: parent.width
            height: elapsed.implicitHeight
            LayoutMirroring.enabled: false

            Text {
              id: elapsed
              textFormat: Text.PlainText
              text: column.length > 0 ? root.clock(scrub.shown) : "--:--"
              color: Qt.alpha(root.fg, 0.5)
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              font.features: { "tnum": 1 }
            }

            Text {
              anchors.right: parent.right
              textFormat: Text.PlainText
              text: column.length > 0 ? "-" + root.clock(column.length - scrub.shown) : "--:--"
              color: Qt.alpha(root.fg, 0.5)
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              font.features: { "tnum": 1 }
            }
          }
        }

        // Previous, play, next keep their order in every language, as their symbols do.
        Row {
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Style.space(8)
          LayoutMirroring.enabled: false
          LayoutMirroring.childrenInherit: true

          Transport {
            text: "󰒮"
            font.pixelSize: Style.space(20)
            active: !!column.player && column.player.canGoPrevious
            onActivated: root.action("previous")
          }
          Transport {
            text: root.isPlaying ? "󰏤" : "󰐊"
            font.pixelSize: Style.space(26)
            active: !!column.player && (column.player.canTogglePlaying || column.player.canPlay || column.player.canPause)
            onActivated: root.action("playPause")
          }
          Transport {
            text: "󰒭"
            font.pixelSize: Style.space(20)
            active: !!column.player && column.player.canGoNext
            onActivated: root.action("next")
          }
        }

        // Several players (a browser tab and Spotify): pick the one the card controls.
        Column {
          id: sources
          visible: root.sourcePlayers.length > 1
          width: parent.width
          spacing: Style.space(2)

          Rectangle {
            width: parent.width
            height: 1
            color: Qt.alpha(root.fg, 0.12)
          }

          Repeater {
            model: root.sourcePlayers

            Rectangle {
              id: source
              required property var modelData
              readonly property bool selected: !!root.activePlayer && !!modelData
                && root.mediaService.playerKey(root.activePlayer) === root.mediaService.playerKey(modelData)
              width: sources.width
              height: Style.space(34)
              radius: Style.space(8)
              color: selected ? Qt.alpha(root.fg, 0.1) : (hover.containsMouse ? Qt.alpha(root.fg, 0.06) : "transparent")

              Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Style.space(8)
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter

                Text {
                  textFormat: Text.PlainText
                  text: source.modelData ? (source.modelData.identity || source.modelData.desktopEntry || Commons.I18n.t("media.mediaSource")) : ""
                  color: root.fg
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  font.weight: source.selected ? Font.DemiBold : Font.Normal
                  elide: Text.ElideRight
                  width: parent.width
                }
                Text {
                  textFormat: Text.PlainText
                  text: source.modelData ? [source.modelData.trackTitle, source.modelData.trackArtist].filter(function(s) { return !!s }).join(" · ") : ""
                  color: Qt.alpha(root.fg, 0.55)
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                  width: parent.width
                  visible: text !== ""
                }
              }

              MouseArea {
                id: hover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.mediaService.selectPlayer(root.mediaService.playerKey(source.modelData))
              }
            }
          }
        }
      }
    }
  }
}
