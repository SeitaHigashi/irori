pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Screen casting (Miracast / Chromecast). GNOME Network Displays' window-less daemon finds the receivers and
// starts a stream; the list, connect and stop are irori's own (Control Center > Cast page).
//  - The daemon runs only while the Cast page is open (`wanted`). Its receiver list comes from D-Bus
//    PropertiesChanged signals, never a poll.
//  - StartStream spawns a systemd user unit (gnome-network-displays-stream-<uuid>.service) that does the
//    capture (portal share picker) and the sending on its own, so a cast keeps going after the page closes.
//    Its process is awaited (waitpid), not polled; Privacy.video tells connecting from casting.
Singleton {
  id: root

  // Checked once at start: without the daemon the tile is not shown.
  property bool available: false
  // The Cast page is open: run the daemon and listen for receivers.
  property bool wanted: false

  // [{ uuid, name, kind }] sorted by GND's priority.
  property var displays: []
  property string unit: ""         // the stream unit we started ("" = none)
  property string target: ""       // its receiver's uuid
  property string targetName: ""
  property bool unitActive: false
  property string failed: ""       // uuid of the receiver whose last connect failed
  property bool sawVideo: false

  readonly property bool active: unit !== ""
  readonly property bool casting: active && unitActive && Privacy.video
  readonly property bool connecting: active && !casting

  // GND's NdSinkProtocol: 3 WFD_P2P and 4 WFD_MICE are Miracast, 5 CC is Chromecast.
  function kindOf(p) { return p === 5 ? "Chromecast" : p === 3 || p === 4 ? "Miracast" : ""; }

  function connect(d) {
    if (active) stop();
    failed = "";
    target = d.uuid;
    targetName = d.name;
    sawVideo = false;
    starter.command = ["busctl", "--user", "call", "org.gnome.NetworkDisplays.Daemon", "/org/gnome/NetworkDisplays/Manager",
      "org.gnome.NetworkDisplays.Manager", "StartStream", "s", d.uuid];
    starter.running = true;
  }
  function stop() {
    if (!unit) return;
    Quickshell.execDetached(["systemctl", "--user", "stop", unit]);
    clear();
  }
  function clear() { unit = ""; target = ""; targetName = ""; unitActive = false; }

  onCastingChanged: if (casting) sawVideo = true

  Process {
    running: true
    command: ["sh", "-c", "command -v gnome-network-displays-daemon"]
    onExited: code => root.available = code === 0
  }

  // The daemon itself; stopping the process ends it (a running stream unit is not its child), and pdeathsig
  // ends it with irori. One left by an older irori would hold the bus name, so its owner is stopped first.
  Process {
    id: daemon
    running: root.available && root.wanted
    command: ["sh", "-c", `
      svc=org.gnome.NetworkDisplays.Daemon
      old=$(busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetConnectionUnixProcessID s $svc 2>/dev/null | cut -d' ' -f2)
      if [ -n "$old" ]; then
        kill "$old"
        i=0; while busctl --user status $svc >/dev/null 2>&1; do i=$((i+1)); [ $i -gt 20 ] && break; sleep 0.1; done
      fi
      exec setpriv --pdeathsig TERM gnome-network-displays-daemon`]
    onRunningChanged: if (!running) root.displays = []
  }

  // Receivers: fetched once the daemon is up, then again on each PropertiesChanged of its manager.
  // busctl is the Process itself (no shell around it), so stopping it leaves nothing behind; pdeathsig
  // ends it with irori too (a restart while the page is open).
  Process {
    running: daemon.running
    command: ["setpriv", "--pdeathsig", "TERM", "busctl", "--user", "monitor", "--json=short",
      "--match", "type='signal',path='/org/gnome/NetworkDisplays/Manager',member='PropertiesChanged'"]
    onStarted: fetch.request()
    stdout: SplitParser { onRead: _ => fetch.request() }
  }
  Process {
    id: fetch
    property bool again: false   // a change arrived while fetching: fetch once more after this one
    function request() { if (running) again = true; else running = true; }
    onExited: if (again) { again = false; running = true; }
    // Waits (at most 5 s) for the daemon to own its name on the first call; later calls return at once.
    command: ["sh", "-c", `
      i=0; until out=$(busctl --user -j get-property org.gnome.NetworkDisplays.Daemon /org/gnome/NetworkDisplays/Manager \
        org.gnome.NetworkDisplays.Manager Displays 2>/dev/null); do i=$((i+1)); [ $i -gt 50 ] && exit 1; sleep 0.1; done
      echo "$out" | tr -d '\n'`]
    stdout: StdioCollector {
      onStreamFinished: {
        if (!daemon.running) return;
        try {
          const v = JSON.parse(text).data ?? [];
          root.displays = v.map(d => ({ uuid: d.uuid.data, name: d["display-name"].data, priority: d.priority.data,
            kind: root.kindOf(d.protocol.data) })).sort((a, b) => b.priority - a.priority);
        } catch (e) {}
      }
    }
  }

  Process {
    id: starter
    stdout: StdioCollector {
      onStreamFinished: {
        const m = text.match(/"([^"]+)"/);
        // The watcher's command is set before `unit` starts it: a bound command is not updated yet when a
        // binding on `running` starts the Process, so it would run with the previous (empty) unit name.
        if (m) { unitWatch.unitName = m[1]; root.unit = m[1]; }
        else { root.failed = root.target; root.clear(); }
      }
    }
  }

  // The stream unit's process: "active" once it runs; the Process ends when it exits (`exec waitpid`
  // waits on a pidfd, and nothing is left behind if irori stops watching first).
  Process {
    id: unitWatch
    property string unitName: ""
    running: root.unit !== ""
    command: ["sh", "-c", `
      i=0; pid=0
      while [ "$pid" = 0 ] || [ -z "$pid" ]; do
        i=$((i+1)); [ $i -gt 30 ] && exit 1
        pid=$(systemctl --user show -P MainPID "$1" 2>/dev/null); [ "$pid" = 0 ] && sleep 0.1
      done
      echo active; exec setpriv --pdeathsig TERM waitpid "$pid"`, "sh", unitWatch.unitName]
    stdout: SplitParser { onRead: line => { if (line.trim() === "active") root.unitActive = true; } }
    onExited: {
      if (!root.unit) return;
      if (!root.sawVideo) root.failed = root.target;
      root.clear();
    }
  }
}
