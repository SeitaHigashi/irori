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

  IconButton { tip: "Back"; code: 0xF0141; iconSize: Theme.iconLg; onClicked: root.back() }   // chevron-left
  Label {
    x: 36
    anchors.verticalCenter: parent.verticalCenter
    text: root.title
    font.pixelSize: Theme.textLg
    font.weight: Font.DemiBold
  }
  Switch {
    visible: root.hasSwitch
    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
    on: root.on
    onToggled: root.toggled()
  }
}
