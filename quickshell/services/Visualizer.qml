pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs

// Audio levels from cava (raw ascii, 36 bars, 30 / 60 fps from Config) for the center island's wavy bottom edge.
// cava only runs while enabled, something is playing and the focused monitor isn't fullscreen
// (unless "Quiet in fullscreen" is off).
Singleton {
  id: root
  readonly property bool enabled: Config.s.visualizer
  readonly property bool active: enabled && Media.playing
    && !(Config.s.fsSuppress && (Hyprland.focusedMonitor?.activeWorkspace?.hasFullscreen ?? false))
  readonly property real amp: ({ Low: 3, Medium: 5, High: 8 })[Config.s.vizAmp] ?? 5   // px
  readonly property int fps: Config.s.vizFps
  property var vals: []   // 0..1, smoothed; [] = flat

  onActiveChanged: if (!active) vals = []

  Process {
    running: root.active
    command: ["sh", "-c", `exec cava -p /dev/stdin <<EOF
[general]
bars = 36
framerate = ${root.fps}
[input]
method = pipewire
source = auto
[output]
method = raw
raw_target = /dev/stdout
data_format = ascii
ascii_max_range = 100
EOF`]
    stdout: SplitParser {
      onRead: line => {
        const t = line.split(";").filter(s => s !== "").map(s => Math.min(1, s / 100));
        if (t.length < 2) return;
        const v = root.vals.length === t.length ? root.vals : t.map(() => 0);
        root.vals = t.map((x, i) => v[i] + (x - v[i]) * 0.5);
      }
    }
  }
}
