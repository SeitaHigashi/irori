pragma Singleton
import QtQml
import Quickshell.Windows as Win

// Quickshell.Networking for the Windows port, which has no such module: the parts irori reads, on top of
// Quickshell.Windows' Network.
// shortcut: only the connected Wi-Fi network is listed, map Win.Network.networks when the Wi-Fi page is ported.
QtObject {
  id: root
  // Without an adapter this reads true, as NetworkManager has it: false would show as airplane mode.
  readonly property bool radioOn: Win.Network.wifiRadioOn || !Win.Network.wifiAdapterPresent
  property bool wifiEnabled: true
  property Binding radio: Binding { root.wifiEnabled: root.radioOn }
  onWifiEnabledChanged: if (wifiEnabled !== radioOn) Win.Network.setWifiRadioEnabled(wifiEnabled)

  readonly property var devices: ({ values: Win.Network.wifiAdapterPresent ? [wired, wifi] : [wired] })

  readonly property QtObject wired: QtObject {
    readonly property int type: DeviceType.Wired
    readonly property bool connected: Win.Network.ethernetConnected
  }
  readonly property QtObject wifi: QtObject {
    readonly property int type: DeviceType.Wifi
    readonly property bool connected: active.connected
    property bool scannerEnabled: false
    readonly property var networks: ({ values: active.name ? [active] : [] })
  }
  readonly property QtObject active: QtObject {
    readonly property string name: Win.Network.activeSsid || Win.Network.wifiConnectingSsid
    readonly property bool connected: Win.Network.activeSsid !== ""
    readonly property bool stateChanging: Win.Network.wifiConnecting
    readonly property int state: stateChanging ? ConnectionState.Connecting : connected ? ConnectionState.Connected : ConnectionState.Disconnected
    readonly property real signalStrength: Win.Network.activeSignalQuality / 100
    readonly property bool known: true
    readonly property int security: WifiSecurityType.Unknown
    signal connectionFailed(int reason)
    function disconnect() { Win.Network.disconnectActive(); }
    function forget() { Win.Network.forgetNetwork(name); }
  }
}
