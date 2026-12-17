pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.popups
import qs.services

CcTile {
  name: "Low Battery"
  order: 80
  code: 0xF032A
  on: LowBattery.active
  sub: LowBattery.auto ? "Auto · " + Battery.percent + "%" : LowBattery.active ? "On"
    : Battery.present && Config.s.lbAuto > 0 ? "Auto at " + Config.s.lbAuto + "%" : "Off"
  function toggle() { LowBattery.toggle(); }
}
