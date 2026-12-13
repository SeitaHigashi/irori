import QtQuick
import qs

// Panel content that an Island shows below its row while `open` (see Island.panels).
Item {
  id: root
  property bool open: false
  property bool resting: false   // open only as a plugin's held panel (api.hold): the island keeps its wave
  property int pad: 14
  default property alias content: col.data
  property alias spacing: col.spacing

  implicitHeight: col.implicitHeight + 2 * pad
  height: implicitHeight
  visible: open
  opacity: open ? 1 : 0
  Behavior on opacity { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }

  Column {
    id: col
    x: root.pad
    y: root.pad
    width: root.width - 2 * root.pad
    spacing: 10
  }
}
