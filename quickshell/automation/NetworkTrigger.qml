import QtQuick
import qs.services

// "Network connects / disconnects": fires when Network.connected changes. `want` picks which way
// (set by the two built-in definitions).
QtObject {
  id: root
  required property var config
  required property var api
  property bool want: true
  signal triggered(var payload)

  property Connections conn: Connections {
    target: Network
    function onConnectedChanged() {
      if (Network.connected === root.want) root.triggered({ network: Network.label });
    }
  }
}
