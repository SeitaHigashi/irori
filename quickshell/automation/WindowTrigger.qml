import QtQuick
import Quickshell
import Quickshell.Hyprland

// "Window opens": a new Hyprland window mapped. Hyprland's openwindow event carries
// "address,workspace,class,title" (newer versions) — use that directly; if it is only an address,
// wait for the toplevel list to catch up. config.app (optional) matches class or title.
QtObject {
  id: root
  required property var config
  required property var api
  signal triggered(var payload)

  function wanted(app, title) {
    const filter = String(root.config.app ?? "").trim().toLowerCase();
    return !filter || app.toLowerCase().includes(filter) || title.toLowerCase().includes(filter);
  }
  function fire(app, title) {
    if (wanted(app, title)) root.triggered({ app: app, title: title });
  }

  property Timer lookup: Timer {
    id: lookup
    property string address: ""
    interval: 80
    onTriggered: {
      const w = Hyprland.toplevels.values.find(x => x.address === address || "0x" + x.address === address);
      if (!w) return;
      root.fire(String(w.lastIpcObject?.class ?? ""), String(w.lastIpcObject?.title ?? ""));
    }
  }
  property Connections conn: Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event.name !== "openwindow") return;
      const data = String(event.data ?? "").trim();
      const parts = data.split(",");
      if (parts.length >= 4) {
        root.fire(parts[2], parts.slice(3).join(","));
        return;
      }
      lookup.address = parts[0].trim();
      Hyprland.refreshToplevels();
      lookup.restart();
    }
  }
}
