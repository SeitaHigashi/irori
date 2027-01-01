import QtQuick
import Quickshell.Wayland

// "Idle for N minutes": fires when the Wayland idle timeout is reached. IdleInhibitors (Stay Awake,
// e.g. the seeded Stay awake while playing automation) are respected, so those keep it from counting as idle.
QtObject {
  id: root
  required property var config
  required property var api
  signal triggered(var payload)

  readonly property int minutes: Math.max(1, Math.min(240, Math.round(Number(config.minutes) || 15)))
  property IdleMonitor monitor: IdleMonitor {
    timeout: root.minutes * 60   // IdleMonitor.timeout is in seconds
    respectInhibitors: true
    enabled: true
  }
  property Connections conn: Connections {
    target: root.monitor
    function onIsIdleChanged() {
      if (root.monitor.isIdle) root.triggered({ minutes: root.minutes });
    }
  }
}
