pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Who is capturing: Pipewire input streams. Mic = audio input stream, camera / screen share =
// any video stream. Uses node.type: `properties` stays empty for nodes nobody tracks.
// The visualizer's own cava stream (node.name "cava") captures the sink monitor, not a mic: skip it.
Singleton {
  readonly property var streams: Pipewire.nodes.values.filter(n => n.isStream && n.name !== "cava")
  readonly property bool mic: streams.some(n => n.type === PwNodeType.AudioInStream)
  readonly property bool video: streams.some(n => (n.type & PwNodeType.Video) !== 0)
}
