pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs

// Event bus for Peek and keyboard-opened panels. Each Bar keeps its own state and listens here.
Singleton {
  id: root
  signal peekRequested(string monitor, string block)
  signal panelRequested(string monitor, string name)
  signal panelSet(string monitor, string name)   // open `name` ("" closes), not toggle
  signal hintsRequested(string monitor, string mode)   // keyboard hint mode: "toggle" / "on" / "off"
  signal leaderRequested(string monitor)               // Super leader tap

  // Resting panels: monitor -> panel key a plugin keeps open under its island while no other panel is
  // open (api.hold). One per monitor; the last hold wins. rows: monitor -> true when that panel takes the
  // place of the island's row while the island is in its short form.
  property var rests: ({})
  property var rows: ({})
  function hold(monitor, key, on, row) {
    if (!on && rests[monitor] !== key) return;
    const r = Object.assign({}, rests), w = Object.assign({}, rows);
    if (on) { r[monitor] = key; w[monitor] = !!row; } else { delete r[monitor]; delete w[monitor]; }
    rests = r;
    rows = w;
  }

  // Services fire change handlers while they bind on startup; don't Peek for those.
  readonly property double startedAt: Date.now()

  function peek(block, monitor) {
    if (Date.now() - startedAt < 2000) return;
    peekRequested(monitor ?? Hyprland.focusedMonitor?.name ?? "", block);
  }

  // Peek the island an element is placed in (Settings > Islands can move it).
  function peekItem(name, monitor) { peek(Config.placeOf(name), monitor); }

  // `qs ipc call <launcher|clipboard|capture|settings> toggle` (Super, Super+V, Print in hyprland.conf)
  // toggles that panel on the focused monitor.
  function request(name) { panelRequested(Hyprland.focusedMonitor?.name ?? "", name); }
  IpcHandler { target: "launcher"; function toggle(): void { root.request("launcher"); } }
  IpcHandler { target: "clipboard"; function toggle(): void { root.request("clipboard"); } }
  IpcHandler { target: "capture"; function toggle(): void { root.request("capture"); } }
  IpcHandler { target: "settings"; function toggle(): void { root.request("settings"); } }
  IpcHandler { target: "overview"; function toggle(): void { root.request("overview"); } }
  // Keyboard hint mode (bar/Hints.qml) on the focused monitor: Super tap on the host, ALT+; in the VM.
  IpcHandler {
    target: "hints"
    function toggle(): void { root.hintsRequested(Hyprland.focusedMonitor?.name ?? "", "toggle"); }
    function on(): void { root.hintsRequested(Hyprland.focusedMonitor?.name ?? "", "on"); }
    function off(): void { root.hintsRequested(Hyprland.focusedMonitor?.name ?? "", "off"); }
  }
  // Super leader (seita-thinkpad: bindr SUPER_L): islands + 2 s for a key: a character starts the launcher
  // search with it, a second tap starts hint mode. A tap while the launcher or hint mode is open closes it.
  IpcHandler { target: "leader"; function tap(): void { root.leaderRequested(Hyprland.focusedMonitor?.name ?? ""); } }
  // Plugin panels by key: `qs ipc call plugins toggle <id>/<name>`; `rescan` re-reads the plugin folder.
  IpcHandler {
    target: "plugins"
    function toggle(name: string): void { root.request(name); }
    function rescan(): void { Plugins.rescan(); }
  }
}
