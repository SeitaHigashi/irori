pragma ComponentBehavior: Bound
import QtQuick
import qs.popups
import qs.services

CcTile {
  name: "Microphone"
  order: 60
  code: Audio.micOn ? 0xF036C : 0xF036D
  on: Audio.micOn
  sub: !Audio.source ? "No input" : Audio.micOn ? (Audio.source.description || "On") : "Muted"
  function toggle() { Audio.setMic(!Audio.micOn); }
}
