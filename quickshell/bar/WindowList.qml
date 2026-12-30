pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs
import qs.popups
import qs.services
import qs.state

// The "Windows" island element (design doc: window list): an icon per window, by workspace then open order.
// The active one shows its name and maximize / close; past "Most icons" the rest fold into "+N" (Overview).
// Click: go there (on the active name: its menu), middle click: close, right click: menu, wheel: previous / next.
// Redrawn only on Hyprland events.
Grid {
  id: root
  required property Island island
  readonly property bool vertical: island.vertical
  columns: vertical ? 1 : 99
  spacing: 4
  horizontalItemAlignment: Grid.AlignHCenter
  verticalItemAlignment: Grid.AlignVCenter

  readonly property HyprlandMonitor monitor: Hyprland.monitors.values.find(m => m.name === island.monitorName) ?? null
  readonly property var windows: {
    const here = Config.s.winScope === "This workspace";
    const ws = monitor?.activeWorkspace?.id;
    const rank = w => w.workspace.id < 0 ? 100000 - w.workspace.id : w.workspace.id;   // special workspaces last
    return Hyprland.toplevels.values.filter(w => w.workspace && (!here || w.workspace.id === ws))
      .map((w, i) => ({ w, i })).sort((a, b) => (rank(a.w) - rank(b.w)) || (a.i - b.i)).map(x => x.w);
  }
  // The window just clicked: once it has widened (and the old one folded) the pointer follows its icon,
  // so it never ends up on that window's Close.
  property string chase: ""
  // Vertical edge column: only as many icons as the screen has room for beside the island's other elements.
  property int fit: 99
  function refit() {
    if (!visible) return;
    const n = Math.floor((Screen.height - 16 - (island.rowHeight - height)) / 30);   // 26px icon + spacing
    fit = Math.max(1, windows.length <= n ? n : n - 1);                              // one place for "+N"
  }
  Timer { id: refitSoon; interval: 50; onTriggered: root.refit() }   // after the column has been laid out
  Connections { target: root.island; enabled: root.vertical; function onRowHeightChanged() { refitSoon.restart(); } }
  onVerticalChanged: refitSoon.restart()
  onVisibleChanged: refitSoon.restart()
  onWindowsChanged: refitSoon.restart()
  // At most winMax, always including the active one.
  readonly property var listed: {
    const n = vertical ? Math.min(Config.s.winMax, fit) : Config.s.winMax;
    if (windows.length <= n) return windows;
    const first = windows.slice(0, n), active = windows.find(w => w.activated);
    if (active && !first.includes(active)) first[n - 1] = active;
    return first;
  }

  // Wheel: the previous / next window in list order (folded ones too), stopping at the ends.
  // Off: the event falls through to the island row, which switches workspace.
  WheelHandler {
    enabled: Config.s.wheelWin
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    margin: 3   // the whole row height, up to the screen edge
    property int turned: 0
    onWheel: event => {
      turned -= event.angleDelta.y;
      const n = Math.trunc(turned / 120), len = root.windows.length;
      if (!n || !len) return;
      turned -= n * 120;
      // From the window just asked for: `activated` may lag behind fast notches.
      const i = root.windows.findIndex(w => root.chase ? "0x" + w.address === root.chase : w.activated);
      const next = root.windows[i < 0 ? (n > 0 ? 0 : len - 1) : Math.max(0, Math.min(len - 1, i + n))];
      if (i >= 0 && next === root.windows[i]) return;
      const p = root.mapToItem(null, point.position.x, point.position.y);
      root.chase = "0x" + next.address;
      Hypr.focusWindowStay(root.chase, (root.monitor?.x ?? 0) + p.x, (root.monitor?.y ?? 0) + p.y);
    }
  }

  Repeater {
    model: root.listed
    Rectangle {
      id: cell
      required property HyprlandToplevel modelData
      readonly property bool on: modelData.activated
      readonly property string addr: "0x" + modelData.address
      readonly property string appId: modelData.wayland?.appId ?? modelData.lastIpcObject?.class ?? ""
      readonly property var entry: DesktopEntries.heuristicLookup(appId)
      readonly property bool wide: on && !root.vertical
      width: wide ? inner.implicitWidth + 4 : 26
      height: 26
      radius: Theme.radiusMd
      color: on ? Theme.accentContainer : "transparent"
      onOnChanged: if (on && root.chase === addr) follow.restart()
      Component.onCompleted: if (on && root.chase === addr) follow.restart()   // unfolded from "+N"
      Timer {
        id: follow
        interval: Theme.motionSlow + 50   // after the island has its new width
        onTriggered: {
          if (root.chase !== cell.addr) return;   // wheeled on to another window meanwhile
          root.chase = "";
          const p = cell.mapToItem(null, 13, 13);
          Hypr.moveCursor((root.monitor?.x ?? 0) + p.x, (root.monitor?.y ?? 0) + p.y);
        }
      }

      Row {
        id: inner
        anchors.verticalCenter: parent.verticalCenter
        x: cell.wide ? 2 : 0
        spacing: 2
        Item {
          width: cell.wide ? head.implicitWidth : 26
          height: 26
          StateLayer {
            area: hit
            radius: Theme.radiusMd
            tip: cell.modelData.title.slice(0, 60) + " · workspace " + cell.modelData.workspace?.name
          }
          Row {
            id: head
            anchors.verticalCenter: parent.verticalCenter
            x: cell.wide ? 0 : 4
            leftPadding: cell.wide ? 4 : 0
            rightPadding: cell.wide ? 4 : 0
            spacing: 6
            AppIcon { size: 18; icon: cell.entry?.icon ?? ""; name: cell.entry?.name ?? cell.appId; anchors.verticalCenter: parent.verticalCenter }
            Label {
              visible: cell.wide && Config.s.winTitle && text !== ""
              width: Math.min(150, implicitWidth)
              elide: Text.ElideRight
              text: cell.modelData.title
              font.pixelSize: Theme.textMd
              anchors.verticalCenter: parent.verticalCenter
            }
          }
          // allow-raw: window icon in the island row, three buttons
          MouseArea {
            id: hit
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
              if (mouse.button === Qt.MiddleButton) { if (Config.s.winMiddle) Hypr.closeWindow(cell.addr); }
              else if (mouse.button === Qt.RightButton || cell.on) root.island.windowMenuRequested(cell.addr);
              else {
                // The bar window starts at the monitor's top left.
                const p = mapToItem(null, mouse.x, mouse.y);
                root.chase = cell.addr;
                Hypr.focusWindowStay(cell.addr, (root.monitor?.x ?? 0) + p.x, (root.monitor?.y ?? 0) + p.y);
              }
            }
          }
        }
        IconButton {
          visible: cell.wide && Config.s.winButtons === "Both"
          anchors.verticalCenter: parent.verticalCenter
          flat: true; size: 22; iconSize: Theme.iconSm
          code: 0xF05AF
          tip: "Maximize"
          onClicked: Hypr.maximize(cell.addr)
        }
        IconButton {
          visible: cell.wide && Config.s.winButtons !== "None"
          anchors.verticalCenter: parent.verticalCenter
          flat: true; size: 22; iconSize: Theme.iconSm
          code: 0xF0156
          tip: "Close"
          iconColor: hovered ? Theme.danger : Theme.fgDim
          onClicked: Hypr.closeWindow(cell.addr)
        }
      }
    }
  }

  Rectangle {
    visible: root.windows.length > root.listed.length
    width: 26; height: 22
    radius: Theme.radiusSm
    color: Theme.subtle
    StateLayer { area: more; tip: "All windows" }
    Label { anchors.centerIn: parent; text: "+" + (root.windows.length - root.listed.length); font.pixelSize: Theme.textSm; font.weight: Font.DemiBold }
    // allow-raw: "+N" chip in the island row
    MouseArea { id: more; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: BarState.panel("overview", "open", root.island.monitorName) }   // the left island may be hidden: open pinned
  }
}
