import QtQuick
import Quickshell.Services.UPower
import qs.services

// "Battery reaches N%": fires when the battery becomes at or below config.percent, optionally
// only on battery power. `atStart` also fires once if that is already true on attach.
QtObject {
  id: root
  required property var config
  required property var api
  signal triggered(var payload)

  readonly property int level: Math.max(1, Math.min(100, Math.round(Number(config.percent ?? 20))))
  readonly property bool onlyOnBattery: config.onBattery === true
  readonly property bool atStart: config.atStart === true
  property bool below: false

  function lowNow() {
    return Battery.present && root.level > 0 && Battery.percent <= root.level
      && (!root.onlyOnBattery || UPower.onBattery);
  }
  function evaluate() {
    const now = root.lowNow();
    if (now && !root.below) root.triggered({ percent: Battery.percent });
    root.below = now;
  }

  Component.onCompleted: {
    const now = root.lowNow();
    root.below = now;
    // After the host has connected `triggered` (createObject finishes first).
    if (root.atStart && now) Qt.callLater(function() {
      if (root.atStart && root.below) root.triggered({ percent: Battery.percent, initial: true });
    });
  }
  property Connections batteryConn: Connections {
    target: Battery
    function onPercentChanged() { root.evaluate(); }
    function onPresentChanged() { root.evaluate(); }
  }
  property Connections powerConn: Connections {
    target: UPower
    function onOnBatteryChanged() { root.evaluate(); }
  }
}
