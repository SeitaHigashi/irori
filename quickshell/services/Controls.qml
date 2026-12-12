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
  Process { running: root.night; command: ["hyprsunset", "-t", String(root.nightK)] }

  // Stay Awake: the tile (not saved, so a restart turns it off) or, with "Stay awake while playing",
  // media playing. Bar windows hold an IdleInhibitor on `inhibit`; nothing runs while it is off.
  property bool awake: false
  readonly property bool awakeMedia: Config.s.awakeMedia && Media.playing
  readonly property bool inhibit: awake || awakeMedia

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
