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
    Hyprland.dispatch(`hl.dsp.focus({ window = ${q("address:" + addr)} })`);
  }
  function raiseWindow(addr) { Hyprland.dispatch(`hl.dsp.window.alter_zorder({ mode = "top", window = ${q("address:" + addr)} })`); }
  function closeWindow(addr) { Hyprland.dispatch(`hl.dsp.window.close({ window = ${q("address:" + addr)} })`); }
  function exit() { Hyprland.dispatch("hl.dsp.exit()"); }
}
