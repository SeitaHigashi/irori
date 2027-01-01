pragma ComponentBehavior: Bound
import QtQuick
import qs.popups
import qs.services

CcTile {
  name: "Low Battery"
  order: 80
  code: 0xF032A
  on: LowBattery.active
  sub: LowBattery.auto ? "Auto · " + Battery.percent + "%" : LowBattery.active ? "On" : "Off"
  function toggle() { LowBattery.toggle(); }
}
