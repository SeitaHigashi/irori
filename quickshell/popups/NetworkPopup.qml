import QtQuick
import Quickshell.Networking as QsNet  // qualified: its `Network` type would shadow services/Network
import qs
import qs.bar
import qs.services

Popup {
  id: root
  width: 300

  Repeater {
    model: Network.devices

    Column {
      id: dev
      required property var modelData
      readonly property bool wifi: modelData.type === QsNet.DeviceType.Wifi
      // Connected first, then by signal.
      readonly property var nets: [...modelData.networks.values].sort((a, b) =>
        (b.connected - a.connected) || ((b.signalStrength ?? 0) - (a.signalStrength ?? 0)))
      width: parent.width
      spacing: 8

      Item {
        width: parent.width
        height: 18
        Label {
          text: dev.wifi ? "WI‑FI" : "有線"
          font.pixelSize: 12
          font.weight: Font.DemiBold
          font.letterSpacing: 0.72
        }
        Label {
          anchors.right: parent.right
          text: dev.modelData.name
          font.pixelSize: 11
          color: Theme.fgDim
        }
      }

      Repeater {
        model: dev.nets.slice(0, 6)

        Rectangle {
          required property var modelData
          width: dev.width
          height: 32
          radius: 8
          color: modelData.connected ? Theme.accentContainer : "transparent"
          Label {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            text: parent.modelData.name
            font.weight: parent.modelData.connected ? Font.Medium : Font.Normal
            color: parent.modelData.connected ? Theme.fg : Qt.rgba(0, 0, 0, 0.75)
          }
          Label {
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            readonly property string sig: dev.wifi ? Math.round(parent.modelData.signalStrength * 100) + "%" : ""
            text: parent.modelData.connected ? ["接続済み", sig].filter(s => s).join(" · ") : sig
            font.pixelSize: 11
            color: Theme.fgDim
          }
        }
      }

      Label {
        visible: dev.nets.length === 0
        x: 10
        text: dev.modelData.connected ? "接続済み" : "未接続"
        font.pixelSize: 12
        color: Theme.fgDim
      }
    }
  }

  Label {
    visible: Network.devices.length === 0
    text: "ネットワークデバイスがありません"
    font.pixelSize: 12
    color: Theme.fgDim
  }
}
