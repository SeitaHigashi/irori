pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Screenshots (grim + slurp) and recordings (wf-recorder). Both land in a file and the clipboard.
Singleton {
  id: root

  property bool recording: false
  property double startedAt: 0
  property int elapsed: 0           // seconds
  property string area: ""          // Region / Window / Screen of the running recording
  property string resolution: ""
  property string path: ""
  property real bytes: 0
  property bool audio: true
  property bool mic: false

  readonly property string clock: {
    const m = Math.floor(elapsed / 60), s = elapsed % 60;
    return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
  }
  // A screenshot / recording is starting or running: desktop widgets stay out of the shot.
  readonly property bool busy: shot.running || rec.running
  readonly property string sizeText: bytes < 1e6 ? Math.round(bytes / 1e3) + " KB" : Math.round(bytes / 1e6) + " MB"

  // Prints "x,y wxh" for Region / Window; empty for Screen (grim/wf-recorder then take -o <output>).
  readonly property string geomSh: `
    case "$AREA" in
      # </dev/null: slurp reads predefined boxes from a non-tty stdin first, and Quickshell's
      # stdin is a pipe that never closes, so slurp would block before showing anything.
      Region) g=$(slurp </dev/null) || exit 1 ;;
      Window) g=$(hyprctl -j activewindow | jq -r '"\\(.at[0]),\\(.at[1]) \\(.size[0])x\\(.size[1])"') ;;
      *) g="" ;;
    esac
    out=$(hyprctl -j monitors | jq -r '.[] | select(.focused) | .name')
    res=$(hyprctl -j monitors | jq -r '.[] | select(.focused) | "\\(.width)x\\(.height)"')
    if [ -n "$g" ]; then set -- -g "$g"; res=\${g#* }; else set -- -o "$out"; fi
  `

  // delay (s): lets the capture panel close first so it isn't in the shot.
  function screenshot(area, delay = 0.3) {
    if (shot.running) return;   // a region is still being picked
    // $1 = the folder; read before geomSh reuses the positional args.
    shot.command = ["sh", "-c", "sleep " + delay + "; dir=$1; AREA=" + area + "\n" + geomSh + `
      mkdir -p "$dir"
      f="$dir/$(date +%F_%H-%M-%S).png"
      grim "$@" "$f" && wl-copy -t image/png < "$f" && notify-send -a Screenshot "Screenshot saved" "$f"
    `, "sh", Config.expand(Config.s.shotDir)];
    shot.running = true;
  }
  Process { id: shot }

  function record(area) {
    if (recording) return;
    root.area = area;
    rec.command = ["sh", "-c", "sleep 0.3; AREA=" + area + "\n" + geomSh + `
      dir=$HOME/Videos/Recordings; mkdir -p "$dir"
      f="$dir/$(date +%F_%H-%M-%S).mp4"
      echo "REC $res $f"
      exec wf-recorder -y "$@" $A -f "$f"
    `];
    // ponytail: wf-recorder takes one audio device; with both on, the system audio wins.
    // A mixed stream needs a Pipewire loopback/combine node.
    rec.environment = { A: audio ? "--audio=@DEFAULT_MONITOR@" : mic ? "--audio=@DEFAULT_SOURCE@" : "" };
    rec.running = true;
  }
  function stop() { if (rec.running) rec.signal(2); }   // SIGINT lets wf-recorder finalize the file

  Process {
    id: rec
    stdout: SplitParser {
      onRead: line => {
        const m = line.match(/^REC (\S+) (.+)$/);
        if (!m) return;
        root.resolution = m[1];
        root.path = m[2];
        root.bytes = 0;
        root.startedAt = Date.now();
        root.elapsed = 0;
        root.recording = true;
      }
    }
    onExited: {
      if (root.recording && root.path)
        // wf-recorder can fail right after it started (bad geometry, encoder): only an actual file counts.
        Quickshell.execDetached(["sh", "-c", 'if [ -s "$1" ]; then printf "file://%s\\n" "$1" | wl-copy -t text/uri-list; notify-send -a Recorder "Recording saved" "$1"; else notify-send -a Recorder "Recording failed" "Nothing was recorded"; fi', "sh", root.path]);
      root.recording = false;
    }
  }

  Timer {
    running: root.recording
    interval: 1000
    repeat: true
    onTriggered: {
      root.elapsed = Math.round((Date.now() - root.startedAt) / 1000);
      size.running = true;
    }
  }
  Process {
    id: size
    command: ["stat", "-c", "%s", root.path]
    stdout: StdioCollector { onStreamFinished: root.bytes = parseFloat(text) || root.bytes }
  }
}
