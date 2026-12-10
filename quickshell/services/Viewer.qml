import QtQuick

// Tells a polling service that something on screen shows its value: while any Viewer of a
// service is active, service.viewers > 0 and it keeps its timer / process running.
QtObject {
  required property var target
  property bool active: false
  property bool counted: false
  function sync() {
    if (active === counted) return;
    counted = active;
    target.viewers += active ? 1 : -1;
  }
  onActiveChanged: sync()
  Component.onCompleted: sync()
  Component.onDestruction: { active = false; sync(); }
}
