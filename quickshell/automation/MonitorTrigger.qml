import QtQuick
import qs.services

// "Monitor connects / disconnects": the set of connected monitors changed. Display reads
// `hyprctl monitors all -j` after Hyprland's monitor events, so layout switches and config reloads
// keep the same set (and disabled monitors stay in it). Already-connected monitors at start or
// when the automation is created never fire. `wantConnected` picks which direction.
QtObject {
  id: root
  required property var config
  required property var api
  property bool wantConnected: true
  signal triggered(var payload)

  property bool primed: false
  property var known: ({})

  function snapshot(list) {
    const out = {};
    for (const m of list ?? []) {
      const name = String(m?.name ?? "");
      if (!name) continue;
      out[name] = {
        name: name,
        description: String(m.description ?? "").trim(),
        enabled: !m.disabled
      };
    }
    return out;
  }
  function wanted(m) {
    const pick = String(root.config.monitor ?? "");
    return !pick || pick === m.name;
  }
  function sync() {
    const list = Display.monitors ?? [];
    if (!root.primed) {
      // The first read may arrive after the trigger is created: remember it without firing.
      if (!list.length) return;
      root.known = root.snapshot(list);
      root.primed = true;
      return;
    }
    const next = root.snapshot(list);
    const added = [], removed = [];
    for (const name of Object.keys(next)) if (!root.known[name]) added.push(next[name]);
    for (const name of Object.keys(root.known)) if (!next[name]) removed.push(root.known[name]);
    root.known = next;
    for (const m of root.wantConnected ? added : removed)
      if (root.wanted(m)) root.triggered({ monitor: m.name, description: m.description, enabled: m.enabled });
  }

  Component.onCompleted: sync()
  property Connections conn: Connections {
    target: Display
    function onMonitorsChanged() { root.sync(); }
  }
}
