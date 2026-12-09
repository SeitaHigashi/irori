import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs

// System tray: the first two items, the rest behind a chevron. Left click activates, right click menu.
// `vertical` (Edge islands "Vertical") stacks them in a column.
Grid {
  id: root
  property bool vertical: false
  columns: vertical ? 1 : 99
  horizontalItemAlignment: Grid.AlignHCenter
  verticalItemAlignment: Grid.AlignVCenter
  readonly property var items: SystemTray.items.values
  property bool expanded: false
  visible: items.length > 0
  spacing: 6

  Repeater {
    model: root.expanded ? root.items : root.items.slice(0, 2)
    Item {
      id: it
      required property var modelData
      width: 16; height: 16
      IconImage { anchors.fill: parent; source: it.modelData.icon }
      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
          const m = it.modelData;
          if (mouse.button === Qt.LeftButton && !m.onlyMenu) { m.activate(); return; }
          if (!m.hasMenu) return;
          const p = it.mapToItem(null, 0, it.height + 8);
          m.display(QsWindow.window, p.x, p.y);
        }
      }
    }
  }
  Rectangle {
    visible: root.items.length > 2
    width: 18; height: 18; radius: 5
    color: chevHover.hovered ? Theme.subtle : "transparent"
    Icon { anchors.centerIn: parent; code: root.expanded ? 0xF0143 : 0xF0140; font.pixelSize: 13 }
    HoverHandler { id: chevHover }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.expanded = !root.expanded }
  }
}
