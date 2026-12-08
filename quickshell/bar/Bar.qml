import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.state
import qs.popups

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
  WlrLayershell.keyboardFocus: popup === "power" || popup === "launcher" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

  property bool shown: false
  property var peekBlocks: ({})
  property string popup: ""   // "", "control", "power", "picker", "launcher", "calendar"
  function toggle(name) { popup = popup === name ? "" : name; }
  readonly property bool fullscreen: monitor?.activeWorkspace?.hasFullscreen ?? false
  // The launcher is opened from the keyboard, so it keeps the bar up without hover.
  readonly property bool held: triggerHovered || hover.hovered || popup === "launcher"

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
    function onLauncherRequested(monitor) { if (monitor === bar.monitor?.name) bar.toggle("launcher"); }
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
  }

  Item {
    anchors.fill: parent
    HoverHandler { id: hover }

    WorkspaceBlock {
      id: left
      x: 0
      monitor: bar.monitor
      prevWs: bar.prevWs
      show: bar.shown || !!bar.peekBlocks.left
      compact: !bar.shown
    }

    InfoBlock {
      id: center
      x: Math.round((parent.width - width) / 2)
      show: bar.shown || !!bar.peekBlocks.center
      compact: !bar.shown
      popup: bar.popup
      onWallpaperHovered: bar.popup = "picker"
      onLauncherClicked: bar.toggle("launcher")
      onCalendarClicked: bar.toggle("calendar")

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
        }
      ]
    }

    UtilityBlock {
      id: right
      x: parent.width - width
      show: bar.shown || !!bar.peekBlocks.right
      powerOpen: bar.popup === "power"
      onClicked: bar.toggle("control")
      onPowerClicked: bar.toggle("power")

      panels: [
        ControlCenter {
          x: parent.width - width
          open: bar.popup === "control"
        },
        PowerMenu {
          x: parent.width - width
          open: bar.popup === "power"
          onCloseRequested: bar.popup = ""
        }
      ]
    }
  }
}
