pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking as QsNet
import Quickshell.Windows as Win

// Windows version of services/Controls.qml: night light and brightness through the port instead of hyprsunset and
// brightnessctl. The radios and Stay Awake are the same as in the shared file.
Singleton {
  id: root

  readonly property var bt: Bluetooth.defaultAdapter
  readonly property bool btOn: bt?.enabled ?? false
  readonly property string btDevice: bt?.devices.values.find(d => d.connected)?.name ?? ""
  readonly property var btConnected: (bt?.devices.values ?? []).filter(d => d.connected).map(d => ({ name: d.name, address: d.address }))
  readonly property bool btBusy: bt?.devices.values.some(d => d.state === BluetoothDeviceState.Connecting || d.pairing) ?? false
  function setBt(on) { if (bt) bt.enabled = on; }

  readonly property bool wifiOn: QsNet.Networking.wifiEnabled
  function setWifi(on) { QsNet.Networking.wifiEnabled = on; }

  readonly property bool airplane: !wifiOn && !btOn
  function setAirplane(on) { setWifi(!on); setBt(!on); }

  // The port puts the colors back when irori quits.
  property bool night: false
  readonly property int nightK: 4500
  onNightChanged: if (night) Win.NightLight.enable(nightK); else Win.NightLight.disable()
  // Windows redraws by itself (bar/Repaint.qml is a Hyprland workaround).
  readonly property bool repaint: false
  function damage() {}

  property bool awake: false
  property var awakeHolds: ({})
  function setAwakeHold(key, on) {
    const k = String(key);
    const h = Object.assign({}, awakeHolds);
    if (on) h[k] = true; else delete h[k];
    awakeHolds = h;
  }
  readonly property bool awakeAuto: Object.keys(awakeHolds).length > 0
  readonly property bool inhibit: awake || awakeAuto

  // shortcut: the slider follows the first screen, give it a screen when someone dims a second one.
  readonly property string dimScreen: Quickshell.screens[0]?.name ?? ""
  property bool ddc: false
  property int brightness: -1   // -1 = can't be changed, the slider hides
  function refreshBrightness() { if (dimScreen) Win.Brightness.query(dimScreen); }
  function setBrightness(pct) {
    brightness = Math.max(1, Math.min(100, Math.round(pct)));
    Win.Brightness.setBrightness(dimScreen, ddc, brightness / 100);
  }
  Connections {
    target: Win.Brightness
    function onQueried(name, available, isDdc, value) {
      if (name !== root.dimScreen) return;
      root.ddc = isDdc;
      root.brightness = available ? Math.round(value * 100) : -1;
    }
    function onSystemBrightnessChanged(name, value) { if (name === root.dimScreen) root.brightness = Math.round(value * 100); }
  }
  Component.onCompleted: refreshBrightness()
}
