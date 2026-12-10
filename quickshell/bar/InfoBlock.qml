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
  property bool wallpaperHover: false   // set by the wallpaper button's HoverHandler
  readonly property bool media: Media.player !== null && Config.island("Now playing")

  leftPad: compact ? 14 : 3
  rightPad: compact ? 14 : 6
  spacing: 4   // between buttons; the media group pads itself to 10 around its hairlines

  SystemClock { id: clock; precision: SystemClock.Minutes }
  // On screen (until fully faded out): feeds the wave; with the full row, also the progress bar.
  Viewer { target: Visualizer; active: root.opacity > 0 }
  Viewer { target: Media; active: root.opacity > 0 && root.media && !root.compact }

  component Btn: Rectangle {
    id: btn
    property bool on: false
    property int code
    property string text: ""
    signal clicked()
    width: text ? lbl.implicitWidth + 30 : 26
    height: 26
    radius: 9
    color: on ? Theme.accent : Theme.subtle
    Row {
      anchors.centerIn: parent
      spacing: 6
      Icon { code: btn.code; font.pixelSize: btn.text ? 13 : 14; color: btn.on ? "white" : Theme.fg; anchors.verticalCenter: parent.verticalCenter }
      Label { id: lbl; visible: !!text; text: btn.text; font.pixelSize: 12; font.weight: Font.Medium; color: btn.on ? "white" : Theme.fg; anchors.verticalCenter: parent.verticalCenter }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
  }

  // Openers (not shown in Peek) and the media group, built in the user's order (Settings > Islands)
  // by one Loader each: a new order rebuilds them, nothing is reparented. Each component says
  // whether it is shown through `shown`, which its Loader follows. Wallpaper opens on hover.
  Repeater {
    model: root.userOrder
    Loader {
      required property string modelData
      anchors.verticalCenter: parent?.verticalCenter
      sourceComponent: root.parts[modelData] ?? null
      visible: item?.shown ?? false   // each part sets `shown`
      // A plugin element ("<id>/<name>") is a PluginElement instead.
      Component.onCompleted: if (!root.parts[modelData]) setSource(Qt.resolvedUrl("PluginElement.qml"), { key: modelData, island: root })
    }
  }
  readonly property var parts: ({
    "Wallpaper button": wallpaperBtn, "Launcher button": launcherBtn, "Clipboard button": clipboardBtn,
    "Capture button": captureBtn, "Date and calendar": dateBtn, "Now playing": nowPlaying
  })
  Component {
    id: wallpaperBtn
    Btn {
      property bool shown: !root.compact && Config.island("Wallpaper button")
      code: 0xF02E9
      on: root.popup === "picker"
      onClicked: root.wallpaperHovered()
      HoverHandler { onHoveredChanged: { root.wallpaperHover = hovered; if (hovered) root.wallpaperHovered(); } }
    }
  }
  Component { id: launcherBtn; Btn { property bool shown: !root.compact && Config.island("Launcher button"); code: 0xF0349; on: root.popup === "launcher"; onClicked: root.launcherClicked() } }
  Component { id: clipboardBtn; Btn { property bool shown: !root.compact && Config.island("Clipboard button"); code: 0xF014C; on: root.popup === "clipboard"; onClicked: root.clipboardClicked() } }
  Component { id: captureBtn; Btn { property bool shown: !root.compact && Config.island("Capture button"); code: 0xF0100; on: root.popup === "capture"; onClicked: root.captureClicked() } }
  Component {
    id: dateBtn
    Btn {
      property bool shown: !root.compact && Config.island("Date and calendar")
      code: 0xF00F0
      text: Qt.locale("en_US").toString(clock.date, "ddd M/d")
      on: root.popup === "calendar"
      onClicked: root.calendarClicked()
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
        visible: !root.compact && root.visibleNames.indexOf("Now playing") > 0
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
        readonly property int at: root.visibleNames.indexOf("Now playing")
        visible: !root.compact && at >= 0 && at < root.visibleNames.length - 1
        width: 1; height: 16
        anchors.verticalCenter: parent.verticalCenter
        color: Qt.rgba(0, 0, 0, 0.12)
      }
    }
  }

  readonly property var userOrder: Config.ordered("center")
  // Shown elements in display order, for the hairlines around the media group.
  readonly property var visibleNames: userOrder.filter(n => n === "Now playing" ? media : !compact && Config.island(n))
}
