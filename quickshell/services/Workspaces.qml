pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
  // ponytail: always shows 1..max(5, highest id on this monitor); ids living on another
  // monitor show as empty here. Per-monitor id ranges if multi-monitor setups need it.
  function forMonitor(monitorName) {
    const ws = Hyprland.workspaces.values.filter(w => w.id > 0 && w.monitor?.name === monitorName);
    const n = Math.max(5, ...ws.map(w => w.id));
    const out = [];
    for (let id = 1; id <= n; id++) {
      const w = ws.find(x => x.id === id);
      out.push({ id: id, active: w?.active ?? false, used: (w?.toplevels.values.length ?? 0) > 0 });
    }
    return out;
  }

  function go(id) { Hyprland.dispatch("workspace " + id); }
}
