import QtQuick
import qs

// On/off switch (44×26) in the accent color.
Rectangle {
  id: root
  property bool on: false
  signal toggled()
  width: 44; height: 26; radius: 13
  color: on ? Theme.accent : Qt.rgba(0, 0, 0, 0.2)
  Rectangle {
    x: root.on ? parent.width - width - 3 : 3
    y: 3
    width: 20; height: 20; radius: 10
    color: "white"
    Behavior on x { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }
  }
  MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled() }
}
