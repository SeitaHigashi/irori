pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Registry of AI-facing tools (design doc: tools for AI (tool registry)). irori core (AiCoreTools) and enabled
// plugins (plugin.json `tools`) define tools in the MCP shape (name, title, description, inputSchema, annotations)
// plus keywords / always / timeoutMs. irori only lists them and runs them; searching and talking to a model is the
// consumer's job (irori-agent, other plugins via api.tools). Names are "<plugin id>.<tool>", core "irori.<tool>".
//
// Policy per tool (Config.s.aiTools[name]): "auto" runs, "ask" shows the confirm card (popups/ToolConfirm.qml),
// "off" refuses and hides the tool from list(). Missing = "auto" for readOnlyHint tools, else "ask".
// Power: only bindings; a call exists only while it runs, the confirm timer only while a card is up.
Singleton {
  id: root
  signal changed()

  // Every defined tool, whatever its policy: core first, then enabled plugins' in plugin order.
  readonly property var all: {
    const out = AiCoreTools.defs.slice();
    for (const p of Plugins.found) if (!p.error && Plugins.isOn(p.id)) for (const t of p.tools) out.push(t);
    return out;
  }
  onAllChanged: changed()

  function find(name) { return all.find(t => t.key === name) ?? null; }
  function origin(def) { return def.plugin === "irori" ? "irori" : (Plugins.plugin(def.plugin)?.name ?? def.plugin); }

  // ---- policy ----
  function policyOf(def) {
    const v = Config.s.aiTools[def.key];
    if (v === "auto" || v === "ask" || v === "off") return v;
    return def.annotations?.readOnlyHint === true ? "auto" : "ask";
  }
  function setPolicy(name, policy) { Config.set("aiTools", Object.assign({}, Config.s.aiTools, { [name]: policy })); }
  // "Don't ask again" is offered for writes that say they are not destructive; the rest stay on ask.
  function canRemember(def) { return def.annotations?.readOnlyHint !== true && def.annotations?.destructiveHint === false; }

  // ---- groups (Settings > AI tools): one per source, in `all`'s order ----
  readonly property var groups: {
    const out = [];
    for (const t of all) {
      let g = out.find(x => x.id === t.plugin);
      if (!g) out.push(g = { id: t.plugin, name: origin(t), tools: [] });
      g.tools.push(t);
    }
    return out;
  }
  // A group's "auto" leaves writes that may not be undoable on "ask"; only their own row can lift that.
  function groupTarget(def, policy) {
    return policy === "auto" && def.annotations?.readOnlyHint !== true && !canRemember(def) ? "ask" : policy;
  }
  // The group button that matches every tool now ("" = mixed). "ask" first: it wins when two would match.
  function groupPolicy(defs) {
    return ["ask", "off", "auto"].find(p => defs.every(d => policyOf(d) === groupTarget(d, p))) ?? "";
  }
  function setGroupPolicy(defs, policy) {
    const next = Object.assign({}, Config.s.aiTools);
    for (const d of defs) next[d.key] = groupTarget(d, policy);
    Config.set("aiTools", next);
  }

  // ---- what consumers see ----
  function view(def) {
    return {
      name: def.key, title: def.title, description: def.description, inputSchema: def.inputSchema,
      annotations: def.annotations, keywords: def.keywords, always: def.always, timeoutMs: def.timeoutMs,
      plugin: def.plugin, origin: origin(def), policy: policyOf(def)
    };
  }
  // Definitions of the tools that are not "off" (opts.plugin: only that plugin's, "irori" for core).
  function list(opts) {
    return all.filter(t => policyOf(t) !== "off" && (!opts?.plugin || t.plugin === opts.plugin)).map(view);
  }
  function get(name) {
    const t = find(name);
    return t && policyOf(t) !== "off" ? view(t) : null;
  }

  // ---- arguments (the small part of JSON Schema the tools use) ----
  function checkValue(s, v, where) {
    if (!s) return "";
    const t = s.type;
    const isObj = typeof v === "object" && v !== null && !Array.isArray(v);
    if (t === "string" && typeof v !== "string") return `${where} must be a string`;
    if (t === "boolean" && typeof v !== "boolean") return `${where} must be true or false`;
    if ((t === "number" || t === "integer") && typeof v !== "number") return `${where} must be a number`;
    if (t === "integer" && !Number.isInteger(v)) return `${where} must be a whole number`;
    if (t === "array" && !Array.isArray(v)) return `${where} must be a list`;
    if (t === "object" && !isObj) return `${where} must be an object`;
    if (s.enum && !s.enum.includes(v)) return `${where} must be one of: ${s.enum.join(", ")}`;
    if (typeof v === "number") {
      if (s.minimum !== undefined && v < s.minimum) return `${where} must be at least ${s.minimum}`;
      if (s.maximum !== undefined && v > s.maximum) return `${where} must be at most ${s.maximum}`;
    }
    if (typeof v === "string" && s.maxLength !== undefined && v.length > s.maxLength) return `${where} is longer than ${s.maxLength} characters`;
    if (t === "object") {
      for (const k of s.required ?? []) if (v[k] === undefined) return `${where === "arguments" ? "" : where + "."}${k} is required`;
      for (const k of Object.keys(v)) {
        const e = checkValue(s.properties?.[k], v[k], where === "arguments" ? k : where + "." + k);
        if (e) return e;
      }
    }
    return "";
  }

  // The answer every caller gets: { ok, text?, data?, error? }.
  function normalize(r) {
    if (r === undefined || r === null) return { ok: true };
    if (typeof r === "string") return { ok: true, text: r };
    if (typeof r !== "object") return { ok: true, text: String(r) };
    return Object.assign({}, r, { ok: !r.error });
  }

  // Runs a tool. opts.confirmed: the caller has asked the user already (irori-agent's own approval); opts.caller:
  // who is asking, shown on the card. done(result) is called once.
  function call(name, args, opts, done) {
    const finish = r => { if (done) done(normalize(r)); };
    const def = find(name);
    if (!def) { finish({ error: `unknown tool ${name}` }); return; }
    const pol = policyOf(def);
    if (pol === "off") { finish({ error: `${name} is turned off in Settings > AI tools` }); return; }
    const bad = checkValue(def.inputSchema, args ?? {}, "arguments");
    if (bad) { finish({ error: bad }); return; }
    const go = () => run(def, args ?? {}, finish);
    if (pol === "auto" || opts?.confirmed === true) go();
    else ask(def, args ?? {}, opts?.caller ?? "", ok => ok ? go() : finish({ error: "the user denied this call" }));
  }

  Component { id: toolCall; PluginToolCall {} }
  function run(def, args, finish) {
    if (def.run) {                       // core tool: a function in AiCoreTools
      let done = false;
      const reply = r => { if (!done) { done = true; finish(r); } };
      try { def.run(args, reply); } catch (e) { reply({ error: String(e) }); }
      return;
    }
    const c = toolCall.createObject(root, { def, args });
    c.finished.connect(finish);
    c.start();
  }

  // ---- confirm card ----
  // Calls waiting for a yes: the first one is on the card. An unanswered card denies after askTimeout ms.
  property var asks: []
  readonly property int askTimeout: 120000
  property int askSeq: 0
  function ask(def, args, caller, cb) {
    askSeq++;
    asks = asks.concat([{ id: askSeq, def, args, caller, cb }]);
  }
  // choice: "once" | "always" | "deny"
  function answer(id, choice) {
    const a = asks.find(x => x.id === id);
    if (!a) return;
    if (choice === "always") setPolicy(a.def.key, "auto");
    // "always" also lets the other waiting calls of the same tool through.
    const same = choice === "always" ? asks.filter(x => x.def.key === a.def.key) : [a];
    asks = asks.filter(x => !same.includes(x));
    for (const x of same) x.cb(choice !== "deny");
  }
  Timer {
    interval: root.askTimeout
    running: root.asks.length > 0
    repeat: true
    onTriggered: if (root.asks.length) root.answer(root.asks[0].id, "deny")
  }

  // ---- IPC (tests and scripts): `qs ipc call aitools list` / `call <name> '<json args>'` then `last` ----
  property string lastResult: ""
  IpcHandler {
    target: "aitools"
    function list(): string { return JSON.stringify(root.all.map(t => ({ name: t.key, policy: root.policyOf(t), readOnly: t.annotations?.readOnlyHint === true }))); }
    function call(name: string, args: string): string {
      let a = {};
      try { a = args ? JSON.parse(args) : {}; } catch (e) { return "bad json: " + e; }
      root.lastResult = "";
      root.call(name, a, { caller: "qs ipc" }, r => { root.lastResult = JSON.stringify(r); });
      return "started";
    }
    function last(): string { return root.lastResult; }
  }
}
