pragma ComponentBehavior: Bound
import QtQuick
import qs.popups
import qs.services

CcTile {
  name: "Bluetooth"
  order: 20
  code: Controls.btOn ? 0xF00AF : 0xF00B2
  on: Controls.btOn
  page: Controls.bt ? "BluetoothPage" : ""
  sub: !Controls.bt ? "No adapter" : !Controls.btOn ? "Off" : Controls.btBusy ? "Connecting…" : Controls.btDevice || "On"
  function toggle() { Controls.setBt(!Controls.btOn); }
}
