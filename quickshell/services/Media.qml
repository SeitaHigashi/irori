pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.state

Singleton {
  // Prefer a playing player, else the first one.
  readonly property MprisPlayer player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
  readonly property string title: player?.trackTitle ?? ""
  readonly property string artist: player?.trackArtist ?? ""
  readonly property bool playing: player?.isPlaying ?? false
  readonly property real progress: player && player.length > 0 ? player.position / player.length : 0

  onTitleChanged: if (title) BarState.peek("center")

  // MprisPlayer.position is not pushed; poll it while playing.
  Timer {
    running: Media.playing
    interval: 1000
    repeat: true
    onTriggered: Media.player.positionChanged()
  }
}
