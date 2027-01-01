pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs
import qs.bar
import qs.popups
import qs.services
import qs.state

// Desktop widgets (design doc: desktop widgets): existing panels kept on the wallpaper below normal
// windows, one small layer surface per widget. Each monitor has its own positions in Config.s.widgets;
// the right-click desktop menu enters edit mode, where an overlay drags, removes and adds widgets.
// Power: a widget's panel exists only while it is shown (not fullscreen, not paused by low battery,
// not taken for a capture); a plugin panel gets api.active = live, so its timers and sync stop too.
Scope {
  id: root
  required property var screen
  readonly property HyprlandMonitor monitor: Hyprland.monitors.values.find(m => m.name === screen?.name) ?? null
  readonly property string name: monitor?.name ?? screen?.name ?? ""
  readonly property int screenW: screen?.width ?? 0
  readonly property int screenH: screen?.height ?? 0

  readonly property var saved: Config.s.widgets ?? ({})
  function asList(v) {
    if (!v) return [];
    if (Array.isArray(v)) return v;
    const out = [];
    for (let i = 0; i < (v.length ?? 0); i++) out.push(v[i]);
    return out;
  }
  function rawList() { return root.asList(root.saved[root.name]); }
  function putRaw(list) {
    if (!root.name) return;
    const all = Object.assign({}, Config.s.widgets ?? ({}));
    if (list.length) all[root.name] = list; else delete all[root.name];
    Config.set("widgets", all);
  }
  // Placeable entries for this monitor, without duplicates; entries of switched-off plugins stay in settings.
  readonly property var entries: {
    const seen = new Set(), out = [];
    for (const w of root.rawList()) {
      if (!w || typeof w.name !== "string" || seen.has(w.name) || !PanelCatalog.placeable.includes(w.name)) continue;
      seen.add(w.name);
      out.push({ name: w.name, x: Number(w.x) || 0, y: Number(w.y) || 0 });
    }
    return out;
  }
  readonly property var addable: PanelCatalog.placeable.filter(n => !root.entries.some(e => e.name === n))
  readonly property var workspace: Hypr.shown(root.monitor)
  readonly property bool fullscreen: (root.workspace?.hasFullscreen ?? false) || BarState.sheetFull(root.name)
  readonly property bool suspended: root.fullscreen || LowBattery.stopWidgets
  readonly property bool live: root.entries.length > 0 && !root.suspended && root.screenW > 0
  readonly property bool hiddenForCapture: Capture.busy
  readonly property bool editing: BarState.widgetEdit === root.name && root.name !== ""
  onFullscreenChanged: if (fullscreen && editing) root.stopEdit()

  // Stable list for the per-widget windows: only names added/removed change the model, not moves.
  property string nameKey: ""
  property var names: []
  function syncNames() {
    const next = root.entries.map(e => e.name);
    const sig = next.join("\u001f");
    if (sig === root.nameKey) return;
    root.nameKey = sig;
    root.names = next;
  }
  onEntriesChanged: root.syncNames()
  onNameChanged: root.syncNames()
  Component.onCompleted: root.syncNames()

  // Natural size reported by each loaded panel; catalog sizes are the fallback before load/suspended.
  property var sizes: ({})
  function report(name, w, h) {
    if (!name || w <= 0 || h <= 0) return;
    const cur = root.sizes[name];
    if (cur && Math.abs(cur.w - w) < 0.5 && Math.abs(cur.h - h) < 0.5) return;
    root.sizes = Object.assign({}, root.sizes, { [name]: { w: w, h: h } });
  }
  function sizeOf(name) {
    return root.sizes[name] ?? { w: PanelCatalog.width(name), h: PanelCatalog.height(name) };
  }
  function clampX(x, w) { return Math.max(0, Math.min(x, Math.max(0, root.screenW - w))); }
  function clampY(y, h) { return Math.max(0, Math.min(y, Math.max(0, root.screenH - h))); }
  function rectOf(e) {
    const s = root.sizeOf(e.name);
    return { x: root.clampX(e.x, s.w), y: root.clampY(e.y, s.h), w: s.w, h: s.h };
  }
  readonly property var rects: {
    const out = {};
    for (const e of root.entries) out[e.name] = root.rectOf(e);
    return out;
  }
  function snapAxis(v, max) {
    const edge = 12, m = Math.max(0, max);
    if (Math.abs(v - edge) <= 8) return Math.min(edge, m);
    if (Math.abs(v - (m - edge)) <= 8) return Math.max(0, m - edge);
    return Math.max(0, Math.min(m, Math.round(v / 8) * 8));
  }
  function placeNew(name) {
    const s = root.sizeOf(name);
    const w = Math.min(s.w, root.screenW), h = Math.min(s.h, root.screenH);
    if (w <= 0 || h <= 0) return { x: 0, y: 0 };
    const taken = root.entries.map(e => root.rectOf(e));
    for (let y = 96; y + h <= root.screenH - 12; y += 32) {
      for (let x = 24; x + w <= root.screenW - 12; x += 32) {
        if (taken.some(t => x < t.x + t.w + 12 && x + w + 12 > t.x && y < t.y + t.h + 12 && y + h + 12 > t.y)) continue;
        return { x: root.snapAxis(x, Math.max(0, root.screenW - w)), y: root.snapAxis(y, Math.max(0, root.screenH - h)) };
      }
    }
    const n = root.entries.length;
    return { x: root.snapAxis(24 + (n % 8) * 32, Math.max(0, root.screenW - w)),
             y: root.snapAxis(96 + (n % 8) * 32, Math.max(0, root.screenH - h)) };
  }
  function add(name) {
    if (!root.name || !PanelCatalog.placeable.includes(name) || root.rawList().some(w => w?.name === name)) return;
    const p = root.placeNew(name);
    root.putRaw(root.rawList().slice().concat([{ name: name, x: p.x, y: p.y }]));
  }
  function move(name, x, y) {
    root.putRaw(root.rawList().map(w => w?.name === name ? Object.assign({}, w, { x: x, y: y }) : w));
  }
  function remove(name) {
    const old = Config.s.widgets;
    const list = root.rawList().filter(w => w?.name !== name);
    const next = Object.assign({}, old ?? ({}));
    if (list.length) next[root.name] = list; else delete next[root.name];
    Undo.widgets.reset(() => Config.set("widgets", next), () => Config.set("widgets", old));
  }
  function stopEdit() { if (BarState.widgetEdit === root.name) BarState.widgetEdit = ""; }
  function openCalendarSettings() {
    const c = Plugins.calendarPlugins;
    if (c.length === 1 && Plugins.hasSettings(c[0].id)) BarState.openPluginSettings(c[0].id, root.name);
    else BarState.settingsPageRequested(root.name, "Plugins");
  }

  Variants {
    model: root.names
    PanelWindow {
      id: win
      required property string modelData
      readonly property string key: modelData
      readonly property var geom: root.rects[key] ?? ({ x: 0, y: 0, w: 0, h: 0 })
      screen: root.screen
      visible: root.live && !root.hiddenForCapture && host.ready && !!root.rects[key]
      anchors { top: true; left: true }
      margins { top: geom.y; left: geom.x }
      implicitWidth: host.implicitWidth
      // A little headroom below the content (masked out for input) keeps small height changes from
      // resizing the layer surface while it is mapped; Hyprland squeezes a few frames on resize.
      implicitHeight: Math.max(1, Math.min(root.screenH - geom.y, Math.max(520, host.implicitHeight)))
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "qs-widget"
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
      mask: Region { item: surface }

      Item {
        id: surface
        width: win.width
        height: Math.min(host.implicitHeight, win.height)
        clip: true
        // allow-raw: right click on a widget opens the same desktop menu as bare wallpaper
        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.RightButton
          onClicked: mouse => BarState.openDesk(root.name, Math.round(win.geom.x + mouse.x), Math.round(win.geom.y + mouse.y))
        }
        WidgetPanel {
          id: host
          name: win.key
          monitorName: root.name
          live: root.live
          onSettingsRequested: root.openCalendarSettings()
        }
        Connections {
          target: host
          // Deferred: loading a panel reports its size while the window's geom binding may still be evaluating.
          function report() { Qt.callLater(() => { if (host.ready) root.report(win.key, host.implicitWidth, host.implicitHeight); }); }
          function onImplicitWidthChanged() { report(); }
          function onImplicitHeightChanged() { report(); }
          function onReadyChanged() { report(); }
        }
      }
    }
  }

  // Edit mode: an overlay above windows with outlines, drag handles, the remove badges and the add
  // chips. The widget windows themselves stay where they are; outlines show the real positions.
  LazyLoader {
    active: root.editing
    PanelWindow {
      id: editWin
      screen: root.screen
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.namespace: "qs-widgets-edit"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      onVisibleChanged: {
        BarState.takeKeys(editWin, visible);
        if (visible) Qt.callLater(() => editRoot.forceActiveFocus());
      }
      Component.onDestruction: BarState.takeKeys(editWin, false)

      Item {
        id: editRoot
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.stopEdit()
        Component.onCompleted: forceActiveFocus()

        Rectangle { anchors.fill: parent; color: Theme.ink(0.14) }
        // allow-raw: a click on bare desktop leaves edit mode
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: root.stopEdit() }

        Repeater {
          model: root.names
          Item {
            id: cell
            required property string modelData
            readonly property var r: root.rects[modelData] ?? ({ x: 0, y: 0, w: PanelCatalog.width(modelData), h: PanelCatalog.height(modelData) })
            readonly property bool dragging: dragArea.drag.active
            x: r.x
            y: r.y
            width: r.w
            height: r.h
            z: dragging ? 2 : 1

            Rectangle {
              anchors.fill: parent
              radius: Theme.radiusLg
              color: Theme.accentContainer
              border.width: 1
              border.color: Theme.accent
            }
            Rectangle {
              x: 8; y: 8
              width: nameLabel.implicitWidth + 16
              height: 24
              radius: Theme.radiusSm
              color: Theme.card
              border.width: 1
              border.color: Theme.outline
              Label { id: nameLabel; anchors.centerIn: parent; text: PanelCatalog.label(cell.modelData); font.pixelSize: Theme.textSm; color: Theme.fg }
            }
            // allow-raw: moves a desktop widget in edit mode
            MouseArea {
              id: dragArea
              anchors.fill: parent
              preventStealing: true
              cursorShape: cell.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
              drag.target: cell
              drag.minimumX: 0
              drag.maximumX: Math.max(0, root.screenW - cell.width)
              drag.minimumY: 0
              drag.maximumY: Math.max(0, root.screenH - cell.height)
              onReleased: {
                if (!drag.active) return;
                const nx = root.snapAxis(cell.x, Math.max(0, root.screenW - cell.width));
                const ny = root.snapAxis(cell.y, Math.max(0, root.screenH - cell.height));
                cell.x = Qt.binding(() => cell.r.x);
                cell.y = Qt.binding(() => cell.r.y);
                root.move(cell.modelData, nx, ny);
              }
              onCanceled: {
                cell.x = Qt.binding(() => cell.r.x);
                cell.y = Qt.binding(() => cell.r.y);
              }
            }
            Rectangle {
              x: parent.width - width - 8
              y: 8
              width: 24; height: 24; radius: 12
              color: Theme.card
              border.width: 1
              border.color: Theme.ink(0.14)
              Icon { anchors.centerIn: parent; code: 0xF0374; font.pixelSize: Theme.iconSm }   // minus
              // allow-raw: removes a desktop widget in edit mode
              MouseArea { id: minusHit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.remove(cell.modelData) }
              StateLayer { area: minusHit; tip: "Remove widget" }
            }
          }
        }

        Rectangle {
          id: palette
          x: Math.round((editRoot.width - width) / 2)
          y: 24
          width: Math.min(640, editRoot.width - 48)
          height: palCol.implicitHeight + 24
          radius: Theme.radiusLg
          color: Theme.card
          border.width: 1
          border.color: Theme.outline
          // allow-raw: clicks on the palette surface stay in edit mode
          MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

          Column {
            id: palCol
            x: 14; y: 12
            width: parent.width - 28
            spacing: 10
            Item {
              width: parent.width
              height: 28
              Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                Label { text: "Desktop widgets"; font.pixelSize: Theme.textXl; font.weight: Font.DemiBold }
                Label {
                  visible: root.names.length > 0
                  text: "Drag to move · Esc"
                  font.pixelSize: Theme.textMd
                  color: Theme.fgDim
                }
              }
              PillButton {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                height: 28
                primary: true
                text: "Done"
                onClicked: root.stopEdit()
              }
            }
            SectionLabel { visible: root.addable.length > 0; text: "Add a widget" }
            Flow {
              visible: root.addable.length > 0
              width: parent.width
              spacing: 6
              Repeater {
                model: root.addable
                Rectangle {
                  id: chip
                  required property string modelData
                  width: chipRow.implicitWidth + 18; height: 30; radius: Theme.radiusMd
                  color: "transparent"
                  border.color: Theme.ink(0.25)
                  StateLayer { area: chipHit }
                  Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 6
                    Icon { code: 0xF0415; font.pixelSize: Theme.iconSm; anchors.verticalCenter: parent.verticalCenter }   // plus
                    Label { text: PanelCatalog.label(chip.modelData); font.pixelSize: Theme.textMd; color: Theme.fgDim; anchors.verticalCenter: parent.verticalCenter }
                  }
                  // allow-raw: add-widget chip in edit mode
                  MouseArea { id: chipHit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.add(chip.modelData) }
                }
              }
            }
            Label {
              visible: root.addable.length === 0
              text: "All panels are on the desktop"
              font.pixelSize: Theme.textMd
              color: Theme.fgDim
            }
            UndoBar { job: Undo.widgets; text: "Widget removed" }
          }
        }
      }
    }
  }
}