pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Singleton {
  id: root
  readonly property PwNode sink: Pipewire.defaultAudioSink
  readonly property bool ready: sink?.ready ?? false
  readonly property int percent: Math.round((sink?.audio?.volume ?? 0) * 100)
  readonly property bool muted: sink?.audio?.muted ?? false
  function setMuted(m) { if (sink?.audio) sink.audio.muted = m; }
  function toggleMute() { setMuted(!muted); }
  function setVolume(pct) { if (sink?.audio) sink.audio.volume = Math.max(0, Math.min(100, pct)) / 100; }

  readonly property PwNode source: Pipewire.defaultAudioSource
  readonly property bool micOn: !!source?.audio && !source.audio.muted
  function setMic(on) { if (source?.audio) source.audio.muted = !on; }

  // Devices (not app streams). Pipewire.nodes is an event-driven model: no polling.
  readonly property var outputs: Pipewire.nodes.values.filter(n => !n.isStream && n.isSink && n.audio)
  readonly property var inputs: Pipewire.nodes.values.filter(n => !n.isStream && !n.isSink && n.audio
    && n.type === PwNodeType.AudioSource && !(n.name ?? "").endsWith(".monitor"))

  function label(n) { return n ? (n.description || n.nickname || n.name) : ""; }
  // Icon by kind, from the node name / description (properties stay empty for untracked nodes).
  function kind(n) {
    const s = ((n?.name ?? "") + " " + (n?.description ?? "")).toLowerCase();
    if (s.includes("bluez") || s.includes("bluetooth")) return "bt";
    if (s.includes("hdmi") || s.includes("displayport")) return "monitor";
    if (s.includes("headphone") || s.includes("headset")) return "headphones";
    if (s.includes("usb")) return "usb";
    return n?.isSink === false ? "mic" : "speaker";
  }
  function icon(n) {
    return ({ bt: 0xF00AF, monitor: 0xF0379, headphones: 0xF02CB, usb: 0xF0553, mic: 0xF036C, speaker: 0xF04C3 })[kind(n)];
  }
  function setOutput(n) { if (n) Pipewire.preferredDefaultAudioSink = n; }
  function setInput(n) { if (n) Pipewire.preferredDefaultAudioSource = n; }
  // First device whose id equals, or name / description contains, the query (case-insensitive).
  function find(list, q) {
    const s = String(q).toLowerCase();
    return list.find(n => String(n.id) === s) ?? list.find(n => label(n).toLowerCase().includes(s) || (n.name ?? "").toLowerCase().includes(s)) ?? null;
  }

  function mode(a, cur, set) {
    const v = a === "toggle" ? !cur : a === "on" ? true : a === "off" ? false : cur;
    if (v !== cur) set(v);
    return v;
  }

  // Node properties (volume) are only populated for tracked objects.
  PwObjectTracker { objects: [root.sink, root.source] }

  IpcHandler {
    target: "audio"
    function outputs(): string { return root.outputs.map(n => (n === root.sink ? "* " : "  ") + n.id + "\t" + root.label(n)).join("\n"); }
    function inputs(): string { return root.inputs.map(n => (n === root.source ? "* " : "  ") + n.id + "\t" + root.label(n)).join("\n"); }
    function output(q: string): string { const n = root.find(root.outputs, q); if (!n) return "no such output"; root.setOutput(n); return root.label(n); }
    // mute / mic take toggle | on | off | status ("on" = muted for mute, = live for mic).
    function mute(a: string): string { return root.mode(a, root.muted, v => root.setMuted(v)) ? "muted" : "unmuted"; }
    function mic(a: string): string { return root.mode(a, root.micOn, v => root.setMic(v)) ? "on" : "muted"; }
    function input(q: string): string { const n = root.find(root.inputs, q); if (!n) return "no such input"; root.setInput(n); return root.label(n); }
  }
}
