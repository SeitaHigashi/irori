pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Every user setting, in ~/.config/irori/settings.json (no secrets). The Settings panel and the
// services write through set(); hand edits apply live (watchChanges). Caches go to ~/.cache/irori/.
Singleton {
  id: root
  readonly property string dir: Quickshell.env("HOME") + "/.config/irori"
  readonly property string path: dir + "/settings.json"
  readonly property string cacheDir: Quickshell.env("HOME") + "/.cache/irori"
  property alias s: store

  // Never write over a file we couldn't parse (a hand edit with a typo): changes stay in memory until
  // it is fixed, and reloading it then replaces them.
  property bool broken: false
  function set(key, value) { check(file.text()); root.s[key] = value; if (!broken) file.writeAdapter(); }
  Component.onCompleted: check(file.text())
  function check(text) {
    let ok = !text.trim();   // empty: nothing to lose
    try { const v = JSON.parse(text); ok = !!v && typeof v === "object" && !Array.isArray(v); } catch (e) {}
    broken = !ok;
  }
  // Delayed: a save in progress isn't reported, and at startup the notification server isn't up yet.
  Timer {
    interval: 2000; running: root.broken
    onTriggered: Quickshell.execDetached(["notify-send", "-a", "irori", "Settings are not being saved",
      "Fix the JSON syntax in " + root.path])
  }
  // The Notion calendar moved into the irori-notion-calendar plugin: hand it the old `cal*` settings and the
  // keyring token once, and switch it on. The old token is left in place.
  function migrateNotion() {
    if (!broken && s.calDb && !s.pluginSettings["notion-calendar"]) notionMove.running = true;
  }
  // Old "stay awake while playing" and low battery auto/charge/warning settings became
  // Automations: seed them once with stable ids, keeping the old on/off values.
  function migrateAutomations() {
    if (broken || Number(s.automationsVersion ?? 0) >= 1) return;
    const list = [];
    const cur = s.automations;
    if (Array.isArray(cur)) for (const a of cur) list.push(a);
    else if (cur && typeof cur.length === "number") for (let i = 0; i < cur.length; i++) list.push(cur[i]);
    const add = a => { if (!list.some(x => x && x.id === a.id)) list.push(a); };
    add({
      id: "builtin-media-awake", name: "Stay awake while playing", enabled: s.awakeMedia === true,
      trigger: { key: "irori.media_playing_state", config: {} },
      actions: [{ key: "irori.stay_awake", config: {} }]
    });
    const lb = Number(s.lbAuto ?? 20);
    add({
      id: "builtin-low-battery-auto", name: "Low battery mode", enabled: lb > 0,
      trigger: { key: "irori.battery_level", config: { percent: lb > 0 ? lb : 20, onBattery: true, atStart: true } },
      actions: [{ key: "irori.low_battery", config: { on: true } }]
    });
    add({
      id: "builtin-low-battery-charge", name: "Stop low battery mode when charging", enabled: s.lbCharge !== false,
      trigger: { key: "irori.battery_plugged", config: {} },
      actions: [{ key: "irori.low_battery", config: { on: false } }]
    });
    add({
      id: "builtin-low-battery-warn", name: "Battery critical warning", enabled: s.lbWarn !== false,
      trigger: { key: "irori.battery_level", config: { percent: 5, onBattery: true, atStart: true } },
      actions: [{ key: "irori.notify", config: {
        title: "Battery at 5%", body: "Plug in the charger soon.", urgency: "critical", icon: "battery-caution"
      } }]
    });
    root.s.automations = list;
    root.s.automationsVersion = 1;
    if (!root.broken) file.writeAdapter();
  }
  Process {
    id: notionMove
    command: ["sh", "-c", `
      secret-tool lookup service irori-notion-calendar >/dev/null 2>&1 && exit 0
      t=$(secret-tool lookup service qs-notion 2>/dev/null) || exit 0
      printf %s "$t" | secret-tool store --label="irori Notion calendar" service irori-notion-calendar
    `]
    onExited: {
      root.set("pluginSettings", Object.assign({}, root.s.pluginSettings, { "notion-calendar":
        { dbId: root.s.calDb, dateProp: root.s.calDateProp, titleProp: root.s.calTitleProp, interval: root.s.calInterval } }));
      root.set("plugins", Object.assign({}, root.s.plugins, { "notion-calendar": true }));
    }
  }

  // "~/x" -> "$HOME/x" for shell commands.
  function expand(p) { return p.replace(/^~(?=\/|$)/, Quickshell.env("HOME")); }

  // First run: seed settings.json from the pre-irori files (theme cache, calendar state).
  Process {
    running: true
    command: ["sh", "-c", `
      mkdir -p "$1" "$2"; [ -e "$3" ] && exit 0
      t=$(cat ~/.cache/qs-theme.json 2>/dev/null) || t={}
      c=$(cat ~/.local/state/qs/calendar.json 2>/dev/null) || c={}
      jq -n --argjson t "$t" --argjson c "$c" '{themeWall: $t.auto, accent: $t.accent, manualAccent: $t.manualAccent,
        wallpaper: $t.wallpaper, visualizer: $t.visualizer, targets: $t.targets, calDb: $c.dbId,
        calDateProp: $c.dateProp, calTitleProp: $c.titleProp, calInterval: $c.interval}
        | with_entries(select(.value != null))' > "$3.new" && mv "$3.new" "$3"
    `, "sh", root.dir, root.cacheDir, root.path]
    onExited: file.reload()
  }

  FileView {
    id: file
    path: root.path
    blockLoading: true
    watchChanges: true
    blockWrites: true    // an async save, once done, sets the settings back to what it wrote: a set() made meanwhile was lost
    printErrors: false   // missing on first run; the first set() creates it
    onFileChanged: reload()
    onLoaded: {
      root.check(text());
      Qt.callLater(root.migrateNotion);
      Qt.callLater(root.migrateAutomations);
    }
    JsonAdapter {
      id: store
      // General
      property bool autoHide: true
      property var hoverPanels: ({})    // panel name -> true: resting ~0.4 s on its button opens it (toggled on the panel)
      property var panelPins: ({})      // panel name -> pin 0 (closes on leave) / 1 (outside click, Esc) / 2 (only its button)
      property var rowPanels: ({})      // island -> panel opened by clicking its row's empty space, "" = none (missing = default)
      property var sheetSizes: ({})     // plugin sheet key -> "half" / "full", the size it last had
      property var sheetFirst: ({})     // plugin sheet key -> true: its panel opens there instead ("Always open here")
      property string reveal: "All islands"   // or "Per island": the top edge in thirds, one island each
      property int trigger: 2          // px, 1 / 2 / 4
      property int hideDelay: 400      // ms
      property int peek: 2500          // ms
      property bool emptyShow: true
      property bool fsSuppress: true
      property string hintChain: "Continue"   // hint mode after a click: "Continue" (new labels) or "Exit"
      // Mouse & windows (design doc: mouse only)
      property int wsShown: 5                        // workspaces always listed
      property string winScope: "All workspaces"     // or "This workspace": what the Windows element lists
      property int winMax: 6                         // icons before "+N"
      property bool winTitle: true                   // the active window's name beside its icon
      property string winButtons: "Both"             // "Both" (maximize, close) / "Close" / "None"
      property bool winMiddle: true                  // middle click closes (window list, Overview)
      property string appsFirst: "All apps"          // launcher before typing, or "Frequent" (a list)
      property var pinnedApps: []                    // desktop ids, in order (launcher grid, desktop menu)
      property bool deskMenu: true                   // right click on the wallpaper
      property bool islandMenu: true                 // right click on an island row's empty space
      property bool wheelWin: true                   // wheel over the window list switches window
      property bool wheelWs: true                    // wheel over an island row switches workspace
      // Appearance
      property bool themeWall: true
      property string accent: "#3D5A80"         // last wallpaper-generated accent (light scheme primary)
      property string accentDark: ""            // the same wallpaper's dark scheme primary ("" = lighten accent)
      property string colorMode: "Auto"         // Auto (wallpaper brightness) / Light / Dark
      property var wallLuma: ({})               // { path, l }: L* (0–100) measured once per wallpaper
      property string manualAccent: "#3D5A80"   // used when themeWall is off
      property string wallpaper: ""
      property var targets: ({ "Hyprland borders": true, "GTK": true, "Qt": true, "Terminal": true, "Neovim": true, "VS Code": false, "App color scheme": true })
      property real opacity: 0.72
      property int radius: 14
      property string motion: "Normal"   // Reduced / Normal / Fast
      property string contrast: "Standard"   // Standard / High
      property string edgeLayout: "Horizontal"   // or "Vertical": left / right island contents in one column, also revealed from the side edges
      property string centerWidth: "Fit"   // or "1/3 screen": center island (and its visualizer) at least a third of the screen wide
      // Islands: element name -> shown (missing = shown)
      property var islands: ({})
      // Element order per island ("left" / "center" / "right") and of the Control Center "tiles":
      // names from `defaults` (missing = default order)
      property var order: ({})
      property var dashboard: ({})      // { columns, cards: [{ name, col, span }] }; empty = default (popups/Dashboard.qml)
      // Control Center tiles and rows: name -> shown (missing = shown)
      property var controls: ({})
      // Media & visualizer
      property bool visualizer: true
      property string vizAmp: "Medium"
      property bool vizSliver: true
      property int vizFps: 30
      // Old media / low battery settings, only read by migrateAutomations()
      property bool awakeMedia: false
      // Displays (services/Display.qml): external monitor ("make model serial") -> { mode, side, res, scale },
      // and the built-in's { res, scale }, kept for when it comes back on after External only
      property var displays: ({})
      property var displayInternal: ({})
      // Battery: low battery mode (services/LowBattery.qml). lbAuto / lbCharge / lbWarn are old
      // settings, only read by migrateAutomations(); lbMeasures = measure -> on / dim %
      // (missing = LowBattery.defaults)
      property int lbAuto: 20
      property bool lbCharge: true
      property bool lbWarn: true
      property var lbMeasures: ({})
      // Notifications
      property bool dnd: false
      property bool critical: true
      property int toast: 5000           // ms
      property int history: 100
      // Integrations
      property int clipSize: 200
      property string shotDir: "~/Pictures/Screenshots"
      property string wallpaperDir: "~/Pictures/wallpapers"
      property string launcherIcons: "App"        // launcher rows: the app's own icon, or "Letter": the first letter of its name
      property bool wallpaperNames: true          // file names under the picker thumbnails and in its Preview row
      // Old Notion calendar settings, only read by migrateNotion()
      property string calDb: ""
      property string calDateProp: "Date"
      property string calTitleProp: "Name"
      property string calInterval: "5 min"
      // Plugins: id -> on (missing = off), and each plugin's own settings (id -> { key: value })
      property var plugins: ({})
      property var pluginSettings: ({})
      // AI tools: tool name ("<plugin>.<tool>", "irori.<tool>") -> "auto" | "ask" | "off"; missing = by its annotations
      property var aiTools: ({})
      property bool aiMcp: false
      // Automations (services/Automation.qml): [{ id, name, enabled, trigger: { key, config }, actions: [{ key, config }] }]
      property var automations: []
      property int automationsVersion: 0   // 1 = built-in rules seeded by migrateAutomations()
    }
  }

  function island(name) { return isSeparator(name) || root.s.islands[name] !== false; }
  function setIsland(name, on) { root.set("islands", Object.assign({}, root.s.islands, { [name]: on })); }
  function setRowPanel(island, name) { root.set("rowPanels", Object.assign({}, root.s.rowPanels, { [island]: name })); }

  // Reorderable elements per group, in the default order (Settings > Islands lists these).
  // Enabled plugins' elements and tiles ("<id>/<name>") follow the built-in ones, so they start last.
  readonly property var builtins: ({
    "left": ["Workspaces", "Windows", "Monitor name"],
    "center": ["Dashboard button", "Wallpaper button", "Launcher button", "Clipboard button", "Capture button", "Date and calendar", "Now playing"],
    "right": ["Stay awake", "Privacy indicators", "System tray", "Input method", "Network", "Bluetooth", "Volume", "Battery", "Clock", "Notifications"],
    "tiles": CcTiles.names   // popups/tiles/, one file per tile
  })
  readonly property var defaults: ({
    "left": builtins.left.concat(Plugins.keys("island", "left")),
    "center": builtins.center.concat(Plugins.keys("island", "center")),
    "right": builtins.right.concat(Plugins.keys("island", "right")),
    // Sliders start after every tile, as they sat below the tiles before they could be moved.
    "tiles": builtins.tiles.concat(Plugins.keys("tile"), CcTiles.sliderNames, Plugins.keys("slider"))
  })
  // Elements that stay in their own island (reorder only); everything else in left / center / right
  // can move to another island (Settings > Islands). REC and power are not listed: they are fixed.
  readonly property var stay: ({ "Workspaces": "left", "Now playing": "center", "Dashboard button": "center" })
  readonly property var islandGroups: ["left", "center", "right"]
  function home(name) { return islandGroups.find(g => root.defaults[g].includes(name)) ?? ""; }
  // The island an element is in: the first saved island list that holds it (left, center, right),
  // else its default island. A fixed element saved in another island's list stays home.
  function placeOf(name) {
    if (isSeparator(name)) return islandGroups.find(g => (root.s.order[g] ?? []).includes(name)) ?? "";
    const h = home(name);
    if (!h) return "";
    if (stay[name]) return h;
    return islandGroups.find(g => (root.s.order[g] ?? []).includes(name)) ?? h;
  }
  // The saved order of `group`: unknown names dropped, names it lacks (added later) at their default place.
  // For an island: the elements placed there (placeOf), in the saved order; ones saved nowhere go
  // to their default place among their home island's defaults.
  function ordered(group) {
    if (!islandGroups.includes(group)) {
      const def = root.defaults[group];
      const out = (root.s.order[group] ?? []).filter((n, i, a) => def.includes(n) && a.indexOf(n) === i);
      def.forEach((n, i) => {
        if (out.includes(n)) return;
        const prev = def.slice(0, i).reverse().find(p => out.includes(p));
        out.splice(prev === undefined ? 0 : out.indexOf(prev) + 1, 0, n);
      });
      return out;
    }
    const def = root.defaults[group];
    const out = (root.s.order[group] ?? []).filter((n, i, a) => a.indexOf(n) === i && placeOf(n) === group);
    def.forEach((n, i) => {
      if (out.includes(n) || placeOf(n) !== group) return;
      const prev = def.slice(0, i).reverse().find(p => out.includes(p));
      out.splice(prev === undefined ? 0 : out.indexOf(prev) + 1, 0, n);
    });
    return out;
  }
  // Settings > Islands drop: `name` goes to `group` at `index`; all three island lists are written at once.
  function moveItem(name, group, index) {
    if (stay[name] && stay[name] !== group) return;
    const o = Object.assign({}, root.s.order);
    for (const g of islandGroups) o[g] = ordered(g).filter(n => n !== name);
    o[group].splice(Math.max(0, Math.min(index, o[group].length)), 0, name);
    root.set("order", o);
  }
  // Separators ("Separator#<n>"): added by the user in Settings > Islands (as many as wanted), they live
  // only in the saved island lists, so Reset removes them all. Drawn by bar/Element.qml.
  function isSeparator(name) { return name.startsWith("Separator#"); }
  function addSeparator(group) {
    const used = islandGroups.reduce((a, g) => a.concat(root.s.order[g] ?? []), []);
    let n = 1;
    while (used.includes("Separator#" + n)) n++;
    moveItem("Separator#" + n, group, ordered(group).length);
  }
  function removeSeparator(name) {
    const o = Object.assign({}, root.s.order);
    for (const g of islandGroups) o[g] = ordered(g).filter(n => n !== name);
    root.set("order", o);
  }
  function resetIslands() {
    const o = Object.assign({}, root.s.order);
    for (const g of islandGroups) delete o[g];
    root.set("order", o);
  }
  function control(name) { return root.s.controls[name] !== false; }
  function setControl(name, on) { root.set("controls", Object.assign({}, root.s.controls, { [name]: on })); }
  function setOrder(group, list) { root.set("order", Object.assign({}, root.s.order, { [group]: list })); }
  function resetOrder(group) {
    const o = Object.assign({}, root.s.order);
    delete o[group];
    root.set("order", o);
  }
}
