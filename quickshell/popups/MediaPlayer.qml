pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import Quickshell.Services.Mpris
import qs
import qs.bar
import qs.services

// Opened by clicking the track title in the center island: artwork, seek bar, transport,
// and a player switcher when more than one MPRIS player is around.
// ponytail: artwork loads straight from trackArtUrl (Qt fetches http too); cache it under
// ~/.cache/qs-art/ if some player hands out URLs Image can't load.
Popup {
  id: root
  readonly property var p: Media.player
  readonly property bool multi: Media.players.length > 1
  readonly property real artSize: Math.max(120, Math.min(220, root.height - 2 * root.pad - 38 - 24 - 52 - (multi ? 1 + 32 : 0) - spacing * (multi ? 5 : 3)))
  sizeKey: "media"
  Viewer { target: Media; active: root.open }
  spacing: 14

  component Btn: Rectangle {
    property int code
    property int size: 32
    property bool on: false
    property alias tip: layer.tip
    signal clicked()
    width: size; height: size; radius: size / 4
    color: on ? Theme.accentContainer : "transparent"
    Icon { anchors.centerIn: parent; code: parent.code; font.pixelSize: parent.size > 32 ? Theme.iconXl : Theme.iconMd }
    // allow-raw: local Btn: square icon button with accent-container state
    MouseArea { id: hit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    StateLayer { id: layer; area: hit }
  }

  ClippingRectangle {
    anchors.horizontalCenter: parent.horizontalCenter
    width: root.artSize; height: root.artSize; radius: Theme.radiusLg
    color: Theme.subtle
    Icon { anchors.centerIn: parent; visible: art.status !== Image.Ready; code: 0xF075A; font.pixelSize: Theme.iconHero; color: Theme.fgDim }
    Image {
      id: art
      anchors.fill: parent
      source: root.p?.trackArtUrl ?? ""
      sourceSize: Qt.size(root.artSize * 2, root.artSize * 2)
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
    }
  }

  Column {
    width: parent.width
    spacing: 3
    Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: Media.title || "Nothing playing"; font.pixelSize: Theme.textXl; font.weight: Font.DemiBold }
    Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: Media.artist; font.pixelSize: Theme.textLg; color: Theme.dim(0.6) }
  }

  Column {
    width: parent.width
    spacing: 6
    Rectangle {
      width: parent.width; height: 4; radius: 2
      color: Theme.ink(0.1)
      Rectangle { width: parent.width * Media.progress; height: 4; radius: 2; color: Theme.accent }
      // allow-raw: seek bar, press and drag
      MouseArea {
        anchors.fill: parent
        anchors.margins: -6   // easier to hit than 4px
        enabled: root.p?.canSeek ?? false
        readonly property bool noClick: true
        function step(d) { root.p.position = Math.max(0, Math.min(root.p.length, root.p.position + 5 * d)); return false; }
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => root.p.position = Math.max(0, Math.min(1, (mouse.x - 6) / (width - 12))) * root.p.length
      }
    }
    Item {
      width: parent.width; height: 14
      Label { text: Media.time(root.p?.position ?? 0); font.family: Theme.mono; font.pixelSize: Theme.textSm; color: Theme.dim(0.6) }
      Label { anchors.right: parent.right; text: Media.time(root.p?.length ?? 0); font.family: Theme.mono; font.pixelSize: Theme.textSm; color: Theme.dim(0.6) }
    }
  }

  Row {
    anchors.horizontalCenter: parent.horizontalCenter
    spacing: 14
    Btn {
      anchors.verticalCenter: parent.verticalCenter
      code: 0xF049D
      tip: "Shuffle"
      on: root.p?.shuffle ?? false
      opacity: root.p?.shuffleSupported ? 1 : 0.4
      onClicked: if (root.p?.shuffleSupported) root.p.shuffle = !root.p.shuffle
    }
    Btn { anchors.verticalCenter: parent.verticalCenter; size: 40; code: 0xF04AE; tip: "Previous"; onClicked: root.p?.previous() }
    Rectangle {
      width: 52; height: 52; radius: 26
      color: Theme.accent
      Icon { anchors.centerIn: parent; code: Media.playing ? 0xF03E4 : 0xF040A; font.pixelSize: Theme.iconXl; color: Theme.onAccent }
      // allow-raw: round play / pause button
      MouseArea { id: hit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.p?.togglePlaying() }
      StateLayer { area: hit; accent: true; tip: "Play / Pause" }
    }
    Btn { anchors.verticalCenter: parent.verticalCenter; size: 40; code: 0xF04AD; tip: "Next"; onClicked: root.p?.next() }
    Btn {
      anchors.verticalCenter: parent.verticalCenter
      readonly property int loop: root.p?.loopState ?? MprisLoopState.None
      tip: "Repeat"
      code: loop === MprisLoopState.Track ? 0xF0458 : 0xF0456
      on: loop !== MprisLoopState.None
      opacity: root.p?.loopSupported ? 1 : 0.4
      // None -> Playlist -> Track -> None
      onClicked: if (root.p?.loopSupported) root.p.loopState = loop === MprisLoopState.None ? MprisLoopState.Playlist
        : loop === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
    }
  }

  Divider { visible: root.multi }
  Item {
    visible: root.multi
    width: parent.width
    height: 32
    Label { anchors.verticalCenter: parent.verticalCenter; text: "Playing on"; font.pixelSize: Theme.textMd; color: Theme.dim(0.6) }
    Rectangle {
      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
      width: seg.implicitWidth + 6; height: 32; radius: Theme.radiusMd
      color: Theme.ink(0.05)
      Row {
        id: seg
        x: 3; y: 3
        spacing: 4
        Repeater {
          model: Media.players
          Rectangle {
            required property var modelData
            readonly property bool on: modelData === root.p
            width: name.implicitWidth + 20; height: 26; radius: Theme.radiusSm
            color: on ? Theme.card : "transparent"
            border.color: on ? Theme.ink(0.12) : "transparent"
            Label { id: name; anchors.centerIn: parent; text: parent.modelData.identity || "Player"; font.pixelSize: Theme.textSm; color: parent.on ? Theme.fg : Theme.dim(0.6) }
            // allow-raw: player chip; no shared chip yet
            MouseArea { id: chipHit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.pinned = parent.modelData }
            StateLayer { area: chipHit }
          }
        }
      }
    }
  }
}
