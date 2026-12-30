pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs

Singleton {
  id: root
  // ponytail: always shows 1..max("Workspaces shown", highest id on this monitor); ids living on another
  // monitor show as empty here. Per-monitor id ranges if multi-monitor setups need it.
  function forMonitor(monitorName) {
    const ws = Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor?.name === monitorName);
    const n = Math.max(Config.s.wsShown, ...ws.map(w => w.id));
    const out = [];
    for (let id = 1; id <= n; id++) {
      const w = ws.find(x => x.id === id);
      out.push({ id: id, active: w?.active ?? false, used: (w?.toplevels.values.length ?? 0) > 0 });
    }
    return out;
  }

  function go(id) { Hypr.workspace(id); }
  // For a panel that holds the keyboard: close it first, then switch. Releasing the keyboard hands focus back
  // to the last window, which pulled the view back from an empty workspace.
  function goLater(id) { later.to = id; later.restart(); }
  Timer { id: later; property int to; interval: 100; onTriggered: root.go(to) }   // 0ms is too early
  // Wheel over an island row: the neighbour of the shown workspace, stopping at 1 and the last listed one.
  function step(monitor, d) {
    const cur = monitor?.activeWorkspace?.id ?? 0;
    const next = Math.max(1, Math.min(forMonitor(monitor?.name).length, cur + d));
    if (cur > 0 && next !== cur) go(next);
  }
}
