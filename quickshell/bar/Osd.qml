import QtQuick
import qs
import qs.state
import qs.services

// Volume / mic mute / brightness change, hanging from the top center for 1.5 s.
// ponytail: brightness only fires for changes made through the shell (Controls.setBrightness);
// watch the backlight device if hardware keys should show it too.
Island {
  id: root
  property bool allowed: true   // focused monitor, bar not shown, no fullscreen window
  property string kind: ""      // "volume", "mic", "brightness"

  rowHeight: 40
  leftPad: 16
  rightPad: 16
  spacing: 12
  show: allowed && kind !== ""

  function fire(k) {
    if (Date.now() - BarState.startedAt < 2000) return;   // services settling on startup
    kind = k;
    hide.restart();
  }
  Timer { id: hide; interval: 1500; onTriggered: root.kind = "" }
  Connections {
    target: Audio
    function onPercentChanged() { if (Audio.ready) root.fire("volume"); }
    function onMutedChanged() { if (Audio.ready) root.fire("volume"); }
    function onMicOnChanged() { root.fire("mic"); }
  }
  Connections {
    target: Controls
    function onBrightnessChanged() { root.fire("brightness"); }
  }

  readonly property int value: kind === "brightness" ? Controls.brightness
    : kind === "mic" ? (Audio.micOn ? 100 : 0)
    : Audio.muted ? 0 : Audio.percent

  Icon {
    anchors.verticalCenter: parent.verticalCenter
    font.pixelSize: 16
    code: root.kind === "brightness" ? 0xF00DF
        : root.kind === "mic" ? (Audio.micOn ? 0xF036C : 0xF036D)
        : Audio.muted ? 0xF075F : 0xF057E
  }
  Rectangle {
    width: 220; height: 6; radius: 3
    anchors.verticalCenter: parent.verticalCenter
    color: Qt.rgba(0, 0, 0, 0.1)
    Rectangle { width: parent.width * Math.min(1, root.value / 100); height: 6; radius: 3; color: Theme.accent }
  }
  Label {
    width: 40
    anchors.verticalCenter: parent.verticalCenter
    horizontalAlignment: Text.AlignRight
    text: root.kind === "mic" ? (Audio.micOn ? "On" : "Muted") : root.value + "%"
    font.family: Theme.mono
    font.pixelSize: 12
  }
}
