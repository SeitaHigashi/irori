pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Screen casting (Miracast / Chromecast) is GNOME Network Displays' job: irori only opens it from the
// Control Center's Cast tile and shows whether it is casting. Both inputs are events (Hyprland's
// window list, Pipewire's streams), so nothing runs or polls while not casting.
Singleton {
  id: root

  readonly property string appId: "org.gnome.NetworkDisplays"
  // Checked once at start: without the app the tile is not shown.
  property bool available: false
  readonly property var window: Hyprland.toplevels.values.find(w => w.wayland?.appId === root.appId) ?? null
  readonly property bool running: window !== null
  // GND's window is open and a screen share stream runs (the red privacy dot shows the same stream).
  readonly property bool casting: running && Privacy.video

  // Not running: start it. Running: bring its window forward (stop / switch receivers there).
  function open() {
    if (window?.wayland) window.wayland.activate();
    else if (!running) Quickshell.execDetached(["gnome-network-displays"]);
  }

  Process {
    running: true
    command: ["sh", "-c", "command -v gnome-network-displays"]
    onExited: code => root.available = code === 0
  }
}
