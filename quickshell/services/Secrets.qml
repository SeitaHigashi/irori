pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Tokens of irori's plugins, in the Secret Service under `service` ("irori-<plugin id>"). Values go over stdin,
// never on a command line.
Singleton {
  id: root
  function read(service, done) { root.run('secret-tool lookup service "$1" 2>/dev/null', [service], "", (code, out) => done(out.trim())); }   // "": none
  function save(service, label, value, done) { root.run('secret-tool store --label="$2" service "$1"', [service, label], value, code => done(code === 0)); }
  function clear(service, done) { root.run('secret-tool clear service "$1"', [service], "", () => done()); }

  function run(script, args, input, done) { job.createObject(root, { command: ["sh", "-c", script, "sh"].concat(args), input, done }); }
  // Through sh, so a missing secret-tool still ends in onExited.
  Component {
    id: job
    Process {
      id: p
      property string input: ""
      property var done: null
      running: true
      stdinEnabled: input !== ""
      stdout: StdioCollector { id: out }
      onStarted: if (input !== "") { write(input); stdinEnabled = false; }
      onExited: code => { p.done(code, out.text); p.destroy(); }
    }
  }
}
