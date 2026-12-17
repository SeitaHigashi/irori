pragma ComponentBehavior: Bound
import QtQuick
import qs.popups
import qs.services

CcTile {
  name: "Stay Awake"
  order: 70
  code: 0xF0176
  on: Controls.inhibit
  sub: Controls.awake ? "On" : Controls.awakeMedia ? "Playing" : "Off"
  function toggle() { Controls.awake = !Controls.awake; }
}
