import QtQuick

// A Column that scrolls once it is taller than `maxHeight` (Control Center page lists).
Flickable {
  id: root
  property real maxHeight: 360
  property int pad: 0   // room inside the clip for a row hover that reaches past its row
  default property alias content: col.data
  property alias spacing: col.spacing
  height: Math.min(col.implicitHeight, maxHeight)
  contentHeight: col.implicitHeight
  clip: true
  boundsBehavior: Flickable.StopAtBounds
  interactive: contentHeight > height

  Column {
    id: col
    x: root.pad
    width: root.width - 2 * root.pad
    spacing: 2
  }
}
