pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs
import qs.state

// Low battery mode (design doc: low battery mode): turned on by hand (Control Center tile,
// `qs ipc call lowbattery toggle`) or when the battery falls to Config.s.lbAuto % on battery power.
// While on, each measure enabled in Settings > Battery is applied once; the values it replaced are
// kept in `saved` (and ~/.cache/irori/lowbattery.json, so a restart can still put them back) and
// restored when the mode or the measure turns off. Only UPower change signals drive it: no polling,
// and nothing keeps running while the mode is on.
Singleton {
  id: root

  // Measures, in Settings order. dim = target brightness % (0 = off).
  readonly property var defaults: ({ profile: true, dim: 30, kbd: true, hypr: true, hz: false, viz: true, motion: true, cal: true, widgets: true })
  function measure(k) { return Config.s.lbMeasures[k] ?? defaults[k]; }
  function setMeasure(k, v) { Config.set("lbMeasures", Object.assign({}, Config.s.lbMeasures, { [k]: v })); }

  property bool manual: false
  property bool auto: false
  property bool suppressed: false   // turned off by hand after an automatic start: no auto again until charged
  property bool warned: false       // the 5% warning was sent this discharge
  readonly property bool active: manual || auto
  readonly property bool onBattery: Battery.present && UPower.onBattery

  // What the rest of the shell reads.
  readonly property bool stopViz: active && measure("viz")
  readonly property bool reduceMotion: active && measure("motion")
  readonly property bool pauseSync: active && measure("cal")
  // Desktop widgets unload and unmap while this is on (bar/Widgets.qml).
  readonly property bool stopWidgets: active && measure("widgets")
  readonly property int applied: active ? Object.keys(defaults).filter(k => !!measure(k)).length : 0

  function setOn(on) {
    if (on === active) return;
    if (on) { manual = true; return; }
    if (auto && onBattery) suppressed = true;
    manual = auto = false;
  }
  function toggle() { setOn(!active); }

  function check() {
    if (!onBattery) {
      if (Battery.present && Config.s.lbCharge) manual = auto = false;
      suppressed = warned = false;
      return;
    }
    const p = Battery.percent;
    if (Config.s.lbAuto > 0 && p <= Config.s.lbAuto && !active && !suppressed) {
      auto = true;
      notifier.command = ["notify-send", "-a", "irori", "-i", "battery-low", "-A", "off=Turn off", "-A", "settings=Settings",
        "Low battery mode on", p + "%" + (Battery.eta ? " · " + Battery.eta : "") + ". " + applied + " measures applied."];
      notifier.running = true;
    }
    if (Config.s.lbWarn && p <= 5 && !warned) {
      warned = true;
      Quickshell.execDetached(["notify-send", "-a", "irori", "-u", "critical", "-i", "battery-caution",
        "Battery at " + p + "%", "Plug in the charger soon."]);
    }
  }
  Connections { target: Battery; function onPercentChanged() { root.check(); } function onPresentChanged() { root.check(); } }
  Connections { target: UPower; function onOnBatteryChanged() { root.check(); } }
  Connections { target: Config.s; function onLbAutoChanged() { root.check(); } }

  // The auto toast: notify-send waits for an action and prints its key.
  Process {
    id: notifier
    stdout: StdioCollector {
      onStreamFinished: {
        const a = text.trim();
        if (a === "off") root.setOn(false);
        else if (a === "settings") BarState.request("settings");
      }
    }
  }

  IpcHandler {
    target: "lowbattery"
    function toggle(): void { root.toggle(); }
    function on(): void { root.setOn(true); }
    function off(): void { root.setOn(false); }
    function status(): string { return root.active ? (root.auto ? "auto" : "on") : "off"; }
  }

  // ---- Measures with something to restore ----
  // saved: measure -> what it replaced (string from the apply script; profile: PowerProfile value).
  property var saved: ({})
  function keep(k, v) {
    const s = Object.assign({}, saved);
    if (v === undefined) delete s[k]; else s[k] = v;
    saved = s;
    store.setText(JSON.stringify(saved));
  }

  // Apply: print the old value (exit non-zero when the machine has nothing to change), then set.
  // Restore: put back $1.
  readonly property var scripts: ({
    dim: {
      apply: `c=$(brightnessctl -m -c backlight 2>/dev/null | cut -d, -f4 | tr -d %); [ -n "$c" ] || exit 1
        echo "$c"; [ "$c" -gt "$1" ] && brightnessctl -q -c backlight set "$1%"; exit 0`,
      restore: `brightnessctl -q -c backlight set "$1%"`
    },
    kbd: {
      apply: `d=$(brightnessctl -l -m -c leds 2>/dev/null | grep -m1 kbd_backlight | cut -d, -f1); [ -n "$d" ] || exit 1
        echo "$d,$(brightnessctl -m -d "$d" | cut -d, -f3)"; brightnessctl -q -d "$d" set 0`,
      restore: `brightnessctl -q -d "\${1%,*}" set "\${1#*,}"`
    },
    hypr: {
      // Saves "<animations> <blur> <shadow>" as true / false ("-" = unknown, left alone on restore).
      apply: `for o in animations:enabled decoration:blur:enabled decoration:shadow:enabled; do
          printf '%s ' "$(hyprctl -j getoption "$o" | jq -r '.int // .bool | if . == null then "-" elif . == true or . == 1 then "true" else "false" end')"; done; echo
        hyprctl eval 'hl.config({ animations = { enabled = false }, decoration = { blur = { enabled = false }, shadow = { enabled = false } } })' >/dev/null`,
      // Also takes the "keyword <option> <0|1>;…" a pre-0.57 irori saved: keep only the values.
      restore: `set -- $(printf %s "$1" | sed -E 's/keyword [^ ]+ //g; s/;/ /g; s/\\b1\\b/true/g; s/\\b0\\b/false/g')
        t=""; [ "$1" = true ] || [ "$1" = false ] && t="$t animations = { enabled = $1 },"
        d=""; [ "$2" = true ] || [ "$2" = false ] && d="$d blur = { enabled = $2 },"
        [ "$3" = true ] || [ "$3" = false ] && d="$d shadow = { enabled = $3 },"
        [ -n "$d" ] && t="$t decoration = {$d },"
        [ -n "$t" ] && hyprctl eval "hl.config({$t })" >/dev/null; exit 0`
    },
    hz: {
      apply: `m=$(hyprctl -j monitors | jq -r 'first(.[] | select(.name | startswith("eDP"))) | select(.refreshRate > 61)
          | "\\(.name),\\(.width)x\\(.height)@\\(.refreshRate),\\(.x)x\\(.y),\\(.scale)"'); [ -n "$m" ] || exit 1
        echo "$m"; monitor "$(echo "$m" | sed -E 's/@[0-9.]+,/@60,/')"`,
      restore: `monitor "$1"`
    }
  })

  // Prepended to every script. Hyprland 0.57's Lua config has no `hyprctl keyword`: options go
  // through `hl.config` and monitor rules through `hl.monitor`, both with `hyprctl eval`.
  readonly property string prelude: `monitor() {  # name,WxH@Hz,XxY,scale
      o=\${1%%,*}; r=\${1#*,}; md=\${r%%,*}; r=\${r#*,}; p=\${r%%,*}; sc=\${r#*,}
      hyprctl eval "hl.monitor({ output = \\"$o\\", mode = \\"$md\\", position = \\"$p\\", scale = \\"$sc\\" })" >/dev/null
    }
`

  function want(k) { return active && !!measure(k); }
  function apply(k) {
    if (k === "profile") {
      if (saved.profile === undefined) keep("profile", PowerProfiles.profile);
      PowerProfiles.profile = PowerProfile.PowerSaver;
      return;
    }
    const p = procs.objectAt(Object.keys(scripts).indexOf(k));
    if (p) p.start();
  }
  function restore(k) {
    const v = saved[k];
    if (v === undefined) return;
    keep(k, undefined);
    if (k === "profile") PowerProfiles.profile = v;
    else Quickshell.execDetached(["sh", "-c", prelude + scripts[k].restore, "sh", String(v)]);
    if (k === "dim") Controls.refreshBrightness();
  }
  function sync(k) { if (want(k)) apply(k); else restore(k); }

  // One watcher per restorable measure: applies or restores when the mode or its switch changes.
  Instantiator {
    model: ["profile", "dim", "kbd", "hypr", "hz"]
    delegate: QtObject {
      required property string modelData
      readonly property bool on: root.want(modelData)
      readonly property int dim: root.measure("dim")
      onOnChanged: if (root.ready) root.sync(modelData)
      onDimChanged: if (modelData === "dim" && on && root.ready) root.apply("dim")
    }
  }
  Instantiator {
    id: procs
    model: Object.keys(root.scripts)
    delegate: QtObject {
      id: m
      required property string modelData
      function start() {
        if (proc.running) return;
        proc.command = ["sh", "-c", root.prelude + root.scripts[modelData].apply, "sh", String(root.measure("dim"))];
        proc.running = true;
      }
      property Process proc: Process {
        id: proc
        stdout: StdioCollector { id: out }
        onExited: code => {
          // Keep the oldest value: a re-apply (dim changed, restart with the mode on) mustn't save its own.
          if (code === 0 && root.saved[m.modelData] === undefined && out.text.trim() !== "")
            root.keep(m.modelData, out.text.trim());
          if (m.modelData === "dim") Controls.refreshBrightness();
        }
      }
    }
  }

  // Values left by a previous run (crash or `qsdev reload` with the mode on): adopted, then restored
  // unless the mode comes straight back on.
  property bool ready: false
  FileView {
    id: store
    path: Config.cacheDir + "/lowbattery.json"
    blockLoading: true
    printErrors: false
  }
  Component.onCompleted: {
    try { saved = JSON.parse(store.text() || "{}"); } catch (e) { saved = {}; }
    if (saved.profile !== undefined) saved = Object.assign({}, saved, { profile: Number(saved.profile) });
    check();
    ready = true;
    for (const k of ["profile", "dim", "kbd", "hypr", "hz"]) sync(k);
  }
}
