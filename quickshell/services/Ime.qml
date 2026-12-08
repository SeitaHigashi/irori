pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// fcitx5 state via fcitx5-remote: 2 = active (あ), 1 / 0 (no focused input) = A; hidden if it fails.
// ponytail: polled every second; switch to fcitx5's D-Bus signals if the poll shows up anywhere.
Singleton {
  id: root
  property int state: -1   // -1 = fcitx5 not running / not installed
  readonly property bool present: state >= 0
  readonly property bool active: state === 2
  function toggle() { Quickshell.execDetached(["fcitx5-remote", "-t"]); poll.running = true; }

  Process {
    id: poll
    command: ["fcitx5-remote"]
    stdout: StdioCollector { onStreamFinished: root.state = parseInt(text) || 0 }
    onExited: code => { if (code !== 0) root.state = -1; }
  }
  Timer { running: true; repeat: true; interval: 1000; onTriggered: poll.running = true }
}
