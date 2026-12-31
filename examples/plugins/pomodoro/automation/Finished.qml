import QtQuick

// Automation trigger pomodoro.finished: fires when a focus or break period ends. `config.mode`
// ("focus" / "break"; empty = any) narrows it down. Created per enabled automation.
QtObject {
  id: root
  required property var api
  required property var config
  signal triggered(var payload)

  property Connections conn: Connections {
    target: root.api.state
    function onFinished(mode) {
      if (root.config.mode && root.config.mode !== mode) return;
      root.triggered({ mode: mode });
    }
  }
}
