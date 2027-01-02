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
  // Fixed desktop grid: widget top-left positions (and new widgets) snap to the standard grid — columns
  // of 380px (halfway 190px) and rows of 100px + 10px gap = 110px (halfway 55px) — centered on the screen
  // with the leftover margin split evenly on both sides. Edit mode draws both line sets.
  readonly property int xPitch: Theme.widgetCol
  readonly property int xHalf: root.xPitch / 2
  readonly property int yPitch: Theme.widgetRow + Theme.widgetGap
  readonly property int yHalf: root.yPitch / 2
  readonly property int xOrigin: Math.round((root.screenW % root.xPitch) / 2)
  readonly property int yOrigin: Math.round((root.screenH % root.yPitch) / 2)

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
  // cols / rows override the panel's declared grid size once the user resizes the widget (0 = default).
  readonly property var entries: {
    const seen = new Set(), out = [];
    for (const w of root.rawList()) {
      if (!w || typeof w.name !== "string" || seen.has(w.name) || !PanelCatalog.desktop.includes(w.name)) continue;
      seen.add(w.name);
      const cols = Number.isFinite(Number(w.cols)) && Number(w.cols) > 0 ? Math.round(Number(w.cols)) : 0;
      const rows = Number.isFinite(Number(w.rows)) && Number(w.rows) > 0 ? Math.round(Number(w.rows)) : 0;
      out.push({ name: w.name, x: Number(w.x) || 0, y: Number(w.y) || 0, cols: cols, rows: rows });
    }
    return out;
  }
  readonly property var addable: PanelCatalog.desktop.filter(n => !root.entries.some(e => e.name === n))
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
  function gridSize(e) {
    const s = PanelSizes.of(e.name);
    return PanelSizes.clampSize(e.name, e.cols || s.cols, e.rows || s.rows);
  }
  // `e` is an entry from entries (or { name } for a widget not placed yet).
  function sizeOf(e) {
    const s = PanelSizes.of(e.name);
    if (s.autoSize) {
      const m = root.sizes[e.name];
      return { w: m?.w ?? PanelCatalog.width(e.name), h: m?.h ?? PanelCatalog.height(e.name), cols: 0, rows: 0 };
    }
    const g = root.gridSize(e);
    return { w: Theme.widgetW(g.cols), h: Theme.widgetH(g.rows), cols: g.cols, rows: g.rows };
  }
  function resizable(name) {
    const s = PanelSizes.of(name);
    return !s.autoSize && (s.minCols < s.maxCols || s.minRows < s.maxRows);
  }
  // Last halfway-grid line at or before max (the last whole cell that still fits).
  function lastLine(max, origin, half) {
    return origin + Math.floor(Math.max(0, Math.max(0, max) - origin) / half) * half;
  }
  // Nearest grid line (major or halfway), kept inside the screen.
  function snapAxis(v, max, origin, half) {
    const m = Math.max(0, max);
    if (m < origin) return 0;
    const top = root.lastLine(m, origin, half);
    return Math.max(origin, Math.min(top, origin + Math.round((v - origin) / half) * half));
  }
  function rectOf(e) {
    const s = root.sizeOf(e);
    return {
      x: root.snapAxis(e.x, root.screenW - s.w, root.xOrigin, root.xHalf),
      y: root.snapAxis(e.y, root.screenH - s.h, root.yOrigin, root.yHalf),
      w: s.w, h: s.h, cols: s.cols, rows: s.rows
    };
  }
  readonly property var rects: {
    const out = {};
    for (const e of root.entries) out[e.name] = root.rectOf(e);
    return out;
  }
  function placeNew(name) {
    const s = root.sizeOf({ name: name });
    const w = Math.min(s.w, root.screenW), h = Math.min(s.h, root.screenH);
    if (w <= 0 || h <= 0) return { x: 0, y: 0 };
    const taken = root.entries.map(e => root.rectOf(e));
    const maxX = root.screenW - w, maxY = root.screenH - h;
    const topX = root.lastLine(maxX, root.xOrigin, root.xHalf);
    const topY = root.lastLine(maxY, root.yOrigin, root.yHalf);
    const y0 = Math.min(topY, root.yOrigin + 2 * root.yPitch);   // leave the edit palette at the top clear
    for (let y = y0; y <= topY; y += root.yHalf) {
      for (let x = root.xOrigin; x <= topX; x += root.xHalf) {
        if (taken.some(t => x < t.x + t.w && x + w > t.x && y < t.y + t.h && y + h > t.y)) continue;
        return { x: x, y: y };
      }
    }
    const n = root.entries.length;
    return {
      x: root.snapAxis(root.xOrigin + root.xHalf * (1 + (n % 8)), maxX, root.xOrigin, root.xHalf),
      y: root.snapAxis(y0 + root.yHalf * (n % 8), maxY, root.yOrigin, root.yHalf)
    };
  }
  function add(name) {
    if (!root.name || !PanelCatalog.desktop.includes(name) || root.rawList().some(w => w?.name === name)) return;
    const p = root.placeNew(name);
    root.putRaw(root.rawList().slice().concat([{ name: name, x: p.x, y: p.y }]));
  }
  function move(name, x, y) {
    root.putRaw(root.rawList().map(w => w?.name === name ? Object.assign({}, w, { x: x, y: y }) : w));
  }
  function resize(name, cols, rows) {
    const s = PanelSizes.clampSize(name, cols, rows);
    const w = Theme.widgetW(s.cols), h = Theme.widgetH(s.rows);
    const cur = root.entries.find(e => e.name === name);
    const maxX = Math.max(0, root.screenW - w), maxY = Math.max(0, root.screenH - h);
    const x = root.snapAxis(cur?.x ?? 0, maxX, root.xOrigin, root.xHalf);
    const y = root.snapAxis(cur?.y ?? 0, maxY, root.yOrigin, root.yHalf);
    root.putRaw(root.rawList().map(e => e?.name === name ? Object.assign({}, e, { x: x, y: y, cols: s.cols, rows: s.rows }) : e));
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
        WidgetHost {
          id: host
          name: win.key
          monitorName: root.name
          cols: win.geom.cols
          rows: win.geom.rows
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

        // Grid guidelines: the standard lines (380px columns / 110px rows) are stronger, the halfway
        // lines (190px / 55px) lighter; both follow the centered grid origin.
        Repeater {
          model: root.xHalf > 0 && editRoot.width >= root.xOrigin
            ? Math.floor((editRoot.width - root.xOrigin) / root.xHalf) + 1 : 0
          Rectangle {
            required property int index
            readonly property bool major: index % 2 === 0
            x: root.xOrigin + index * root.xHalf
            y: 0
            width: 1
            height: editRoot.height
            color: Theme.ink(major ? 0.30 : 0.14)
          }
        }
        Repeater {
          model: root.yHalf > 0 && editRoot.height >= root.yOrigin
            ? Math.floor((editRoot.height - root.yOrigin) / root.yHalf) + 1 : 0
          Rectangle {
            required property int index
            readonly property bool major: index % 2 === 0
            x: 0
            y: root.yOrigin + index * root.yHalf
            width: editRoot.width
            height: 1
            color: Theme.ink(major ? 0.30 : 0.14)
          }
        }

        Repeater {
          model: root.names
          Item {
            id: cell
            required property string modelData
            readonly property var r: root.rects[modelData] ?? ({ x: 0, y: 0, w: PanelCatalog.width(modelData), h: PanelCatalog.height(modelData), cols: 0, rows: 0 })
            readonly property bool dragging: dragArea.drag.active
            property bool moved: false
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
              // Snap the outline to the grid while dragging; the release commits the snapped position.
              onPositionChanged: {
                if (!drag.active) return;
                cell.moved = true;
                const nx = root.snapAxis(cell.x, Math.max(0, root.screenW - cell.width), root.xOrigin, root.xHalf);
                const ny = root.snapAxis(cell.y, Math.max(0, root.screenH - cell.height), root.yOrigin, root.yHalf);
                if (cell.x !== nx) cell.x = nx;
                if (cell.y !== ny) cell.y = ny;
              }
              onReleased: {
                if (!cell.moved) return;
                const nx = root.snapAxis(cell.x, Math.max(0, root.screenW - cell.width), root.xOrigin, root.xHalf);
                const ny = root.snapAxis(cell.y, Math.max(0, root.screenH - cell.height), root.yOrigin, root.yHalf);
                cell.moved = false;
                const name = cell.modelData;
                cell.x = Qt.binding(() => cell.r.x);
                cell.y = Qt.binding(() => cell.r.y);
                root.move(name, nx, ny);
              }
              onCanceled: {
                cell.moved = false;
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
            Rectangle {
              visible: root.resizable(cell.modelData)
              x: parent.width - width - 8
              y: parent.height - height - 8
              width: 24; height: 24; radius: 8
              color: Theme.card
              border.width: 1
              border.color: Theme.ink(0.14)
              Icon { anchors.centerIn: parent; code: 0xF045D; font.pixelSize: Theme.iconSm; color: Theme.fgDim }   // resize-bottom-right
              // allow-raw: resizes a desktop widget in edit mode
              MouseArea {
                id: resizeHit
                anchors.fill: parent
                preventStealing: true
                cursorShape: Qt.SizeFDiagCursor
                property point start: Qt.point(0, 0)
                property real startW: 0
                property real startH: 0
                property bool resizing: false
                onPressed: mouse => {
                  start = mapToItem(editRoot, mouse.x, mouse.y);
                  startW = cell.width;
                  startH = cell.height;
                  resizing = true;
                }
                onPositionChanged: mouse => {
                  if (!resizing) return;
                  const p = mapToItem(editRoot, mouse.x, mouse.y);
                  const s = PanelSizes.of(cell.modelData);
                  const maxCols = Math.max(s.minCols, Math.min(s.maxCols,
                    Math.floor((root.screenW - cell.x + Theme.widgetGap) / (Theme.widgetCol + Theme.widgetGap))));
                  const maxRows = Math.max(s.minRows, Math.min(s.maxRows,
                    Math.floor((root.screenH - cell.y + Theme.widgetGap) / (Theme.widgetRow + Theme.widgetGap))));
                  const cols = Math.max(s.minCols, Math.min(maxCols,
                    Math.round((startW + p.x - start.x + Theme.widgetGap) / (Theme.widgetCol + Theme.widgetGap))));
                  const rows = Math.max(s.minRows, Math.min(maxRows,
                    Math.round((startH + p.y - start.y + Theme.widgetGap) / (Theme.widgetRow + Theme.widgetGap))));
                  cell.width = Theme.widgetW(cols);
                  cell.height = Theme.widgetH(rows);
                }
                onReleased: {
                  if (!resizing) return;
                  resizing = false;
                  const cols = Math.round((cell.width + Theme.widgetGap) / (Theme.widgetCol + Theme.widgetGap));
                  const rows = Math.round((cell.height + Theme.widgetGap) / (Theme.widgetRow + Theme.widgetGap));
                  cell.width = Qt.binding(() => cell.r.w);
                  cell.height = Qt.binding(() => cell.r.h);
                  root.resize(cell.modelData, cols, rows);
                }
                onCanceled: {
                  resizing = false;
                  cell.width = Qt.binding(() => cell.r.w);
                  cell.height = Qt.binding(() => cell.r.h);
                }
              }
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
                  text: "Drag to move · corner to resize · Esc"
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
              text: "All widgets are on the desktop"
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