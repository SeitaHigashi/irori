pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import Quickshell.Services.UPower
import qs
import qs.bar
import qs.services
import "../services/powerseries.js" as Series

// Opened from the battery in an island (design doc: battery panel): charge, power use now, the last
// 6 hours and the battery's health. History and sysfs values are read once each time it opens.
Popup {
  id: root
  sizeKey: "battery"
  spacing: 12

  readonly property int span: 21600
  readonly property var bat: UPower.devices.values.find(d => d.isLaptopBattery) ?? null
  property var history: []
  property var info: ({})
  property real now: 0
  readonly property var chartData: Series.series(history, PowerUse.samples, now, span, UPower.onBattery)
  readonly property int limit: info.charge_control_end_threshold ?? 100
  readonly property int health: {
    const full = info.energy_full ?? info.charge_full, design = info.energy_full_design ?? info.charge_full_design;
    return full && design ? Math.round(full / design * 100) : 0;
  }
  function watts(w) { return w.toFixed(1) + " W"; }

  function load() {
    if (!bat) return;
    now = Date.now() / 1000;
    historyProc.running = true;
    infoProc.running = true;
  }
  property bool counted: false
  function count(on) { if (on !== counted) { counted = on; PowerUse.viewers += on ? 1 : -1; } }
  onOpenChanged: { count(open); if (open) load(); }
  Component.onDestruction: count(false)
  // UPower reports about every 30 s while something changes: follow it while open.
  Connections { target: PowerUse; enabled: root.open; function onRateChanged() { root.load(); } function onSamplesChanged() { root.now = Date.now() / 1000; } }

  Process {
    id: historyProc
    command: ["busctl", "--system", "--json=short", "call", "org.freedesktop.UPower",
      "/org/freedesktop/UPower/devices/battery_" + (root.bat?.nativePath ?? ""), "org.freedesktop.UPower.Device",
      "GetHistory", "suu", "rate", String(root.span), "200"]
    stdout: StdioCollector {
      onStreamFinished: { try { root.history = JSON.parse(text).data[0]; } catch (e) { root.history = []; } }
    }
  }
  Process {
    id: infoProc
    command: ["sh", "-c", 'cd "/sys/class/power_supply/$1" && for f in cycle_count charge_control_end_threshold energy_full energy_full_design charge_full charge_full_design; do [ -r $f ] && echo "$f $(cat $f)"; done', "sh", root.bat?.nativePath ?? ""]
    stdout: StdioCollector {
      onStreamFinished: {
        const o = {};
        for (const line of text.trim().split("\n")) {
          const [k, v] = line.split(" ");
          if (k) o[k] = Number(v);
        }
        root.info = o;
      }
    }
  }

  component Dim: Label {
    font.pixelSize: Theme.textSm
    color: Theme.dim(0.6)
  }

  Item {
    width: parent.width
    height: title.implicitHeight
    Label { id: title; text: "Battery " + Battery.percent + "%"; font.pixelSize: Theme.textXl; font.weight: Font.DemiBold }
    Dim {
      anchors { right: parent.right; baseline: title.baseline }
      font.pixelSize: Theme.textMd
      text: UPower.onBattery || Battery.charging ? Battery.eta : "On AC, not charging"
    }
  }

  Item {
    width: parent.width
    height: big.visible ? big.implicitHeight : note.implicitHeight
    readonly property real value: UPower.onBattery ? PowerUse.rate : PowerUse.estimate
    Label {
      id: big
      visible: parent.value > 0
      text: UPower.onBattery ? root.watts(parent.value) : "~" + Math.round(parent.value) + " W"
      font.pixelSize: Theme.textDisplay
      font.weight: Font.DemiBold
    }
    Dim {
      visible: big.visible
      anchors { left: big.right; leftMargin: 8; baseline: big.baseline }
      font.pixelSize: Theme.textMd
      text: UPower.onBattery ? "now" : "rough estimate"
    }
    Dim {
      id: note
      x: big.visible ? parent.width - width : 0
      y: big.visible ? big.baselineOffset - baselineOffset : 0
      font.pixelSize: Theme.textMd
      text: UPower.onBattery ? (root.chartData.avg > 0 ? "avg " + root.watts(root.chartData.avg) : "")
          : Battery.charging ? Math.round(PowerUse.rate) + " W into the battery"
          : root.bat?.state === UPowerDeviceState.FullyCharged ? "Fully charged"
          : root.limit < 100 ? "Paused at " + root.limit + "% limit" : ""
    }
  }

  Column {
    visible: root.chartData.lines.length > 0
    width: parent.width
    spacing: 8
    Item {
      width: parent.width
      height: span6.implicitHeight
      Dim { id: span6; text: "Last 6 hours" }
      Dim { anchors.right: parent.right; text: root.chartData.max + " W"; font.family: Theme.mono }
    }
    Canvas {
      id: chart
      width: parent.width
      height: 96
      readonly property var series: root.chartData
      readonly property color accent: Theme.accent
      readonly property color rule: Theme.ink(0.1)
      onSeriesChanged: requestPaint()
      onAccentChanged: requestPaint()
      onRuleChanged: requestPaint()
      onPaint: {
        const c = getContext("2d"), w = width, h = height;
        const x = t => (t - (root.now - root.span)) / root.span * w;
        const y = v => h - Math.min(v, series.max) / series.max * (h - 2) - 1;
        c.reset();
        c.fillStyle = Theme.ink(0.06);
        for (const b of series.bands) c.fillRect(x(b[0]), 0, x(b[1]) - x(b[0]), h);
        c.strokeStyle = rule;
        c.lineWidth = 1;
        for (const v of [0, series.max / 2, series.max]) { c.beginPath(); c.moveTo(0, y(v)); c.lineTo(w, y(v)); c.stroke(); }
        c.strokeStyle = accent;
        c.lineWidth = 2;
        c.lineJoin = c.lineCap = "round";
        for (const line of series.lines) {
          c.beginPath();
          line.forEach((p, i) => i ? c.lineTo(x(p[0]), y(p[1])) : c.moveTo(x(p[0]), y(p[1])));
          c.stroke();
          c.lineTo(x(line[line.length - 1][0]), h);
          c.lineTo(x(line[0][0]), h);
          c.fillStyle = Qt.rgba(accent.r, accent.g, accent.b, 0.12);
          c.fill();
        }
      }
    }
    Item {
      width: parent.width
      height: ago.implicitHeight
      Dim { id: ago; text: "6 h ago" }
      Dim { anchors.horizontalCenter: parent.horizontalCenter; text: "3 h ago" }
      Dim { anchors.right: parent.right; text: "Now" }
    }
  }

  Divider {}
  Item {
    width: parent.width
    height: foot.implicitHeight
    Dim { id: foot; text: root.health ? "Health " + root.health + "%" : "" }
    Dim { anchors.horizontalCenter: parent.horizontalCenter; text: root.info.cycle_count ? root.info.cycle_count + " cycles" : "" }
    Dim { anchors.right: parent.right; text: root.limit < 100 ? "Limit " + root.limit + "%" : "" }
  }
}
