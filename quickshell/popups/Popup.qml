import QtQuick
import qs

// Card drawn inside the bar window under an island; fades/slides in when `open`.
Rectangle {
  id: root
  property bool open: false
  property int pad: 14
  default property alias content: col.data
  property alias spacing: col.spacing

  implicitHeight: col.implicitHeight + 2 * pad
  radius: Theme.radius
  color: Theme.surface
  border.color: Theme.outline
  border.width: 1

  visible: opacity > 0
  opacity: open ? 1 : 0
  transform: Translate { y: root.open ? 0 : -8; Behavior on y { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } } }
  Behavior on opacity { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }

  Column {
    id: col
    x: root.pad
    y: root.pad
    width: root.width - 2 * root.pad
    spacing: 10
  }
}
