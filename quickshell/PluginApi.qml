import QtQuick
import qs.popups
import qs.state
import qs.services

// What a plugin part sees of irori (api 1): its parts declare `required property var api`.
// Kept small and stable on purpose; plugins don't import irori's own modules.
QtObject {
  id: api
  required property string pluginId
  property string partName: ""
  // On screen: the island is shown (element), the panel is open, the desktop widget is visible,
  // the Control Center is open (tile), or any of the plugin's parts is (State). Run timers and processes only while this is true.
  property bool active: false
  property bool compact: false    // the island shows its short form (Peek)
  property bool vertical: false   // Edge islands "Vertical": the element sits in a 40px column
  property string island: ""      // "left" / "center" / "right", "bottom" for a sheet, "desktop" for a desktop widget ("" for State)
  property string monitor: ""
  property bool panelOpen: false  // element: its own panel is open, or the bottom island opened in its place
  property string panel: ""       // element: the panel it opens (plugin.json "panel")

  property string sheetSize: ""   // sheet: "half" / "full"

  // Low battery mode: plugins stop optional work and motion while these are true.
  readonly property bool lowBattery: LowBattery.active
  readonly property bool reduceMotion: LowBattery.reduceMotion
  readonly property bool pauseSync: LowBattery.pauseSync

  readonly property string dir: Plugins.plugin(pluginId)?.dir ?? ""
  readonly property var state: Plugins.stateOf(pluginId)
  readonly property var settings: Config.s.pluginSettings[pluginId] ?? ({})
  function set(key, value) { Plugins.setSetting(pluginId, key, value); }

  readonly property QtObject theme: QtObject {
    readonly property color accent: Theme.accent
    readonly property color fg: Theme.fg
    readonly property color fgDim: Theme.fgDim
    readonly property color subtle: Theme.subtle
    readonly property color outline: Theme.outline
    // Color mode (dark / light): plugins draw with these instead of fixed white / black.
    readonly property bool dark: Theme.dark
    readonly property color card: Theme.card          // fields, cards, selected segment
    property color onAccent  // text and icons on an accent fill (assigned: see Theme.qml)
    Component.onCompleted: onAccent = Qt.binding(() => Theme.onAccent)
    readonly property color danger: Theme.danger
    function ink(a) { return Theme.ink(a); }          // text-coloured overlay at alpha a (hover, tracks)
    function onInk(a) { return Theme.onInk(a); }      // onAccent at alpha a
    readonly property string font: Theme.font
    readonly property string mono: Theme.mono   // Nerd Font: icons by code point
    readonly property int radius: Theme.radius
    readonly property int animMs: Theme.animMs
    readonly property color control: Theme.control
    readonly property int radiusXs: Theme.radiusXs
    readonly property int radiusSm: Theme.radiusSm
    readonly property int radiusMd: Theme.radiusMd
    readonly property int radiusLg: Theme.radiusLg
    readonly property int motionFast: Theme.motionFast
    readonly property int motionBase: Theme.motionBase
    readonly property int motionSlow: Theme.motionSlow
    readonly property var moveCurve: Theme.moveCurve   // easing.bezierCurve for things that move
    readonly property int islandHeight: Theme.islandHeight
    // Panel / widget grid: hosts give a widget widgetW(cols) × widgetH(rows), standard pad panelPad (lists panelPadList).
    readonly property int widgetCol: Theme.widgetCol
    readonly property int widgetRow: Theme.widgetRow
    readonly property int widgetGap: Theme.widgetGap
    readonly property int panelPad: Theme.panelPad
    readonly property int panelPadList: Theme.panelPadList
    function widgetW(cols) { return Theme.widgetW(cols); }
    function widgetH(rows) { return Theme.widgetH(rows); }
    // Type scale (sizes in px): use these instead of numbers so plugins follow the shell.
    readonly property int textXs: Theme.textXs
    readonly property int textSm: Theme.textSm
    readonly property int textMd: Theme.textMd
    readonly property int textLg: Theme.textLg
    readonly property int textXl: Theme.textXl
    readonly property int textDisplay: Theme.textDisplay
    readonly property int textHuge: Theme.textHuge
    readonly property int textStage: Theme.textStage
    readonly property int iconSm: Theme.iconSm
    readonly property int iconMd: Theme.iconMd
    readonly property int iconLg: Theme.iconLg
    readonly property int iconXl: Theme.iconXl
    readonly property int iconHero: Theme.iconHero
  }

  // AI tools (services/AiTools.qml): the registry of tools irori and the enabled plugins define. irori only lists and
  // runs them; searching and talking to a model is the consumer's job. list(opts) / get(name) give definitions
  // (MCP shape; "off" tools left out), call(name, args, opts, done) runs one and calls done({ ok, text?, data?, error? }).
  // opts.confirmed: the caller already asked the user; opts.caller: shown on the confirm card (default: the plugin).
  readonly property QtObject tools: QtObject {
    id: toolsApi
    signal changed()
    function list(opts) { return AiTools.list(opts); }
    function get(name) { return AiTools.get(name); }
    function call(name, args, opts, done) {
      if (typeof opts === "function") { done = opts; opts = {}; }
      AiTools.call(name, args, Object.assign({ caller: Plugins.plugin(api.pluginId)?.name ?? api.pluginId }, opts), done);
    }
    property Connections registry: Connections { target: AiTools; function onChanged() { toolsApi.changed(); } }
  }

  // Hover / press colours (and a tooltip) for a plugin's own control: feedback(mouseArea, { tip, accent }) draws
  // irori's state layer over the MouseArea's parent. tip / accent (an accent-filled control) may be functions,
  // followed like bindings.
  property Component stateLayer: Component { StateLayer {} }
  function feedback(area, opts) {
    const layer = stateLayer.createObject(area.parent, { area });
    for (const k of ["tip", "accent"]) {
      const v = opts?.[k];
      if (v !== undefined) layer[k] = typeof v === "function" ? Qt.binding(v) : v;
    }
    return layer;
  }
  // Deleting with a way back: irori shows the Undo bar at the foot of the plugin's panel or bottom island, calls
  // commit() 5 s later (also with the panel closed) or restore() on Undo. Hide the item when calling. Keep the
  // two functions in State (a panel's QML is gone once it closes). Switched off meanwhile: neither runs.
  function undo(text, commit, restore) { Undo.plugin(pluginId, text, commit, restore); }

  // The plugin's `secret` setting (or what it saved itself): done(value), "" when there is none.
  function secret(done) { Secrets.read("irori-" + pluginId, done); }

  // Panels by their plugin.json name (default: this element's `panel`), on this monitor.
  // Tiles and State have no monitor of their own: they use the focused one.
  function key(name) { return name ? pluginId + "/" + name : panel; }
  function mon() { return monitor || BarState.focused(); }
  function togglePanel(name) { BarState.panel(key(name), "toggle", mon()); }
  // The user can set a panel to open in its bottom island instead ("Always open here"); where "panel": the panel
  // even then, e.g. for one that opens by itself.
  function openPanel(name, where) { BarState.panel(key(name), where === "panel" ? "panel" : "open", mon()); }
  function closePanel() { BarState.panel("", "close", mon()); }
  // The bottom island: a `sheet` part by its plugin.json name. size: "half" / "full" (default: the size it last had).
  // It takes the place of an open panel. closeSheet closes this plugin's sheet on any monitor; hideSheet(true)
  // takes it off the screen with its contents kept (for a screenshot), until hideSheet(false).
  function openSheet(name, size) { BarState.openSheet(pluginId + "/sheet:" + name, size ?? "", mon()); }
  function closeSheet() { for (const m in BarState.sheets) if (BarState.sheets[m].key.startsWith(pluginId + "/")) BarState.closeSheet(m); }
  function hideSheet(on) { BarState.sheetHidden = on; }
  // Opens irori Settings on this plugin's page (its `settings` rows and `settingsPage`).
  function openSettings() { closeSheet(); BarState.openPluginSettings(pluginId, mon()); }
  // Keeps panel `name` open under its island while no other panel is, with the island in its short form,
  // until hold(name, false) (or the plugin goes off). Not over a fullscreen window. For things that
  // follow playback (lyrics); call it on state changes, never on a timer.
  // opts.row: the panel takes the place of the island's row while the island is in its short form
  // (the full form on hover keeps the row, with the panel under it).
  function hold(name, on, opts) {
    if (holding && (on === false || holding !== mon() + "\n" + key(name))) BarState.hold(holding.split("\n")[0], holding.split("\n")[1], false);
    holding = on === false ? "" : mon() + "\n" + key(name);
    if (holding) BarState.hold(mon(), key(name), true, !!opts?.row);
  }
  // A panel part sets busy while mid-task (a form being filled): the panel stays at least at pin 1 meanwhile.
  property bool busy: false
  property string holding: ""   // "<monitor>\n<key>" held by this part; released when the part goes
  // Shows this part's island for the Peek duration; call it when the state changes, not on a timer.
  function peek() { if (island) BarState.peek(island, monitor || undefined); }

  property bool counted: false
  function sync() {
    if (active === counted || !island) return;
    counted = active;
    Plugins.count(pluginId, active ? 1 : -1);
  }
  onActiveChanged: sync()
  Component.onCompleted: sync()
  Component.onDestruction: { active = false; sync(); if (holding) hold("", false); }
}
