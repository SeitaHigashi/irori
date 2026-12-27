import QtQuick
import qs
import qs.bar

// Square icon button for panel headers (back, close, edit, settings, month arrows…).
// `flat`: the quiet variant for small per-item actions (notification close / copy): no fill until hovered,
// dimmed glyph. Use it with size 24 and Theme.iconSm.
Rectangle {
  id: root
  property int code
  property int size: 28
  property int iconSize: Theme.iconMd
  property bool flat: false
  property bool on: false     // a toggle that is on: accent fill
  property color iconColor: on ? Theme.onAccent : flat ? Theme.fgDim : Theme.fg
  signal clicked()
  width: size
  height: size
  radius: Theme.radiusSm
  color: on ? Theme.accent : !flat || area.containsMouse ? Theme.subtle : "transparent"
  Icon { anchors.centerIn: parent; code: root.code; font.pixelSize: root.iconSize; color: root.iconColor }
  MouseArea { id: area; anchors.fill: parent; hoverEnabled: root.flat; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
