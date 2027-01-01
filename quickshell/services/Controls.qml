pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking as QsNet
import qs

// State behind the Control Center tiles that has no other home.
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

  // Airplane = every radio off; toggling it flips them all.
  readonly property bool airplane: !wifiOn && !btOn
  function setAirplane(on) { setWifi(!on); setBt(!on); }

  // Night light: hyprsunset runs only while on (killed when `running` drops).
  property bool night: false
  readonly property int nightK: 4500
  Process {
    running: root.night
    command: ["hyprsunset", "-t", String(root.nightK)]
    onStarted: repaintTimer.restart()
    onExited: repaintTimer.restart()
  }
  // Hyprland fades the new color matrix in (~0.5 s) without damaging anything, so a panel with self
  // refresh (ThinkPad eDP) keeps showing the old colors until something redraws. `repaint` maps a
  // transparent full-screen surface (bar/Repaint.qml) from the toggle until the fade has ended: its
  // map and unmap each damage the whole output once. Nothing runs between toggles.
  property bool repaint: false
  onNightChanged: damage()
  // Also after a monitor rule change (Display): Hyprland applies it on the next frame only.
  function damage() { repaint = true; repaintTimer.restart(); }
  Timer { id: repaintTimer; interval: 700; onTriggered: root.repaint = false }

  // Stay Awake: the tile sets `awake` (not saved, so a restart turns it off); automations hold it
  // while their condition is true (e.g. media playing), each under its own token. Bar windows hold
  // an IdleInhibitor on `inhibit`; nothing runs while it is off.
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

  // Brightness via brightnessctl; -1 = no backlight (the VM), the slider hides.
  property int brightness: -1
  function refreshBrightness() { brightnessProc.running = true; }
  function setBrightness(pct) {
    brightness = Math.max(1, Math.min(100, Math.round(pct)));
    Quickshell.execDetached(["brightnessctl", "-q", "set", brightness + "%"]);
  }
  Process {
    id: brightnessProc
    command: ["brightnessctl", "-m", "-c", "backlight"]
    // -m: "device,class,current,percent%,max"
    stdout: StdioCollector { onStreamFinished: root.brightness = parseInt(text.split(",")[3]) || -1 }
    onExited: code => { if (code !== 0) root.brightness = -1; }
  }
  Component.onCompleted: refreshBrightness()
}
