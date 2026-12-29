pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs
import qs.popups

// System tray: the first two items, the rest behind a chevron. Left click activates, right click asks
// for the item's menu (popups/TrayMenu.qml via Bar; menu-only items open it on left click too).
// `vertical` (Edge islands "Vertical") stacks them in a column.
Grid {
  id: root
  property bool vertical: false
  columns: vertical ? 1 : 99
  horizontalItemAlignment: Grid.AlignHCenter
  verticalItemAlignment: Grid.AlignVCenter
  readonly property var items: SystemTray.items.values
  property bool expanded: false
  signal menuRequested(var item)
  visible: items.length > 0
  spacing: 6

  Repeater {
    model: root.expanded ? root.items : root.items.slice(0, 2)
    Item {
      id: it
      required property var modelData
      width: 16; height: 16
      IconImage { anchors.fill: parent; source: it.modelData.icon }
      Halo { area: trayHit; tip: it.modelData.tooltipTitle || it.modelData.title }
      // allow-raw: tray icon: left / right click
      MouseArea {
        id: trayHit
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
          const m = it.modelData;
          if (mouse.button === Qt.LeftButton && !m.onlyMenu) { m.activate(); return; }
          if (m.hasMenu) root.menuRequested(m);
        }
      }
    }
  }
  Rectangle {
    visible: root.items.length > 2
    width: 18; height: 18; radius: Theme.radiusXs
    color: "transparent"
    StateLayer { area: chevHit; tip: root.expanded ? "Show fewer" : "Show all" }
    Icon { anchors.centerIn: parent; code: root.expanded ? 0xF0143 : 0xF0140; font.pixelSize: Theme.iconSm }
    // allow-raw: 18px hover-only chevron; no shared widget this size
    MouseArea { id: chevHit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.expanded = !root.expanded }
  }
}
