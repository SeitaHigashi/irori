import QtQuick
import qs

// On/off switch (44×26) in the accent color.
Rectangle {
  id: root
  property bool on: false
  signal toggled()
  width: 44; height: 26; radius: 13
  color: on ? Theme.accent : Theme.ink(0.06)
  border.width: on ? 0 : 1.5
  border.color: Theme.control
  StateLayer { area: hit; accent: root.on }
  Rectangle {
    x: root.on ? root.width - width - 3 : 6
    anchors.verticalCenter: parent.verticalCenter
    width: root.on ? 20 : 14; height: width; radius: width / 2
    color: root.on ? Theme.onAccent : Theme.control
    Behavior on x { NumberAnimation { duration: Theme.motionBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.moveCurve } }
    Behavior on width { NumberAnimation { duration: Theme.motionBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.moveCurve } }
  }
  MouseArea { id: hit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled() }
}
