import QtQuick
import Quickshell.Windows

// Windows version of automation/IdleTrigger.qml: the port has no IdleMonitor, so this polls the last input time.
// shortcut: Stay Awake doesn't keep it from counting as idle, add the check when an automation relies on that.
QtObject {
  id: root
  required property var config
  required property var api
  signal triggered(var payload)

  readonly property int minutes: Math.max(1, Math.min(240, Math.round(Number(config.minutes) || 15)))
  property bool idle: false
  onIdleChanged: if (idle) triggered({ minutes: minutes })
  property Timer poll: Timer {
    interval: 15000
    running: true
    repeat: true
    onTriggered: root.idle = IdlePower.idleSeconds() >= root.minutes * 60
  }
}
