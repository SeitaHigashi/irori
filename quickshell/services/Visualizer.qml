pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs
import qs.state

// Audio levels from cava (raw ascii, 36 bars, 30 / 60 fps from Config) for the center island's wavy bottom edge.
// cava only runs while enabled, something is playing, the focused monitor isn't fullscreen
// (unless "Quiet in fullscreen" is off) and something can show it: the hidden-bar sliver is on,
// or a center island is on screen (Viewer).
Singleton {
  id: root
  readonly property bool enabled: Config.s.visualizer
  property int viewers: 0   // Viewer count: center islands on screen
  readonly property bool active: enabled && !LowBattery.stopViz && Media.playing && (Config.s.vizSliver || viewers > 0)
    && !(Config.s.fsSuppress && (BarState.sheetFull(BarState.focused()) || (Hypr.shown(Hyprland.focusedMonitor)?.hasFullscreen ?? false)))
  readonly property real amp: ({ Low: 3, Medium: 5, High: 8 })[Config.s.vizAmp] ?? 5   // px
  readonly property int fps: Config.s.vizFps
  property var vals: []   // 0..1, smoothed; [] = flat
  property var smooth: []   // unquantized smoothing state

  onActiveChanged: if (!active) vals = smooth = []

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
        const v = root.smooth.length === t.length ? root.smooth : t.map(() => 0);
        root.smooth = t.map((x, i) => v[i] + (x - v[i]) * 0.5);
        // Redraw only when the wave moves by a visible amount (1/32 of the amplitude, under 0.3px):
        // a steady or silent signal stops repainting the island instead of redrawing the same shape.
        const q = root.smooth.map(x => Math.round(x * 32) / 32);
        if (q.length !== root.vals.length || q.some((x, i) => x !== root.vals[i])) root.vals = q;
      }
    }
  }
}
