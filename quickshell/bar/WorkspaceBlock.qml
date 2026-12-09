import QtQuick
import Quickshell.Hyprland
import qs
import qs.services

Island {
  id: root
  required property HyprlandMonitor monitor
  property bool compact: false   // Peek: "prev → active"
  property int prevWs: 0
  readonly property var list: Workspaces.forMonitor(monitor?.name)

  edge: -1
  spacing: 6

  Repeater {
    model: root.compact || !Config.island("Workspaces") ? [] : root.list

    Rectangle {
      required property var modelData
      width: 22; height: 22; radius: 11
      anchors.verticalCenter: parent.verticalCenter
      color: modelData.active ? Theme.accent : modelData.used ? Qt.rgba(0, 0, 0, 0.07) : "transparent"
      border.width: 1
      border.color: modelData.active ? Theme.accent : modelData.used ? "transparent" : Qt.rgba(0, 0, 0, 0.25)

      Label {
        anchors.centerIn: parent
        text: parent.modelData.id
        font.pixelSize: 11
        font.weight: Font.DemiBold
        color: parent.modelData.active ? "white" : parent.modelData.used ? "#222222" : Theme.fgDim
      }
      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Workspaces.go(parent.modelData.id)
      }
    }
  }

  Label {
    visible: root.compact
    anchors.verticalCenter: parent.verticalCenter
    text: root.prevWs
    font.pixelSize: 12
    color: Theme.fgDim
  }
  Icon { visible: root.compact; code: 0xF0054; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
  Rectangle {
    visible: root.compact
    width: 22; height: 22; radius: 11
    anchors.verticalCenter: parent.verticalCenter
    color: Theme.accent
    Label {
      anchors.centerIn: parent
      text: root.monitor?.activeWorkspace?.id ?? ""
      font.pixelSize: 11
      font.weight: Font.DemiBold
      color: "white"
    }
  }

  Label {
    visible: !root.compact && Config.island("Monitor name")
    anchors.verticalCenter: parent.verticalCenter
    leftPadding: 4
    text: root.monitor?.name ?? ""
    font.family: Theme.mono
    font.pixelSize: 11
    color: Theme.fgDim
  }
}
