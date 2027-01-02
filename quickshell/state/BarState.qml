pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs
import qs.services

// Event bus for Peek, panels and modes opened from IPC, keybinds or plugins. Each Bar keeps its own
// state and listens here; requests without a monitor go to the focused one.
//
// IPC (`qs ipc call <target> <function>`), one target per thing, verbs by kind:
//   panels  toggle / open / close    panel <name> (any panel; panel pin <name> 0|1|2|cycle), launcher / clipboard / capture / settings /
//                                    overview (toggle; the shortcuts in hyprland.conf), plugins toggle <id>/<name>
//   sheet   toggle / open <id>/<name>, close, size half|full   (a plugin's bottom island)
//   modes   toggle / on / off        hints, lowbattery (+ status)
//   other   capture screenshot <region|window|screen>, settings open / page <name> (Settings page), leader tap, display cycle / set / side / status, plugins rescan / enable <id> / disable <id>
Singleton {
  id: root
  signal peekRequested(string monitor, string block)
  signal panelRequested(string monitor, string name, string mode)   // mode: "toggle" / "open" / "close" ("" closes any) / "panel" (open, never the bottom island)
  signal hintsRequested(string monitor, string mode)                // keyboard hint mode: "toggle" / "on" / "off"
  signal settingsPageRequested(string monitor, string page)         // Settings opened on a page
  signal pluginSettingsRequested(string monitor, string plugin)     // Settings opened on a plugin's page
  signal pinRequested(string monitor, string name, string level)    // panel pin: "0" / "1" / "2" / "cycle"
  signal leaderRequested(string monitor)                            // Super leader tap

  // Desktop menu (bar/Desktop.qml): { monitor, x, y } while it is open.
  property var desk: null
  function openDesk(monitor, x, y) { desk = { monitor, x, y }; }
  // Desktop widgets (bar/Widgets.qml): the monitor whose widget edit mode is on ("" = none).
  property string widgetEdit: ""
  function editWidgets(monitor) { widgetEdit = monitor || focused(); }

  function focused() { return Hyprland.focusedMonitor?.name ?? ""; }

  // Resting panels: monitor -> panel key a plugin keeps open under its island while no other panel is
  // open (api.hold). One per monitor; the last hold wins. rows: monitor -> true when that panel takes the
  // place of the island's row while the island is in its short form.
  property var rests: ({})
  property var rows: ({})
  function hold(monitor, key, on, row) {
    if (!on && rests[monitor] !== key) return;
    const r = Object.assign({}, rests), w = Object.assign({}, rows);
    if (on) { r[monitor] = key; w[monitor] = !!row; } else { delete r[monitor]; delete w[monitor]; }
    rests = r;
    rows = w;
  }

  // Bottom island (bar/Sheet.qml): monitor -> { key, size } of the plugin sheet open there.
  property var sheets: ({})
  property bool sheetHidden: false   // off the screen for a moment, contents kept (api.hideSheet)
  // Who has the keyboard to itself now (a bar with the launcher open, a prompt); the bottom island gives way.
  property var keyTakers: []
  function takeKeys(who, on) { keyTakers = keyTakers.filter(w => w !== who).concat(on ? [who] : []); }
  function sheetFull(monitor) { return sheets[monitor ?? ""]?.size === "full"; }
  function openSheet(key, size, monitor) {
    const p = Plugins.part(key), m = monitor || focused();
    if (p?.kind !== "sheet" || !m) return;
    panel("", "close", m);
    sheetHidden = false;
    setSheet(m, { key, size: ["half", "full"].includes(size) ? size : Config.s.sheetSizes[key] ?? p.size });
  }
  function closeSheet(monitor) { if (sheets[monitor]) { sheetHidden = false; setSheet(monitor, null); } }
  // The size is remembered per sheet.
  function sizeSheet(size, monitor) {
    const s = sheets[monitor];
    if (!s || !["half", "full"].includes(size)) return;
    setSheet(monitor, { key: s.key, size });
    Config.set("sheetSizes", Object.assign({}, Config.s.sheetSizes, { [s.key]: size }));
  }
  // "Always open here": the panel that offers this sheet opens it instead. sheetFor: the sheet a panel opens, "" = itself.
  function sheetFor(panel) { const k = Plugins.part(panel)?.sheet ?? ""; return k && Config.s.sheetFirst[k] ? k : ""; }
  function toggleSheetFirst(key) { Config.set("sheetFirst", Object.assign({}, Config.s.sheetFirst, { [key]: !Config.s.sheetFirst[key] })); }
  function setSheet(monitor, v) {
    const o = Object.assign({}, sheets);
    if (v) o[monitor] = v; else delete o[monitor];
    sheets = o;
  }

  // Services fire change handlers while they bind on startup; don't Peek for those.
  readonly property double startedAt: Date.now()

  function peek(block, monitor) {
    if (Date.now() - startedAt < 2000) return;
    peekRequested(monitor ?? focused(), block);
  }

  // Peek the island an element is placed on (unless it is not on an island).
  function peekItem(name, monitor) { const at = Config.placeOf(name); if (at) peek(at, monitor); }

  // Panels by name (Bar.panels; plugin panels "<id>/<name>"). close: only `name` if it is the open one,
  // any open panel for "".
  function panel(name, mode, monitor) { panelRequested(monitor || focused(), name, mode); }
  function request(name) { panel(name, "toggle"); }
  function openPluginSettings(id, monitor) { pluginSettingsRequested(monitor || focused(), id); }

  IpcHandler {
    target: "panel"
    function toggle(name: string): void { root.panel(name, "toggle"); }
    function open(name: string): void { root.panel(name, "open"); }
    function close(name: string): void { root.panel(name, "close"); }
    function pin(name: string, level: string): void { root.pinRequested(root.focused(), name, level); }
  }
  // Bottom island, on the focused monitor: `sheet toggle <id>/<name>`, `sheet size half|full`.
  IpcHandler {
    target: "sheet"
    function key(name: string): string { return name.replace("/", "/sheet:"); }
    function toggle(name: string): void {
      const m = root.focused();
      if (root.sheets[m]?.key === key(name)) root.closeSheet(m); else root.openSheet(key(name), "", m);
    }
    function open(name: string): void { root.openSheet(key(name), "", root.focused()); }
    function close(): void { root.closeSheet(root.focused()); }
    function size(size: string): void { root.sizeSheet(size, root.focused()); }
  }
  // Shortcuts kept for keybinds (Super, Super+V, Print in hyprland.conf and the dotfiles).
  IpcHandler { target: "launcher"; function toggle(): void { root.request("launcher"); } }
  IpcHandler { target: "clipboard"; function toggle(): void { root.request("clipboard"); } }
  IpcHandler {
    target: "capture"
    function toggle(): void { root.request("capture"); }
    // Shoots at once, without the panel (Super+Shift+S = region).
    function screenshot(area: string): string {
      const a = { region: "Region", window: "Window", screen: "Screen" }[area.toLowerCase()];
      if (!a) return "unknown area: " + area + " (region, window or screen)";
      Capture.screenshot(a, 0);
      return "";
    }
  }
  IpcHandler {
    target: "settings"
    function toggle(): void { root.request("settings"); }
    function open(): void { root.panel("settings", "open"); }
    function page(name: string): void { root.settingsPageRequested(root.focused(), name); }
  }
  IpcHandler { target: "overview"; function toggle(): void { root.request("overview"); } }
  // Keyboard hint mode (bar/Hints.qml) on the focused monitor: Super tap on the host, ALT+; in the VM.
  function hints(mode) { hintsRequested(focused(), mode); }
  IpcHandler {
    target: "hints"
    function toggle(): void { root.hints("toggle"); }
    function on(): void { root.hints("on"); }
    function off(): void { root.hints("off"); }
  }
  // Super leader (seita-thinkpad: bindr SUPER_L): a tap opens the Dashboard (typing there starts the launcher),
  // the next tap hint mode, a third closes both. A tap while the launcher is open closes it.
  IpcHandler { target: "leader"; function tap(): void { root.leaderRequested(root.focused()); } }
  // Plugin panels by key: `qs ipc call plugins toggle <id>/<name>` (same as `panel toggle`); `rescan`
  // re-reads the plugin folder; `enable <id>` / `disable <id>` switch a plugin on / off (Settings > Plugins).
  IpcHandler {
    target: "plugins"
    function toggle(name: string): void { root.request(name); }
    function rescan(): void { Plugins.rescan(); }
    function enable(id: string): void { Plugins.setOn(id, true); }
    function disable(id: string): void { Plugins.setOn(id, false); }
  }
  // Desktop widgets (bar/Widgets.qml): `widgets edit [monitor]`, `widgets done`, `widgets status`.
  IpcHandler {
    target: "widgets"
    function edit(monitor: string): void { root.editWidgets(monitor); }
    function done(): void { root.widgetEdit = ""; }
    function status(): string {
      const all = Config.s.widgets ?? ({});
      let placed = 0;
      for (const m in all) placed += all[m]?.length ?? 0;
      return "placed=" + placed + " editing=" + (root.widgetEdit || "-")
        + " suspended=" + (LowBattery.stopWidgets ? "low-battery" : "no");
    }
  }
}
