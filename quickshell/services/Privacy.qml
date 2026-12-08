pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Who is capturing: Pipewire input streams. Mic = audio input stream, camera / screen share =
// any video stream. Uses node.type: `properties` stays empty for nodes nobody tracks.
Singleton {
  readonly property var streams: Pipewire.nodes.values.filter(n => n.isStream)
  readonly property bool mic: streams.some(n => n.type === PwNodeType.AudioInStream)
  readonly property bool video: streams.some(n => (n.type & PwNodeType.Video) !== 0)
}
