pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// fcitx5 state via fcitx5-remote: 2 = active (あ), 1 / 0 (no focused input) = A; hidden if it fails.
// Polled every second only while the indicator can be seen (a Viewer is active), and once at startup.
Singleton {
  id: root
  property int viewers: 0   // Viewer count: indicators on screen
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
  onViewersChanged: if (viewers > 0) poll.running = true
  Component.onCompleted: poll.running = true
  Timer { running: root.viewers > 0; repeat: true; interval: 1000; onTriggered: poll.running = true }
}
