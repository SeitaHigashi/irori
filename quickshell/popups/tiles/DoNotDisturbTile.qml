pragma ComponentBehavior: Bound
import QtQuick
import qs.popups
import qs.services

CcTile {
  name: "Do Not Disturb"
  order: 30
  code: 0xF0F65
  on: Notifications.dnd
  sub: Notifications.dnd ? "On" : "Off"
  function toggle() { Notifications.setDnd(!Notifications.dnd); }
}
