pragma ComponentBehavior: Bound
import QtQuick
import qs.popups
import qs.services

CcTile {
  name: "Airplane"
  order: 50
  code: 0xF001D
  on: Controls.airplane
  sub: Controls.airplane ? "On" : "Off"
  function toggle() { Controls.setAirplane(!Controls.airplane); }
}
