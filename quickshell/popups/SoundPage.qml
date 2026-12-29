pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.bar
import qs.services

// Control Center page behind the Speakers slider's ›: the output volume, then the output devices (sinks)
// and input devices (mics). A click makes one the default; streams that follow the default move with it.
// The lists follow Pipewire's node model (events only).
Column {
  id: root
  property bool active: false
  signal back()
  spacing: 10

  Keys.onEscapePressed: root.back()
  onActiveChanged: if (active) forceActiveFocus()

  PageHeader {
    width: parent.width
    title: "Sound"
    hasSwitch: false
    onBack: root.back()
  }

  component VolumeBar: Item {
    id: vb
    width: parent.width
    height: 14
    IconButton { x: -4; anchors.verticalCenter: parent.verticalCenter; size: 22; flat: true; iconColor: Theme.fg; code: Audio.muted ? 0xF075F : 0xF057E; tip: Audio.muted ? "Unmute" : "Mute"; onClicked: Audio.toggleMute() }
    Rectangle {
      id: track
      x: 24
      width: parent.width - x - 44
      height: 6
      radius: 3
      anchors.verticalCenter: parent.verticalCenter
      color: Theme.ink(0.1)
      Rectangle { width: parent.width * Math.min(1, Audio.percent / 100); height: parent.height; radius: 3; color: Theme.accent }
    }
    Label { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: Audio.percent + "%"; font.family: Theme.mono; font.pixelSize: Theme.textSm; color: Theme.dim(0.6) }
    // allow-raw: slider track, press and drag
    MouseArea {
      x: track.x
      width: track.width
      height: parent.height
      cursorShape: Qt.PointingHandCursor
      readonly property bool noClick: true
      function step(d) { Audio.setVolume(Math.max(0, Math.min(100, Audio.percent + 5 * d))); return false; }
      function set(mx) { Audio.setVolume(Math.round(Math.max(0, Math.min(1, mx / width)) * 100)); }
      onPressed: mouse => set(mouse.x)
      onPositionChanged: mouse => set(mouse.x)
    }
  }
  VolumeBar {}

  component DeviceList: Column {
    id: dl
    property var nodes: []
    property var current: null
    property string empty: ""
    signal picked(var node)
    width: parent.width
    spacing: 2
    Label { visible: dl.nodes.length === 0; leftPadding: 10; text: dl.empty; font.pixelSize: Theme.textMd; color: Theme.fgDim }
    Repeater {
      model: dl.nodes
      Rectangle {
        id: row
        required property var modelData
        readonly property bool sel: modelData === dl.current
        width: dl.width
        height: 36
        radius: Theme.radiusMd
        color: ma.pressed ? Theme.ink(0.14) : sel ? Theme.subtle : ma.containsMouse ? Theme.ink(0.08) : "transparent"
        Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; code: Audio.icon(row.modelData); font.pixelSize: Theme.iconLg; color: row.sel ? Theme.accent : Theme.fg }
        Label {
          x: 36
          width: parent.width - x - 32
          anchors.verticalCenter: parent.verticalCenter
          text: Audio.label(row.modelData)
          elide: Text.ElideRight
          font.pixelSize: Theme.textMd
          font.weight: row.sel ? Font.DemiBold : Font.Normal
        }
        Icon { visible: row.sel; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } code: 0xF012C; font.pixelSize: Theme.iconMd; color: Theme.accent }   // check
        // allow-raw: list row
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: dl.picked(row.modelData) }
      }
    }
  }

  SectionLabel { text: "OUTPUT" }
  DeviceList { nodes: Audio.outputs; current: Audio.sink; empty: "No output"; onPicked: n => Audio.setOutput(n) }
  Item {
    width: parent.width
    height: 22
    SectionLabel { anchors.verticalCenter: parent.verticalCenter; text: "INPUT" }
    IconButton {
      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
      visible: !!Audio.source
      size: 22
      flat: true
      iconColor: Audio.micOn ? Theme.fg : Theme.fgDim
      tip: Audio.micOn ? "Mute" : "Unmute"
      code: Audio.micOn ? 0xF036C : 0xF036D
      onClicked: Audio.setMic(!Audio.micOn)
    }
  }
  DeviceList { nodes: Audio.inputs; current: Audio.source; empty: "No input"; onPicked: n => Audio.setInput(n) }
}
