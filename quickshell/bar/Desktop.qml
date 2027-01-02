pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.bar
import qs.popups
import qs.services
import qs.state

// The desktop menu (design doc: desktop menu). A transparent bottom layer takes right clicks on the bare
// wallpaper and never repaints; the menu's window exists only while it is open (also from an island row).
Scope {
  id: root
  required property var screen
  readonly property string name: Hyprland.monitorFor(screen)?.name ?? ""

  PanelWindow {
    screen: root.screen
    visible: Config.s.deskMenu
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "qs-desktop"
    WlrLayershell.layer: WlrLayer.Bottom
    // allow-raw: the wallpaper itself
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.RightButton
      onClicked: mouse => BarState.openDesk(root.name, mouse.x, mouse.y)
    }
  }

  LazyLoader {
    active: BarState.desk?.monitor === root.name
    PanelWindow {
      id: win
      screen: root.screen
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "qs-deskmenu"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      // Pinned apps (the first 5), else the 3 most used.
      readonly property var apps: {
        const pins = Config.s.pinnedApps.map(id => DesktopEntries.byId(id)).filter(a => a);
        if (pins.length) return pins.slice(0, 5);
        return [...DesktopEntries.applications.values].filter(a => !a.noDisplay && AppUsage.score(a.id) > 0)
          .sort((a, b) => AppUsage.score(b.id) - AppUsage.score(a.id)).slice(0, 3);
      }
      function close() { BarState.desk = null; }
      function panel(name) { const m = root.name; close(); BarState.panel(name, "open", m); }
      function editWidgets() { close(); BarState.editWidgets(root.name); }

      Item { focus: true; Keys.onEscapePressed: win.close() }
      // allow-raw: outside click closes the menu
      MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: win.close() }

      Rectangle {
        x: Math.max(4, Math.min(BarState.desk?.x ?? 0, win.width - width - 4))
        y: Math.max(4, Math.min(BarState.desk?.y ?? 0, win.height - height - 4))
        width: 220
        height: col.implicitHeight + 20
        radius: Theme.radiusLg
        color: Theme.card
        border.color: Theme.outline
        // allow-raw: swallows clicks on the menu's own surface
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        Column {
          id: col
          x: 10; y: 10
          width: parent.width - 20
          Repeater {
            model: win.apps
            Item {
              id: app
              required property var modelData
              width: col.width
              height: 32
              MenuRow {
                text: ""
                onClicked: { AppUsage.record(app.modelData.id); Hypr.launch(app.modelData.command, app.modelData.workingDirectory); win.close(); }
              }
              AppIcon { x: 8; anchors.verticalCenter: parent.verticalCenter; size: 18; icon: app.modelData.icon; name: app.modelData.name }
              Label { x: 32; width: parent.width - 40; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: app.modelData.name }
            }
          }
          MenuRow { code: 0xF003B; text: "All apps…"; onClicked: win.panel("launcher") }
          Divider {}
          MenuRow { code: 0xF056C; text: "Overview"; onClicked: win.panel("overview") }
          MenuRow { code: 0xF014C; text: "Clipboard history"; onClicked: win.panel("clipboard") }
          MenuRow { code: 0xF0100; text: "Screenshot…"; onClicked: win.panel("capture") }
          MenuRow { code: 0xF02E9; text: "Wallpaper…"; onClicked: win.panel("picker") }
          MenuRow { code: 0xF056E; text: "Desktop widgets…"; onClicked: win.editWidgets() }
          MenuRow { code: 0xF0493; text: "Settings…"; onClicked: win.panel("settings") }
          Divider {}
          MenuRow { code: 0xF0425; text: "Power…"; onClicked: win.panel("power") }
        }
      }
    }
  }
}
