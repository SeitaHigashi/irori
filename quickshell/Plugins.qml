pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import QtQml
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import "automation/fields.js" as AutoFields
import "services/files.js" as Files

// User plugins: ~/.config/irori/plugins/<id>/plugin.json + QML. Read once at startup and on
// rescan() (Settings > Plugins, `qs ipc call plugins rescan`); the folder is not watched.
// A plugin is off until switched on (Config.s.plugins[id] = true); IRORI_NO_PLUGINS=1 loads none.
// A plugin may also define AI tools (`tools` in plugin.json, validated here, run by services/AiTools.qml)
// and Automation triggers / actions (`triggers` / `actions`, run by services/Automation.qml).
// Parts are keyed "<id>/<name>" ("<id>/cc:tile:<name>" for tiles, "<id>/cc:slider:<name>" for sliders,
// "<id>/sheet:<name>" for sheets, "<id>/widget:<name>" for desktop widgets). Island elements
// are known to Config.islandNames (placed only when the user puts them on an island), tiles and sliders join
// Config.defaults.tiles, panels join Bar's panel registry. Every part gets a PluginApi.
// A plugin item's `island` is optional: for an island element it is only legacy metadata (the user
// places it), for a panel it is the fallback opening island when no opener is placed (default center).
// Power: nothing of a plugin is created while it is off; panels and tiles only while on screen.
// A calendar plugin (`"calendar": true`) hands events to irori's calendar through its State's `calendarEvents`.
Singleton {
  id: root
  readonly property int apiVersion: 1
  readonly property string dir: Config.dir + "/plugins"
  readonly property bool off: Quickshell.env("IRORI_NO_PLUGINS") === "1"

  // Every plugin found: { id, name, dir, error, items: [part], triggers: [def], actions: [def], state: url | "" }
  property var found: []
  // The first scan has finished (or plugins are off): Automation waits for this before building triggers,
  // so a startup trigger never runs before a plugin action it uses is known.
  property bool ready: false
  Component.onCompleted: if (root.off) root.ready = true; else rescan()
  // Load errors seen by hosts, "<id>/<name>" or "<id>" -> message.
  property var errors: ({})

  function isOn(id) { return !off && Config.s.plugins[id] === true; }
  function setOn(id, on) { Config.set("plugins", Object.assign({}, Config.s.plugins, { [id]: on })); }

  // Parts of enabled plugins, by key.
  readonly property var parts: {
    const out = {};
    for (const p of found) if (!p.error && isOn(p.id)) for (const it of p.items) out[it.key] = it;
    return out;
  }
  function part(key) { return parts[key] ?? null; }
  // Keys of one kind ("island" / "tile" / "slider" / "panel" / "sheet" / "widget"), in plugin then file order; `island` filters.
  function keys(kind, island) {
    return Object.values(parts).filter(it => it.kind === kind && (island === undefined || it.island === island)).map(it => it.key);
  }
  function label(key) { return parts[key]?.name ?? key; }
  function plugin(id) { return found.find(p => p.id === id) ?? null; }

  // Per-plugin settings in settings.json ("pluginSettings": { id: { key: value } }).
  function setSetting(id, key, value) {
    const all = Object.assign({}, Config.s.pluginSettings);
    all[id] = Object.assign({}, all[id] ?? {}, { [key]: value });
    Config.set("pluginSettings", all);
  }

  // A host could not load a part (the QML error is also in the qs log).
  function report(key, url) {
    const c = Qt.createComponent(url);
    const msg = (c.errorString() || "failed to load").trim().split("\n")[0].replace(/^.*\/plugins\/[^/]+\//, "");
    c.destroy();
    errors = Object.assign({}, errors, { [key]: msg });
  }
  function errorOf(id) {
    const p = plugin(id);
    if (p?.error) return p.error;
    const k = Object.keys(errors).find(k => k === id || k.startsWith(id + "/"));
    return k ? errors[k] : "";
  }

  // On-screen parts per plugin, for the State object's api.active.
  property var seen: ({})
  function count(id, d) { seen = Object.assign({}, seen, { [id]: Math.max(0, (seen[id] ?? 0) + d) }); }

  function validate(dir, m) {
    const id = dir.replace(/\/$/, "").split("/").pop();
    const p = { id, name: m?.name || id, dir, error: "", items: [], tools: [], triggers: [], actions: [], state: "", settings: [], page: "", launcher: null, calendar: false };
    const rel = s => typeof s === "string" && /^[\w.\/-]+\.qml$/.test(s) && !s.split("/").includes("..");
    if (!m || typeof m !== "object") { p.error = "plugin.json is not valid JSON"; return p; }
    if (m.id !== undefined && m.id !== id) { p.error = `id "${m.id}" does not match the folder name`; return p; }
    if (m.api !== root.apiVersion) { p.error = `api ${m.api ?? "(none)"} is not supported (irori has ${root.apiVersion})`; return p; }
    if (m.state !== undefined) {
      if (!rel(m.state)) { p.error = `state: "${m.state}" is not a .qml file in the plugin`; return p; }
      p.state = Files.url(dir + m.state);
    }
    for (const it of Array.isArray(m.items) ? m.items : []) {
      const rawKinds = Array.isArray(it.kind) ? it.kind : [it.kind];
      const kinds = [];
      for (const k of rawKinds) if (!kinds.includes(k)) kinds.push(k);
      if (!kinds.length || kinds.some(k => typeof k !== "string" || !["island", "tile", "slider", "panel", "sheet", "widget"].includes(k))) {
        p.error = `unknown kind "${it.kind}"`; return p;
      }
      if (typeof it.name !== "string" || !/^[\w .-]+$/.test(it.name)) { p.error = `bad name "${it.name}"`; return p; }
      if (!rel(it.source)) { p.error = `${it.name}: source must be a .qml file in the plugin`; return p; }
      const where = ["left", "center", "right"].includes(it.island);
      // An island element has no island of its own (the user places it, or not). A panel's island is
      // only a fallback when no element opens it or its opener is not on an island; default center.
      if ((kinds.includes("island") || kinds.includes("panel")) && it.island !== undefined && !where) {
        p.error = `${it.name}: island must be left, center or right`; return p;
      }
      // Panel / widget size on the widget grid: "colsxrows" (cols 1–3, rows 1–8);
      // default 1x4 for panels and 2x1 for widgets. Optional "minSize" / "maxSize" (aliases "min" / "max")
      // bound user resizing in Dashboard and desktop widgets; omitted bounds cover the whole grid
      // (1x1 – 3x8). `size` must lie within them.
      let cols = 0, rows = 0, minCols = 1, minRows = 1, maxCols = 3, maxRows = 8;
      if (kinds.includes("panel") || kinds.includes("widget")) {
        const readSize = value => {
          const m = typeof value === "string" && /^([1-9])x([1-9])$/.exec(value);
          return !m || +m[1] > 3 || +m[2] > 8 ? null : { cols: +m[1], rows: +m[2] };
        };
        const hasSize = it.size !== undefined;
        if (hasSize) {
          const m = readSize(it.size);
          if (!m) { p.error = `${it.name}: size must be "colsxrows" (cols 1–3, rows 1–8), e.g. "1x4"`; return p; }
          cols = m.cols; rows = m.rows;
        } else if (kinds.includes("widget")) { cols = 2; rows = 1; }
        else { cols = 1; rows = 4; }
        const minRaw = it.minSize !== undefined ? it.minSize : it.min;
        const maxRaw = it.maxSize !== undefined ? it.maxSize : it.max;
        if (minRaw !== undefined) {
          const m = readSize(minRaw);
          if (!m) { p.error = `${it.name}: minSize must be "colsxrows" (cols 1–3, rows 1–8), e.g. "1x2"`; return p; }
          minCols = m.cols; minRows = m.rows;
        }
        if (maxRaw !== undefined) {
          const m = readSize(maxRaw);
          if (!m) { p.error = `${it.name}: maxSize must be "colsxrows" (cols 1–3, rows 1–8), e.g. "3x6"`; return p; }
          maxCols = m.cols; maxRows = m.rows;
        }
        if (minCols > maxCols || minRows > maxRows) { p.error = `${it.name}: minSize must be at most maxSize`; return p; }
        if (hasSize) {
          if (cols < minCols || rows < minRows || cols > maxCols || rows > maxRows) {
            p.error = `${it.name}: size must be within minSize and maxSize`; return p;
          }
        } else {
          cols = Math.max(minCols, Math.min(maxCols, cols));
          rows = Math.max(minRows, Math.min(maxRows, rows));
        }
      }
      for (const kind of kinds) {
        if (p.items.some(o => o.kind === kind && o.name === it.name)) {
          p.error = `${it.name}: two items with this name`; return p;
        }
        const cc = kind === "tile" || kind === "slider";
        const sheet = kind === "sheet";
        const widget = kind === "widget";
        const key = id + "/" + (cc ? "cc:" + kind + ":" : widget ? "widget:" : sheet ? "sheet:" : "") + it.name;
        if (p.items.some(o => o.key === key)) {
          p.error = `${it.name}: ${kind} key is already used`; return p;
        }
        p.items.push({
          // Tiles, sliders, sheets and widgets get their own key spaces ("<id>/cc:tile:<name>", …), so
          // they may share an element's name.
          kind: kind, name: it.name, key: key, plugin: id,
          island: cc ? "right" : sheet ? "bottom" : (kind === "island" || kind === "panel") ? (where ? it.island : "") : "",
          url: Files.url(dir + it.source),
          panel: typeof it.panel === "string" ? id + "/" + it.panel : "",
          sheet: typeof it.sheet === "string" ? id + "/sheet:" + it.sheet : "",   // panel: the sheet its expand button opens
          size: it.size === "full" ? "full" : "half",                            // sheet: its first size
          cols: cols, rows: rows,                                                // panel / widget: grid size (PanelSizes)
          minCols: minCols, minRows: minRows, maxCols: maxCols, maxRows: maxRows, // panel / widget: user resize bounds
          keys: it.keys === true, held: it.held === true,
          autoSize: (kind === "panel" || kind === "widget") && it.autoSize === true,
          frameless: (kind === "panel" || kind === "widget") && it.frameless === true
        });
      }
    }
    // AI tools (services/AiTools.qml): MCP-shaped definitions; `source` is a QML file with run(args, reply).
    for (const t of Array.isArray(m.tools) ? m.tools : []) {
      const bad = why => { p.error = `tool ${t?.name ?? "?"}: ${why}`; return p; };
      if (typeof t?.name !== "string" || !/^[a-z][a-z0-9_]{0,39}$/.test(t.name) || t.name.includes("__")) return bad("name must be snake_case (a-z, 0-9, _), no __");
      if (typeof t.description !== "string" || !t.description.trim()) return bad("description is required");
      if (!rel(t.source)) return bad("source must be a .qml file in the plugin");
      if (t.inputSchema !== undefined && (typeof t.inputSchema !== "object" || t.inputSchema === null || t.inputSchema.type !== "object")) return bad("inputSchema must be a JSON Schema object with type \"object\"");
      if (t.annotations !== undefined && (typeof t.annotations !== "object" || t.annotations === null)) return bad("annotations must be an object");
      if (t.keywords !== undefined && !(Array.isArray(t.keywords) && t.keywords.every(k => typeof k === "string"))) return bad("keywords must be a list of strings");
      if (p.tools.some(o => o.name === t.name)) return bad("two tools with this name");
      const ms = Number(t.timeoutMs ?? 10000);
      p.tools.push({
        key: id + "." + t.name, name: t.name, plugin: id, title: typeof t.title === "string" ? t.title : t.name,
        description: t.description, inputSchema: t.inputSchema ?? { type: "object", properties: {} },
        annotations: t.annotations ?? {}, keywords: t.keywords ?? [], always: t.always === true,
        timeoutMs: ms >= 1000 && ms <= 120000 ? ms : 10000, url: Files.url(dir + t.source)
      });
    }
    // Automation triggers / actions (services/Automation.qml): the same `fields` rows as Settings, plus
    // a QML `source` (trigger: signal triggered(payload); action: run(config, ctx, reply)).
    for (const t of Array.isArray(m.triggers) ? m.triggers : []) {
      const bad = why => { p.error = `trigger ${t?.name ?? "?"}: ${why}`; return p; };
      if (typeof t?.name !== "string" || !/^[a-z][a-z0-9_]{0,39}$/.test(t.name) || t.name.includes("__")) return bad("name must be snake_case (a-z, 0-9, _), no __");
      if (typeof t.title !== "string" || !t.title.trim()) return bad("title is required");
      if (typeof t.description !== "string" || !t.description.trim()) return bad("description is required");
      if (!rel(t.source)) return bad("source must be a .qml file in the plugin");
      if (p.triggers.some(o => o.name === t.name)) return bad("two triggers with this name");
      const fs = AutoFields.normalizeFields(t.fields);
      if (!fs.ok) return bad(fs.error);
      p.triggers.push({
        key: id + "." + t.name, name: t.name, plugin: id, title: t.title.trim(), description: t.description.trim(),
        fields: fs.fields, url: Files.url(dir + t.source)
      });
    }
    for (const a of Array.isArray(m.actions) ? m.actions : []) {
      const bad = why => { p.error = `action ${a?.name ?? "?"}: ${why}`; return p; };
      if (typeof a?.name !== "string" || !/^[a-z][a-z0-9_]{0,39}$/.test(a.name) || a.name.includes("__")) return bad("name must be snake_case (a-z, 0-9, _), no __");
      if (typeof a.title !== "string" || !a.title.trim()) return bad("title is required");
      if (typeof a.description !== "string" || !a.description.trim()) return bad("description is required");
      if (!rel(a.source)) return bad("source must be a .qml file in the plugin");
      if (p.actions.some(o => o.name === a.name)) return bad("two actions with this name");
      const fs = AutoFields.normalizeFields(a.fields);
      if (!fs.ok) return bad(fs.error);
      const ms = Number(a.timeoutMs ?? 10000);
      p.actions.push({
        key: id + "." + a.name, name: a.name, plugin: id, title: a.title.trim(), description: a.description.trim(),
        fields: fs.fields, timeoutMs: ms >= 1000 && ms <= 120000 ? ms : 10000, url: Files.url(dir + a.source)
      });
    }
    // Settings (Settings > Plugins > the plugin): rows irori draws, then an optional QML page.
    for (const r of Array.isArray(m.settings) ? m.settings : []) {
      const row = settingRow(r);
      if (typeof row === "string") { p.error = `setting ${r?.label ?? r?.key ?? "?"}: ${row}`; return p; }
      if (row.type === "secret" && p.settings.some(o => o.type === "secret")) { p.error = "only one secret setting"; return p; }
      p.settings.push(row);
    }
    if (m.settingsPage !== undefined) {
      if (!rel(m.settingsPage)) { p.error = `settingsPage: "${m.settingsPage}" is not a .qml file in the plugin`; return p; }
      p.page = Files.url(dir + m.settingsPage);
    }
    p.calendar = m.calendar === true;
    if (p.calendar && !p.state) p.error = "calendar needs a state";
    // Launcher results (popups/Launcher.qml): `true`, or { keyword } for a search of its own ("<keyword> text").
    // { keyword, ask: "Main" } sends the text there instead of searching (Enter / Ctrl+Enter: launcherRun({ text })).
    // The State object holds `launcherItems`, `launcherSearch(text, done)` and `launcherRun(item, done)`.
    if (m.launcher !== undefined && m.launcher !== false) {
      const k = m.launcher === true ? "" : m.launcher?.keyword;
      if (typeof k !== "string" || (m.launcher !== true && !/^[a-z0-9]{1,12}$/.test(k))) { p.error = "launcher must be true or { \"keyword\": \"a-z0-9\" }"; return p; }
      if (!p.state) { p.error = "launcher needs a state"; return p; }
      const ask = typeof m.launcher?.ask === "string" ? m.launcher.ask : "";
      p.launcher = { keyword: k, ask: k ? ask : "", icon: typeof m.launcher?.icon === "number" ? m.launcher.icon : 0xF048A };
    }
    if (!p.items.length && !p.tools.length && !p.triggers.length && !p.actions.length && !p.launcher && !p.calendar) p.error = "no items";
    return p;
  }

  // One validated row, or why it is refused. options: "a" or ["label", value] -> [label, value].
  function settingRow(r) {
    const types = ["switch", "choice", "number", "text", "secret", "head"];
    if (!types.includes(r?.type)) return `unknown type "${r?.type}"`;
    if (typeof r.label !== "string" || !r.label) return "label is required";
    const keyed = r.type !== "secret" && r.type !== "head";
    if (keyed && (typeof r.key !== "string" || !/^\w+$/.test(r.key))) return "key is required";
    if (keyed && r.default === undefined) return "default is required";
    const row = { type: r.type, label: r.label, hint: typeof r.hint === "string" ? r.hint : "", key: r.key ?? "", def: r.default,
      placeholder: typeof r.placeholder === "string" ? r.placeholder : "" };
    if (r.type === "choice") {
      if (typeof r.optionsFrom === "string") row.from = r.optionsFrom;
      else if (Array.isArray(r.options) && r.options.length) row.opts = root.options(r.options);
      else return "options or optionsFrom is required";
    }
    if (r.type === "number") {
      row.min = typeof r.min === "number" ? r.min : -Infinity;
      row.max = typeof r.max === "number" ? r.max : Infinity;
      row.step = r.step > 0 ? r.step : 1;
      row.unit = typeof r.unit === "string" ? r.unit : "";
    }
    return row;
  }
  function options(list) { return (Array.isArray(list) ? list : []).map(o => Array.isArray(o) ? [String(o[0]), o[1]] : [String(o), o]); }
  // Plugins with a settings page: on, loaded, and with rows or a page.
  function hasSettings(id) { const p = plugin(id); return !!p && !p.error && isOn(id) && (p.settings.length > 0 || p.page !== "" || !!p.launcher); }
  // Plugins that add to the launcher now: on, loaded, and not switched off with "Show in launcher".
  readonly property var launchers: found.filter(p => p.launcher && !p.error && isOn(p.id) && states[p.id]
      && (Config.s.pluginSettings[p.id]?.showInLauncher ?? true))
    .map(p => ({ id: p.id, name: p.name, keyword: p.launcher.keyword, ask: p.launcher.ask, icon: p.launcher.icon, state: states[p.id] }))

  // Calendar plugins, and how many calendar popups are open (their State is `active` meanwhile).
  readonly property var calendarPlugins: found.filter(p => !p.error && p.calendar && isOn(p.id))
  property int calendarViews: 0
  // { "yyyy-MM-dd": [{ t: "19:00" | "All day", title, plugin, event }] }, all day first, then by time.
  // `event` is the plugin's own object, kept for a later click action.
  readonly property var calendarEvents: {
    const out = {};
    for (const p of calendarPlugins) {
      for (const e of states[p.id]?.calendarEvents ?? []) {
        const start = String(e?.start ?? "");
        const allDay = /^\d{4}-\d{2}-\d{2}$/.test(start);
        const d = new Date(start);
        if (!allDay && isNaN(d)) continue;
        const key = allDay ? start : Qt.formatDate(d, "yyyy-MM-dd");
        (out[key] = out[key] ?? []).push({ t: allDay ? "All day" : Qt.formatTime(d, "HH:mm"), title: String(e.title || "Untitled"), plugin: p.id, event: e });
      }
    }
    for (const k in out) out[k].sort((a, b) => a.t === b.t ? 0 : a.t === "All day" ? -1 : b.t === "All day" ? 1 : a.t.localeCompare(b.t));
    return out;
  }

  function rescan() { errors = ({}); lister.createObject(root); }
  // One listing per scan, then gone, so the folder isn't watched. Without the folder the model lists the
  // current directory instead, hence the check.
  Component {
    id: lister
    FolderListModel {
      readonly property string want: Files.url(root.dir)
      folder: want
      showFiles: false
      onStatusChanged: {
        if (status !== FolderListModel.Ready) return;
        root.load(String(folder) === want ? Array.from({ length: count }, (_, i) => get(i, "fileName")) : []);
        destroy();
      }
    }
  }
  Component {
    id: manifest
    FileView {
      property bool missing: false
      blockLoading: true
      printErrors: false
      onLoadFailed: error => missing = error === FileViewError.FileNotFound
    }
  }
  function load(names) {
    const out = [];
    for (const n of names) {
      const d = root.dir + "/" + n + "/";
      const file = manifest.createObject(root, { path: d + "plugin.json" });
      const json = file.text();
      if (!file.missing) {
        let m = null;
        try { m = JSON.parse(json); } catch (e) {}
        out.push(root.validate(d, m));
      }
      file.destroy();
    }
    out.sort((a, b) => a.id.localeCompare(b.id));
    // A keyword belongs to the first plugin (by id) that asks for it.
    const taken = {}, clash = {};
    for (const p of out) {
      const k = p.error ? "" : p.launcher?.keyword;
      if (!k) continue;
      if (taken[k]) { clash[p.id] = `launcher keyword "${k}" is already used by ${taken[k]}`; p.launcher.keyword = ""; }
      else taken[k] = p.id;
    }
    root.errors = Object.assign({}, root.errors, clash);
    root.found = out;
    root.ready = true;
  }

  // One State object per enabled plugin that declares one, shared by all its parts and monitors.
  property var states: ({})
  function stateOf(id) { return states[id] ?? null; }
  Instantiator {
    model: root.found.filter(p => !p.error && p.state && root.isOn(p.id))
    delegate: QtObject {
      id: holder
      required property var modelData
      property var api: PluginApi { pluginId: holder.modelData.id; active: (root.seen[holder.modelData.id] ?? 0) > 0 || (holder.modelData.calendar && root.calendarViews > 0) }
      property var obj: null
      Component.onCompleted: {
        const c = Qt.createComponent(modelData.state);
        if (c.status !== Component.Ready) { root.report(modelData.id, modelData.state); return; }
        obj = c.createObject(holder, { api });
        if (!obj) root.report(modelData.id, modelData.state);
        else root.states = Object.assign({}, root.states, { [modelData.id]: obj });
      }
      Component.onDestruction: {
        const s = Object.assign({}, root.states);
        delete s[modelData.id];
        root.states = s;
        obj?.destroy();
      }
    }
  }
}
