pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.state
import qs.services

// Alt+Tab over every window of every workspace (design doc: Alt+Tab). Hyprland owns the keys: its binds
// send `hl.dsp.event("alttab <verb>")` (socket2 `custom>>alttab next`), so fast taps stay in order and
// nothing is spawned. The most-recently-used order comes from activewindow events: nothing polls.
// The panel (popups/AltTab.qml) shows only after showMs, so a quick tap just goes back one window.
Singleton {
  id: root
  property var mru: []          // window addresses (hex, no 0x), newest first
  property bool hasActive: true // false: no window focused, so the first Tab picks the newest one
  property var windows: []      // HyprlandToplevels of the open switcher, frozen while it is up
  property int index: 0
  property bool open: false
  property string monitor: ""
  readonly property int showMs: 120

  function order() {
    const all = Hyprland.toplevels.values.filter(w => w.workspace);
    const rank = w => {
      const i = mru.indexOf(w.address);
      return i >= 0 ? i : 1000 + (w.lastIpcObject?.focusHistoryID ?? 999);
    };
    return all.slice().sort((a, b) => rank(a) - rank(b));
  }

  function step(d) {
    if (!open) {
      const list = order();
      if (!list.length) return;
      windows = list;
      const first = hasActive ? (d > 0 ? 1 : list.length - 1) : (d > 0 ? 0 : list.length - 1);
      index = first % list.length;
      monitor = BarState.focused();
      open = true;
      delay.restart();
      return;
    }
    if (windows.length) index = (index + d + windows.length) % windows.length;
  }

  function cancel() {
    if (!open) return;
    open = false;
    delay.stop();
    BarState.panel("alttab", "close", monitor);
    windows = [];
  }

  function commit(i) {
    if (!open) return;
    const w = windows[i ?? index];
    cancel();
    if (!w) return;
    Hypr.focusWindow("0x" + w.address);
    Hypr.raiseWindow("0x" + w.address);
  }

  function closeSelected() {
    const w = windows[index];
    if (!open || !w) return;
    Hypr.closeWindow("0x" + w.address);
    windows = windows.filter(x => x !== w);
    if (!windows.length) cancel();
    else index = Math.min(index, windows.length - 1);
  }

  Timer { id: delay; interval: root.showMs; onTriggered: BarState.panel("alttab", "open", root.monitor) }

  // Fills lastIpcObject.focusHistoryID for windows focused before the shell started.
  Component.onCompleted: Hyprland.refreshToplevels()

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event.name === "activewindowv2") {
        const a = event.data.trim();
        root.hasActive = a !== "" && a !== ",";
        if (root.hasActive) root.mru = [a].concat(root.mru.filter(x => x !== a));
      } else if (event.name === "closewindow") {
        root.mru = root.mru.filter(x => x !== event.data);
        const w = root.windows.find(x => x.address === event.data);
        if (w) {
          root.windows = root.windows.filter(x => x !== w);
          if (root.open && !root.windows.length) root.cancel();
          else root.index = Math.max(0, Math.min(root.index, root.windows.length - 1));
        }
      } else if (event.name === "custom" && event.data.startsWith("alttab ")) {
        root.run(event.data.slice(7));
      }
    }
  }

  function run(verb) {
    if (verb === "next") step(1);
    else if (verb === "prev") step(-1);
    else if (verb === "commit") commit();
    else if (verb === "cancel") cancel();
    else if (verb === "close") closeSelected();
  }

  // For tests and scripts: the same verbs, plus `status`.
  IpcHandler {
    target: "alttab"
    function next(): void { root.run("next"); }
    function prev(): void { root.run("prev"); }
    function commit(): void { root.run("commit"); }
    function cancel(): void { root.run("cancel"); }
    function close(): void { root.run("close"); }
    function status(): string {
      return JSON.stringify({ open: root.open, index: root.index,
        windows: (root.open ? root.windows : root.order()).map(w => w.title) });
    }
  }
}
