pragma Singleton
import QtQuick
import Quickshell
import qs.services

// Light tokens from the design doc ("Theme from wallpaper"). Only accent follows the wallpaper.
Singleton {
  readonly property color surface: Qt.rgba(1, 1, 1, 0.72)
  readonly property color fg: "#111111"
  readonly property color fgDim: Qt.rgba(0, 0, 0, 0.55)
  readonly property color outline: Qt.rgba(0, 0, 0, 0.08)
  readonly property color subtle: Qt.rgba(0, 0, 0, 0.06)   // button / used-workspace fill
  readonly property color accent: ThemeGen.accent
  readonly property color accentContainer: Qt.rgba(accent.r, accent.g, accent.b, 0.14)

  readonly property int islandHeight: 32
  readonly property int marginTop: 6
  readonly property int radius: 12
  readonly property int triggerHeight: 2   // 1–4; raise if the VM cursor can't reach row 0
  readonly property int centerMaxWidth: 480

  readonly property int animMs: 220
  readonly property int peekMs: 2500
  readonly property int hideMs: 400

  readonly property string font: "Inter"
  readonly property string mono: "JetBrainsMono Nerd Font"
}
