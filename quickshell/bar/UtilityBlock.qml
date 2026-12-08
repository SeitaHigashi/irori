import QtQuick
import Quickshell
import qs
import qs.services

// Right: network, bluetooth (if on), volume, battery (if any), clock, power button.
// Click on the island toggles the Control Center; the power button opens the power menu.
Island {
  id: root
  signal clicked()
  signal powerClicked()
  property bool powerOpen: false

  edge: 1
  leftPad: 14
  rightPad: 3
  spacing: 14

  SystemClock { id: clock; precision: SystemClock.Minutes }

  Row {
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
    visible: Controls.btOn
    anchors.verticalCenter: parent.verticalCenter
    code: Controls.btDevice ? 0xF00B1 : 0xF00AF
  }
  Row {
    spacing: 6
    anchors.verticalCenter: parent.verticalCenter
    Icon {
      anchors.verticalCenter: parent.verticalCenter
      code: Audio.muted ? 0xF075F : Audio.percent < 34 ? 0xF057F : Audio.percent < 67 ? 0xF0580 : 0xF057E
    }
    Label { text: Audio.ready ? Audio.percent + "%" : "—"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
  }
  Row {
    visible: Battery.present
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

  Rectangle {
    width: 26; height: 26; radius: 9
    anchors.verticalCenter: parent.verticalCenter
    color: root.powerOpen ? Theme.accent : Theme.subtle
    Icon { anchors.centerIn: parent; code: 0xF0425; font.pixelSize: 14; color: root.powerOpen ? "white" : Theme.fg }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.powerClicked() }
  }

  MouseArea {
    parent: root
    z: -1   // below the row, so the power button gets its own clicks
    width: parent.width
    height: Theme.islandHeight   // the row only, not the open panel
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
