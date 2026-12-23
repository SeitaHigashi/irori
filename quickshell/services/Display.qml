pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs

// External monitors: Extend / Mirror / External only / Built-in only, and where an extended one sits
// (left / right / above / below the built-in) or which display a mirror copies. Applied as runtime monitor rules (`hl.monitor`
// through `hyprctl eval`, Hyprland 0.57's Lua config) and remembered
// per external monitor in Config.s.displays, so the next plug-in (or a `hyprctl reload`) gets the
// same layout. Nothing runs while idle: Hyprland's monitor events and
// the Control Center opening read `hyprctl monitors all -j` once.
Singleton {
  id: root

  // `hyprctl monitors all -j` (disabled ones included).
  property var monitors: []
  // The built-in panel: eDP / LVDS / DSI, else the first monitor (the VM's Virtual-1).
  readonly property var internal: monitors.find(m => /^(eDP|LVDS|DSI)/.test(m.name)) ?? monitors[0] ?? null
  readonly property var externals: monitors.filter(m => m !== internal)
  readonly property bool hasExternal: externals.length > 0

  readonly property var modes: ["extend", "mirror", "external", "internal"]
  readonly property var modeNames: ({ extend: "Extend", mirror: "Mirror", external: "External only", internal: "Built-in only" })
  readonly property var sideNames: ({ left: "Left", right: "Right", up: "Above", down: "Below" })

  // The mode the monitors are in now ("single" without an external).
  readonly property string mode: {
    if (!hasExternal || !internal) return "single";
    if (internal.disabled) return "external";
    if (externals.every(m => m.disabled)) return "internal";
    if (monitors.some(m => mirrorName(m))) return "mirror";
    return "extend";
  }
  // Where an (enabled) external sits next to the built-in, from the layout Hyprland reports.
  function sideOf(m) {
    const i = internal;
    if (!i || !m || m.disabled || i.disabled || mirrorName(m) || mirrorName(i)) return saved(m)?.side ?? "right";
    const w = v => v.width / (v.scale || 1), h = v => v.height / (v.scale || 1);
    if (m.x >= i.x + w(i) - 1) return "right";
    if (m.x + w(m) <= i.x + 1) return "left";
    if (m.y + h(m) <= i.y + 1) return "up";
    return "down";
  }
  // Mirror: the display the others copy now.
  readonly property var source: monitors.find(o => monitors.some(m => mirrorName(m) === o.name)) ?? internal
  readonly property string label: mode === "single" ? "1 display"
    : mode === "mirror" && source !== internal ? "Mirror · " + source.name
    : mode === "extend" ? "Extend · " + sideNames[sideOf(externals.find(m => !m.disabled))]
    : modeNames[mode]

  // `mirrorOf` is the source's id ("none" when not mirroring).
  function mirrorName(m) { return m.mirrorOf && m.mirrorOf !== "none" ? (monitors.find(o => String(o.id) === String(m.mirrorOf))?.name ?? m.mirrorOf) : ""; }
  function key(m) { return [m.make, m.model, m.serial].filter(s => s).join(" ") || m.description || m.name; }
  // What this session wrote, read before Config.s: right after Config.set(), Config.s can still hold
  // the previous value, which put the last switch's scale back on every switch.
  property var mem: ({})
  function saved(m) { return m ? mem[key(m)] ?? Config.s.displays[key(m)] ?? null : null; }
  // The remembered mirror source; the built-in when none was picked or it is not connected.
  function savedSource() { const k = saved(externals[0])?.source; return externals.find(m => key(m) === k) ?? internal; }
  function remember(m, entry) {
    const e = Object.assign({}, saved(m) ?? {}, entry);
    mem = Object.assign({}, mem, { [key(m)]: e });
    Config.set("displays", Object.assign({}, Config.s.displays, mem));
  }

  // ---- Reading ----
  function refresh() { reader.running = true; }
  Process {
    id: reader
    command: ["hyprctl", "monitors", "all", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        try { root.monitors = JSON.parse(text); } catch (e) { return; }
        root.settled();
      }
    }
  }
  Component.onCompleted: refresh()

  // Hotplug, our own changes and config reloads come as a burst of events: read once after it.
  property bool reloaded: false
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      const n = event.name;
      if (n === "configreloaded") root.reloaded = true;
      if (n === "configreloaded" || n.startsWith("monitoradded") || n.startsWith("monitorremoved")) burst.restart();
    }
  }
  Timer { id: burst; interval: 300; onTriggered: root.refresh() }
  Timer { id: recheck; interval: 3000; onTriggered: root.refresh() }

  // After a read: put back what is remembered when Hyprland's own rules (hotplug, reload) differ,
  // and never leave the screen dark (External only with the external gone).
  property bool applying: false
  property real lastApply: 0   // reads within 3 s of our own change only report, never re-apply (no loops)
  function settled() {
    if (applying) return;
    if (Date.now() - lastApply < 3000) { recheck.restart(); return; }   // an unplug may hide in the burst
    const i = internal;
    if (i && mirrorName(i)) internalMirrors = true;
    if (i && i.disabled && !externals.some(m => !m.disabled)) { run([internalRule()]); return; }
    if (!hasExternal) {
      // The external it copied is gone: its own size and scale again.
      if (i && internalMirrors) run([internalRule()]);
      reloaded = false;
      return;
    }
    const want = saved(externals[0])?.mode ?? "extend";
    const sidesOff = want === "extend" && externals.some(m => (saved(m)?.side ?? "right") !== sideOf(m));
    const sourceOff = want === "mirror" && savedSource() !== source;
    if ((want !== mode || sidesOff || sourceOff) && (reloaded || externals.some(m => saved(m)))) apply(want);
    reloaded = false;
  }

  // ---- Writing ----
  // A monitor's resolution and refresh rate as a rule field ("preferred" when unknown).
  function res(m) { return m && m.width > 0 ? `${m.width}x${m.height}@${m.refreshRate.toFixed(3)}` : "preferred"; }
  // The built-in's resolution and scale, kept while it is on so it comes back the same after External only.
  property var internalMem: null
  property bool internalMirrors: false   // it shows an external's picture: its size and scale now are not its own
  // A rule is { output, mode, position, scale, mirror } or { output, disabled: true }.
  function internalRule() {
    const i = internal;
    let k = internalMem ?? Config.s.displayInternal;
    // On: use what it has now (and keep it); off (after External only) or mirroring: what was kept.
    if (!i.disabled && !mirrorName(i) && !internalMirrors) {
      k = { res: res(i), scale: i.scale };
      internalMem = k;
      if (JSON.stringify(Config.s.displayInternal) !== JSON.stringify(k)) Config.set("displayInternal", k);
    }
    internalMirrors = false;
    return { output: i.name, mode: k.res ?? "preferred", position: "0x0", scale: k.scale ?? "auto" };
  }
  function extRule(m, side) {
    const e = saved(m) ?? {};
    return { output: m.name, mode: e.res ?? "preferred", position: "auto-" + side, scale: e.scale ?? "auto" };
  }

  // Switch every external to `m` ("extend" / "mirror" / "external" / "internal") and remember it.
  function set(m) {
    if (!hasExternal || !internal || !modes.includes(m)) return;
    for (const e of externals) remember(e, { mode: m });
    apply(m);
  }
  // Move one external to a side of the built-in (Extend).
  function setSide(m, side) {
    remember(m, { side: side, mode: "extend" });
    for (const e of externals) if (e !== m) remember(e, { mode: "extend" });
    apply("extend");
  }
  // Mirror `src` (one of `monitors`) on every other display.
  function setSource(src) {
    if (!hasExternal || !src) return;
    for (const e of externals) remember(e, { mode: "mirror", source: src === internal ? "" : key(src) });
    apply("mirror");
  }
  function apply(m) {
    const i = internal;
    const src = m === "mirror" ? savedSource() : i;
    const own = internalRule();   // always, so its size and scale are kept before it goes off or mirrors
    const rules = [];
    // Keep how each shown external looks and sits before it is turned off or mirrored, so Extend
    // brings it back the same (not Hyprland's auto scale, not "below" from the mirror's 0,0).
    for (const e of externals)
      if (!e.disabled && !mirrorName(e)) remember(e, Object.assign({ res: res(e), scale: e.scale }, saved(e)?.side ? {} : { side: sideOf(e) }));
    // The built-in comes on first (and goes off last), so there is always a screen.
    if (m !== "external") rules.push(own);
    for (const e of externals) {
      const side = saved(e)?.side ?? (e.disabled ? "right" : sideOf(e));
      if (m === "internal") rules.push({ output: e.name, disabled: true });
      else rules.push(extRule(e, side));
    }
    if (m === "external") rules.push({ output: i.name, disabled: true });
    if (m !== "mirror") { run(rules); return; }
    internalMirrors = src !== i;
    const mirrors = monitors.filter(o => o !== src).map(o => ({ output: o.name, mode: "preferred", position: "auto", scale: 1, mirror: src.name }));
    // Hyprland 0.57 only mirrors well between displays that are already on and unmirrored: the source
    // can't be a mirror, and one mirrored straight from off never gets its wl_output (no islands) back.
    if (monitors.some(o => o.disabled || mirrorName(o))) run(rules, mirrors);
    else run(mirrors);
  }
  // A rule is `hl.monitor{...}` through `hyprctl eval`. hl.monitor merges into the output's earlier
  // rule, so every field is spelled out (mirror "" ends a mirror, disabled = false re-enables).
  function luaRule(r) {
    const q = v => JSON.stringify(String(v));
    return r.disabled ? `hl.monitor({ output = ${q(r.output)}, disabled = true })`
      : `hl.monitor({ output = ${q(r.output)}, disabled = false, mode = ${q(r.mode)}, position = ${q(r.position)}, scale = ${q(r.scale)}, mirror = ${q(r.mirror ?? "")} })`;
  }
  property var nextRules: []   // applied once `rules` have taken effect
  function run(rules, next) {
    step.stop();
    nextRules = next ?? [];
    settle.stop();
    applying = true;
    lastApply = Date.now();
    writer.command = ["hyprctl", "eval", rules.map(luaRule).join("\n")];
    writer.running = true;
  }
  Process {
    id: writer
    stdout: StdioCollector { onStreamFinished: if (/error|unknown|invalid/i.test(text)) console.warn("Display: hyprctl: " + text.trim()) }
    // A runtime monitor rule takes effect on the next frame: damage the screen so it comes now.
    onExited: { Controls.damage(); (root.nextRules.length ? step : settle).restart(); }
  }
  Timer { id: step; interval: 500; onTriggered: root.run(root.nextRules) }
  // Let the outputs settle (their events arrive), then read the result.
  Timer { id: settle; interval: 600; onTriggered: { root.applying = false; root.refresh(); } }

  // ---- Display key (Fn): each press highlights the next mode, 1 s after the last it applies ----
  property int pending: -1     // index in `modes` highlighted on the OSD, -1 = none
  signal cycled()
  function cycle() {
    if (hasExternal) {
      const from = pending >= 0 ? pending : Math.max(0, modes.indexOf(mode));
      pending = (from + 1) % modes.length;
      commit.restart();
    }
    cycled();
  }
  Timer {
    id: commit
    interval: 1000
    onTriggered: { const m = root.modes[root.pending]; root.pending = -1; if (m !== root.mode) root.set(m); }
  }

  IpcHandler {
    target: "display"
    function cycle(): void { root.cycle(); }
    function set(mode: string): void { root.set(mode); }
    function side(side: string): void { const e = root.externals.find(m => !m.disabled) ?? root.externals[0]; if (e && root.sideNames[side]) root.setSide(e, side); }
    function source(name: string): void { root.setSource(root.monitors.find(m => m.name === name)); }
    function status(): string { return root.mode === "extend" ? "extend " + root.sideOf(root.externals.find(m => !m.disabled)) : root.mode === "mirror" ? "mirror " + root.source.name : root.mode; }
  }
}
