import QtQuick
import qs.services

// "While media is playing": a stateful trigger. `active` is true while Media.playing; the host
// reads it once on attach and receives `triggered` on every change so the actions can end.
QtObject {
  id: root
  required property var config
  required property var api
  signal triggered(var payload)

  property bool active: Media.playing
  onActiveChanged: {
    const p = Media.player;
    root.triggered({
      active: root.active,
      title: String(p?.trackTitle ?? ""), artist: String(p?.trackArtist ?? ""), player: String(p?.identity ?? "")
    });
  }
}
