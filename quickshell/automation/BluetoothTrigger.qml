import QtQuick
import qs.services

// "Bluetooth device connects / disconnects": Controls.btConnected tracks the connected devices of
// the default adapter. The first snapshot is remembered without firing; later diffs fire for
// connects (wantConnected) or disconnects. Turning Bluetooth off disconnects its devices; without
// an adapter nothing fires.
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
    for (const d of list ?? []) {
      const address = String(d?.address ?? "");
      if (!address) continue;
      out[address] = { name: String(d.name ?? ""), address: address };
    }
    return out;
  }
  function wanted(d) {
    const filter = String(root.config.device ?? "").trim().toLowerCase();
    return !filter || d.name.toLowerCase().includes(filter) || d.address.toLowerCase().includes(filter);
  }
  function sync() {
    if (!Controls.bt) return;
    const next = root.snapshot(Controls.btConnected);
    if (!root.primed) {
      root.known = next;
      root.primed = true;
      return;
    }
    const added = [], removed = [];
    for (const a of Object.keys(next)) if (!root.known[a]) added.push(next[a]);
    for (const a of Object.keys(root.known)) if (!next[a]) removed.push(root.known[a]);
    root.known = next;
    for (const d of root.wantConnected ? added : removed)
      if (root.wanted(d)) root.triggered({ device: d.name, address: d.address });
  }

  Component.onCompleted: if (Controls.bt) { known = snapshot(Controls.btConnected); primed = true; }
  property Connections conn: Connections {
    target: Controls
    function onBtConnectedChanged() { root.sync(); }
    function onBtChanged() {
      if (!Controls.bt) { root.known = ({}); root.primed = false; return; }
      if (!root.primed) root.sync();
    }
  }
}
