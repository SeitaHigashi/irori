pragma ComponentBehavior: Bound
import QtQuick
import qs.popups
import qs.services

CcTile {
  name: "Speakers"
  order: 1000
  slider: true
  code: Audio.muted ? 0xF075F : Audio.icon(Audio.sink)
  sub: Audio.label(Audio.sink)
  page: "SoundPage"
  value: Audio.percent
  iconClickable: true
  function moved(v) { Audio.setVolume(v); }
  function iconClicked() { Audio.toggleMute(); }
}
