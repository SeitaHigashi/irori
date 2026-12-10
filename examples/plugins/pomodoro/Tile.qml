import QtQuick

// Control Center tile: irori draws it from code / on / sub; a click calls toggle().
// Exists only while the Control Center is open (api.active), so its 1s tick does too.
Item {
  id: root
  required property var api
  readonly property var st: api.state
  property double now: Date.now()
  Timer {
    running: root.api.active && (root.st?.running ?? false)
    interval: 1000
    repeat: true
    onTriggered: root.now = Date.now()
  }

  readonly property int code: 0xF051B   // timer-outline
  readonly property bool on: st?.running ?? false
  readonly property string sub: !st ? "" : (st.mode === "focus" ? "Focus · " : "Break · ") + st.format(st.remaining(now))
  function toggle() { st?.toggle(); }
}
