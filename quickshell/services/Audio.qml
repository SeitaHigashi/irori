pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.state

Singleton {
  readonly property PwNode sink: Pipewire.defaultAudioSink
  readonly property bool ready: sink?.ready ?? false
  readonly property int percent: Math.round((sink?.audio?.volume ?? 0) * 100)
  readonly property bool muted: sink?.audio?.muted ?? false
  function setVolume(pct) { if (sink?.audio) sink.audio.volume = Math.max(0, Math.min(100, pct)) / 100; }

  readonly property PwNode source: Pipewire.defaultAudioSource
  readonly property bool micOn: !!source?.audio && !source.audio.muted
  function setMic(on) { if (source?.audio) source.audio.muted = !on; }

  onPercentChanged: if (ready) BarState.peek("right")
  onMutedChanged: if (ready) BarState.peek("right")

  // Node properties (volume) are only populated for tracked objects.
  PwObjectTracker { objects: [Audio.sink, Audio.source] }
}
