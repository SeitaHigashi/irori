pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Event bus for Peek and keyboard-opened panels. Each Bar keeps its own state and listens here.
Singleton {
  id: root
  signal peekRequested(string monitor, string block)
  signal panelRequested(string monitor, string name)

  // Services fire change handlers while they bind on startup; don't Peek for those.
  readonly property double startedAt: Date.now()

  function peek(block, monitor) {
    if (Date.now() - startedAt < 2000) return;
    peekRequested(monitor ?? Hyprland.focusedMonitor?.name ?? "", block);
  }

  // `qs ipc call <launcher|clipboard|capture|settings> toggle` (Super, Super+V, Print in hyprland.conf)
  // toggles that panel on the focused monitor.
  function request(name) { panelRequested(Hyprland.focusedMonitor?.name ?? "", name); }
  IpcHandler { target: "launcher"; function toggle(): void { root.request("launcher"); } }
  IpcHandler { target: "clipboard"; function toggle(): void { root.request("clipboard"); } }
  IpcHandler { target: "capture"; function toggle(): void { root.request("capture"); } }
  IpcHandler { target: "settings"; function toggle(): void { root.request("settings"); } }
  IpcHandler { target: "overview"; function toggle(): void { root.request("overview"); } }
}
