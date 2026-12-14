import QtQuick
import qs
import qs.bar

// Square icon button for panel headers (back, close, edit, settings, month arrows…).
Rectangle {
  id: root
  property int code
  property int size: 28
  property int iconSize: Theme.iconMd
  signal clicked()
  width: size
  height: size
  radius: 8
  color: Theme.subtle
  Icon { anchors.centerIn: parent; code: root.code; font.pixelSize: root.iconSize }
  MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
