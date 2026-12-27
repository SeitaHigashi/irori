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
  property string kind: ""      // "volume", "mic", "brightness", "display", "output"
  readonly property bool disp: kind === "display"

  rowHeight: disp && Display.hasExternal ? 78 : 40
  leftPad: 16
  rightPad: 16
  spacing: 12
  show: allowed && kind !== ""

  function fire(k) {
    if (Date.now() - BarState.startedAt < 2000) return;   // services settling on startup
    kind = k;
    hide.restart();
  }
  // Display key: the four modes, the next one highlighted; it applies 1 s after the last press.
  Connections {
    target: Display
    function onCycled() { root.fire("display"); }
  }
  property real outputAt: 0
  function switching() { return Date.now() - outputAt < 400; }
  Timer { id: hide; interval: 1500; onTriggered: root.kind = "" }
  Connections {
    target: Audio
    // A new sink brings its own volume / mute: keep showing its name rather than switch to the bar.
    function onPercentChanged() { if (Audio.ready && !root.switching()) root.fire("volume"); }
    function onMutedChanged() { if (Audio.ready && !root.switching()) root.fire("volume"); }
    function onMicOnChanged() { root.fire("mic"); }
    // Default output changed (picked, headphones plugged, Bluetooth connected): name the new device.
    function onSinkChanged() { if (Audio.sink) { root.outputAt = Date.now(); root.fire("output"); } }
  }
  Connections {
    target: Controls
    function onBrightnessChanged() { root.fire("brightness"); }
  }

  readonly property int value: kind === "brightness" ? Controls.brightness
    : kind === "mic" ? (Audio.micOn ? 100 : 0)
    : Audio.muted ? 0 : Audio.percent

  Row {
    visible: root.disp && Display.hasExternal
    anchors.verticalCenter: parent.verticalCenter
    spacing: 4
    Repeater {
      model: [
        { mode: "extend", name: "Extend", code: 0xF037A },
        { mode: "mirror", name: "Mirror", code: 0xF0191 },
        { mode: "external", name: "External", code: 0xF0379 },
        { mode: "internal", name: "Built-in", code: 0xF0322 }
      ]
      Rectangle {
        id: opt
        required property var modelData
        required property int index
        readonly property bool hi: Display.pending === index
        width: 76; height: 62; radius: Theme.radiusMd
        color: hi ? Theme.accent : "transparent"
        Column {
          anchors.centerIn: parent
          spacing: 4
          Icon { anchors.horizontalCenter: parent.horizontalCenter; code: opt.modelData.code; font.pixelSize: Theme.iconXl; color: opt.hi ? Theme.onAccent : Theme.fg }
          Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: (Display.mode === opt.modelData.mode ? "• " : "") + opt.modelData.name
            font.pixelSize: Theme.textSm
            font.weight: Font.DemiBold
            color: opt.hi ? Theme.onAccent : Theme.fg
          }
        }
      }
    }
  }
  Icon {
    visible: !root.disp || !Display.hasExternal
    anchors.verticalCenter: parent.verticalCenter
    font.pixelSize: Theme.iconLg
    code: root.kind === "brightness" ? 0xF00DF
        : root.kind === "mic" ? (Audio.micOn ? 0xF036C : 0xF036D)
        : root.disp ? 0xF0379
        : root.kind === "output" ? Audio.icon(Audio.sink)
        : Audio.muted ? 0xF075F : 0xF057E
  }
  Label {
    visible: root.kind === "output"
    width: 220
    anchors.verticalCenter: parent.verticalCenter
    elide: Text.ElideRight
    text: Audio.label(Audio.sink)
    font.pixelSize: Theme.textMd
    font.weight: Font.DemiBold
  }
  Rectangle {
    visible: !root.disp && root.kind !== "output"
    width: 220; height: 6; radius: 3
    anchors.verticalCenter: parent.verticalCenter
    color: Theme.ink(0.1)
    Rectangle { width: parent.width * Math.min(1, root.value / 100); height: 6; radius: 3; color: Theme.accent }
  }
  Label {
    visible: root.disp && !Display.hasExternal
    anchors.verticalCenter: parent.verticalCenter
    text: "No external display"
    font.pixelSize: Theme.textMd
  }
  Label {
    visible: !root.disp
    width: 40
    anchors.verticalCenter: parent.verticalCenter
    horizontalAlignment: Text.AlignRight
    text: root.kind === "mic" ? (Audio.micOn ? "On" : "Muted") : root.kind === "volume" && Audio.muted ? "Muted" : root.value + "%"
    font.family: Theme.mono
    font.pixelSize: Theme.textMd
  }
}
