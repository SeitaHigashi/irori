import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.state
import qs.popups
import qs.services

// One per screen. States: Hidden (nothing), Peek (changed blocks for peekMs), Shown (hover).
// Popups live inside the islands (Island.panels) and extend them downward.
PanelWindow {
  id: bar
  property bool triggerHovered: false
  readonly property HyprlandMonitor monitor: Hyprland.monitorFor(screen)

  anchors { top: true; left: true; right: true }
  implicitHeight: 560   // islands + room for the open panels; everything outside `mask` is click-through
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: "qs-bar"
  WlrLayershell.layer: WlrLayer.Overlay
  // Grab keys only while a keyboard-driven panel is open; OnDemand misses the click that opened it.
  readonly property bool wantsKeys: ["power", "launcher", "clipboard", "calsettings"].includes(popup)
  WlrLayershell.keyboardFocus: wantsKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  property bool shown: false
  property var peekBlocks: ({})
  // "", "control", "power", "notif", "rec", "picker", "launcher", "clipboard", "capture", "calendar", "calsettings", "media"
  property string popup: ""
  function toggle(name) { popup = popup === name ? "" : name; }
  readonly property bool fullscreen: monitor?.activeWorkspace?.hasFullscreen ?? false
  // Keyboard-opened panels keep the bar up without hover.
  // Hovering a toast keeps the toast (paused), not the bar.
  readonly property bool held: triggerHovered || (hover.hovered && !toast.hovered) || ["launcher", "clipboard", "capture"].includes(popup)
  readonly property bool focused: Hyprland.focusedMonitor === monitor
  // No regular window on this monitor's workspace: the islands stay up (no exclusive zone).
  readonly property bool empty: (monitor?.activeWorkspace?.toplevels?.values.length ?? 1) === 0
  readonly property bool up: shown || empty

  onHeldChanged: {
    if (held) { shown = true; hideTimer.stop(); }
    else hideTimer.restart();
  }
  Timer {
    id: hideTimer
    interval: Theme.hideMs
    onTriggered: { bar.shown = false; bar.popup = ""; }
  }
  // Picker closes once the cursor has left both it and its opener button.
  readonly property bool pickerHeld: popup === "picker" && (picker.hovered || center.wallpaperHover)
  onPickerHeldChanged: if (pickerHeld) pickerTimer.stop(); else if (popup === "picker") pickerTimer.restart();
  Timer { id: pickerTimer; interval: Theme.hideMs; onTriggered: if (bar.popup === "picker") bar.popup = "" }
  Timer { id: peekTimer; interval: Theme.peekMs; onTriggered: bar.peekBlocks = ({}) }

  // Peek is suppressed over fullscreen windows; hover still works (Overlay layer).
  function peek(block) {
    if (fullscreen) return;
    peekBlocks = Object.assign({}, peekBlocks, { [block]: true });
    peekTimer.restart();
  }
  Connections {
    target: BarState
    function onPeekRequested(monitor, block) { if (monitor === bar.monitor?.name) bar.peek(block); }
    function onPanelRequested(monitor, name) { if (monitor === bar.monitor?.name) bar.toggle(name); }
  }

  readonly property int activeWs: monitor?.activeWorkspace?.id ?? 0
  property int lastWs: 0
  property int prevWs: 0
  onActiveWsChanged: {
    prevWs = lastWs;
    lastWs = activeWs;
    if (prevWs > 0) BarState.peek("left", monitor.name);
  }

  mask: Region {
    Region { item: left.show ? left : null }
    Region { item: center.show ? center : null }
    Region { item: right.show ? right : null }
    Region { item: toast.show ? toast : null }
    Region { item: osd.show ? osd : null }
  }

  Item {
    anchors.fill: parent
    HoverHandler { id: hover }

    WorkspaceBlock {
      id: left
      x: 0
      monitor: bar.monitor
      prevWs: bar.prevWs
      show: bar.up || !!bar.peekBlocks.left
      compact: !bar.up
    }

    InfoBlock {
      id: center
      x: Math.round((parent.width - width) / 2)
      // On an empty desktop the OSD takes its place while it shows.
      show: bar.shown || !!bar.peekBlocks.center || (bar.empty && !osd.show)
      compact: !bar.up
      popup: bar.popup
      wave: Visualizer.active && !bar.fullscreen ? Visualizer.vals : []
      onWallpaperHovered: bar.popup = "picker"
      onLauncherClicked: bar.toggle("launcher")
      onCalendarClicked: bar.popup = bar.popup === "calendar" || bar.popup === "calsettings" ? "" : "calendar"
      onClipboardClicked: bar.toggle("clipboard")
      onCaptureClicked: bar.toggle("capture")
      onMediaClicked: bar.toggle("media")

      panels: [
        WallpaperPicker {
          id: picker
          x: Math.round((parent.width - width) / 2)
          open: bar.popup === "picker"
        },
        Launcher {
          x: Math.round((parent.width - width) / 2)
          open: bar.popup === "launcher"
          onCloseRequested: bar.popup = ""
        },
        Calendar {
          x: Math.round((parent.width - width) / 2)
          open: bar.popup === "calendar"
          onSettingsRequested: bar.popup = "calsettings"
        },
        CalendarSettings {
          x: Math.round((parent.width - width) / 2)
          open: bar.popup === "calsettings"
          onBackRequested: bar.popup = "calendar"
        },
        Clipboard {
          x: Math.round((parent.width - width) / 2)
          open: bar.popup === "clipboard"
          onCloseRequested: bar.popup = ""
        },
        MediaPlayer {
          x: Math.round((parent.width - width) / 2)
          open: bar.popup === "media"
        },
        CapturePanel {
          x: Math.round((parent.width - width) / 2)
          open: bar.popup === "capture"
          onCloseRequested: bar.popup = ""
        }
      ]
    }

    UtilityBlock {
      id: right
      x: parent.width - width
      // A recording keeps it up; with the bar hidden it shrinks to REC + Stop.
      // On an empty desktop a toast takes its place while it shows.
      show: bar.shown || !!bar.peekBlocks.right || Capture.recording || (bar.empty && !toast.show)
      recOnly: !bar.up && !bar.peekBlocks.right
      popup: bar.popup
      onClicked: bar.toggle("control")
      onPowerClicked: bar.toggle("power")
      onBellClicked: bar.toggle("notif")
      onRecClicked: bar.toggle("rec")

      panels: [
        ControlCenter {
          x: parent.width - width
          open: bar.popup === "control"
        },
        PowerMenu {
          x: parent.width - width
          open: bar.popup === "power"
          onCloseRequested: bar.popup = ""
        },
        NotificationCenter {
          x: parent.width - width
          open: bar.popup === "notif"
        },
        RecordingPanel {
          x: parent.width - width
          open: bar.popup === "rec" && Capture.recording
          onCloseRequested: bar.popup = ""
        }
      ]
    }

    // Toasts and the OSD take the place of the right / center island unless the bar is shown,
    // on the focused monitor only; neither shows over a fullscreen window (like Peek).
    Toast {
      id: toast
      x: parent.width - width
      active: bar.focused && !bar.shown && !bar.peekBlocks.right && !Capture.recording && !bar.fullscreen
    }
    // Hidden + playing: a 96×3 sliver of the center island keeps waving.
    Island {
      x: Math.round((parent.width - width) / 2)
      leftPad: 48
      rightPad: 48
      rowHeight: 3
      fillet: 4
      waveAmp: 4
      wave: Visualizer.vals
      show: Visualizer.active && !center.show && !osd.show && !bar.fullscreen && Visualizer.vals.length > 1
    }
    Osd {
      id: osd
      x: Math.round((parent.width - width) / 2)
      allowed: bar.focused && !bar.shown && !bar.fullscreen
    }
  }
}
