pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Event bus for Peek. Each Bar keeps its own Hidden/Peek/Shown state and listens here.
Singleton {
  signal peekRequested(string monitor, string block)

  // Services fire change handlers while they bind on startup; don't Peek for those.
  readonly property double startedAt: Date.now()

  function peek(block, monitor) {
    if (Date.now() - startedAt < 2000) return;
    peekRequested(monitor ?? Hyprland.focusedMonitor?.name ?? "", block);
  }
}
