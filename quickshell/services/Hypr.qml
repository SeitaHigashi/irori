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
  function focusWindow(addr) {
    if (!addr) return;
    // An open special workspace stays over a window outside it: close it first.
    const ws = Hyprland.toplevels.values.find(w => "0x" + w.address === addr)?.workspace;
    const mon = ws?.monitor;
    const special = mon?.lastIpcObject?.specialWorkspace?.name ?? "";
    if (special && special !== ws.name) {
      if (mon !== Hyprland.focusedMonitor) Hyprland.dispatch(`hl.dsp.focus({ monitor = ${q(mon.name)} })`);
      Hyprland.dispatch(`hl.dsp.workspace.toggle_special(${q(special.replace(/^special:/, ""))})`);
    }
    Hyprland.dispatch(`hl.dsp.focus({ window = ${q("address:" + addr)} })`);
  }
  // Focus without losing the pointer: Hyprland warps it to the window, so it is put back (x, y: layout coords).
  function focusWindowStay(addr, x, y) {
    focusWindow(addr);
    moveCursor(x, y);
  }
  function moveCursor(x, y) { Hyprland.dispatch(`hl.dsp.cursor.move({ x = ${Math.round(x)}, y = ${Math.round(y)} })`); }
  function raiseWindow(addr) { Hyprland.dispatch(`hl.dsp.window.alter_zorder({ mode = "top", window = ${q("address:" + addr)} })`); }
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
