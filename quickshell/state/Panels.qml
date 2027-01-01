pragma Singleton
import QtQuick
import Quickshell
import qs

// Panel registry: name -> the island that shows it, whether it takes the keyboard (keys: wantsKeys),
// whether Hover open is on by default (hover) and whether it keeps the bar up without hover (held).
// A panel opened by an element follows the island that element is placed on; when the element is
// not on an island, the panel falls back to its builtin island (plugin: `island` in plugin.json,
// else center) so keybinds / IPC still open it. No island element belongs to an island itself.
// Also the island row panels (Settings > Islands): clicking an island's empty row, and the left
// island's active workspace dot, opens that island's configured panel (Config.s.rowPanels), or none.
Singleton {
  id: root

  readonly property var builtinPanels: ({
    "overview": { island: "left", keys: true, held: true },
    "dashboard": { island: "center", keys: true },
    "alttab": { island: "center" },
    "picker": { island: "center", hover: true },
    "launcher": { island: "center", keys: true, held: true },
    "calendar": { island: "center" },
    "clipboard": { island: "center", keys: true, held: true },
    "media": { island: "center" },
    "battery": { island: "right" },
    "capture": { island: "center", held: true },
    "settings": { island: "center", keys: true, held: true },
    "control": { island: "right", hover: true },
    "power": { island: "right", keys: true },
    "traymenu": { island: "right", keys: true },
    "winmenu": { island: "left", held: true },
    "notif": { island: "right" },
    "rec": { island: "right" }
  })
  readonly property var openers: ({
    "picker": "Wallpaper button", "launcher": "Launcher button", "calendar": "Date and calendar",
    "clipboard": "Clipboard button", "capture": "Capture button", "notif": "Notifications", "traymenu": "System tray",
    "battery": "Battery", "winmenu": "Windows", "dashboard": "Dashboard button", "media": "Now playing",
    "power": "Power", "rec": "REC"
  })
  function fallbackIsland(name) {
    const p = Plugins.part(name);
    if (p) return ["left", "center", "right"].includes(p.island) ? p.island : "center";
    return builtinPanels[name]?.island ?? "center";
  }
  readonly property var registry: {
    const o = {};
    for (const n in builtinPanels) {
      const at = openers[n] ? Config.placeOf(openers[n]) : "";
      o[n] = Object.assign({}, builtinPanels[n], openers[n] ? { island: at || builtinPanels[n].island } : {});
    }
    const elements = Plugins.keys("island");
    for (const k of Plugins.keys("panel")) {
      const p = Plugins.part(k);
      // A plugin panel opened by one of its plugin's elements follows that element's island (any
      // placed opener if several name it).
      const at = elements.filter(e => Plugins.part(e).panel === k).map(e => Config.placeOf(e)).find(Boolean) ?? "";
      o[k] = { island: at || fallbackIsland(k), keys: p.keys, held: p.held };
    }
    return o;
  }

  readonly property var rowDefaults: ({ left: "overview", center: "dashboard", right: "control" })
  // Panels that only make sense with context (a key held, a window or tray item, a recording); they
  // are never offered as an island's row panel.
  readonly property var contextual: ["alttab", "winmenu", "traymenu", "rec"]
  readonly property var labels: ({
    "overview": "Overview", "dashboard": "Dashboard", "picker": "Wallpaper",
    "launcher": "Launcher", "calendar": "Calendar", "clipboard": "Clipboard", "media": "Media player",
    "battery": "Battery", "capture": "Capture", "settings": "Settings", "control": "Control Center",
    "power": "Power", "notif": "Notifications"
  })
  // Display name: "" (none) -> None, built-ins by name, plugin panels "Part (Plugin)".
  function label(name) {
    if (!name) return "None";
    if (labels[name]) return labels[name];
    const p = Plugins.part(name);
    if (!p) return name;
    const pl = Plugins.plugin(p.plugin);
    return pl && pl.name !== p.name ? p.name + " (" + pl.name + ")" : p.name;
  }
  // Panels an island's row can open: everything shown by that island that opens on its own.
  function choices(island) {
    return Object.keys(registry).filter(n => registry[n].island === island && !contextual.includes(n));
  }
  // The panel opened by clicking `island`'s row: the configured name if it can open on this island,
  // "" for None, else that island's default while the choice is unavailable (plugin off, opener moved).
  function resolvedRow(island) {
    const want = Config.s.rowPanels?.[island];
    if (want === "") return "";
    const n = want === undefined ? root.rowDefaults[island] : want;
    if (registry[n]?.island === island && !contextual.includes(n)) return n;
    const def = root.rowDefaults[island];
    return registry[def]?.island === island ? def : "";
  }
}