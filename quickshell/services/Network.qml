pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking
import qs.state

// Quickshell.Networking (NetworkManager backend) replaces the doc's nmcli Process.
Singleton {
  readonly property var devices: Networking.devices?.values ?? []
  readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) ?? null
  readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
  readonly property var wifiNet: wifi?.networks.values.find(n => n.connected) ?? null
  // A network being joined (the Wi‑Fi tile reads "Connecting…").
  readonly property bool wifiBusy: wifi?.networks.values.some(n => n.stateChanging && !n.connected) ?? false

  readonly property bool connected: wifiNet !== null || wired !== null
  readonly property bool isWifi: wifiNet !== null
  readonly property int strength: Math.round((wifiNet?.signalStrength ?? 0) * 100)
  readonly property string label: wifiNet?.name ?? (wired ? "Wired" : "Offline")

  onLabelChanged: BarState.peekItem("Network")
}
