import QtQuick
import qs

// Hover / press feedback (design doc: hover and press): a layer in the control's text colour over its fill,
// 8% / 14%; on accent fills (`accent`) 12% / 20%. Put it first in the control and give it the MouseArea.
Rectangle {
  id: root
  required property MouseArea area
  property bool accent: false
  anchors.fill: parent
  radius: parent.radius ?? 0
  color: Qt.alpha(accent ? Theme.onAccent : Theme.fg,
                  area.pressed ? (accent ? 0.2 : 0.14) : area.containsMouse ? (accent ? 0.12 : 0.08) : 0)
  Behavior on color { ColorAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
  Binding { target: root.area; property: "hoverEnabled"; value: true }
}
