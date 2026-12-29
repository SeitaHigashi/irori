import QtQuick
import qs

// Hover / press feedback behind something with no fill of its own (an island row item, a list header): the same
// layer as StateLayer, `pad` around the parent. Drawn under the parent's content (z -1), so the parent must
// not paint itself.
Rectangle {
  id: root
  required property MouseArea area
  property string tip: ""
  property int pad: 4
  anchors { fill: parent; margins: -pad }
  z: -1
  radius: Theme.radiusSm
  color: "transparent"
  StateLayer { area: root.area; tip: root.tip }
}
