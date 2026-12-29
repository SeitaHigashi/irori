pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.bar
import qs.services

// Control Center page behind the Cast tile's ›: the receivers GNOME Network Displays' daemon finds
// (Miracast / Chromecast). Click one to cast to it, click it again to stop. The daemon runs only
// while this page is shown; a cast keeps going after it closes.
Column {
  id: root
  property bool active: false
  signal back()
  spacing: 10

  Keys.onEscapePressed: root.back()
  onActiveChanged: if (active) forceActiveFocus()
  Binding { target: Cast; property: "wanted"; value: root.active }

  PageHeader {
    width: parent.width
    title: "Cast"
    hasSwitch: false
    onBack: root.back()
  }

  Row {
    visible: Cast.displays.length === 0
    x: 10
    spacing: 8
    Spinner { anchors.verticalCenter: parent.verticalCenter }
    Label { text: "Looking for receivers…"; font.pixelSize: Theme.textSm; color: Theme.fgDim }
  }

  Column {
    width: parent.width
    spacing: 2
    Repeater {
      model: Cast.displays
      Rectangle {
        id: row
        required property var modelData
        readonly property bool sel: Cast.target === modelData.uuid
        readonly property bool failed: Cast.failed === modelData.uuid
        width: parent.width
        height: 44
        radius: Theme.radiusMd
        color: ma.pressed ? Theme.ink(0.14) : sel ? Theme.subtle : ma.containsMouse ? Theme.ink(0.08) : "transparent"
        Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; code: 0xF0118; font.pixelSize: Theme.iconLg; color: row.sel ? Theme.accent : Theme.fg }   // cast
        Column {
          x: 36
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width - 36 - 110
          Label {
            width: parent.width
            text: row.modelData.name
            elide: Text.ElideRight
            font.pixelSize: Theme.textMd
            font.weight: row.sel ? Font.DemiBold : Font.Normal
          }
          Label {
            text: row.failed ? "Couldn’t connect" : row.modelData.kind
            font.pixelSize: Theme.textSm
            color: row.failed ? Theme.danger : Theme.fgDim
          }
        }
        Row {
          anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
          spacing: 6
          Spinner { visible: row.sel && Cast.connecting; anchors.verticalCenter: parent.verticalCenter }
          Label {
            visible: row.sel
            text: Cast.casting ? "Casting" : "Connecting…"
            font.pixelSize: Theme.textSm
            color: Theme.accent
          }
        }
        // allow-raw: list row
        MouseArea {
          id: ma
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: row.sel ? Cast.stop() : Cast.connect(row.modelData)
        }
      }
    }
  }
}
