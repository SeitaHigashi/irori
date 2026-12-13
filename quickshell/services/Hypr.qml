pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Hyprland commands that differ between the hyprlang config (<= 0.55) and the Lua config (0.57+).
// With Lua, `dispatch X` runs `hl.dispatch(X)`: the dispatcher has to be an `hl.dsp.*` call, and
// `hyprctl keyword` is gone (runtime options go through `hyprctl eval 'hl.config{...}'`, see
// ThemeSync / LowBattery, which check `hyprctl eval` themselves since they run as scripts).
// `Hyprland.usingLua` comes from Quickshell 0.3+ (an older one has no such property: old syntax).
Singleton {
  readonly property bool lua: Hyprland.usingLua === true

  function q(v) { return JSON.stringify(String(v)); }
  function workspace(id) { Hyprland.dispatch(lua ? `hl.dsp.focus({ workspace = ${q(id)} })` : "workspace " + id); }
  // addr: "0x…", as in hyprctl clients / lastIpcObject.
  function focusWindow(addr) {
    if (!addr) return;
    Hyprland.dispatch(lua ? `hl.dsp.focus({ window = ${q("address:" + addr)} })` : "focuswindow address:" + addr);
  }
  function exit() { Hyprland.dispatch(lua ? "hl.dsp.exit()" : "exit"); }
}
