pragma ComponentBehavior: Bound
import QtQuick
import qs.popups
import qs.services

CcTile {
  name: "Night Light"
  order: 40
  code: 0xF0599
  on: Controls.night
  sub: Controls.night ? Controls.nightK + "K" : "Off"
  function toggle() { Controls.night = !Controls.night; }
}
