pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.services

// Center: the elements placed here (default: wallpaper / launcher / clipboard / capture / calendar buttons)
// and the media group (title opens the player), in the user's order (Settings > Islands; bar/Element.qml).
// Always a row, also under Edge islands "Vertical". Peek shows a compact NOW PLAYING.
Island {
  id: root
  readonly property bool media: Media.player !== null && Config.island("Now playing")

  name: "center"
  ownParts: ({ "Now playing": nowPlaying })
  leftPad: compact ? 14 : 3
  rightPad: compact ? 14 : 6
  spacing: 4   // between buttons; the media group pads itself to 10 around its hairlines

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

  // Media. Hairlines set it off from the buttons on whichever sides have one.
  Component {
    id: nowPlaying
    Row {
      property bool shown: root.media
      spacing: 10
      leftPadding: sepL.visible ? 6 : 0
      rightPadding: sepR.visible ? 6 : 0
      Rectangle {
        id: sepL
        visible: !root.compact && root.shownBefore(true)
        width: 1; height: 16
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.ink(0.12)
      }
      Icon { code: 0xF075A; font.pixelSize: Theme.iconMd; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
      Label {
        visible: root.compact
        anchors.verticalCenter: parent.verticalCenter
        text: "NOW PLAYING"
        font.pixelSize: Theme.textSm
        font.weight: Font.DemiBold
        font.letterSpacing: 0.66
        color: Theme.ink(0.6)
      }
      Label {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, 200)
        elide: Text.ElideRight
        text: Media.title
        font.weight: Font.Medium
        color: root.popup === "media" ? Theme.accent : Theme.fg
        // allow-raw: track title in the island row opens the player
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.panelRequested("media") }
      }
      Label {
        visible: Media.artist !== ""
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, 120)
        elide: Text.ElideRight
        text: Media.artist
        color: Theme.fgDim
      }
      Rectangle {
        visible: !root.compact
        width: 72; height: 3; radius: 2
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.ink(0.1)
        Rectangle { width: parent.width * Media.progress; height: 3; radius: 2; color: Theme.accent }
      }
      Rectangle {
        visible: !root.compact
        width: 26; height: 26; radius: 8
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.subtle
        Icon { anchors.centerIn: parent; code: Media.playing ? 0xF03E4 : 0xF040A; font.pixelSize: Theme.iconMd }
        // allow-raw: media button in the island row
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.player.togglePlaying() }
      }
      Rectangle {
        visible: !root.compact
        width: 26; height: 26; radius: 8
        anchors.verticalCenter: parent.verticalCenter
        color: "transparent"
        Icon { anchors.centerIn: parent; code: 0xF04AD; font.pixelSize: Theme.iconMd }
        // allow-raw: media button in the island row
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.player.next() }
      }
      Rectangle {
        id: sepR
        visible: !root.compact && root.shownBefore(false)
        width: 1; height: 16
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.ink(0.12)
      }
    }
  }

  readonly property var userOrder: Config.ordered("center")
  // Hairlines: is a shown element before (or after) the media group? Read from the row's visible
  // children, so moved-in indicators that hide themselves (no Bluetooth, no tray items) count right.
  function shownBefore(before) {
    const kids = Array.from(root.contentRow.visibleChildren).filter(c => c.name !== undefined && c.name !== "");
    const at = kids.findIndex(c => c.name === "Now playing");
    return at >= 0 && (before ? at > 0 : at < kids.length - 1);
  }
}
