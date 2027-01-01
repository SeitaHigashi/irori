pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.popups
import qs.services
import qs.state

// Center: the elements placed here (default: wallpaper / launcher / clipboard / capture / calendar buttons)
// and the media group (title opens the player), in the user's order (Settings > Islands; bar/Element.qml).
// Always a row, also under Edge islands "Vertical". Peek shows a compact NOW PLAYING.
Island {
  id: root
  readonly property bool media: Media.player !== null && Config.island("Now playing")

  name: "center"
  rowClick: Panels.resolvedRow("center") !== ""   // empty space in the row: center island's row panel
  ownParts: ({ "Now playing": nowPlaying })
  leftPad: compact ? 14 : 3
  rightPad: compact ? 14 : 6
  spacing: 4   // between elements; separators (Settings > Islands) carry their own 6px either side

  // On screen (until fully faded out): feeds the wave; with the full row, also the progress bar.
  Viewer { target: Visualizer; active: root.opacity > 0 }
  Viewer { target: Media; active: root.opacity > 0 && root.media && !root.compact }

  // One Loader per element, in the user's order: a new order rebuilds them, nothing is reparented.
  Repeater {
    model: root.userOrder
    Element {
      required property string modelData
      anchors.verticalCenter: parent?.verticalCenter
      name: modelData
      island: root
    }
  }

  // Media. No hairlines of its own: the user adds separators where they want them.
  Component {
    id: nowPlaying
    Row {
      property bool shown: root.media
      spacing: 10
      Icon {
        code: 0xF075A; font.pixelSize: Theme.iconMd; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter
        // allow-raw: island row item opens the player
        MouseArea { id: noteHit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.panelRequested("media") }
        Halo { area: noteHit; tip: "Player" }
      }
      Label {
        visible: root.compact
        anchors.verticalCenter: parent.verticalCenter
        text: "NOW PLAYING"
        font.pixelSize: Theme.textSm
        font.weight: Font.DemiBold
        font.letterSpacing: 0.66
        color: Theme.dim(0.6)
      }
      Label {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, 200)
        elide: Text.ElideRight
        text: Media.title
        font.weight: Font.Medium
        color: root.popup === "media" ? Theme.accent : Theme.fg
        // allow-raw: island row item opens the player
        MouseArea { id: titleHit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.panelRequested("media") }
        Halo { area: titleHit }
      }
      Label {
        visible: Media.artist !== ""
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, 120)
        elide: Text.ElideRight
        text: Media.artist
        color: Theme.fgDim
        // allow-raw: island row item opens the player
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.panelRequested("media") }
      }
      Rectangle {
        visible: !root.compact
        width: 72; height: 3; radius: 2
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.ink(0.1)
        Rectangle { width: parent.width * Media.progress; height: 3; radius: 2; color: Theme.accent }
        // allow-raw: progress bar in the island row opens the player (taller hit area than the 3px bar)
        MouseArea { anchors.fill: parent; anchors.topMargin: -11; anchors.bottomMargin: -11; cursorShape: Qt.PointingHandCursor; onClicked: root.panelRequested("media") }
      }
      Rectangle {
        visible: !root.compact
        width: 26; height: 26; radius: Theme.radiusSm
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.subtle
        Icon { anchors.centerIn: parent; code: Media.playing ? 0xF03E4 : 0xF040A; font.pixelSize: Theme.iconMd }
        // allow-raw: media button in the island row
        MouseArea { id: playHit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.player.togglePlaying() }
        StateLayer { area: playHit; tip: "Play / Pause" }
      }
      Rectangle {
        visible: !root.compact
        width: 26; height: 26; radius: Theme.radiusSm
        anchors.verticalCenter: parent.verticalCenter
        color: "transparent"
        Icon { anchors.centerIn: parent; code: 0xF04AD; font.pixelSize: Theme.iconMd }
        // allow-raw: media button in the island row
        MouseArea { id: nextHit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.player.next() }
        StateLayer { area: nextHit; tip: "Next" }
      }
    }
  }

  readonly property var userOrder: Config.ordered("center")
}
