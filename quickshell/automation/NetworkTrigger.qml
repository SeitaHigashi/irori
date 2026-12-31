import QtQuick
import qs.services

// "Network connects / disconnects": fires when Network.connected changes. `want` picks which way
// (set by the two built-in definitions). config.network, when set, keeps only that network (part
// of the SSID or "Wired"). On disconnect Network.label may already read "Offline", so remember the
// last connected name.
QtObject {
  id: root
  required property var config
  required property var api
  property bool want: true
  signal triggered(var payload)

  property string lastLabel: ""
  function remember() {
    if (Network.connected && Network.label !== "Offline") root.lastLabel = Network.label;
  }
  function wanted(name) {
    const filter = String(root.config.network ?? "").trim().toLowerCase();
    return !filter || String(name ?? "").toLowerCase().includes(filter);
  }
  function fire() {
    if (!root.lastLabel || !root.wanted(root.lastLabel)) return;
    root.triggered({ network: root.lastLabel });
  }

  Component.onCompleted: remember()
  property Connections conn: Connections {
    target: Network
    function onLabelChanged() {
      if (Network.connected) root.remember();
    }
    function onConnectedChanged() {
      if (Network.connected) {
        root.remember();
        if (root.want) root.fire();
      } else if (!root.want) {
        root.fire();
      }
    }
  }
}
