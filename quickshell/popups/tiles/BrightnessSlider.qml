pragma ComponentBehavior: Bound
import QtQuick
import qs.popups
import qs.services

CcTile {
  name: "Brightness"
  order: 1010
  slider: true
  usable: Controls.brightness >= 0   // no backlight (the VM): left out
  code: 0xF00DF
  value: Controls.brightness
  function moved(v) { Controls.setBrightness(v); }
}
