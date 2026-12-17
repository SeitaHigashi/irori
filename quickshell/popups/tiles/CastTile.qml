pragma ComponentBehavior: Bound
import QtQuick
import qs.popups
import qs.services

CcTile {
  name: "Cast"
  order: 90
  code: 0xF0118
  on: Cast.active
  page: "CastPage"
  sub: !Cast.active ? "Off" : Cast.casting ? Cast.targetName : "Connecting…"
  usable: Cast.available   // needs GNOME Network Displays' daemon
  function toggle() { if (Cast.active) Cast.stop(); else return "CastPage"; }
}
