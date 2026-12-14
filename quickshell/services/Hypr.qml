pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Hyprland dispatches. irori needs Hyprland 0.57+ with the Lua config: `dispatch X` runs
// `hl.dispatch(X)`, so the dispatcher has to be an `hl.dsp.*` call. There is no `hyprctl keyword`:
// runtime options go through `hyprctl eval 'hl.config{...}'` and monitors through `hl.monitor`.
Singleton {
  function q(v) { return JSON.stringify(String(v)); }
  function workspace(id) { Hyprland.dispatch(`hl.dsp.focus({ workspace = ${q(id)} })`); }
  // addr: "0x…", as in hyprctl clients / lastIpcObject.
  function focusWindow(addr) {
    if (!addr) return;
    Hyprland.dispatch(`hl.dsp.focus({ window = ${q("address:" + addr)} })`);
  }
  function exit() { Hyprland.dispatch("hl.dsp.exit()"); }
}
