pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.UPower
import qs
import qs.bar
import qs.services

// Opened by clicking the right island: quick toggles, volume / brightness, battery, power profile.
// The gear in its header opens irori Settings; the pencil turns on edit mode (reorder / hide).
Popup {
  id: root
  signal settingsRequested()
  signal closeRequested()
  sizeKey: "control"

  onOpenChanged: if (open) { Controls.refreshBrightness(); Display.refresh(); } else { editing = false; page = ""; }

  // A page in place of the tiles ("" = the main view): the name of a file in popups/ (a CcTile's `page`, e.g. "WifiPage"),
  // opened by a tile's ›. It is loaded only while shown and gets `active` + `back()`. Bar holds the
  // panel and gives it the keyboard while one is open (password / PIN fields, Esc goes back).
  property string page: ""
  readonly property bool main: page === ""

  // Edit mode (the pencil): tiles and sliders are dragged to reorder and hidden with their minus badge, the
  // rows below get switches. Bar keeps the right island up and takes Esc while it is on.
  property bool editing: false
  readonly property bool busy: editing || page !== ""   // Bar keeps the panel at least at pin 1 meanwhile
  onEditingChanged: if (editing) keys.forceActiveFocus()
  Item { id: keys; width: 0; height: 0; Keys.onEscapePressed: root.editing = false }
  readonly property var rowNames: ["Audio visualizer", "Battery", "Power profile"]
  function reset() {
    const order = Config.s.order["tiles"], controls = Config.s.controls;
    Undo.tiles.reset(() => { Config.resetOrder("tiles"); Config.set("controls", {}); },
                     () => { if (order) Config.setOrder("tiles", order); Config.set("controls", controls); });
  }

  // Tile / slider state by name (Config.defaults.tiles): a built-in CcTile (popups/tiles/, services/CcTiles.qml)
  // or a plugin tile or slider.
  function info(name) {
    const b = CcTiles.get(name);
    if (b) return { code: b.code, on: b.on, sub: b.sub, page: b.page, toggle: () => b.toggle(),
                    slider: b.slider, value: b.value, iconClickable: b.iconClickable, moved: v => b.moved(v), iconClicked: () => b.iconClicked() };
    // A plugin part ("<id>/cc:tile:<name>", "<id>/cc:slider:<name>"): its state object, alive only while the panel is open.
    const slider = isSlider(name);
    const t = pluginTile(name);
    if (t) return { code: t.code ?? 0xF0431, on: !!t.on, sub: t.sub ?? "", label: t.label, toggle: () => t.toggle?.(),
                    slider: slider, value: Math.round(t.value ?? 0), iconClickable: typeof t.iconClicked === "function",
                    moved: v => t.moved?.(v), iconClicked: () => t.iconClicked?.() };
    return { code: 0xF0431, on: false, sub: "", toggle: () => {}, slider: slider, value: 0, moved: () => {}, iconClicked: () => {} };   // puzzle
  }
  function isSlider(name) { return CcTiles.get(name)?.slider ?? (name.indexOf("/cc:slider:") >= 0 || Plugins.part(name)?.kind === "slider"); }
  // Tiles that need an app that is not installed are left out (a CcTile's `usable`, e.g. Cast), and so are
  // plugin tiles that hide themselves (`shown: false`, e.g. a slot the plugin has nothing for).
  function usable(name) {
    const b = CcTiles.get(name);
    if (b) return b.usable;
    if (name.indexOf("/cc:tile:") < 0 && name.indexOf("/cc:slider:") < 0) return true;
    const t = pluginTile(name);
    return !!t && t.shown !== false;
  }
  // A plugin tile may name itself (`label`); otherwise its plugin.json name.
  function tileLabel(name) { return pluginTile(name)?.label || Plugins.label(name); }
  function pluginTile(name) {
    for (const c of tileHost.children) if (c.key === name) return c.item;
    return null;
  }
  Item {
    id: tileHost
    width: 0; height: 0
    visible: false
    Repeater {
      model: root.open ? Plugins.keys("tile").concat(Plugins.keys("slider")) : []
      PluginPart {
        required property string modelData
        key: modelData
        api.active: root.open
      }
    }
  }

  component Tile: Rectangle {
    id: tile
    property int code
    property string label
    property string sub
    property bool on
    property bool editing: false
    property bool more: false     // a › at the right end opens the tile's page
    readonly property bool chevron: more && !editing
    signal toggled()
    signal moreClicked()
    property bool iconClickable: false   // the icon is a button (Speakers: mute)
    signal iconClicked()
    readonly property bool lit: on && !editing
    height: 48
    radius: Theme.radiusMd
    color: lit ? Theme.accent : Theme.subtle
    border.width: editing ? 1 : 0
    border.color: Theme.ink(0.18)
    StateLayer { area: body; accent: tile.lit }
    Icon { visible: tile.editing; x: 6; anchors.verticalCenter: parent.verticalCenter; code: 0xF01DD; font.pixelSize: Theme.iconMd; color: Theme.fgDim }   // drag-vertical
    Icon { x: tile.editing ? 22 : 12; anchors.verticalCenter: parent.verticalCenter; code: tile.code; font.pixelSize: Theme.iconLg; color: tile.lit ? Theme.onAccent : tile.on ? Theme.accent : Theme.fg }
    Column {
      x: tile.editing ? 46 : 38
      width: parent.width - x - (tile.chevron ? 34 : 10)
      anchors.verticalCenter: parent.verticalCenter
      spacing: 1
      Label { text: tile.label; font.pixelSize: Theme.textMd; font.weight: Font.DemiBold; color: tile.lit ? Theme.onAccent : Theme.fg }
      Label { width: parent.width; elide: Text.ElideRight; text: tile.sub; font.pixelSize: Theme.textSm; color: tile.lit ? Theme.onInk(0.8) : Theme.fgDim }
    }
    // allow-raw: tile body
    MouseArea {
      width: parent.width - (tile.chevron ? 28 : 0)
      height: parent.height
      enabled: !tile.editing
      id: body
      cursorShape: Qt.PointingHandCursor
      onClicked: tile.toggled()
    }
    Item {
      visible: tile.chevron
      x: parent.width - 28
      width: 28
      height: parent.height
      StateLayer { area: moreHit; accent: tile.lit; radius: Theme.radiusMd }
      Rectangle { width: 1; height: parent.height - 16; y: 8; color: tile.lit ? Theme.onInk(0.25) : Theme.ink(0.1) }
      Icon { anchors.centerIn: parent; code: 0xF0142; font.pixelSize: Theme.iconLg; color: tile.lit ? Theme.onAccent : Theme.fg }   // chevron-right
      // allow-raw: tile chevron
      MouseArea { id: moreHit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tile.moreClicked() }
    }
  }

  component Slider: Column {
    id: slider
    property string label
    property int code
    property int value
    property string sub: ""     // next to the label (Speakers: the output device)
    property bool more: false   // a › at the right end opens a page
    signal moved(int value)
    signal moreClicked()
    property bool iconClickable: false   // the icon is a button (Speakers: mute)
    signal iconClicked()
    property bool editing: false         // edit mode: a grip instead of the icon, no › and no dragging the value
    width: parent.width
    spacing: 6
    Item {
      width: parent.width
      height: 14
      Label {
        width: parent.width - 50 - (slider.more ? 22 : 0)
        elide: Text.ElideRight
        text: slider.label + (slider.sub ? " · " + slider.sub : "")
        font.pixelSize: Theme.textSm
        color: Theme.dim(0.6)
      }
      Label { anchors { right: parent.right; rightMargin: slider.more ? 22 : 0 } text: slider.value + "%"; font.family: Theme.mono; font.pixelSize: Theme.textSm; color: Theme.dim(0.6) }
    }
    Item {
      width: parent.width - (slider.more ? 22 : 0)
      height: 14
      IconButton {
        visible: slider.more && !slider.editing
        x: parent.width + 4
        anchors.verticalCenter: parent.verticalCenter
        size: 20
        flat: true
        tip: "Sound devices"
        code: 0xF0142   // chevron-right
        onClicked: slider.moreClicked()
      }
      Icon { visible: slider.editing; anchors.verticalCenter: parent.verticalCenter; code: 0xF01DD; font.pixelSize: Theme.iconMd; color: Theme.fgDim }   // drag-vertical
      Icon { visible: !slider.iconClickable && !slider.editing; anchors.verticalCenter: parent.verticalCenter; code: slider.code; font.pixelSize: Theme.iconMd }
      IconButton { visible: slider.iconClickable && !slider.editing; x: -4; anchors.verticalCenter: parent.verticalCenter; size: 22; flat: true; iconColor: Theme.fg; code: slider.code; tip: Audio.muted ? "Unmute" : "Mute"; onClicked: slider.iconClicked() }
      Rectangle {
        id: track
        x: 24
        width: parent.width - x
        height: 6
        radius: 3
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.ink(0.1)
        Rectangle { width: parent.width * Math.min(1, slider.value / 100); height: parent.height; radius: 3; color: Theme.accent }
      }
      // allow-raw: slider track, press and drag
      MouseArea {
        x: track.x
        width: track.width
        height: parent.height
        enabled: !slider.editing
        cursorShape: Qt.PointingHandCursor
        readonly property bool noClick: true
        function step(d) { slider.moved(Math.max(0, Math.min(100, slider.value + 5 * d))); return false; }
        function set(mx) { slider.moved(Math.round(Math.max(0, Math.min(1, mx / width)) * 100)); }
        onPressed: mouse => set(mouse.x)
        onPositionChanged: mouse => set(mouse.x)
      }
    }
  }

  ScrollColumn {
    id: mainScroll
    visible: root.main
    width: parent.width
    spacing: 10
    maxHeight: root.height - 2 * root.pad - (Undo.tiles.pending ? 40 + mainScroll.spacing : 0)
    Item {
      visible: root.main
      width: parent.width
      height: 28
      Label { anchors.verticalCenter: parent.verticalCenter; text: "irori"; font.pixelSize: Theme.textLg; font.weight: Font.DemiBold }
      Row {
        anchors.right: parent.right
        spacing: 6
        // Edit mode: Reset and Done; otherwise the pencil that starts it.
        PillButton { visible: root.editing; height: 28; flat: true; pad: 16; text: "Reset"; onClicked: root.reset() }
        PillButton { visible: root.editing; height: 28; primary: true; text: "Done"; onClicked: root.editing = false }
        IconButton { visible: !root.editing; tip: "Edit tiles"; code: 0xF03EB; onClicked: root.editing = true }   // pencil
        IconButton { tip: "Settings"; code: 0xF0493; onClicked: root.settingsRequested() }                       // cog
      }
    }

    // Tiles and sliders in the user's order. Tiles go two per row; a slider takes a whole row, and a tile left
    // alone on its row (before a slider, or the last one) spans both columns. Placed by hand (not a Grid) so a
    // dragged item can float while the others slide into their new slots.
    Item {
      id: tiles
      visible: root.main
      readonly property int gap: 6
      readonly property int tileH: 48
      readonly property int sliderH: 34
      readonly property int sliderGap: 12   // around a slider row, as between the panel's other rows
      readonly property real colW: (width - gap) / 2
      property var temp: null   // shown items' order while one is dragged
      readonly property var shown: temp ?? Config.ordered("tiles").filter(n => Config.control(n) && root.usable(n))
      readonly property var rects: layout(shown)
      width: parent.width
      height: rects.length ? Math.max(...rects.map(r => r.y + r.h)) : 0

      // One rect { x, y, w, h } per name of `list`.
      function layout(list) {
        const rows = [];
        for (const n of list) {
          const last = rows[rows.length - 1];
          if (!root.isSlider(n) && last && !last.slider && last.names.length === 1) last.names.push(n);
          else rows.push({ slider: root.isSlider(n), names: [n] });
        }
        const out = [];
        let y = 0;
        rows.forEach((r, i) => {
          if (i > 0) y += r.slider || rows[i - 1].slider ? sliderGap : gap;
          const h = r.slider ? sliderH : tileH;
          r.names.forEach((n, k) => out.push({ x: k * (colW + gap), y: y, w: r.names.length === 1 ? width : colW, h: h }));
          y += h;
        });
        return out;
      }
      // Drop: the shown items take their new places among the slots of all items (hidden ones stay put).
      function commit() {
        if (!temp) return;
        const all = Config.ordered("tiles");
        const queue = temp.slice();
        const next = all.map(n => Config.control(n) && root.usable(n) ? queue.shift() : n);
        if (next.join() !== all.join()) Config.setOrder("tiles", next);
        temp = null;
      }
      // While dragging: the place whose slot lies nearest the dragged item's centre.
      function dragTo(name, cx, cy) {
        const rest = shown.filter(n => n !== name);
        let best = shown, bestD = Infinity;
        for (let k = 0; k <= rest.length; k++) {
          const o = rest.slice();
          o.splice(k, 0, name);
          const r = layout(o)[k];
          const d = Math.hypot(r.x + r.w / 2 - cx, r.y + r.h / 2 - cy);
          if (d < bestD) { bestD = d; best = o; }
        }
        if (best.join() !== shown.join()) temp = best;
      }

      Repeater {
        model: Config.defaults.tiles
        Item {
          id: cell
          required property string modelData
          readonly property int slot: tiles.shown.indexOf(modelData)
          readonly property var r: tiles.rects[slot] ?? { x: 0, y: 0, w: 0, h: 0 }
          readonly property bool dragging: dragArea.drag.active
          readonly property var d: root.info(modelData)
          readonly property string label: d.label || Plugins.label(modelData)
          visible: slot >= 0
          x: r.x
          y: r.y
          z: dragging ? 2 : 0
          width: r.w
          height: r.h
          Behavior on x { enabled: !cell.dragging; NumberAnimation { duration: Theme.motionBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.moveCurve } }
          Behavior on y { enabled: !cell.dragging; NumberAnimation { duration: Theme.motionBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.moveCurve } }

          Tile {
            visible: !cell.d.slider
            width: parent.width
            label: cell.label
            code: cell.d.code
            on: cell.d.on
            sub: cell.d.sub
            editing: root.editing
            more: !!cell.d.page
            onToggled: { const p = cell.d.toggle(); if (typeof p === "string" && p) root.page = p; }
            onMoreClicked: root.page = cell.d.page
          }
          // Edit mode: a frame like a tile's, so the slider reads as something to drag.
          Rectangle {
            visible: cell.d.slider && root.editing
            anchors { fill: parent; margins: -6 }
            radius: Theme.radiusMd
            color: Theme.subtle
            border.width: 1
            border.color: Theme.ink(0.18)
          }
          Slider {
            visible: cell.d.slider
            width: parent.width
            label: cell.label
            code: cell.d.code
            sub: cell.d.sub
            value: cell.d.value
            more: !!cell.d.page
            iconClickable: !!cell.d.iconClickable
            editing: root.editing
            onMoved: v => cell.d.moved(v)
            onIconClicked: cell.d.iconClicked()
            onMoreClicked: root.page = cell.d.page
          }

          // allow-raw: tile / slider drag in edit mode
          MouseArea {
            id: dragArea
            anchors.fill: parent
            enabled: root.editing
            cursorShape: cell.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            drag.target: cell
            drag.minimumX: 0
            drag.maximumX: tiles.width - cell.width
            drag.minimumY: 0
            drag.maximumY: tiles.height - cell.height
            onPositionChanged: if (drag.active) tiles.dragTo(cell.modelData, cell.x + cell.width / 2, cell.y + cell.height / 2)
            onReleased: {
              tiles.commit();
              cell.x = Qt.binding(() => cell.r.x);
              cell.y = Qt.binding(() => cell.r.y);
            }
          }
          // Minus badge: hides the item (edit mode only).
          Rectangle {
            visible: root.editing
            x: parent.width - width + (cell.d.slider ? 12 : 6)
            y: cell.d.slider ? -12 : -6
            z: 3
            width: 20; height: 20; radius: 10
            color: Theme.card
            border.color: Theme.ink(0.14)
            Icon { anchors.centerIn: parent; code: 0xF0374; font.pixelSize: Theme.iconSm }   // minus
            // allow-raw: tile minus badge (edit mode)
            MouseArea { id: minusHit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Config.setControl(cell.modelData, false) }
            StateLayer { area: minusHit }
          }
        }
      }
    }

    // Edit mode: hidden tiles and sliders, each a chip that brings it back at the end.
    Column {
      id: hiddenCol
      readonly property var hidden: Config.ordered("tiles").filter(n => !Config.control(n) && root.usable(n))
      visible: root.main && root.editing && hidden.length > 0
      width: parent.width
      spacing: 6
      SectionLabel { text: "HIDDEN" }
      Flow {
        width: parent.width
        spacing: 6
        Repeater {
          model: hiddenCol.hidden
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
              Label { text: root.tileLabel(chip.modelData); font.pixelSize: Theme.textMd; color: Theme.fgDim; anchors.verticalCenter: parent.verticalCenter }
            }
            // allow-raw: dashed add-tile chip (edit mode)
            MouseArea {
              id: chipHit
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                Config.setOrder("tiles", Config.ordered("tiles").filter(n => n !== chip.modelData).concat([chip.modelData]));
                Config.setControl(chip.modelData, true);
              }
            }
          }
        }
      }
    }

    // Edit mode: the rows under the tiles, each with a switch (their order is fixed).
    Repeater {
      model: root.editing ? root.rowNames : []
      Item {
        id: er
        required property string modelData
        readonly property bool on: Config.control(modelData)
        width: parent.width
        height: 28
        Label { anchors.verticalCenter: parent.verticalCenter; text: er.modelData; font.pixelSize: Theme.textMd; font.weight: Font.DemiBold; color: er.on ? Theme.fg : Theme.fgDim }
        Switch { anchors { right: parent.right; verticalCenter: parent.verticalCenter } on: er.on; onToggled: Config.setControl(er.modelData, !on) }
      }
    }

    Item {
      visible: root.main && !root.editing && Config.control("Audio visualizer")
      width: parent.width
      height: 26
      Label { anchors.verticalCenter: parent.verticalCenter; text: "Audio visualizer"; font.pixelSize: Theme.textMd; font.weight: Font.DemiBold }
      Switch { anchors.right: parent.right; on: Config.s.visualizer; onToggled: Config.set("visualizer", !on) }
    }

    Divider { visible: root.main && !root.editing && ((Battery.present && Config.control("Battery")) || Config.control("Power profile")) }

    Item {
      visible: root.main && !root.editing && Battery.present && Config.control("Battery")
      width: parent.width
      height: 16
      Label { text: "Battery " + Battery.percent + "%"; font.pixelSize: Theme.textMd; font.weight: Font.DemiBold }
      Label { anchors.right: parent.right; text: (!PowerUse.onAc && PowerUse.rate > 0 ? PowerUse.rate.toFixed(1) + " W · " : "") + Battery.eta; font.pixelSize: Theme.textMd; color: Theme.dim(0.6) }
    }

    // power-profiles-daemon may lack Performance (the VM: placeholder driver).
    Segmented {
      readonly property var profiles: ({ Saver: PowerProfile.PowerSaver, Balanced: PowerProfile.Balanced, Performance: PowerProfile.Performance })
      visible: root.main && !root.editing && Config.control("Power profile")
      height: 34
      fontSize: Theme.textSm
      options: Object.keys(profiles)
      value: options.find(n => profiles[n] === PowerProfiles.profile) ?? ""
      enabledFor: n => n !== "Performance" || PowerProfiles.hasPerformanceProfile
      onPicked: n => PowerProfiles.profile = profiles[n]
    }
  }

  ScrollColumn {
    id: pageScroll
    visible: !root.main
    width: parent.width
    spacing: 0
    maxHeight: root.height - 2 * root.pad
    Loader {
      id: pageLoader
      active: root.page !== ""
      visible: active
      width: parent.width
      source: active ? root.page + ".qml" : ""
      // Set after creation, so a page sees `active` turn on (it takes the keyboard then).
      onLoaded: item.active = Qt.binding(() => root.open && pageLoader.visible)
      Connections {
        target: pageLoader.item
        ignoreUnknownSignals: true
        function onBack() { root.page = ""; }
      }
    }
  }

  UndoBar { visible: job.pending && root.main; job: Undo.tiles; text: "Tiles reset" }
}
