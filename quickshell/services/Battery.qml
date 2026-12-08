pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower

Singleton {
  readonly property var device: UPower.displayDevice
  readonly property bool present: (device?.ready ?? false) && device.isLaptopBattery
  readonly property int percent: Math.round((device?.percentage ?? 0) * 100)
  readonly property bool charging: device?.state === UPowerDeviceState.Charging
  // "2h 10m left" / "full in 40m"; empty when UPower has no estimate.
  readonly property string eta: {
    const s = charging ? device?.timeToFull : device?.timeToEmpty;
    if (!s) return "";
    const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), t = (h ? h + "h " : "") + m + "m";
    return charging ? "full in " + t : t + " left";
  }
}
