import QtQuick
import Quickshell.Hyprland

// "Workspace changes": the focused monitor's workspace changed. Hyprland sends both "workspace" and
// "workspacev2" for one change; ignore a second event within 200ms.
QtObject {
  id: root
  required property var config
  required property var api
  signal triggered(var payload)

  property double last: 0
  property Connections conn: Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event.name !== "workspace" && event.name !== "workspacev2") return;
      const now = Date.now();
      if (now - root.last < 200) return;
      root.last = now;
      root.triggered({ workspace: String(event.data ?? "").trim() });
    }
  }
}
