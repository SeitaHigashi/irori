import QtQuick
import Quickshell.Services.UPower
import qs.services

// "Charger plugged in / unplugged": UPower onBattery crossing. `wantPlugged` picks which way.
QtObject {
  id: root
  required property var config
  required property var api
  property bool wantPlugged: true
  signal triggered(var payload)

  property bool lastOnBattery: UPower.onBattery
  Component.onCompleted: lastOnBattery = UPower.onBattery
  property Connections conn: Connections {
    target: UPower
    function onOnBatteryChanged() {
      const on = UPower.onBattery;
      if (on === root.lastOnBattery) return;
      root.lastOnBattery = on;
      if (UPower.onBattery !== root.wantPlugged)
        root.triggered({ percent: Battery.percent });
    }
  }
}
