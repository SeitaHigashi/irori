import QtQuick
import qs
import qs.bar

// Pin of an open panel (design doc: panel pin): none (outline, dim) -> pin 1 (filled) -> pin 2 (accent fill
// + underline). Island.qml puts one at the top right of every open panel; clicking cycles the level.
Rectangle {
  id: root
  property int level: 0
  signal clicked()
  width: 22
  height: 22
  radius: Theme.radiusSm
  color: level === 2 ? Theme.accent : level === 1 ? Theme.subtle : "transparent"
  StateLayer { area: area; accent: root.level === 2; tip: ["Keep open", "Keep open on outside clicks", "Unpin"][root.level] ?? "" }
  Icon {
    anchors.centerIn: parent
    anchors.verticalCenterOffset: root.level === 2 ? -1 : 0
    code: root.level === 0 ? 0xF0931 : 0xF0403   // pin-outline / pin
    font.pixelSize: Theme.iconMd
    color: root.level === 2 ? Theme.onAccent : root.level === 1 ? Theme.fg : Theme.fgDim
  }
  Rectangle {
    visible: root.level === 2
    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 3 }
    width: 10
    height: 2
    radius: 1
    color: Theme.onAccent
  }
  MouseArea { id: area; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
