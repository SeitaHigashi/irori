pragma Singleton
import QtQuick
import Quickshell
import qs.services

// Light tokens from the design doc ("Theme from wallpaper"). Accent follows the wallpaper;
// surface opacity, island radius and timings come from the Settings panel (Config).
Singleton {
  readonly property color surface: Qt.rgba(1, 1, 1, Config.s.opacity)
  readonly property color fg: "#111111"
  readonly property color fgDim: Qt.rgba(0, 0, 0, 0.55)
  readonly property color outline: Qt.rgba(0, 0, 0, 0.08)
  readonly property color subtle: Qt.rgba(0, 0, 0, 0.06)   // button / used-workspace fill
  readonly property color accent: ThemeGen.accent
  readonly property color accentContainer: Qt.rgba(accent.r, accent.g, accent.b, 0.14)
  readonly property color danger: "#B03A2E"   // errors (wrong password, failed pairing)

  readonly property int islandHeight: 32
  readonly property int marginTop: 6
  readonly property int radius: 12
  readonly property int triggerHeight: Config.s.trigger   // 1–4; raise if the VM cursor can't reach row 0
  readonly property int centerMaxWidth: 480

  readonly property int islandRadius: Config.s.radius   // island bottom corners; +4 with a panel open
  readonly property int animMs: LowBattery.reduceMotion ? 0 : ({ Reduced: 0, Normal: 220, Fast: 140 })[Config.s.motion] ?? 220
  readonly property int peekMs: Config.s.peek
  readonly property int hideMs: Config.s.hideDelay

  readonly property string font: "Inter"
  readonly property string mono: "JetBrainsMono Nerd Font"
}
