import QtQuick
import qs
import qs.bar

// One row of a menu (window menu, desktop menu, an app's menu): optional icon, label, check.
Rectangle {
  id: root
  property int code: 0
  property string text
  property bool checked: false
  property bool danger: false
  signal clicked()
  width: parent?.width ?? 0
  height: 32
  radius: Theme.radiusSm
  opacity: enabled ? 1 : 0.4
  color: "transparent"
  StateLayer { area: area }
  Icon { visible: root.code > 0; x: 8; anchors.verticalCenter: parent.verticalCenter; code: root.code; color: root.danger ? Theme.danger : Theme.fgDim }
  Label {
    x: root.code > 0 ? 32 : 10
    width: parent.width - x - 28
    anchors.verticalCenter: parent.verticalCenter
    elide: Text.ElideRight
    text: root.text
    color: root.danger ? Theme.danger : Theme.fg
  }
  Icon { visible: root.checked; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } code: 0xF012C; font.pixelSize: Theme.iconMd; color: Theme.accent }
  MouseArea { id: area; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
