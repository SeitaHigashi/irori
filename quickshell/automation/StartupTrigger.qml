import QtQuick
import qs.services

// "When irori starts" trigger: fires once when the shell has finished starting (Automation.boot).
// Created after boot (an automation added later): never fires.
QtObject {
  id: root
  required property var config
  required property var api
  signal triggered(var payload)

  property bool fired: false
  property Connections conn: Connections {
    target: Automation
    function onBoot() {
      if (root.fired) return;
      root.fired = true;
      root.triggered({});
    }
  }
  Component.onCompleted: if (Automation.booted) root.fired = true
}
