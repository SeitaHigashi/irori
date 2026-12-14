import QtQuick

// A Column that scrolls once it is taller than `maxHeight` (Control Center page lists).
Flickable {
  id: root
  property real maxHeight: 360
  default property alias content: col.data
  property alias spacing: col.spacing
  height: Math.min(col.implicitHeight, maxHeight)
  contentHeight: col.implicitHeight
  clip: true
  boundsBehavior: Flickable.StopAtBounds
  interactive: contentHeight > height

  Column {
    id: col
    width: root.width
    spacing: 2
  }
}
