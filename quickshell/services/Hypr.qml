pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Hyprland dispatches. irori needs Hyprland 0.57+ with the Lua config: `dispatch X` runs
// `hl.dispatch(X)`, so the dispatcher has to be an `hl.dsp.*` call. There is no `hyprctl keyword`:
// runtime options go through `hyprctl eval 'hl.config{...}'` and monitors through `hl.monitor`.
Singleton {
  // The workspace a monitor is showing: its open special workspace (scratchpad) if there is one,
  // else its regular one. Quickshell's activeWorkspace never becomes a special workspace, so the
  // bar's empty / fullscreen checks would read the workspace behind it. The monitor's
  // lastIpcObject carries specialWorkspace; Quickshell only re-reads monitors on some events, so
  // activespecial asks for a refresh (one request per open/close, no polling).
  function shown(monitor) {
    const name = monitor?.lastIpcObject?.specialWorkspace?.name ?? "";
    const special = name ? Hyprland.workspaces.values.find(w => w.name === name) : null;
    return special ?? monitor?.activeWorkspace ?? null;
  }
  Connections {
    target: Hyprland
    function onRawEvent(event) { if (event.name === "activespecial") Hyprland.refreshMonitors(); }
  }

  function q(v) { return JSON.stringify(String(v)); }
  function workspace(id) { Hyprland.dispatch(`hl.dsp.focus({ workspace = ${q(id)} })`); }
  // addr: "0x…", as in hyprctl clients / lastIpcObject.
  function focusCalls(addr) {
    const calls = [];
    // An open special workspace stays over a window outside it: close it first.
    const ws = Hyprland.toplevels.values.find(w => "0x" + w.address === addr)?.workspace;
    const mon = ws?.monitor;
    const special = mon?.lastIpcObject?.specialWorkspace?.name ?? "";
    if (special && special !== ws.name) {
      if (mon !== Hyprland.focusedMonitor) calls.push(`hl.dsp.focus({ monitor = ${q(mon.name)} })`);
      calls.push(`hl.dsp.workspace.toggle_special(${q(special.replace(/^special:/, ""))})`);
    }
    calls.push(`hl.dsp.focus({ window = ${q("address:" + addr)} })`);
    // The focus alone doesn't always bring an overlapping (floating) window to the front.
    calls.push(`hl.dsp.window.alter_zorder({ mode = "top", window = ${q("address:" + addr)} })`);
    return calls;
  }
  function focusWindow(addr) {
    if (!addr) return;
    for (const c of focusCalls(addr)) Hyprland.dispatch(c);
  }
  // Focus without moving the pointer (x, y: where it is, layout coords). Hyprland warps it to the
  // window, and a wheel event in that gap goes to the window, so it all runs as one request with
  // warps off; the final move gives pointer focus back to the bar.
  function focusWindowStay(addr, x, y) {
    if (!addr) return;
    const calls = focusCalls(addr).map(c => `hl.dispatch(${c})`).join(" ");
    Hyprland.dispatch(`(function() local old = hl.get_config("cursor.no_warps") hl.config({ cursor = { no_warps = true } }) `
      + `pcall(function() ${calls} end) hl.config({ cursor = { no_warps = old } }) return ${moveCall(x, y)} end)()`);
  }
  function moveCall(x, y) { return `hl.dsp.cursor.move({ x = ${Math.round(x)}, y = ${Math.round(y)} })`; }
  function moveCursor(x, y) { Hyprland.dispatch(moveCall(x, y)); }
  // Launch through Hyprland, not directly from irori: children of irori.service inherit its cgroup and
  // are killed when the service restarts, while Hyprland's live with the session. argv is shell-quoted
  // for Hyprland's exec dispatcher; cwd is the desktop entry's Path (optional).
  function shq(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }
  function launch(argv, cwd) {
    if (!argv || argv.length === 0) return;
    const args = [];
    for (let i = 0; i < argv.length; i++) args.push(shq(argv[i]));
    Hyprland.dispatch(`hl.dsp.exec_cmd(${q((cwd ? `cd ${shq(cwd)} && ` : "") + "exec " + args.join(" "))})`);
  }
  function shell(cmd) { Hyprland.dispatch(`hl.dsp.exec_cmd(${q(cmd)})`); }

  function closeWindow(addr) { Hyprland.dispatch(`hl.dsp.window.close({ window = ${q("address:" + addr)} })`); }
  // Window actions from the mouse UI (Windows element menu, Overview).
  function windowDo(call, args, addr) {
    Hyprland.dispatch(`hl.dsp.window.${call}({ ${args}window = ${q("address:" + addr)} })`);
  }
  function maximize(addr) { windowDo("fullscreen", 'mode = "maximized", ', addr); }
  function fullscreen(addr) { windowDo("fullscreen", 'mode = "fullscreen", ', addr); }
  function toggleFloat(addr) { windowDo("float", 'action = "toggle", ', addr); }
  function togglePin(addr) { windowDo("pin", 'action = "toggle", ', addr); }
  // The view doesn't follow the moved window.
  function moveWindow(addr, ws) { windowDo("move", `workspace = ${q(ws)}, follow = false, `, addr); }
  function exit() { Hyprland.dispatch("hl.dsp.exit()"); }
}
