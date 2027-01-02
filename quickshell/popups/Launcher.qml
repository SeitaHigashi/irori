pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import qs
import qs.services
import qs.bar

// App launcher in the center island (Super, or the search button).
// Empty: every app as a grid (AppGrid), or with "Frequent" the most used ones. Text: fuzzy app names and matching open windows (Enter focuses).
// "@" lists every window, "> cmd" runs a shell command, "= expr" evaluates arithmetic (Enter copies the result).
// With a Japanese IME on, the kana (also while still composing) are searched as romaji too (Romaji.qml).
// irori's own Settings pages and rows (settingsIndex, from Settings.searchIndex) follow the apps under "Settings";
// choosing one asks the bar to open Settings there (settingsRequested).
// Plugins add their own (plugin.json "launcher", Plugins.launchers): items their State already holds are matched
// here as you type, under the plugin's name; "<keyword> text" hands the list to that plugin's search, the only
// time what is typed leaves the launcher.
// A plugin with "ask" (an AI chat) takes "<keyword> text" as a request: Enter sends it, nothing is searched,
// and Ctrl+Enter sends whatever is typed to the first such plugin, so the IME can stay on. With no app or window
// to open, the same plugin gets a row that Enter sends without the keyword.
// Keys follow vim insert mode (ListKeys.qml): Ctrl+N/P move, Ctrl+Y runs, Ctrl+E closes, Ctrl+W/U/H edit.
Popup {
  id: root
  signal closeRequested()
  signal settingsRequested(string sec, string label, string plugin)   // sec "" = Settings where it was left; label "" = the page only
  property var settingsIndex: []   // [{ sec, label, hint, page, plugin? }] from Settings.searchIndex
  sizeKey: "launcher"
  pad: Theme.panelPadList
  spacing: 6
  readonly property real bodyH: Math.max(0, root.height - 2 * root.pad - 40 - root.spacing)
  function revealSel() {
    if (listScroll.contentHeight <= listScroll.height) return;
    const it = rowsRep.itemAt(root.sel);
    if (!it) return;
    const r = it.mapToItem(listScroll, 0, 0);
    const maxY = Math.max(0, listScroll.contentHeight - listScroll.height);
    if (r.y < listScroll.contentY) listScroll.contentY = Math.min(r.y, maxY);
    else if (r.y + it.height > listScroll.contentY + listScroll.height)
      listScroll.contentY = Math.max(0, Math.min(maxY, r.y + it.height - listScroll.height));
  }

  readonly property var appIcons: Config.s.launcherIcons === "App" ? AppIcons : null   // starts the lookup with the shell, not on first open
  property int sel: 0
  property string prefill: ""   // the character typed on the Dashboard starts the search
  // displayText includes the IME's preedit, so results follow the typing before the kana are confirmed.
  readonly property string q: input.displayText.trim()
  // "sp words": the plugin whose keyword starts the line, and the words after it.
  readonly property var kw: {
    const m = input.displayText.replace(/^\s+/, "").match(/^([A-Za-z0-9]+)[ \u3000](.*)$/);
    const p = m ? Plugins.launchers.find(x => x.keyword === m[1].toLowerCase()) : null;
    return p ? { plugin: p, text: m[2].trim() } : null;
  }
  readonly property string mode: kw ? "plug" : q.startsWith(">") ? "cmd" : q.startsWith("=") ? "calc" : q.startsWith("@") ? "win" : "app"

  // Fuzzy subsequence match: { score, at: [indices] } or null. Word starts and runs score higher.
  // Tried twice (letters at word starts first, then plain left-to-right); the better one wins.
  function fuzzy(text, s) {
    if (!s) return { score: 0, at: [] };
    const t = text.toLowerCase();
    const start = i => i === 0 || /[\s\-_.\/]/.test(text[i - 1]) || (text[i] !== t[i] && text[i - 1] === t[i - 1]);
    let best = null;
    for (const words of [true, false]) {
      const at = [];
      let from = 0, ok = true;
      for (const c of s) {
        let k = -1;
        if (words) for (let i = t.indexOf(c, from); i >= 0; i = t.indexOf(c, i + 1)) if (start(i)) { k = i; break; }
        if (k < 0) k = t.indexOf(c, from);
        if (k < 0) { ok = false; break; }
        at.push(k);
        from = k + 1;
      }
      if (!ok) continue;
      let score = 0;
      at.forEach((k, j) => {
        score += 1 + (k === 0 ? 8 : start(k) ? 5 : 0) + (j > 0 && at[j - 1] === k - 1 ? 4 : 0);
        if (j > 0) score -= 0.1 * (k - at[j - 1] - 1);
      });
      if (t.includes(s)) score += t.startsWith(s) ? 12 : 6;
      if (!best || score > best.score) best = { score: score, at: at };
    }
    return best;
  }
  // fuzzy() against the query and, with kana in it (toks = Romaji.tokens(s)), against the romaji spelling
  // that fits this text: the better one wins.
  function fuzzyAny(text, s, toks) {
    const m = root.fuzzy(text, s);
    const r = toks ? Romaji.pick(text, toks) : "";
    const n = r ? root.fuzzy(text, r) : null;
    return n && (!m || n.score > m.score) ? n : m;
  }
  // Name as StyledText with the matched letters bold (accent, or underlined on the selected row).
  function marked(text, at, on) {
    const esc = c => c === "&" ? "&amp;" : c === "<" ? "&lt;" : c === ">" ? "&gt;" : c;
    let out = "";
    for (let i = 0; i < text.length; i++)
      out += at.includes(i) ? (on ? "<b><u>" + esc(text[i]) + "</u></b>" : "<b><font color='" + Theme.accent + "'>" + esc(text[i]) + "</font></b>") : esc(text[i]);
    return out;
  }

  // Apps: empty query = most used first (AppUsage), else fuzzy name hits, then description / keyword hits.
  // Computed only while open.
  readonly property var apps: {
    if (!open || mode !== "app") return [];
    const all = [...DesktopEntries.applications.values].filter(a => !a.noDisplay);
    const s = q.toLowerCase();
    const toks = Romaji.tokens(s);
    if (!s) {
      const used = all.map(a => ({ e: a, u: AppUsage.score(a.id) }));
      return used.sort((a, b) => (b.u - a.u) || a.e.name.localeCompare(b.e.name)).slice(0, 8).map(x => ({ e: x.e, at: [] }));
    }
    const hit = [], more = [];
    for (const a of all) {
      const m = root.fuzzyAny(a.name, s, toks);
      if (m) hit.push({ e: a, at: m.at, k: m.score + 2 * Math.log2(1 + AppUsage.score(a.id)) });
      else {
        const about = (a.genericName + " " + a.comment + " " + a.keywords.join(" ")).toLowerCase();
        if (about.includes(s) || (toks && Romaji.contains(about, toks))) more.push({ e: a, at: [], k: AppUsage.score(a.id) });
      }
    }
    // Ties go to the shorter name ("fot": Foot before Foot Client).
    return hit.sort((a, b) => (b.k - a.k) || (a.e.name.length - b.e.name.length)).concat(more.sort((a, b) => b.k - a.k)).slice(0, 8);
  }
  // Open windows matching the title or app (3 at most above the apps), or all of them for "@".
  readonly property var wins: {
    if (!open || (mode !== "app" && mode !== "win") || (mode === "app" && !q)) return [];
    const s = (mode === "win" ? q.slice(1) : q).trim().toLowerCase();
    const toks = Romaji.tokens(s);
    const out = [];
    for (const w of Hyprland.toplevels.values) {
      const ipc = w.lastIpcObject;
      const cls = ipc?.class ?? "";
      if (!ipc?.address) continue;
      const entry = DesktopEntries.heuristicLookup(cls);
      const name = entry?.name || cls || "Window";
      const mt = root.fuzzyAny(w.title, s, toks), mn = root.fuzzyAny(name, s, toks);
      if (s && !mt && !mn) continue;
      out.push({ w: w, ipc: ipc, name: name, icon: entry?.icon ?? "", at: mn && (!mt || mn.score >= mt.score) ? mn.at : [],
        k: Math.max(mt?.score ?? -1e9, mn?.score ?? -1e9), h: ipc.focusHistoryID ?? 99 });
    }
    out.sort((a, b) => (s ? b.k - a.k : 0) || a.h - b.h);
    return mode === "win" ? out : out.slice(0, 3);
  }
  // Settings pages and rows (3 at most, after the apps): name hits first, then hint / page / keyword hits.
  // "Settings" itself answers to 設定 / せってい / preferences. Computed only while open, from two letters on.
  readonly property var sets: {
    if (!open || mode !== "app" || q.length < 2) return [];
    const s = q.toLowerCase();
    const toks = Romaji.tokens(s);
    const self = { sec: "", label: "Settings", hint: "Opens at the page you were last on", page: true, words: "設定 せってい settei preferences config" };
    const hit = [], more = [];
    for (const e of [self].concat(settingsIndex)) {
      const m = root.fuzzyAny(e.label, s, toks);
      if (m) hit.push({ e: e, at: m.at, k: m.score });
      else {
        const about = (e.hint + " " + (e.words ?? "") + " " + (e.page ? "" : e.sec)).toLowerCase();
        if (about.includes(s) || (toks && Romaji.contains(about, toks))) more.push({ e: e, at: [], k: 0 });
      }
    }
    hit.sort((a, b) => (b.k - a.k) || (a.e.label.length - b.e.label.length));
    return hit.concat(more).slice(0, 3);
  }
  readonly property string calc: {
    if (mode !== "calc") return "";
    const e = q.slice(1).replace(/\^/g, "**");
    if (!/^[\d\s+\-*/%().]*$/.test(e) || !e.trim()) return "";
    try { const v = Function("return (" + e + ")")(); return Number.isFinite(v) ? String(+v.toPrecision(12)) : ""; }
    catch (_) { return ""; }
  }
  // What plugins hold already (3 each, 6 in all), and a way into each search. From two letters on.
  // Kana are compared as hiragana, so アイコン is found by あいこん (the indices stay the same).
  function hira(t) { return t.replace(/[\u30a1-\u30f6]/g, c => String.fromCharCode(c.charCodeAt(0) - 0x60)); }
  readonly property var plugRows: {
    if (!open || mode !== "app" || q.length < 2) return [];
    const s = root.hira(q.toLowerCase());
    const toks = Romaji.tokens(s);
    const out = [];
    for (const p of Plugins.launchers) {
      const hit = [], more = [];
      for (const it of p.state.launcherItems ?? []) {
        const name = String(it.name ?? "");
        const m = root.tightAny(root.hira(name), s, toks);
        if (m) hit.push({ it: it, at: m.at, k: m.score });
        else {
          const about = root.hira(String(it.words ?? "").toLowerCase());
          if (about.includes(s) || (toks && Romaji.contains(about, toks))) more.push({ it: it, at: [], k: 0 });
        }
      }
      hit.sort((a, b) => b.k - a.k);
      const rows = hit.concat(more).slice(0, 3).map(x => root.itemRow(p, x.it, x.at));
      const self = p.keyword && !p.ask ? root.tightAny(p.name, s, toks) : null;
      if (self && rows.length < 3) rows.push({ plugin: p, name: "Search " + p.name, at: self.at.map(i => i + 7), desc: "Type " + p.keyword + " and a space", code: 0xF0349, fill: p.keyword + " " });
      const room = 6 - out.length;
      rows.slice(0, room).forEach((r, i) => out.push(Object.assign(r, { head: i === 0 ? p.name : "" })));
    }
    return out;
  }
  // Plugin results can act on the home (an AC), so they match tighter than app names: a run of letters as typed,
  // or letters that each continue a run or start a word ("edm" must not find "Bedroom AC").
  function tight(text, s) {
    const m = root.fuzzy(text, s);
    if (!m) return null;
    const i = text.toLowerCase().indexOf(s);
    if (i >= 0) return { score: m.score, at: Array.from(s, (c, j) => i + j) };
    const start = k => k === 0 || /[\s\-_.\/·]/.test(text[k - 1]);
    return m.at.every((k, j) => (j > 0 && m.at[j - 1] === k - 1) || start(k)) ? m : null;
  }
  function tightAny(text, s, toks) {
    const r = toks ? Romaji.pick(text, toks) : "";
    return root.tight(text, s) || (r ? root.tight(text, r) : null);
  }
  function itemRow(p, it, at) {
    return { plugin: p, item: it, name: String(it.name ?? ""), at: at ?? [], desc: it.desc ?? "", code: it.icon ?? 0xF0431, image: it.image ?? "" };
  }

  // Keyword search: asked once typing pauses. The rows of the last answer stay, dimmed, until the next one.
  property var found: ({ id: "", text: "", items: [], error: "", settings: false })
  property int asked: 0
  readonly property bool waiting: !!kw && !kw.plugin.ask && kw.text !== "" && (found.id !== kw.plugin.id || found.text !== kw.text)
  readonly property string kwKey: open && kw ? kw.plugin.id + "\n" + kw.text : ""
  onKwKeyChanged: { asked++; if (kwKey && kw.text) pause.restart(); else { pause.stop(); found = { id: "", text: "", items: [], error: "", settings: false }; } }
  Timer {
    id: pause
    interval: 400
    onTriggered: {
      if (!root.kw || root.kw.plugin.ask) return;
      const p = root.kw.plugin, text = root.kw.text, n = root.asked;
      const done = r => {
        if (n !== root.asked) return;   // an older question
        root.found = { id: p.id, text: text, items: r?.items ?? [], error: r?.error ?? "", settings: !!r?.settings };
      };
      try { p.state.launcherSearch(text, done); } catch (e) { done({ error: p.name + " could not search: " + e.message }); }
    }
  }
  // The one row that sends `text` to an "ask" plugin.
  function askRow(p, text) {
    const note = p.state.launcherNote ?? "";
    return { plugin: p, item: { text: text }, name: text, at: [], code: p.icon, desc: "Ask " + p.ask + (note ? " · " + note : "") };
  }
  function sendAsk() {
    const p = (kw && kw.plugin.ask) ? kw.plugin : Plugins.launchers.find(x => x.ask);
    const text = (kw && kw.plugin === p ? kw.text : input.displayText).trim();
    if (!p || !text) return false;
    launch(p, { text: text });
    closeRequested();
    return true;
  }
  function launch(p, item) {
    const failed = e => { if (e) Quickshell.execDetached(["notify-send", "-a", "irori", "--", p.name, String(e)]); };
    try { p.state.launcherRun(item, failed); } catch (e) { failed(e.message); }
  }
  readonly property var searchRows: {
    if (mode === "plug" && kw.plugin.ask) return kw.text ? [askRow(kw.plugin, kw.text)] : [];
    if (mode !== "plug" || found.id !== kw.plugin.id || !kw.text) return [];
    const p = kw.plugin;
    if (found.error) return [{ plugin: p, name: found.error, at: [], code: 0xF0026, openSettings: found.settings,
      desc: found.settings ? "Enter opens Settings › Plugins › " + p.name : "" }];
    let last = "";
    return found.items.map(it => {
      const head = it.head && it.head !== last ? it.head : "";
      last = it.head ?? last;
      return Object.assign(root.itemRow(p, it), { head: head });
    });
  }

  // Before typing: the icon grid (AppGrid) in place of the list.
  readonly property bool gridMode: open && mode === "app" && !q && Config.s.appsFirst === "All apps"
  readonly property var rows: {
    if (gridMode) return [];
    if (mode === "plug") return searchRows;
    if (mode === "cmd") return q.length > 1 ? [{ name: q.slice(1).trim(), desc: "Run in shell", letter: ">" }] : [];
    if (mode === "calc") return calc ? [{ name: calc, desc: "Enter to copy", letter: "=" }] : [];
    const out = wins.map((w, i) => ({ head: i === 0 ? "Windows" : "", name: w.name, at: w.at, win: w.ipc.address, icon: w.icon,
      desc: "Window · " + w.w.title + " · WS " + (w.ipc.workspace?.name ?? "?") }));
    const list = out.concat(apps.map((a, i) => ({ head: i === 0 ? (q ? (out.length || plugRows.length ? "Apps" : "") : "Frequent") : "",
      name: a.e.name, at: a.at, desc: a.e.genericName || a.e.comment || "", letter: a.e.name.charAt(0), icon: a.e.icon, entry: a.e })));
    const all = list.concat(plugRows).concat(sets.map((x, i) => ({ head: i === 0 ? "Settings" : "", name: x.e.label, at: x.at, set: { sec: x.e.sec, label: x.e.page ? "" : x.e.label, plugin: x.e.plugin ?? "" },
      desc: x.e.sec === "" ? x.e.hint : x.e.page ? (x.e.plugin ? "Settings › Plugins" : "Settings page") : "Settings › " + x.e.sec + (x.e.hint ? " · " + x.e.hint : "") })));
    // Nothing to open here: offer to send it to an "ask" plugin (Enter, first), and to search the others for it.
    if (wins.length === 0 && apps.length === 0) {
      if (mode === "app" && q) for (const p of Plugins.launchers) if (p.ask)
        all.push(Object.assign(askRow(p, q), { name: "Ask " + p.ask + " “" + q + "”", desc: "Enter sends it" }));
      if (q.length > 1) for (const p of Plugins.launchers) if (p.keyword && !p.ask)
        all.push({ plugin: p, name: "Search " + p.name + " for “" + q + "”", at: [], desc: "Enter shows the results here", code: 0xF0349, fill: p.keyword + " " + q });
    }
    return all;
  }

  onRowsChanged: sel = 0
  onSelChanged: Qt.callLater(revealSel)
  onGridModeChanged: Qt.callLater(revealSel)
  onOpenChanged: if (open) {
    Hyprland.refreshToplevels();
    input.text = prefill;
    prefill = "";
    input.cursorPosition = input.text.length;
    sel = 0;
    grid.item?.reset();
    input.forceActiveFocus();
  }

  function run(i) {
    const r = rows[i];
    if (!r) return;
    if (waiting) return;
    if (r.fill !== undefined) { input.text = r.fill; input.cursorPosition = input.text.length; return; }
    if (r.openSettings) { settingsRequested("Plugins", "", r.plugin.id); return; }
    if (r.plugin) {
      if (!r.item) return;   // an error line
      launch(r.plugin, r.item);
    }
    else if (mode === "cmd") Hypr.shell(r.name);
    else if (mode === "calc") Quickshell.clipboardText = r.name;
    else if (r.win) Hypr.focusWindow(r.win);
    else if (r.set) { settingsRequested(r.set.sec, r.set.label, r.set.plugin); return; }   // the bar swaps this panel for Settings
    else { AppUsage.record(r.entry.id); Hypr.launch(r.entry.command, r.entry.workingDirectory); }
    closeRequested();
  }

  Rectangle {
    width: parent.width
    height: 40
    radius: Theme.radiusMd
    color: Theme.ink(0.05)
    Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; code: 0xF0349; font.pixelSize: Theme.iconLg; color: Theme.fgDim }
    // allow-raw: launcher search line with icon and list keys, not a card field
    TextInput {
      id: input
      x: 38
      width: parent.width - 38 - 50
      anchors.verticalCenter: parent.verticalCenter
      font.family: Theme.font
      font.pixelSize: Theme.textLg
      color: Theme.fg
      selectByMouse: true
      Text {
        visible: !input.displayText
        text: "Search apps, windows and settings"
        font: input.font
        color: Theme.fgDim
      }
      Keys.onPressed: event => {
        if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.sendAsk()) { event.accepted = true; return; }
        if ((event.modifiers & Qt.AltModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) { root.run(event.key - Qt.Key_1); event.accepted = true; return; }
        const g = grid.item;
        if (g && g.menu && event.key === Qt.Key_Escape) { g.menu = null; event.accepted = true; return; }
        if (g) {
          const ctrl = event.modifiers & Qt.ControlModifier;
          const d = event.key === Qt.Key_Left ? [-1, 0] : event.key === Qt.Key_Right ? [1, 0]
            : event.key === Qt.Key_Up ? [0, -1] : event.key === Qt.Key_Down ? [0, 1]
            : ctrl && event.key === Qt.Key_P ? [-1, 0] : ctrl && event.key === Qt.Key_N ? [1, 0] : null;
          if (d) { g.move(d[0], d[1]); event.accepted = true; return; }
        }
        const r = ListKeys.handle(event, input, root.sel, root.rows.length);
        if (!r) return;
        if (r.act === "close") root.closeRequested();
        else if (r.act === "run") { if (g) g.run(); else root.run(root.sel); }
        else if (r.sel !== undefined) root.sel = r.sel;
        event.accepted = true;
      }
    }
    Label { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: root.kw ? root.kw.plugin.name : "Super"; font.family: Theme.mono; font.pixelSize: Theme.textSm; color: Theme.fgDim }
  }

  Loader {
    id: grid
    width: parent.width
    height: root.bodyH
    active: root.gridMode
    visible: active
    sourceComponent: AppGrid {
      // entry null: the app's menu already ran an action.
      onLaunch: entry => {
        if (entry) { AppUsage.record(entry.id); Hypr.launch(entry.command, entry.workingDirectory); }
        root.closeRequested();
      }
    }
  }

  ScrollColumn {
    id: listScroll
    width: parent.width
    visible: !root.gridMode
    spacing: root.spacing
    maxHeight: root.bodyH
    Repeater {
      id: rowsRep
      model: root.rows
      Column {
        id: rowItem
        required property var modelData
        required property int index
        readonly property bool on: index === root.sel
        width: parent.width
        spacing: 2
        opacity: root.waiting ? 0.5 : 1
        // Section heading (Frequent / Windows / Apps) above the first row of its kind.
        Label {
          visible: !!rowItem.modelData.head
          topPadding: rowItem.index > 0 ? 4 : 0
          leftPadding: 4
          text: rowItem.modelData.head ?? ""
          font.pixelSize: Theme.textSm
          font.weight: Font.DemiBold
          color: Theme.fgDim
        }
        Rectangle {
          width: parent.width
          height: 48
          radius: Theme.radiusMd
          color: rowItem.on ? Theme.accent : "transparent"
          // The app's own icon ("Launcher icons": App) when there is one, else the tile below.
          IconImage {
            id: appIcon
            visible: status === Image.Ready
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: 30
            source: rowItem.modelData.image || (root.appIcons && rowItem.modelData.icon ? root.appIcons.url(rowItem.modelData.icon) : "")
          }
          Rectangle {
            visible: !appIcon.visible
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 30; height: 30; radius: Theme.radiusSm
            color: rowItem.on ? Theme.onInk(0.2) : Theme.ink(0.07)
            Label { visible: !rowItem.modelData.win && !rowItem.modelData.set && !rowItem.modelData.code; anchors.centerIn: parent; text: rowItem.modelData.letter ?? ""; font.pixelSize: Theme.textLg; font.weight: Font.DemiBold; color: rowItem.on ? Theme.onAccent : Theme.fg }
            Icon { visible: !!rowItem.modelData.win || !!rowItem.modelData.set || !!rowItem.modelData.code; anchors.centerIn: parent; code: rowItem.modelData.code || (rowItem.modelData.set ? 0xF0493 : 0xF05AF); font.pixelSize: Theme.iconLg; color: rowItem.on ? Theme.onAccent : Theme.fg }
          }
          Column {
            x: 52
            width: parent.width - 52 - 70
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Label {
              width: parent.width
              elide: Text.ElideRight
              textFormat: rowItem.modelData.at?.length ? Text.StyledText : Text.PlainText
              text: rowItem.modelData.at?.length ? root.marked(rowItem.modelData.name, rowItem.modelData.at, rowItem.on) : rowItem.modelData.name
              font.pixelSize: Theme.textLg
              font.weight: Font.Medium
              color: rowItem.on ? Theme.onAccent : Theme.fg
            }
            Label { visible: text !== ""; width: parent.width; elide: Text.ElideRight; text: rowItem.modelData.desc; font.pixelSize: Theme.textSm; color: rowItem.on ? Theme.onInk(0.8) : Theme.fgDim }
          }
          Label {
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            text: rowItem.on ? "Enter" : rowItem.index < 9 ? "Alt+" + (rowItem.index + 1) : ""
            font.family: Theme.mono
            font.pixelSize: Theme.textSm
            color: rowItem.on ? Theme.onInk(0.8) : Theme.fgDim
          }
          // allow-raw: list row
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onEntered: root.sel = rowItem.index
            onClicked: root.run(rowItem.index)
          }
        }
      }
    }
    Label {
      visible: root.rows.length === 0 && (root.q !== "" || !!root.kw)
      leftPadding: 4
      text: root.mode === "plug" ? (!root.kw.text ? (root.kw.plugin.ask ? "Type a request for " + root.kw.plugin.ask : "Type to search " + root.kw.plugin.name) : root.waiting ? "Searching…" : "No matches") : root.mode === "calc" ? "Type an expression" : root.mode === "cmd" ? "Type a command" : "No matches"
      font.pixelSize: Theme.textMd
      color: Theme.fgDim
    }
  }
}
