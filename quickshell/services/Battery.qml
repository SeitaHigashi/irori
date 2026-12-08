pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower

Singleton {
  readonly property var device: UPower.displayDevice
  readonly property bool present: (device?.ready ?? false) && device.isLaptopBattery
  readonly property int percent: Math.round((device?.percentage ?? 0) * 100)
}
