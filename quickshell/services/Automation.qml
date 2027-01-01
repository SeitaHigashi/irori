pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.automation
import "../automation/fields.js" as Fields

// Automations: "when something happens, do these actions". One trigger and an ordered list of actions
// per automation, built in Settings > Automations and stored in Config.s.automations.
//
// Definitions come from automation/AutomationCore.qml (irori's own) and enabled plugins' plugin.json
// `triggers` / `actions` (validated in Plugins.qml). A trigger is a QML object that emits triggered(payload)
// (AutomationTrigger loads it, one per enabled automation while Plugins.ready); an action is a function
// (core) or a plugin QML's run(config, ctx, reply) (PluginActionCall, timeout-bounded).
// Editing an automation rebuilds its trigger; failures stop the remaining actions and stay in lastRuns
// for the editor's last-run line. Deletion goes through Undo (Undo.automations).
Singleton {
  id: root

  signal boot()

  // ---- registry ----
  readonly property var triggerDefs: {
    const out = [];
    for (const d of AutomationCore.triggers) out.push(d);
    for (const p of Plugins.found)
      if (!p.error && Plugins.isOn(p.id)) for (const t of (p.triggers ?? [])) out.push(t);
    return out;
  }
  readonly property var actionDefs: {
    const out = [];
    for (const d of AutomationCore.actions) out.push(d);
    for (const p of Plugins.found)
      if (!p.error && Plugins.isOn(p.id)) for (const a of (p.actions ?? [])) out.push(a);
    return out;
  }
  function triggerDef(key) { return triggerDefs.find(d => d.key === key) ?? null; }
  function actionDef(key) { return actionDefs.find(d => d.key === key) ?? null; }
  function origin(def) { return !def || def.plugin === "irori" ? "Built-in" : (Plugins.plugin(def.plugin)?.name ?? def.plugin); }
  function groupsFor(defs) {
    const out = [];
    for (const d of defs) {
      let g = out.find(x => x.id === d.plugin);
      if (!g) out.push(g = { id: d.plugin, name: origin(d), defs: [] });
      g.defs.push(d);
    }
    return out;
  }
  readonly property var triggerGroups: groupsFor(triggerDefs)
  readonly property var actionGroups: groupsFor(actionDefs)
  function actionDefsFor(stateful) {
    return actionDefs.filter(d => !stateful || typeof d.runOff === "function");
  }
  function actionGroupsFor(stateful) { return groupsFor(actionDefsFor(stateful)); }
  function fieldsFor(def, stateful) {
    return stateful && def?.whileFields ? def.whileFields : (def?.fields ?? []);
  }
  function triggerIsStateful(a) { return triggerDef(a?.trigger?.key)?.state === true; }

  // Dynamic choice fields: live options instead of static `options`. A saved value that is not
  // available now stays selectable (marked missing) at the top of the picker instead of vanishing.
  function fieldOptions(field) {
    if (!field) return [];
    if (field.source === "monitors") {
      const out = [{ label: "Any monitor", value: "" }];
      for (const m of Display.monitors) {
        const value = String(m?.name ?? "");
        if (!value || out.some(o => o.value === value)) continue;
        const desc = [m.make, m.model].filter(Boolean).join(" ").trim() || String(m.description ?? "").trim();
        out.push({ label: desc && desc !== value ? value + " — " + desc : value, value: value });
      }
      return out;
    }
    return field.options ?? [];
  }
  function fieldOptionsFor(field, value) {
    const opts = fieldOptions(field);
    const v = String(value ?? "");
    if (!field?.source || !v || opts.some(o => o.value === v)) return opts;
    return [{ label: v + " (not connected)", value: v, missing: true }].concat(opts);
  }
  function fieldLabel(field, value) {
    const v = String(value ?? "");
    const hit = fieldOptions(field).find(o => o.value === v);
    return hit ? hit.label : field?.source && v ? v + " (not connected)" : "Choose";
  }

  // ---- saved automations ----
  // settings.json hands lists loaded at startup back as Qt list wrappers (not JS Arrays); make plain arrays.
  function asList(v) {
    if (!v) return [];
    if (Array.isArray(v)) return v;
    const out = [];
    if (typeof v.length === "number") for (let i = 0; i < v.length; i++) out.push(v[i]);
    return out;
  }
  function actionsOf(a) { return asList(a?.actions); }
  readonly property var automations: asList(Config.s.automations)
  function save(list) { Config.set("automations", list); }
  function find(id) { return automations.find(a => a && a.id === id) ?? null; }
  function indexOf(id) { return automations.findIndex(a => a && a.id === id); }
  function genId() {
    const used = automations.map(a => a?.id);
    let id;
    do { id = Date.now().toString(36) + Math.random().toString(36).slice(2, 6); } while (used.includes(id));
    return id;
  }
  function add() {
    const id = genId();
    save(automations.concat([{ id: id, name: "", enabled: true, trigger: { key: "", config: {} }, actions: [] }]));
    return id;
  }
  // Puts a deleted automation back at its old place (Undo).
  function restore(a, index) {
    if (!a || !a.id || indexOf(a.id) >= 0) return;
    const next = automations.slice();
    const at = Math.max(0, Math.min(Number(index ?? next.length), next.length));
    next.splice(at, 0, a);
    save(next);
  }
  function update(id, patch) {
    const i = indexOf(id);
    if (i < 0) return;
    const next = automations.slice();
    next[i] = Object.assign({}, next[i], patch);
    save(next);
  }
  function remove(id) {
    const i = indexOf(id);
    if (i < 0) return;
    const next = automations.slice();
    next.splice(i, 1);
    save(next);
  }
  function setEnabled(id, on) { update(id, { enabled: !!on }); }
  function setName(id, name) { update(id, { name: String(name ?? "").trim() }); }
  function setTrigger(id, key) {
    const a = find(id);
    const def = triggerDef(key);
    const prev = a?.trigger ?? {};
    const config = def ? (prev.key === key ? Fields.merge(def.fields, prev.config ?? {}) : Fields.defaults(def.fields)) : {};
    update(id, { trigger: { key: key, config: config } });
  }
  function setTriggerConfig(id, key, value) {
    const a = find(id);
    if (!a) return;
    const t = a.trigger ?? {};
    update(id, { trigger: { key: t.key ?? "", config: Object.assign({}, t.config ?? {}, { [key]: value }) } });
  }
  function addAction(id, key) {
    const def = actionDef(key);
    const a = find(id);
    if (!def || !a) return;
    const fields = root.fieldsFor(def, root.triggerIsStateful(a));
    update(id, { actions: root.actionsOf(a).concat([{ key: key, config: Fields.defaults(fields) }]) });
  }
  // Replaces the action at index (keeps old values whose key the new action also has).
  function setAction(id, index, key) {
    const def = actionDef(key);
    const a = find(id);
    if (!def || !a) return;
    const list = root.actionsOf(a).slice();
    const prev = list[index] ?? {};
    const next = Fields.defaults(root.fieldsFor(def, root.triggerIsStateful(a)));
    const old = prev.config ?? {};
    for (const k of Object.keys(next)) if (Object.prototype.hasOwnProperty.call(old, k)) next[k] = old[k];
    list[index] = { key: key, config: next };
    update(id, { actions: list });
  }
  function setActionConfig(id, index, key, value) {
    const a = find(id);
    if (!a) return;
    const list = root.actionsOf(a).slice();
    const act = list[index];
    if (!act) return;
    list[index] = Object.assign({}, act, { config: Object.assign({}, act.config ?? {}, { [key]: value }) });
    update(id, { actions: list });
  }
  function removeAction(id, index) {
    const a = find(id);
    if (!a) return;
    const list = root.actionsOf(a).slice();
    if (index < 0 || index >= list.length) return;
    list.splice(index, 1);
    update(id, { actions: list });
  }

  // ---- one-line names for lists and headings ----
  function triggerSummary(def, config) {
    if (!def) return "";
    const c = Fields.merge(def.fields ?? [], config ?? {});
    return typeof def.summary === "function" ? String(def.summary(c)) : def.title;
  }
  function actionsSummary(a) {
    return root.actionsOf(a).map(x => actionDef(x.key)?.title ?? "Unavailable action").join(", ");
  }
  function rowTitle(a) {
    if (!a) return "";
    const n = String(a.name ?? "").trim();
    if (n) return n;
    const def = triggerDef(a.trigger?.key);
    if (def) return triggerSummary(def, a.trigger?.config ?? {});
    return a.trigger?.key ? "Trigger unavailable" : "New automation";
  }
  function rowSummary(a) {
    if (!a) return "";
    const n = String(a.name ?? "").trim();
    const def = triggerDef(a.trigger?.key);
    const ts = def ? triggerSummary(def, a.trigger?.config ?? {}) : (a.trigger?.key ? "Trigger unavailable" : "");
    const acts = actionsSummary(a);
    if (n) return [ts, acts].filter(x => x).join(" · ");
    return acts || (ts ? "" : "No trigger yet");
  }

  // ---- live triggers ----
  // Enabled automations whose trigger and actions all resolve now; Plugins.ready holds them until the
  // first plugin scan is done, so a startup trigger never runs before its plugin actions exist.
  readonly property var activeRules: {
    if (!Plugins.ready) return [];
    const out = [];
    for (const a of automations) {
      if (!a || !a.id || a.enabled === false) continue;
      const def = triggerDef(a.trigger?.key);
      if (!def) continue;
      const acts = root.actionsOf(a);
      if (!acts.length) continue;
      if (acts.some(x => !actionDef(x?.key))) continue;
      out.push({ id: a.id, def: def, config: Fields.merge(def.fields ?? [], a.trigger?.config ?? {}), rule: a });
    }
    return out;
  }
  Instantiator {
    model: root.activeRules
    delegate: AutomationTrigger {
      id: triggerHost
      required property var modelData
      readonly property string ruleId: modelData.id
      def: modelData.def
      config: modelData.config
      Component.onCompleted: start()
      onFired: payload => root.onTriggerFired(modelData, payload)
      Component.onDestruction: root.triggerGone(ruleId)
    }
  }

  // Boot: once the first plugin scan is done and the startup triggers have had a moment to attach.
  // StartupTrigger created after this point never fires.
  property bool booted: false
  Timer {
    interval: 900
    running: Plugins.ready && !root.booted
    onTriggered: { if (root.booted) return; root.booted = true; root.boot(); }
  }

  // ---- running actions ----
  property var lastRuns: ({})
  readonly property var lastResult: lastResultStore.value
  property QtObject lastResultStore: QtObject { property string value: "" }
  function setLastRun(id, patch) {
    lastRuns = Object.assign({}, lastRuns, { [id]: Object.assign({}, lastRuns[id] ?? {}, patch) });
  }
  function normalize(r) {
    if (r === undefined || r === null) return { ok: true, text: "", error: "" };
    if (typeof r === "string") return { ok: true, text: r, error: "" };
    if (typeof r !== "object") return { ok: true, text: String(r), error: "" };
    return { ok: !r.error, text: r.text !== undefined && r.text !== null ? String(r.text) : "", error: r.error ? String(r.error) : "" };
  }
  function runAction(def, config, ctx, cb, phase) {
    const off = phase === "off";
    const fn = off ? def.runOff : def.run;
    if (typeof fn === "function") {
      let answered = false;
      const reply = r => { if (answered) return; answered = true; cb(root.normalize(r)); };
      try { fn.call(def, config, ctx, reply); } catch (e) { reply({ error: String(e) }); }
      return;
    }
    if (off) { cb(root.normalize({ error: "This action cannot be undone" })); return; }
    const call = actionCall.createObject(root, { def: def, config: config, ctx: ctx });
    call.finished.connect(r => cb(root.normalize(r)));
    call.start();
  }
  function finishRun(id, cb, error, texts) {
    const res = error ? { ok: false, error: error, text: "" } : { ok: true, error: "", text: (texts ?? []).join(" · ") };
    setLastRun(id, { running: false, at: Date.now(), ok: res.ok, error: res.error, text: res.text });
    if (cb) cb(res);
  }
  function execute(a, payload, cb, phase, token) {
    const id = a.id;
    if (lastRuns[id]?.running) { if (cb) cb({ ok: false, error: "This automation is already running", text: "" }); return; }
    const stateful = root.triggerIsStateful(a);
    const ph = phase ?? (stateful ? "on" : "run");
    const tok = token ?? (stateful ? id + ":" + (++root.runSeq) : "");
    const actions = root.actionsOf(a);
    setLastRun(id, { running: true, ok: false, error: "", text: "" });
    if (!actions.length) { finishRun(id, cb, "This automation has no actions"); return; }
    const ctx = { automationId: id, automationName: a.name ?? "", payload: payload ?? {}, phase: ph, token: tok };
    const texts = [];
    let i = 0;
    const step = () => {
      if (i >= actions.length) { finishRun(id, cb, "", texts); return; }
      const act = actions[i++];
      const def = actionDef(act?.key);
      if (!def) { finishRun(id, cb, "Action unavailable: " + String(act?.key ?? "?")); return; }
      const fields = root.fieldsFor(def, stateful);
      const cfg = Fields.merge(fields, act.config ?? {});
      const bad = Fields.validateConfig(fields, cfg);
      if (bad) { finishRun(id, cb, def.title + ": " + bad); return; }
      runAction(def, cfg, ctx, r => {
        if (!r.ok) { finishRun(id, cb, def.title + ": " + (r.error || "failed")); return; }
        if (r.text) texts.push(r.text);
        step();
      }, ph);
    };
    step();
  }

  // Stateful ("While") rules: active = the rule's condition currently holds. Each activation gets
  // its own token so an action's hold is released by the exact run that acquired it, even when a
  // rebuilt trigger enters before the old one is destroyed.
  property int runSeq: 0
  property var whileActive: ({})   // automation id -> { rule, token }
  property var initialSeen: ({})   // "id|trigger|config": initial state already fired this session
  function onTriggerFired(model, payload) {
    const id = model.id, def = model.def;
    if (def?.state === true) {
      const active = !!payload?.active;
      if (active === !!whileActive[id]) return;
      if (active) {
        const token = id + ":" + (++root.runSeq);
        whileActive = Object.assign({}, whileActive, { [id]: { rule: model.rule, token: token } });
        execute(model.rule, payload ?? {}, null, "on", token);
      } else {
        stopWhile(id, payload);
      }
      return;
    }
    // Battery-level style triggers may announce an initial match on attach; run it once per
    // trigger/config (a name edit rebuilds the trigger but must not notify again).
    if (payload?.initial === true) {
      const sig = id + "|" + String(def?.key ?? "") + "|" + JSON.stringify(model.config ?? {});
      if (initialSeen[sig]) return;
      initialSeen = Object.assign({}, initialSeen, { [sig]: true });
    }
    root.fire(id, payload);
  }
  function stopWhile(id, payload) {
    const cur = whileActive[id];
    if (!cur) return;
    const m = Object.assign({}, whileActive);
    delete m[id];
    whileActive = m;
    if (cur.rule) execute(cur.rule, payload ?? {}, null, "off", cur.token);
  }
  function triggerGone(id) { stopWhile(id, {}); }

  // Fire from a trigger (only when the automation is enabled; rebuilt triggers are private to it).
  function fire(id, payload) {
    const a = find(id);
    if (!a || a.enabled === false) return;
    execute(a, payload ?? {});
  }
  // Manual "Run now" from the editor: ignores enabled and the trigger, keeps the running guard.
  // A While rule runs its actions once and immediately ends them again.
  function run(id, cb) {
    const a = find(id);
    if (!a) { if (cb) cb({ ok: false, error: "This automation no longer exists", text: "" }); return; }
    if (root.triggerIsStateful(a)) {
      const token = id + ":" + (++root.runSeq);
      execute(a, {}, r => {
        if (!r.ok) { if (cb) cb(r); return; }
        execute(a, {}, cb, "off", token);
      }, "on", token);
      return;
    }
    execute(a, {}, cb);
  }
  Component { id: actionCall; PluginActionCall {} }

  // ---- IPC (tests and scripts): list / run <id> / last ----
  IpcHandler {
    target: "automation"
    function list(): string {
      return JSON.stringify(root.automations.map(a => ({
        id: a.id, name: a.name ?? "", enabled: a.enabled !== false,
        trigger: a.trigger?.key ?? "", actions: root.actionsOf(a).map(x => x.key)
      })));
    }
    function run(id: string): string {
      if (!root.find(id)) return "no such automation";
      root.lastResultStore.value = "";
      root.run(id, r => { root.lastResultStore.value = JSON.stringify(r); });
      return "started";
    }
    function last(): string { return root.lastResultStore.value; }
  }
}
