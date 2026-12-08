import QtQuick
import qs

// Rounded translucent container; slides up and fades out when !show.
Rectangle {
  id: island
  property bool show: true
  property int leftPad: 12
  property int rightPad: 12
  property alias spacing: row.spacing
  default property alias content: row.data

  implicitWidth: row.implicitWidth + leftPad + rightPad
  implicitHeight: Theme.islandHeight
  radius: Theme.radius
  color: Theme.surface
  border.color: Theme.outline
  border.width: 1

  y: show ? Theme.marginTop : -height - 4
  opacity: show ? 1 : 0
  Behavior on y { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }
  Behavior on opacity { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }

  Row {
    id: row
    x: island.leftPad
    anchors.verticalCenter: parent.verticalCenter
    spacing: 8
  }
}
