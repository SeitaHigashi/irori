import QtQuick
import qs.services

// "Media starts playing / pauses": fires when Media.playing changes. `want` picks which way.
QtObject {
  id: root
  required property var config
  required property var api
  property bool want: true
  signal triggered(var payload)

  property Connections conn: Connections {
    target: Media
    function onPlayingChanged() {
      if (Media.playing !== root.want) return;
      const p = Media.player;
      root.triggered({
        title: String(p?.trackTitle ?? ""), artist: String(p?.trackArtist ?? ""), player: String(p?.identity ?? "")
      });
    }
  }
}
