import QtQuick
import qs
import qs.bar

// Hover open of an open panel (design doc: hover open, icon B): off = cursor outline, dim; on = cursor with
// click lines, filled. Island.qml puts it left of the PinButton; clicking toggles it for that panel.
Rectangle {
  id: root
  property bool on: false
  signal clicked()
  width: 22
  height: 22
  radius: Theme.radiusSm
  color: on || area.containsMouse ? Theme.subtle : "transparent"
  Icon {
    anchors.centerIn: parent
    code: root.on ? 0xF0CFD : 0xF01BF   // cursor-default-click / cursor-default-outline
    font.pixelSize: Theme.iconMd
    color: root.on ? Theme.fg : Theme.fgDim
  }
  MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
