import QtQuick
import qs.services

// "Battery reaches N%": fires when the battery falls from above config.percent to that level or below.
QtObject {
  id: root
  required property var config
  required property var api
  signal triggered(var payload)

  property real last: Battery.percent
  Component.onCompleted: last = Battery.percent
  property Connections conn: Connections {
    target: Battery
    function onPercentChanged() {
      const p = Battery.percent;
      const level = Number(root.config.percent ?? 20);
      if (Battery.present && level > 0 && root.last > level && p <= level)
        root.triggered({ percent: p });
      root.last = p;
    }
  }
}
