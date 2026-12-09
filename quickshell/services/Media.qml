pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.state

Singleton {
  id: root
  // The player picked in the media panel, else a playing one, else the first.
  property MprisPlayer pinned: null
  readonly property var players: Mpris.players.values
  readonly property MprisPlayer player: (players.includes(pinned) ? pinned : null)
    ?? players.find(p => p.isPlaying) ?? players[0] ?? null
  readonly property string title: player?.trackTitle ?? ""
  readonly property string artist: player?.trackArtist ?? ""
  readonly property bool playing: player?.isPlaying ?? false
  readonly property real progress: player && player.length > 0 ? player.position / player.length : 0

  function time(s) {
    s = Math.max(0, Math.floor(s));
    return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
  }

  onTitleChanged: if (title) BarState.peek("center")

  // MprisPlayer.position is not pushed; poll it while playing.
  Timer {
    running: root.playing
    interval: 1000
    repeat: true
    onTriggered: root.player.positionChanged()
  }
}
