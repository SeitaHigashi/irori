import QtQuick
import Quickshell
import qs
import qs.services

// Center: wallpaper button | media (or date + clock). Peek shows a compact NOW PLAYING.
Island {
  id: root
  property bool compact: false
  property bool pickerOpen: false
  signal wallpaperHovered()
  readonly property bool wallpaperHover: wpHover.hovered

  leftPad: compact ? 14 : 3
  rightPad: compact ? 14 : 6
  spacing: 10

  SystemClock { id: clock; precision: SystemClock.Minutes }

  // Wallpaper / theme picker opener (not shown in Peek).
  Rectangle {
    visible: !root.compact
    width: 26; height: 26; radius: 9
    anchors.verticalCenter: parent.verticalCenter
    color: root.pickerOpen ? Theme.accent : Theme.subtle
    Icon { anchors.centerIn: parent; code: 0xF02E9; font.pixelSize: 14; color: root.pickerOpen ? "white" : Theme.fg }
    HoverHandler { id: wpHover; onHoveredChanged: if (hovered) root.wallpaperHovered() }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.wallpaperHovered() }
  }
  Rectangle {
    visible: !root.compact
    width: 1; height: 16
    anchors.verticalCenter: parent.verticalCenter
    color: Qt.rgba(0, 0, 0, 0.12)
  }

  // Media
  Icon { visible: Media.player !== null; code: 0xF075A; font.pixelSize: 14; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
  Label {
    visible: root.compact
    anchors.verticalCenter: parent.verticalCenter
    text: "NOW PLAYING"
    font.pixelSize: 11
    font.weight: Font.DemiBold
    font.letterSpacing: 0.66
    color: Qt.rgba(0, 0, 0, 0.6)
  }
  Label {
    visible: Media.player !== null
    anchors.verticalCenter: parent.verticalCenter
    width: Math.min(implicitWidth, 200)
    elide: Text.ElideRight
    text: Media.title
    font.weight: Font.Medium
  }
  Label {
    visible: Media.player !== null && Media.artist !== ""
    anchors.verticalCenter: parent.verticalCenter
    width: Math.min(implicitWidth, 120)
    elide: Text.ElideRight
    text: Media.artist
    color: Theme.fgDim
  }
  Rectangle {
    visible: Media.player !== null && !root.compact
    width: 72; height: 3; radius: 2
    anchors.verticalCenter: parent.verticalCenter
    color: Qt.rgba(0, 0, 0, 0.1)
    Rectangle { width: parent.width * Media.progress; height: 3; radius: 2; color: Theme.accent }
  }
  Rectangle {
    visible: Media.player !== null && !root.compact
    width: 26; height: 26; radius: 8
    anchors.verticalCenter: parent.verticalCenter
    color: Theme.subtle
    Icon { anchors.centerIn: parent; code: Media.playing ? 0xF03E4 : 0xF040A; font.pixelSize: 14 }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.player.togglePlaying() }
  }
  Rectangle {
    visible: Media.player !== null && !root.compact
    width: 26; height: 26; radius: 8
    anchors.verticalCenter: parent.verticalCenter
    color: "transparent"
    Icon { anchors.centerIn: parent; code: 0xF04AD; font.pixelSize: 14 }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.player.next() }
  }

  // No player: date + clock
  Label {
    visible: Media.player === null
    anchors.verticalCenter: parent.verticalCenter
    leftPadding: 4
    text: Qt.locale("ja_JP").toString(clock.date, "M月d日 (ddd)")
    color: Theme.fgDim
  }
  Label {
    visible: Media.player === null
    anchors.verticalCenter: parent.verticalCenter
    rightPadding: 8
    text: Qt.formatDateTime(clock.date, "HH:mm")
    font.family: Theme.mono
    font.weight: Font.Medium
  }
}
