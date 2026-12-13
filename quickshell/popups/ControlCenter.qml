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

  // A page in place of the tiles ("" = the main view): "wifi" / "bt" / "display", opened by a tile's ›. Bar holds the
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

  // Tile state by name (Config.defaults.tiles).
  function info(name) {
    switch (name) {
    case "Wi‑Fi": return { code: Controls.wifiOn ? 0xF05A9 : 0xF05AA, on: Controls.wifiOn, page: "wifi",
      sub: !Controls.wifiOn ? "Off" : Network.wifiBusy ? "Connecting…" : Network.isWifi ? Network.label : "Not connected",
      toggle: () => Controls.setWifi(!Controls.wifiOn) };
    case "Bluetooth": return { code: Controls.btOn ? 0xF00AF : 0xF00B2, on: Controls.btOn, page: Controls.bt ? "bt" : "",
      sub: !Controls.bt ? "No adapter" : !Controls.btOn ? "Off" : Controls.btBusy ? "Connecting…" : Controls.btDevice || "On",
      toggle: () => Controls.setBt(!Controls.btOn) };
    case "Do Not Disturb": return { code: 0xF0F65, on: Notifications.dnd, sub: Notifications.dnd ? "On" : "Off",
      toggle: () => Notifications.setDnd(!Notifications.dnd) };
    case "Night Light": return { code: 0xF0599, on: Controls.night, sub: Controls.night ? Controls.nightK + "K" : "Off",
      toggle: () => Controls.night = !Controls.night };
    case "Airplane": return { code: 0xF001D, on: Controls.airplane, sub: Controls.airplane ? "On" : "Off",
      toggle: () => Controls.setAirplane(!Controls.airplane) };
    case "Microphone": return { code: Audio.micOn ? 0xF036C : 0xF036D, on: Audio.micOn,
      sub: !Audio.source ? "No input" : Audio.micOn ? (Audio.source.description || "On") : "Muted", toggle: () => Audio.setMic(!Audio.micOn) };
    case "Stay Awake": return { code: 0xF0176, on: Controls.inhibit,
      sub: Controls.awake ? "On" : Controls.awakeMedia ? "Playing" : "Off", toggle: () => Controls.awake = !Controls.awake };
    case "Low Battery": return { code: 0xF032A, on: LowBattery.active,
      sub: LowBattery.auto ? "Auto · " + Battery.percent + "%" : LowBattery.active ? "On"
        : Battery.present && Config.s.lbAuto > 0 ? "Auto at " + Config.s.lbAuto + "%" : "Off",
      toggle: () => LowBattery.toggle() };
    case "Cast": return { code: 0xF0118, on: Cast.casting, sub: Cast.casting ? "Casting" : "Off",
      toggle: () => { const was = Cast.running; Cast.open(); if (!was) root.closeRequested(); } };
    case "Display": return { code: Display.mode === "mirror" ? 0xF0191 : Display.mode === "internal" ? 0xF0322 : Display.hasExternal ? 0xF037A : 0xF0379,
      on: Display.hasExternal, sub: Display.label, page: Display.hasExternal ? "display" : "",
      toggle: () => { if (Display.hasExternal) Display.set(Display.mode === "mirror" ? "extend" : "mirror"); } };
    }
    // A plugin tile ("<id>/<name>"): its state object, alive only while the panel is open.
    const t = pluginTile(name);
    if (t) return { code: t.code ?? 0xF0431, on: !!t.on, sub: t.sub ?? "", toggle: () => t.toggle?.() };
    return { code: 0xF0431, on: false, sub: "", toggle: () => {} };   // puzzle
  }
  // Tiles that need an app that is not installed are left out (Cast: GNOME Network Displays).
  function usable(name) { return name !== "Cast" || Cast.available; }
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
    readonly property bool lit: on && !editing
    height: 48
    radius: 10
    color: lit ? Theme.accent : Theme.subtle
    border.width: editing ? 1 : 0
    border.color: Theme.ink(0.18)
    Icon { visible: tile.editing; x: 6; anchors.verticalCenter: parent.verticalCenter; code: 0xF01DD; font.pixelSize: 14; color: Theme.fgDim }   // drag-vertical
    Icon { x: tile.editing ? 22 : 12; anchors.verticalCenter: parent.verticalCenter; code: tile.code; font.pixelSize: 16; color: tile.lit ? Theme.onAccent : tile.on ? Theme.accent : Theme.fg }
    Column {
      x: tile.editing ? 46 : 38
      width: parent.width - x - (tile.chevron ? 34 : 10)
      anchors.verticalCenter: parent.verticalCenter
      spacing: 1
      Label { text: tile.label; font.pixelSize: 12; font.weight: Font.DemiBold; color: tile.lit ? Theme.onAccent : Theme.fg }
      Label { width: parent.width; elide: Text.ElideRight; text: tile.sub; font.pixelSize: 11; color: tile.lit ? Theme.onInk(0.8) : Theme.fgDim }
    }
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
      Icon { anchors.centerIn: parent; code: 0xF0142; font.pixelSize: 16; color: tile.lit ? Theme.onAccent : Theme.fg }   // chevron-right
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
      Icon { anchors.centerIn: parent; code: 0xF0374; font.pixelSize: 12 }   // minus
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tile.hideClicked() }
    }
  }

  component Slider: Column {
    id: slider
    property string label
    property int code
    property int value
    signal moved(int value)
    width: parent.width
    spacing: 6
    Item {
      width: parent.width
      height: 14
      Label { text: slider.label; font.pixelSize: 11; color: Theme.ink(0.6) }
      Label { anchors.right: parent.right; text: slider.value + "%"; font.family: Theme.mono; font.pixelSize: 11; color: Theme.ink(0.6) }
    }
    Item {
      width: parent.width
      height: 14
      Icon { anchors.verticalCenter: parent.verticalCenter; code: slider.code; font.pixelSize: 14 }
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
    Label { anchors.verticalCenter: parent.verticalCenter; text: "irori"; font.pixelSize: 13; font.weight: Font.DemiBold }
    Row {
      anchors.right: parent.right
      spacing: 6
      // Edit mode: Reset and Done; otherwise the pencil that starts it.
      Rectangle {
        visible: root.editing
        width: resetLbl.implicitWidth + 16; height: 28; radius: 8
        color: "transparent"
        Label { id: resetLbl; anchors.centerIn: parent; text: "Reset"; font.pixelSize: 12; color: Theme.fgDim }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.reset() }
      }
      Rectangle {
        visible: root.editing
        width: doneLbl.implicitWidth + 24; height: 28; radius: 8
        color: Theme.accent
        Label { id: doneLbl; anchors.centerIn: parent; text: "Done"; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.onAccent }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.editing = false }
      }
      Rectangle {
        visible: !root.editing
        width: 28; height: 28; radius: 8
        color: Theme.subtle
        Icon { anchors.centerIn: parent; code: 0xF03EB; font.pixelSize: 14 }   // pencil
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.editing = true }
      }
      Rectangle {
        width: 28; height: 28; radius: 8
        color: Theme.subtle
        Icon { anchors.centerIn: parent; code: 0xF0493; font.pixelSize: 14 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.settingsRequested() }
      }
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
        label: Plugins.label(modelData)
        code: d.code
        on: d.on
        sub: d.sub
        editing: root.editing
        more: !!d.page
        onToggled: d.toggle()
        onMoreClicked: root.page = d.page
        onHideClicked: Config.setControl(modelData, false)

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
    Label { text: "HIDDEN"; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 0.66; color: Theme.fgDim }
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
            Icon { code: 0xF0415; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }   // plus
            Label { text: Plugins.label(chip.modelData); font.pixelSize: 12; color: Theme.fgDim; anchors.verticalCenter: parent.verticalCenter }
          }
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
      Label { anchors.verticalCenter: parent.verticalCenter; text: er.modelData; font.pixelSize: 12; font.weight: Font.DemiBold; color: er.on ? Theme.fg : Theme.fgDim }
      Switch { anchors { right: parent.right; verticalCenter: parent.verticalCenter } on: er.on; onToggled: Config.setControl(er.modelData, !on) }
    }
  }

  Slider {
    visible: root.main && !root.editing && Config.control("Speakers")
    label: "Speakers"
    code: 0xF057E
    value: Audio.percent
    onMoved: v => Audio.setVolume(v)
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
    Label { anchors.verticalCenter: parent.verticalCenter; text: "Audio visualizer"; font.pixelSize: 12; font.weight: Font.DemiBold }
    Switch { anchors.right: parent.right; on: Config.s.visualizer; onToggled: Config.set("visualizer", !on) }
  }

  Rectangle {
    visible: root.main && !root.editing && ((Battery.present && Config.control("Battery")) || Config.control("Power profile"))
    width: parent.width; height: 1; color: Theme.outline
  }

  Item {
    visible: root.main && !root.editing && Battery.present && Config.control("Battery")
    width: parent.width
    height: 16
    Label { text: "Battery " + Battery.percent + "%"; font.pixelSize: 12; font.weight: Font.DemiBold }
    Label { anchors.right: parent.right; text: Battery.eta; font.pixelSize: 12; color: Theme.ink(0.6) }
  }

  Rectangle {
    visible: root.main && !root.editing && Config.control("Power profile")
    width: parent.width
    height: 34
    radius: 9
    color: Theme.ink(0.05)
    Row {
      x: 3
      y: 3
      spacing: 4
      Repeater {
        model: [
          { name: "Saver", profile: PowerProfile.PowerSaver },
          { name: "Balanced", profile: PowerProfile.Balanced },
          { name: "Performance", profile: PowerProfile.Performance }
        ]
        Rectangle {
          required property var modelData
          readonly property bool on: PowerProfiles.profile === modelData.profile
          // power-profiles-daemon may lack Performance (the VM: placeholder driver).
          readonly property bool avail: modelData.profile !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile
          opacity: avail ? 1 : 0.4
          width: (root.width - 2 * root.pad - 6 - 8) / 3
          height: 28
          radius: 7
          color: on ? Theme.card : "transparent"
          border.color: on ? Theme.ink(0.12) : "transparent"
          Label {
            anchors.centerIn: parent
            text: parent.modelData.name
            font.pixelSize: 11
            font.weight: Font.Medium
            color: parent.on ? Theme.fg : Theme.ink(0.6)
          }
          MouseArea { anchors.fill: parent; enabled: parent.avail; cursorShape: Qt.PointingHandCursor; onClicked: PowerProfiles.profile = parent.modelData.profile }
        }
      }
    }
  }

  WifiPage {
    visible: root.page === "wifi"
    active: root.open && visible
    width: parent.width
    onBack: root.page = ""
  }
  BluetoothPage {
    visible: root.page === "bt"
    active: root.open && visible
    width: parent.width
    onBack: root.page = ""
  }
  DisplayPage {
    visible: root.page === "display"
    active: root.open && visible
    width: parent.width
    onBack: root.page = ""
  }
}
