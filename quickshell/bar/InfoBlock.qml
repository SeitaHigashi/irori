pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.services

// Center: wallpaper / launcher / clipboard / capture / calendar buttons | media (title opens the player),
// in the user's order (Settings > Islands). Peek shows a compact NOW PLAYING.
Island {
  id: root
  property bool compact: false
  property string popup: ""   // Bar.popup, to light up the matching button
  signal wallpaperHovered()
  signal launcherClicked()
  signal calendarClicked()
  signal clipboardClicked()
  signal captureClicked()
  signal mediaClicked()
  readonly property bool wallpaperHover: wpHover.hovered
  readonly property bool media: Media.player !== null && Config.island("Now playing")

  leftPad: compact ? 14 : 3
  rightPad: compact ? 14 : 6
  spacing: 4   // between buttons; the media group pads itself to 10 around its hairlines

  SystemClock { id: clock; precision: SystemClock.Minutes }

  component Btn: Rectangle {
    id: btn
    property bool on: false
    property int code
    property string text: ""
    signal clicked()
    width: text ? lbl.implicitWidth + 30 : 26
    height: 26
    radius: 9
    anchors.verticalCenter: parent.verticalCenter
    color: on ? Theme.accent : Theme.subtle
    Row {
      anchors.centerIn: parent
      spacing: 6
      Icon { code: btn.code; font.pixelSize: btn.text ? 13 : 14; color: btn.on ? "white" : Theme.fg; anchors.verticalCenter: parent.verticalCenter }
      Label { id: lbl; visible: !!text; text: btn.text; font.pixelSize: 12; font.weight: Font.Medium; color: btn.on ? "white" : Theme.fg; anchors.verticalCenter: parent.verticalCenter }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
  }

  // Openers (not shown in Peek) and the media group, each an item of its own so Settings > Islands
  // can reorder them. Wallpaper opens on hover, the others on click.
  Btn {
    objectName: "Wallpaper button"
    visible: !root.compact && Config.island("Wallpaper button")
    code: 0xF02E9
    on: root.popup === "picker"
    onClicked: root.wallpaperHovered()
    HoverHandler { id: wpHover; onHoveredChanged: if (hovered) root.wallpaperHovered() }
  }
  Btn { objectName: "Launcher button"; visible: !root.compact && Config.island("Launcher button"); code: 0xF0349; on: root.popup === "launcher"; onClicked: root.launcherClicked() }
  Btn { objectName: "Clipboard button"; visible: !root.compact && Config.island("Clipboard button"); code: 0xF014C; on: root.popup === "clipboard"; onClicked: root.clipboardClicked() }
  Btn { objectName: "Capture button"; visible: !root.compact && Config.island("Capture button"); code: 0xF0100; on: root.popup === "capture"; onClicked: root.captureClicked() }
  Btn {
    objectName: "Date and calendar"
    visible: !root.compact && Config.island("Date and calendar")
    code: 0xF00F0
    text: Qt.locale("en_US").toString(clock.date, "ddd M/d")
    on: root.popup === "calendar"
    onClicked: root.calendarClicked()
  }

  // Media. Hairlines set it off from the buttons on whichever sides have one.
  Row {
    id: mediaRow
    objectName: "Now playing"
    visible: root.media
    anchors.verticalCenter: parent.verticalCenter
    spacing: 10
    leftPadding: sepL.visible ? 6 : 0
    rightPadding: sepR.visible ? 6 : 0
    Rectangle {
      id: sepL
      visible: !root.compact && root.shown.indexOf("Now playing") > 0
      width: 1; height: 16
      anchors.verticalCenter: parent.verticalCenter
      color: Qt.rgba(0, 0, 0, 0.12)
    }
    Icon { code: 0xF075A; font.pixelSize: 14; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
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
      anchors.verticalCenter: parent.verticalCenter
      width: Math.min(implicitWidth, 200)
      elide: Text.ElideRight
      text: Media.title
      font.weight: Font.Medium
      color: root.popup === "media" ? Theme.accent : Theme.fg
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.mediaClicked() }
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
      color: Qt.rgba(0, 0, 0, 0.1)
      Rectangle { width: parent.width * Media.progress; height: 3; radius: 2; color: Theme.accent }
    }
    Rectangle {
      visible: !root.compact
      width: 26; height: 26; radius: 8
      anchors.verticalCenter: parent.verticalCenter
      color: Theme.subtle
      Icon { anchors.centerIn: parent; code: Media.playing ? 0xF03E4 : 0xF040A; font.pixelSize: 14 }
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.player.togglePlaying() }
    }
    Rectangle {
      visible: !root.compact
      width: 26; height: 26; radius: 8
      anchors.verticalCenter: parent.verticalCenter
      color: "transparent"
      Icon { anchors.centerIn: parent; code: 0xF04AD; font.pixelSize: 14 }
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.player.next() }
    }
    Rectangle {
      id: sepR
      readonly property int at: root.shown.indexOf("Now playing")
      visible: !root.compact && at >= 0 && at < root.shown.length - 1
      width: 1; height: 16
      anchors.verticalCenter: parent.verticalCenter
      color: Qt.rgba(0, 0, 0, 0.12)
    }
  }

  // The user's order (Settings > Islands), applied only when it changes.
  readonly property var userOrder: Config.ordered("center")
  // Shown elements in display order, for the hairlines around the media group.
  readonly property var shown: userOrder.filter(n => n === "Now playing" ? media : Config.island(n))
  // Not before completion: the first read of Config (or its file) can fire onUserOrderChanged while
  // the children are still being created, and a partial `declared` would drop the rest for good.
  property bool ready: false
  property var declared: []
  function arrange() {
    if (!ready) return;
    if (declared.length === 0) declared = Array.from(contentRow.children);
    else for (const it of contentRow.children) if (!declared.includes(it)) declared.push(it);   // never drop a child
    contentRow.children = Config.arrange(declared, "center");
  }
  Component.onCompleted: { ready = true; arrange(); }
  onUserOrderChanged: arrange()
}
