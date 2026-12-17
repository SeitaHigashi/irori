pragma ComponentBehavior: Bound
import QtQuick
import qs.popups
import qs.services

CcTile {
  name: "Wi‑Fi"
  order: 10
  code: Controls.wifiOn ? 0xF05A9 : 0xF05AA
  on: Controls.wifiOn
  page: "WifiPage"
  sub: !Controls.wifiOn ? "Off" : Network.wifiBusy ? "Connecting…" : Network.isWifi ? Network.label : "Not connected"
  function toggle() { Controls.setWifi(!Controls.wifiOn); }
}
