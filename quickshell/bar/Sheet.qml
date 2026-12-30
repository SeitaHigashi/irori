import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.state
import qs.popups
import qs.services

// The bottom island (design doc: bottom island): a plugin's `sheet` part, rising from the bottom edge at half size
// (up to 1120px wide, half the screen tall) or over the whole screen. One per screen; its window and the plugin's
// QML exist only while it is open. BarState.sheets says which one is open and how big it is.
Scope {
  id: root
  required property var screen
  readonly property HyprlandMonitor monitor: Hyprland.monitors.values.find(m => m.name === screen?.name) ?? null
  readonly property var want: BarState.sheets[screen?.name ?? ""] ?? null
  // A plugin switched off takes its sheet with it.
  readonly property var part: want ? Plugins.part(want.key) : null
  onPartChanged: if (want && !part) BarState.closeSheet(screen.name)
  property string key: ""   // the part on screen; stays set while it slides out
  onWantChanged: {
    if (want) { leave.stop(); key = want.key; }
    else leave.restart();
  }
  Timer { id: leave; interval: Theme.motionSlow + 20; onTriggered: root.key = "" }

  // Full size covers the workspace, so switching to another one closes it (half stays).
  readonly property var workspace: Hypr.shown(monitor)
  readonly property int workspaceId: workspace?.id ?? 0
  onWorkspaceIdChanged: if (want?.size === "full") BarState.closeSheet(screen.name)

  LazyLoader {
    active: root.key !== ""

    PanelWindow {
      id: win
      screen: root.screen
      // The whole screen from the start and only the island moves: Hyprland draws the first frames of a
      // resized window squeezed (see Bar.qml). Clicks outside the island go through.
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "qs-bar"   // same blur rule as the islands
      // Below the islands (Overlay), so they still come down over it; above a fullscreen window, which hides Top.
      WlrLayershell.layer: root.workspace?.hasFullscreen ? WlrLayer.Overlay : WlrLayer.Top
      // Exclusive as it opens: with OnDemand Hyprland gives the keys back to the app under the pointer. Once the
      // pointer moves outside the island: OnDemand, clicks out there go through, and a click on the island takes
      // the keys back.
      property bool grab: true
      Connections { target: root; function onKeyChanged() { win.tabbing = false; if (root.key) { outside.start = null; win.grab = true; } } }
      // A top panel or prompt with the keyboard (launcher, Polkit) borrows it: back here when it closes, else nobody would have it.
      // Back a moment later: the other window letting go clears the focus, and may reach Hyprland after our asking.
      readonly property bool taken: BarState.keyTakers.length > 0
      property bool lent: taken
      onTakenChanged: if (taken) { giveBack.stop(); lent = true; } else giveBack.restart()
      Timer { id: giveBack; interval: 150; onTriggered: win.lent = false }
      onLentChanged: if (lent && sheet.Window.active) { outside.start = null; grab = true; }
      WlrLayershell.keyboardFocus: !root.want ? WlrKeyboardFocus.None : grab && !lent ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
      mask: Region { item: !root.want ? null : win.grab && !win.lent ? outside : sheet }

      readonly property real screenW: screen?.width ?? 0
      readonly property real screenH: screen?.height ?? 0

      // allow-raw: sees the pointer leave the island, only while the island has the keys to itself
      MouseArea {
        id: outside
        property var start: null
        anchors.fill: parent
        enabled: win.grab && !win.lent
        hoverEnabled: true
        onReleased: win.grab = false   // not on press: Hyprland moves the focus only with no button held
        onPositionChanged: m => {
          start = start ?? Qt.point(m.x, m.y);   // the first event only says where the pointer rests
          const out = m.y < win.screenH - sheet.targetH || Math.abs(m.x - win.screenW / 2) > sheet.targetW / 2;
          if (out && Math.hypot(m.x - start.x, m.y - start.y) > 8) win.grab = false;
        }
      }

      // The Tab ring (FocusRing.qml) as in the bar; it asks its `bar` for these.
      property bool tabbing: false
      property bool synthing: false
      readonly property bool pointerInside: pointer.hovered
      function pointerAt() { return sheet.mapToItem(null, pointer.point.position.x, pointer.point.position.y); }
      function sendKey(key, text, modifiers) { synth.key(key, text, modifiers); }
      function sendClick(item) { synth.click(item, win, () => ring.item?.settleSoon()); }
      Synth { id: synth }

      Item {
        id: sheet
        // What the ring asks of an island: no row, and no scrolling to the target.
        readonly property Item contentRow: null
        // shortcut: a target scrolled out of the plugin's own list stays out of view; needs a reveal in api if it bites.
        function reveal(it) {}
        HoverHandler {
          id: pointer
          // A real pointer move takes the ring away.
          property point last
          onPointChanged: {
            const p = point.position;
            if (win.tabbing && ring.item && !win.synthing && (p.x !== last.x || p.y !== last.y)) ring.item.back();
            last = p;
          }
        }
        opacity: BarState.sheetHidden ? 0 : 1   // not unmapped: Hyprland's fade-out would still be in the screenshot
        property bool up: false
        Component.onCompleted: up = true
        property string size: "half"
        Binding on size { when: root.want !== null; value: root.want?.size ?? "half"; restoreMode: Binding.RestoreNone }
        readonly property bool full: size === "full"
        readonly property real targetW: full ? win.screenW : Math.round(Math.min(1120, win.screenW * 0.7))
        readonly property real targetH: full ? win.screenH : Math.round(win.screenH / 2)
        readonly property int fillet: 14
        readonly property int r: full ? 0 : Theme.islandRadius + 4
        width: targetW
        height: targetH
        x: Math.round((win.screenW - width) / 2)
        y: up && root.want ? win.screenH - height : win.screenH + 2
        Behavior on width { NumberAnimation { duration: Theme.motionSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.moveCurve } }
        Behavior on height { NumberAnimation { duration: Theme.motionSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.moveCurve } }
        Behavior on y { enabled: !resizing.running; NumberAnimation { duration: Theme.motionSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.moveCurve } }
        // While the height animates, y follows it directly: two eased animations would lift the bottom off the edge.
        onSizeChanged: if (up) resizing.restart()
        Timer { id: resizing; interval: Theme.motionSlow + 20 }

        // Opaque pieces in one layer, the surface alpha on the layer (as in Island.qml).
        readonly property color solid: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 1)
        Item {
          x: -sheet.fillet
          width: sheet.width + 2 * sheet.fillet
          height: sheet.height
          clip: true
          opacity: Theme.panelAlpha
          layer.enabled: true
          Rectangle {
            x: sheet.fillet
            width: sheet.width
            height: sheet.height + radius + 1   // the bottom side is off-screen
            radius: sheet.r
            color: sheet.solid
            border.color: Theme.outline
            border.width: sheet.full ? 0 : 1
          }
          Fillet { visible: !sheet.full; color: sheet.solid; flip: true; x: 1; y: sheet.height - height }
          Fillet { visible: !sheet.full; color: sheet.solid; flip: true; mirror: true; x: sheet.fillet + sheet.width - 1; y: sheet.height - height }
        }
        // allow-raw: swallows clicks on the sheet's surface
        MouseArea { anchors.fill: parent }

        TipLayer {}

        FocusScope {
          id: scope
          anchors.fill: parent
          clip: true
          focus: true
          Keys.onPressed: event => {
            if (event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab) return;
            event.accepted = true;
            const d = event.key === Qt.Key_Backtab ? -1 : 1;
            if (win.tabbing) { ring.item?.move(d); return; }
            win.tabbing = true;
            const it = ring.item;
            if (!it) return;
            it.bar = win;
            it.island = sheet;
            it.start(d);
          }
          Loader {
            id: ring
            anchors.fill: parent
            z: 1000
            active: win.tabbing
            source: "FocusRing.qml"
          }
          // Esc the plugin didn't take itself (e.g. to stop an answer).
          Keys.onEscapePressed: BarState.closeSheet(root.screen.name)

          Label {
            x: 20
            y: 8
            height: 28
            verticalAlignment: Text.AlignVCenter
            text: Plugins.plugin(Plugins.part(root.key)?.plugin ?? "")?.name ?? ""
            font.weight: Font.DemiBold
          }
          Row {
            y: 8
            x: sheet.width - width - 12
            spacing: 6
            IconButton {   // "Always open here": the panel's button opens this
              visible: Plugins.keys("panel").some(k => Plugins.part(k)?.sheet === root.key)
              tip: "Always open here"
              code: 0xF10A9   // dock-bottom
              on: Config.s.sheetFirst[root.key] ?? false
              onClicked: BarState.toggleSheetFirst(root.key)
            }
            IconButton {
              tip: sheet.full ? "Half screen" : "Full screen"
              code: sheet.full ? 0xF0615 : 0xF0616   // arrow-collapse / arrow-expand
              onClicked: BarState.sizeSheet(sheet.full ? "half" : "full", root.screen.name)
            }
            IconButton { tip: "Close"; code: 0xF0156; onClicked: BarState.closeSheet(root.screen.name) }   // close
          }
          Repeater {
            readonly property string plugin: Plugins.part(root.key)?.plugin ?? ""
            model: Undo.plugins[plugin] ? [Undo.plugins[plugin]] : []
            UndoBar {
              required property var modelData
              z: 1
              x: Math.round((sheet.width - width) / 2)
              y: sheet.height - height - 12
              width: Math.min(420, sheet.width - 24)
              job: modelData
              text: modelData.text
            }
          }
          // Laid out once at the size the island is heading for, not on every frame of the animation.
          // A Repeater, so another plugin's sheet taking its place builds a new part.
          Repeater {
            model: root.key ? [root.key] : []
            PluginPart {
              required property string modelData
              y: 40
              width: sheet.targetW
              height: sheet.targetH - 40
              key: modelData
              api.island: "bottom"
              api.monitor: root.screen?.name ?? ""
              api.active: root.want !== null
              api.sheetSize: sheet.size
            }
          }
        }
      }
    }
  }

  Component.onDestruction: BarState.closeSheet(screen?.name ?? "")
}
