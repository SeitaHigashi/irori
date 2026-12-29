pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.services

// Power use (design doc: battery panel). On battery it is UPower's discharge rate (events only). On AC
// it is a rough estimate from RAPL psys, readable only where the system allows it: read once a minute
// for the history, every 2 s while a battery panel is open. Without a readable psys nothing is sampled.
Singleton {
  id: root

  readonly property bool onAc: Battery.present && !UPower.onBattery
  // W into or out of the battery.
  readonly property real rate: Math.abs(Battery.device?.changeRate ?? 0)
  property real estimate: 0          // psys W on AC, 0 = no reading
  property var samples: []           // [time s, W], last 6 h, in memory only
  property int viewers: 0            // open battery panels
  property string zone: ""           // the psys powercap zone, "" = none readable
  property real range: 0             // counter wraps at this (uJ)

  property var last: null            // [time s, uJ]: for the live number
  property var mark: null            // same, for the minute history

  function read() {
    energy.reload();
    const uj = Number(energy.text().trim()), t = Date.now() / 1000;
    if (!uj) return;
    // Watts since `from`; a long gap (suspend) is no reading.
    const watts = from => ((uj - from[1] + (uj < from[1] ? range : 0)) / 1e6) / (t - from[0]);
    if (last && t - last[0] >= 1 && t - last[0] < 120) estimate = watts(last);
    if (!mark || t - mark[0] >= 120) mark = [t, uj];
    else if (t - mark[0] >= 59) {
      samples = samples.filter(s => s[0] > t - 21600).concat([[t, watts(mark)]]);
      mark = [t, uj];
    }
    last = [t, uj];
  }
  function reset() { last = mark = null; estimate = 0; }
  onOnAcChanged: reset()
  // A number from before the panel was closed would be stale: take a fresh pair.
  onViewersChanged: if (viewers > 0 && onAc && zone) { last = null; estimate = 0; read(); }

  Timer {
    interval: root.viewers > 0 ? 2000 : 60000
    running: root.onAc && root.zone !== ""
    repeat: true
    triggeredOnStart: true
    onTriggered: root.read()
  }
  FileView {
    id: energy
    path: root.zone ? root.zone + "/energy_uj" : ""
    blockAllReads: true
    printErrors: false
  }
  Process {
    running: Battery.present
    command: ["sh", "-c", 'for z in /sys/class/powercap/intel-rapl:*; do [ "$(cat $z/name)" = psys ] && [ -r $z/energy_uj ] && echo $z $(cat $z/max_energy_range_uj) && break; done']
    stdout: StdioCollector {
      onStreamFinished: {
        const [z, r] = text.trim().split(" ");
        root.range = Number(r ?? 0);
        root.zone = z ?? "";
      }
    }
  }
}
