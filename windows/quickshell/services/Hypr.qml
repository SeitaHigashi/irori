pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Windows as Win

// Windows version of services/Hypr.qml: the port reads single `hl.dsp.*` calls, but runs no Lua and has no
// special workspaces. Launching goes through the Start menu entry instead of a shell.
Singleton {
  function shown(monitor) { return monitor?.activeWorkspace ?? null; }

  function q(v) { return JSON.stringify(String(v)); }
  function workspace(id) { Hyprland.dispatch(`hl.dsp.focus({ workspace = ${q(id)} })`); }
  function focusWindow(addr) { if (addr) Hyprland.dispatch(`hl.dsp.focus({ window = ${q("address:" + addr)} })`); }
  // Windows doesn't move the pointer on focus, so there is nothing to put back.
  function focusWindowStay(addr, x, y) { focusWindow(addr); }
  function moveCursor(x, y) {}

  function launch(argv, cwd) {
    if (!argv || argv.length === 0) return;
    const app = DesktopEntries.applications.values.find(a => a.command[0] === argv[0]);
    if (app) app.execute();
    else Quickshell.execDetached({ command: argv, workingDirectory: cwd ?? "" });
  }
  function shell(cmd) { Hyprland.dispatch("exec " + cmd); }

  function windowDo(call, args, addr) {
    Hyprland.dispatch(`hl.dsp.window.${call}({ ${args}window = ${q("address:" + addr)} })`);
  }
  function closeWindow(addr) { windowDo("close", "", addr); }
  function maximize(addr) { windowDo("maximize", "", addr); }
  function fullscreen(addr) { windowDo("fullscreen", 'mode = "fullscreen", ', addr); }
  function toggleFloat(addr) { windowDo("float", 'action = "toggle", ', addr); }
  function togglePin(addr) { windowDo("pin", 'action = "toggle", ', addr); }
  function moveWindow(addr, ws) { windowDo("move", `workspace = ${q(ws)}, follow = false, `, addr); }
  function exit() { Win.Session.logout(); }
}
