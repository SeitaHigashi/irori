pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Event bus for Peek and the launcher. Each Bar keeps its own state and listens here.
Singleton {
  signal peekRequested(string monitor, string block)
  signal launcherRequested(string monitor)

  // Services fire change handlers while they bind on startup; don't Peek for those.
  readonly property double startedAt: Date.now()

  function peek(block, monitor) {
    if (Date.now() - startedAt < 2000) return;
    peekRequested(monitor ?? Hyprland.focusedMonitor?.name ?? "", block);
  }

  // `qs ipc call launcher toggle` (bound to Super in hyprland.conf) opens it on the focused monitor.
  IpcHandler {
    target: "launcher"
    function toggle(): void { launcherRequested(Hyprland.focusedMonitor?.name ?? ""); }
  }
}
