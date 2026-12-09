import QtQuick
import Quickshell
import qs
import qs.services

// Right: [REC] privacy dot, tray, IME, network, bluetooth (if on), volume, battery (if any), clock,
// bell, power. Click on the island toggles the Control Center; bell / power / REC open their panels.
// While recording the island stays up; with the bar hidden it shows only REC, Stop and the clock.
Island {
  id: root
  signal clicked()
  signal powerClicked()
  signal bellClicked()
  signal recClicked()
  property string popup: ""     // Bar.popup, to light up the matching button
  property bool recOnly: false

  readonly property color red: "#B03A2E"

  edge: 1
  leftPad: Capture.recording && !recOnly ? 4 : 14
  rightPad: 3
  spacing: 14

  SystemClock { id: clock; precision: SystemClock.Minutes }

  component IconBtn: Rectangle {
    property int code
    property bool on: false
    signal clicked()
    width: 26; height: 26; radius: 9
    anchors.verticalCenter: parent.verticalCenter
    color: on ? Theme.accent : Theme.subtle
    Icon { anchors.centerIn: parent; code: parent.code; font.pixelSize: 14; color: parent.on ? "white" : Theme.fg }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
  }

  // Recording: bare "● REC mm:ss" + Stop while hidden, a chip opening the details when shown.
  Rectangle {
    visible: Capture.recording
    readonly property bool chip: !root.recOnly
    readonly property bool open: root.popup === "rec"
    width: recRow.implicitWidth + (chip ? 20 : 0)
    height: 26; radius: 9
    anchors.verticalCenter: parent.verticalCenter
    color: !chip ? "transparent" : open ? root.red : Qt.rgba(0.69, 0.23, 0.18, 0.12)
    Row {
      id: recRow
      anchors.centerIn: parent
      spacing: 6
      Rectangle { width: 8; height: 8; radius: 4; anchors.verticalCenter: parent.verticalCenter; color: parent.parent.open ? "white" : root.red }
      Label { text: "REC"; font.pixelSize: 12; font.weight: Font.DemiBold; color: parent.parent.open ? "white" : root.red; anchors.verticalCenter: parent.verticalCenter }
      Label { text: Capture.clock; font.family: Theme.mono; font.pixelSize: 12; font.weight: Font.Medium; color: parent.parent.open ? "white" : root.red; anchors.verticalCenter: parent.verticalCenter }
    }
    MouseArea { anchors.fill: parent; enabled: parent.chip; cursorShape: Qt.PointingHandCursor; onClicked: root.recClicked() }
  }
  Rectangle {
    visible: root.recOnly
    width: stopLbl.implicitWidth + 20; height: 24; radius: 7
    anchors.verticalCenter: parent.verticalCenter
    color: root.red
    Label { id: stopLbl; anchors.centerIn: parent; text: "Stop"; font.pixelSize: 11; font.weight: Font.DemiBold; color: "white" }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Capture.stop() }
  }

  // Privacy: orange = microphone in use, red = camera / screen share. REC replaces it.
  Row {
    visible: !Capture.recording && (Privacy.mic || Privacy.video) && Config.island("Privacy indicators")
    spacing: 4
    anchors.verticalCenter: parent.verticalCenter
    Rectangle { visible: Privacy.mic; width: 8; height: 8; radius: 4; color: "#D9822B" }
    Rectangle { visible: Privacy.video; width: 8; height: 8; radius: 4; color: root.red }
  }

  Tray { visible: !root.recOnly && items.length > 0 && Config.island("System tray"); anchors.verticalCenter: parent.verticalCenter }

  Rectangle {
    visible: !root.recOnly && Ime.present && Config.island("Input method")
    width: 20; height: 20; radius: 5
    anchors.verticalCenter: parent.verticalCenter
    color: "transparent"
    border.color: Qt.rgba(0, 0, 0, 0.3)
    Label { anchors.centerIn: parent; text: Ime.active ? "あ" : "A"; font.pixelSize: 11; font.weight: Font.DemiBold }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Ime.toggle() }
  }

  Row {
    visible: !root.recOnly
    spacing: 6
    anchors.verticalCenter: parent.verticalCenter
    Icon {
      anchors.verticalCenter: parent.verticalCenter
      code: !Network.connected ? 0xF092D
          : !Network.isWifi ? 0xF0200
          : [0xF091F, 0xF0922, 0xF0925, 0xF0928][Math.min(3, Math.floor(Network.strength / 25))]
    }
    Label { text: Network.label; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
  }
  Icon {
    visible: !root.recOnly && Controls.btOn && Config.island("Bluetooth")
    anchors.verticalCenter: parent.verticalCenter
    code: Controls.btDevice ? 0xF00B1 : 0xF00AF
  }
  Row {
    visible: !root.recOnly
    spacing: 6
    anchors.verticalCenter: parent.verticalCenter
    Icon {
      anchors.verticalCenter: parent.verticalCenter
      code: Audio.muted ? 0xF075F : Audio.percent < 34 ? 0xF057F : Audio.percent < 67 ? 0xF0580 : 0xF057E
    }
    Label { text: Audio.ready ? Audio.percent + "%" : "—"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
  }
  Row {
    visible: !root.recOnly && Battery.present && Config.island("Battery")
    spacing: 6
    anchors.verticalCenter: parent.verticalCenter
    Icon { code: 0xF0079; anchors.verticalCenter: parent.verticalCenter }
    Label { text: Battery.percent + "%"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
  }
  Label {
    anchors.verticalCenter: parent.verticalCenter
    text: Qt.formatDateTime(clock.date, "HH:mm")
    font.family: Theme.mono
    font.pixelSize: 12
    font.weight: Font.Medium
  }

  IconBtn {
    visible: !root.recOnly && Config.island("Notifications")
    code: 0xF009A
    on: root.popup === "notif"
    onClicked: root.bellClicked()
    Rectangle {
      visible: Notifications.unread > 0
      x: parent.width - width - 2
      y: 2
      width: Math.max(14, badge.implicitWidth + 6); height: 14; radius: 7
      color: Theme.accent
      Label { id: badge; anchors.centerIn: parent; text: Notifications.unread; font.pixelSize: 9; font.weight: Font.Bold; color: "white" }
    }
  }
  IconBtn { code: 0xF0425; on: root.popup === "power"; onClicked: root.powerClicked() }

  MouseArea {
    parent: root
    z: -1   // below the row, so the buttons get their own clicks
    width: parent.width
    height: Theme.islandHeight   // the row only, not the open panel
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
