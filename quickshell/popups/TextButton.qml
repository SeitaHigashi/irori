import QtQuick
import qs
import qs.bar

// Small text button for panel rows (Forget, Cancel, Connect…); `filled` = the accent one.
Rectangle {
  id: root
  property string text
  property bool filled: false
  signal clicked()
  width: lbl.implicitWidth + (filled ? 28 : 16)
  height: 22
  radius: Theme.radiusSm
  opacity: enabled ? 1 : 0.4
  color: filled ? Theme.accent : area.containsMouse ? Theme.subtle : "transparent"
  Label {
    id: lbl
    anchors.centerIn: parent
    text: root.text
    font.pixelSize: Theme.textSm
    font.weight: root.filled ? Font.DemiBold : Font.Normal
    color: root.filled ? Theme.onAccent : Theme.fgDim
  }
  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
