pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Bluetooth pairing from the Control Center, with BlueZ's confirmations. Quickshell has no BlueZ
// agent, so `bluetoothctl` runs as the default agent (KeyboardDisplay) from pair() until that
// pairing ends: nothing runs otherwise, and pairing started by the other device isn't answered.
// Its questions become `prompt` ({ kind, code }), shown under the device's row:
//   confirm  "Confirm passkey 123456 (yes/no):"  → answer("yes") / cancel()
//   type     "Passkey: 123456"  (keyboards: type it there)
//   show     "PIN code: 0000"   (enter it on the device)
//   pin      "Enter PIN code:" / "Enter passkey …:"  → answer(text)
Singleton {
  id: root

  property var device: null      // the BluetoothDevice being paired
  property var prompt: null
  property bool cancelled: false // the last pairing was cancelled here, not failed

  // Trusted devices skip "Authorize service", so ours never asks and we can refuse the others.
  property bool wasTrusted: false
  function pair(d) {
    if (device) return;
    device = d;
    wasTrusted = d.trusted;
    d.trusted = true;
    cancelled = false;
    prompt = null;
    buf = "";
    started = false;
    proc.running = true;
    fallback.restart();
  }
  function answer(text) {
    if (!prompt) return;
    proc.write(text + "\n");
    prompt = null;
  }
  function cancel() {
    if (!device) return;
    cancelled = true;
    if (prompt?.kind === "confirm" || prompt?.kind === "pin") proc.write((prompt.kind === "pin" ? "" : "no") + "\n");
    prompt = null;
    if (device.pairing) device.cancelPair();
    else end();
  }
  function end() {
    fallback.stop();
    proc.running = false;
    prompt = null;
    if (device && !device.paired) device.trusted = wasTrusted;
    device = null;
  }

  // Start pairing once our agent is the default one (or after 3 s: an agent may already be there).
  property bool started: false
  function start() {
    fallback.stop();
    if (started || !device) return;
    started = true;
    device.pair();
  }
  Timer { id: fallback; interval: 3000; onTriggered: root.start() }

  Connections {
    target: root.device
    function onPairingChanged() { if (root.started && !root.device.pairing) root.end(); }
  }

  // An unanswered question gives up after 30 s, like BlueZ's own timeout.
  Timer { running: root.prompt !== null; interval: 30000; onTriggered: root.cancel() }

  // bluetoothctl prints its questions as readline prompts (no newline), so read raw chunks.
  property string buf: ""
  function parse(chunk) {
    // Drop colors and readline's prompt markers.
    buf = (buf + chunk).replace(/\x1b\[[0-9;]*m/g, "").replace(/[\x01\x02\r]/g, "");
    const re = /(Default agent request successful)|Confirm passkey (\d+) \(yes\/no\):|(Enter PIN code:|Enter passkey[^:]*:)|Passkey: (\d+)|PIN code: (\S+)|(Accept pairing \(yes\/no\):|Authorize service [^:]*\(yes\/no\):)|(Request canceled)/g;
    let m, last = 0;
    while ((m = re.exec(buf)) !== null) {
      last = re.lastIndex;
      if (m[1]) start();
      else if (m[2]) prompt = { kind: "confirm", code: m[2].padStart(6, "0") };
      else if (m[3]) prompt = { kind: "pin", code: "" };
      else if (m[4]) prompt = { kind: "type", code: m[4] };
      else if (m[5]) prompt = { kind: "show", code: m[5] };
      // Never ours (BlueZ accepts our outgoing Just Works itself): another device asking.
      else if (m[6]) proc.write("no\n");
      else if (m[7]) prompt = null;
    }
    // Keep only what may still be the start of a question.
    buf = buf.slice(last).slice(-200);
  }

  Process {
    id: proc
    command: ["bluetoothctl"]
    environment: ({ TERM: "dumb" })
    stdinEnabled: true
    stdout: SplitParser { splitMarker: ""; onRead: data => root.parse(data) }
    onStarted: write("agent KeyboardDisplay\ndefault-agent\n")
    onExited: if (root.device && !root.started) root.end()
  }
}
