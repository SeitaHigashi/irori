import QtQuick
import qs
import qs.bar

// Header of a Control Center page: back arrow, title, the radio's switch.
Item {
  id: root
  property string title
  property bool on
  property bool hasSwitch: true
  signal back()
  signal toggled()
  height: 28

  Rectangle {
    width: 28; height: 28; radius: 8
    color: Theme.subtle
    Icon { anchors.centerIn: parent; code: 0xF0141; font.pixelSize: 16 }   // chevron-left
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.back() }
  }
  Label {
    x: 36
    anchors.verticalCenter: parent.verticalCenter
    text: root.title
    font.pixelSize: 13
    font.weight: Font.DemiBold
  }
  Switch {
    visible: root.hasSwitch
    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
    on: root.on
    onToggled: root.toggled()
  }
}
