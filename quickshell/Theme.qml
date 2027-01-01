pragma Singleton
import QtQuick
import Quickshell
import qs.services

// Light and dark tokens from the design doc ("Theme from wallpaper", "Color mode"). Accent follows the
// wallpaper; ThemeGen.dark picks the set (Auto: wallpaper brightness). `k` runs 0 (light) -> 1 (dark) over
// animMs on a switch, so every colour below crossfades; it is still while nothing changes.
// surface opacity, island radius and timings come from the Settings panel (Config).
Singleton {
  id: theme
  readonly property bool dark: ThemeGen.dark
  property real k: dark ? 1 : 0
  Behavior on k { NumberAnimation { duration: theme.motionFast; easing.type: Easing.OutCubic } }

  function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t); }
  // Text-coloured overlay at alpha a: black on light, white on dark (hover fills, tracks, dividers).
  function ink(a) { return Qt.rgba(k, k, k, a); }
  // Text on an accent / danger fill: white on light, near-black on dark (the dark accent is a light tone).
  function onInk(a) { return Qt.rgba(1 - k * 0.937, 1 - k * 0.925, 1 - k * 0.898, a); }

  // Settings > Appearance > Contrast "High": stronger edges and dim text, a more solid surface.
  readonly property bool high: Config.s.contrast === "High"
  function dim(a) { return ink(high ? Math.max(a, 0.75 + k * 0.05) : a); }   // secondary text

  readonly property color surface: { const c = mix(Qt.color("#FFFFFF"), Qt.color("#16161A"), k); return Qt.rgba(c.r, c.g, c.b, high ? Math.max(0.94, Config.s.opacity) : Config.s.opacity); }
  // Open panels, toasts and dialogs are at least this solid, so fgDim stays readable over any window.
  readonly property real panelAlpha: Math.max(surface.a, 0.86)
  // The solid panel surface itself (desktop widgets, island surfaces), with the readable alpha.
  readonly property color panel: Qt.rgba(surface.r, surface.g, surface.b, panelAlpha)
  readonly property color card: mix(Qt.color("#FFFFFF"), Qt.color("#2A2A30"), k)   // fields, cards, selected segment
  readonly property color fg: mix(Qt.color("#111111"), Qt.color("#F2F2F2"), k)
  readonly property color fgDim: dim(0.6)
  readonly property color control: ink(high ? 0.7 : 0.45 - k * 0.05)   // switch and field edges (3:1)
  readonly property color outline: ink(0.08 + k * 0.02)
  readonly property color subtle: ink(0.06 + k * 0.02)   // button / used-workspace fill
  readonly property color accent: mix(Qt.color(ThemeGen.accentLight), Qt.color(ThemeGen.accentDark), k)
  readonly property color accentContainer: Qt.rgba(accent.r, accent.g, accent.b, 0.14 + k * 0.08)
  // "on" + capital reads as a signal handler, so a declared binding is silently dropped (stayed black): assign it.
  property color onAccent
  Component.onCompleted: onAccent = Qt.binding(() => onInk(1))
  readonly property color danger: mix(Qt.color("#B03A2E"), Qt.color("#F2B8B5"), k)   // errors (wrong password, failed pairing)
  readonly property color warn: mix(Qt.color("#7A4B00"), Qt.color("#F2C879"), k)   // allowed but not recommended
  readonly property color ok: mix(Qt.color("#1F5E3A"), Qt.color("#9AD7A8"), k)

  readonly property int islandHeight: 32
  readonly property int marginTop: 6
  // Corner steps (design doc: corners and motion). Nested: inner = outer - padding. Tracks stay height / 2.
  readonly property int radiusXs: 4    // badges, kind chips
  readonly property int radiusSm: 8    // buttons, fields, small chips
  readonly property int radiusMd: 10   // tiles, list rows, segmented, OSD
  readonly property int radiusLg: 12   // cards, notifications, dialogs
  readonly property int radius: radiusLg
  readonly property int triggerHeight: Config.s.trigger   // 1–4; raise if the VM cursor can't reach row 0
  readonly property int centerMaxWidth: 480

  // Panel / widget grid (design doc: panel sizes): columns of 380, rows of 100, gap 10. A widget's declared
  // size is cols × rows; hosts (islands, Dashboard, the future Background) give it widgetW(cols) × widgetH(rows).
  readonly property int widgetCol: 380
  readonly property int widgetRow: 100
  readonly property int widgetGap: 10
  readonly property int panelPad: 14
  readonly property int panelPadList: 10
  function widgetW(cols) { return cols * widgetCol + Math.max(0, cols - 1) * widgetGap; }
  function widgetH(rows) { return rows * widgetRow + Math.max(0, rows - 1) * widgetGap; }

  readonly property int islandRadius: Config.s.radius   // island bottom corners; +4 with a panel open
  // Motion steps [fast, base, slow]: hover and colours / knobs, tiles, opacity / islands and panels growing.
  readonly property var motionMs: LowBattery.reduceMotion || Config.s.motion === "Reduced" ? [0, 0, 0]
                                : Config.s.motion === "Fast" ? [80, 140, 180] : [120, 220, 280]
  readonly property int motionFast: motionMs[0]
  readonly property int motionBase: motionMs[1]
  readonly property int motionSlow: motionMs[2]
  readonly property int animMs: motionBase
  readonly property var moveCurve: [0.27, 1.06, 0.18, 1, 1, 1]   // M3 standard, for things that move; no visible bounce
  readonly property int peekMs: Config.s.peek
  readonly property int showMs: Config.s.showDelay
  readonly property int hideMs: Config.s.hideDelay

  readonly property string font: "Inter"
  readonly property string mono: "JetBrainsMono Nerd Font"

  // Type scale: every text and icon size comes from these steps (design doc: type scale).
  readonly property int textXs: 10        // badges, small chips, window names in Overview
  readonly property int textSm: 11        // secondary lines, section labels, times, hints
  readonly property int textMd: 12        // body: rows, tiles, buttons, menus, island text
  readonly property int textLg: 13        // row titles, primary buttons, search fields (Label default)
  readonly property int textXl: 16        // panel titles, track title, page headings
  readonly property int textDisplay: 28   // big numbers: recording clock, pairing code
  readonly property int textHuge: 32      // bottom island at full size: the lines around the big one
  readonly property int textStage: 56     // bottom island at full size: read from across the room
  readonly property int iconSm: 12        // inside labelled buttons, chevrons, spinner
  readonly property int iconMd: 14        // small round buttons, checks, sliders
  readonly property int iconLg: 16        // island icons (Icon default), tiles, list rows
  readonly property int iconXl: 20        // OSD, media controls
  readonly property int iconHero: 48      // media artwork placeholder
}
