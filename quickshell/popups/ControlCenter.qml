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
  width: 340
  spacing: 12

  onOpenChanged: if (open) { Controls.refreshBrightness(); Display.refresh(); } else { editing = false; page = ""; }

  // A page in place of the tiles ("" = the main view): the name of a file in popups/ (a CcTile's `page`, e.g. "WifiPage"),
  // opened by a tile's ›. It is loaded only while shown and gets `active` + `back()`. Bar holds the
  // panel and gives it the keyboard while one is open (password / PIN fields, Esc goes back).
  property string page: ""
  readonly property bool main: page === ""

  // Edit mode (the pencil): tiles are dragged to reorder and hidden with their minus badge, the
  // rows below get switches. Bar keeps the right island up and takes Esc while it is on.
  property bool editing: false
  onEditingChanged: if (editing) keys.forceActiveFocus()
  Item { id: keys; width: 0; height: 0; Keys.onEscapePressed: root.editing = false }
  readonly property var rowNames: ["Speakers", "Brightness", "Audio visualizer", "Battery", "Power profile"]
  function reset() {
    Config.resetOrder("tiles");
    Config.set("controls", {});
  }

  // Tile state by name (Config.defaults.tiles): a built-in CcTile (popups/tiles/, services/CcTiles.qml) or a plugin tile.
  function info(name) {
    const b = CcTiles.get(name);
    if (b) return { code: b.code, on: b.on, sub: b.sub, page: b.page, toggle: () => b.toggle() };
  // A plugin tile ("<id>/<name>"): its state object, alive only while the panel is open.
    const t = pluginTile(name);
    if (t) return { code: t.code ?? 0xF0431, on: !!t.on, sub: t.sub ?? "", label: t.label, toggle: () => t.toggle?.() };
    return { code: 0xF0431, on: false, sub: "", toggle: () => {} };   // puzzle
  }
  // Tiles that need an app that is not installed are left out (a CcTile's `usable`, e.g. Cast), and so are
  // plugin tiles that hide themselves (`shown: false`, e.g. a slot the plugin has nothing for).
  function usable(name) {
    const b = CcTiles.get(name);
    if (b) return b.usable;
    if (name.indexOf("/tile:") < 0) return true;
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
      model: root.open ? Plugins.keys("tile") : []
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
    signal hideClicked()
    signal moreClicked()
    property bool iconClickable: false   // the icon is a button (Speakers: mute)
    signal iconClicked()
    readonly property bool lit: on && !editing
    height: 48
    radius: 10
    color: lit ? Theme.accent : Theme.subtle
    border.width: editing ? 1 : 0
    border.color: Theme.ink(0.18)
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
      cursorShape: Qt.PointingHandCursor
      onClicked: tile.toggled()
    }
    Item {
      visible: tile.chevron
      x: parent.width - 28
      width: 28
      height: parent.height
      Rectangle { width: 1; height: parent.height - 16; y: 8; color: tile.lit ? Theme.onInk(0.25) : Theme.ink(0.1) }
      Icon { anchors.centerIn: parent; code: 0xF0142; font.pixelSize: Theme.iconLg; color: tile.lit ? Theme.onAccent : Theme.fg }   // chevron-right
      // allow-raw: tile chevron
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tile.moreClicked() }
    }
    // Minus badge: hides the tile (edit mode only).
    Rectangle {
      visible: tile.editing
      x: parent.width - width + 6
      y: -6
      z: 3
      width: 20; height: 20; radius: 10
      color: Theme.card
      border.color: Theme.ink(0.14)
      Icon { anchors.centerIn: parent; code: 0xF0374; font.pixelSize: Theme.iconSm }   // minus
      // allow-raw: tile minus badge (edit mode)
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tile.hideClicked() }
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
        color: Theme.ink(0.6)
      }
      Label { anchors { right: parent.right; rightMargin: slider.more ? 22 : 0 } text: slider.value + "%"; font.family: Theme.mono; font.pixelSize: Theme.textSm; color: Theme.ink(0.6) }
    }
    Item {
      width: parent.width - (slider.more ? 22 : 0)
      height: 14
      IconButton {
        visible: slider.more
        x: parent.width + 4
        anchors.verticalCenter: parent.verticalCenter
        size: 20
        flat: true
        code: 0xF0142   // chevron-right
        onClicked: slider.moreClicked()
      }
      Icon { visible: !slider.iconClickable; anchors.verticalCenter: parent.verticalCenter; code: slider.code; font.pixelSize: Theme.iconMd }
      IconButton { visible: slider.iconClickable; x: -4; anchors.verticalCenter: parent.verticalCenter; size: 22; flat: true; iconColor: Theme.fg; code: slider.code; onClicked: slider.iconClicked() }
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
        cursorShape: Qt.PointingHandCursor
        function set(mx) { slider.moved(Math.round(Math.max(0, Math.min(1, mx / width)) * 100)); }
        onPressed: mouse => set(mouse.x)
        onPositionChanged: mouse => set(mouse.x)
      }
    }
  }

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
      IconButton { visible: !root.editing; code: 0xF03EB; onClicked: root.editing = true }   // pencil
      IconButton { code: 0xF0493; onClicked: root.settingsRequested() }                       // cog
    }
  }

  // Tiles in the user's order, two per row; an odd last one spans both columns. Placed by hand
  // (not a Grid) so a dragged tile can float while the others slide into their new slots.
  Item {
    id: tiles
    visible: root.main
    readonly property int gap: 8
    readonly property int tileH: 48
    readonly property real colW: (width - gap) / 2
    property var temp: null   // shown tiles' order while one is dragged
    readonly property var shown: temp ?? Config.ordered("tiles").filter(n => Config.control(n) && root.usable(n))
    width: parent.width
    height: Math.ceil(shown.length / 2) * (tileH + gap) - gap

    function slotX(i) { return i % 2 * (colW + gap); }
    function slotY(i) { return Math.floor(i / 2) * (tileH + gap); }
    function slotW(i) { return i === shown.length - 1 && i % 2 === 0 ? width : colW; }
    // Drop: the shown tiles take their new places among the slots of all tiles (hidden ones stay put).
    function commit() {
      if (!temp) return;
      const all = Config.ordered("tiles");
      const queue = temp.slice();
      const next = all.map(n => Config.control(n) ? queue.shift() : n);
      if (next.join() !== all.join()) Config.setOrder("tiles", next);
      temp = null;
    }

    Repeater {
      model: Config.defaults.tiles
      Tile {
        id: tile
        required property string modelData
        readonly property int slot: tiles.shown.indexOf(modelData)
        readonly property bool dragging: dragArea.drag.active
        readonly property var d: root.info(modelData)
        visible: slot >= 0
        x: tiles.slotX(slot)
        y: tiles.slotY(slot)
        z: dragging ? 2 : 0
        width: tiles.slotW(slot)
        Behavior on x { enabled: !tile.dragging; NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }
        Behavior on y { enabled: !tile.dragging; NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }
        label: d.label || Plugins.label(modelData)
        code: d.code
        on: d.on
        sub: d.sub
        editing: root.editing
        more: !!d.page
        onToggled: { const p = d.toggle(); if (typeof p === "string" && p) root.page = p; }
        onMoreClicked: root.page = d.page
        onHideClicked: Config.setControl(modelData, false)

        // allow-raw: tile drag in edit mode
        MouseArea {
          id: dragArea
          anchors.fill: parent
          enabled: root.editing
          cursorShape: tile.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
          drag.target: tile
          drag.minimumX: 0
          drag.maximumX: tiles.width - tile.width
          drag.minimumY: 0
          drag.maximumY: tiles.height - tile.height
          onPositionChanged: {
            if (!drag.active) return;
            const list = tiles.shown;
            const col = tile.x + tile.width / 2 > tiles.width / 2 ? 1 : 0;
            const row = Math.round(tile.y / (tiles.tileH + tiles.gap));
            const at = Math.max(0, Math.min(list.length - 1, row * 2 + col));
            const o = list.filter(n => n !== tile.modelData);
            o.splice(at, 0, tile.modelData);
            if (o.join() !== list.join()) tiles.temp = o;
          }
          onReleased: {
            tiles.commit();
            tile.x = Qt.binding(() => tiles.slotX(tile.slot));
            tile.y = Qt.binding(() => tiles.slotY(tile.slot));
          }
        }
      }
    }
  }

  // Edit mode: hidden tiles, each a chip that brings it back at the end.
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
          width: chipRow.implicitWidth + 18; height: 30; radius: 9
          color: "transparent"
          border.color: Theme.ink(0.25)
          Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 6
            Icon { code: 0xF0415; font.pixelSize: Theme.iconSm; anchors.verticalCenter: parent.verticalCenter }   // plus
            Label { text: root.tileLabel(chip.modelData); font.pixelSize: Theme.textMd; color: Theme.fgDim; anchors.verticalCenter: parent.verticalCenter }
          }
          // allow-raw: dashed add-tile chip (edit mode)
          MouseArea {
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
    model: root.editing ? root.rowNames.filter(n => n !== "Brightness" || Controls.brightness >= 0 || !Config.control(n)) : []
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

  Slider {
    visible: root.main && !root.editing && Config.control("Speakers")
    label: "Speakers"
    code: Audio.muted ? 0xF075F : Audio.icon(Audio.sink)
    iconClickable: true
    onIconClicked: Audio.toggleMute()
    sub: Audio.label(Audio.sink)
    more: true
    value: Audio.percent
    onMoved: v => Audio.setVolume(v)
    onMoreClicked: root.page = "SoundPage"
  }
  Slider {
    visible: root.main && !root.editing && Config.control("Brightness") && Controls.brightness >= 0
    label: "Brightness"
    code: 0xF00DF
    value: Controls.brightness
    onMoved: v => Controls.setBrightness(v)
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
    Label { anchors.right: parent.right; text: Battery.eta; font.pixelSize: Theme.textMd; color: Theme.ink(0.6) }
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
