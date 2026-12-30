pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs
import qs.popups
import qs.services

// System tray: the first two items, the rest behind a chevron. Left click goes to the app's open window,
// else activates; right click asks for the item's menu (popups/TrayMenu.qml via Bar; a menu-only item
// with no window opens it on left click too).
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

  // The app's most recently used window. SNI gives no pid, so they are matched by name: the window's
  // class (or its last dotted part, or desktop entry name) as words of the item's id / title / tooltip,
  // or containing one of those ("libdiscord"). Electron's "chrome_status_icon_N" id names no app.
  function windowOf(item) {
    const clean = v => String(v ?? "").toLowerCase().replace(/[^a-z0-9]+/g, " ").trim();
    const names = [item.id.startsWith("chrome_status_icon") ? "" : item.id, item.title, item.tooltipTitle]
      .map(clean).filter(n => n);
    return Switcher.order().find(w => {
      const app = w.wayland?.appId || w.lastIpcObject?.class || "";
      return [app, app.split(".").pop(), DesktopEntries.heuristicLookup(app)?.name].map(clean)
        .some(c => c.length > 2 && !["desktop", "client", "app"].includes(c) && names.some(n => ` ${n} `.includes(` ${c} `) || (n.length > 3 && c.includes(n))));
    });
  }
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
          if (mouse.button === Qt.LeftButton) {
            const w = root.windowOf(m);
            if (w) { Hypr.focusWindow("0x" + w.address); return; }
            if (!m.onlyMenu) { m.activate(); return; }
          }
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
