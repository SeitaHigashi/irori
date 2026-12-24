import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.bar

// A plugin's `secret` setting: stored in the Secret Service as `service irori-<plugin id>`. The value
// is write-only here (over stdin, never shown or put on a command line); the plugin's State gets
// secretChanged() so it reads it itself.
Row {
  id: root
  required property string plugin
  property bool saved: false
  property string notice: ""
  signal escapePressed()
  spacing: 6

  readonly property string service: "irori-" + plugin
  function changed() { Plugins.stateOf(plugin)?.secretChanged?.(); }
  function save(v) {
    v = v.trim();
    if (!v || store.running) return;
    store.value = v;
    store.running = true;
  }

  Label { visible: root.notice !== ""; anchors.verticalCenter: parent.verticalCenter; text: root.notice; font.pixelSize: Theme.textSm; color: Theme.danger }
  Field {
    id: field
    width: 220
    height: 32
    inset: 10
    echoMode: TextInput.Password
    placeholder: root.saved ? "Saved. Type to replace" : "Type to save"
    onEditingFinished: { root.save(text); text = ""; }
    onEscapePressed: { text = ""; root.escapePressed(); }
  }
  PillButton {
    visible: root.saved
    anchors.verticalCenter: parent.verticalCenter
    text: "Forget"
    onClicked: clear.running = true
  }

  Process {
    id: lookup
    running: true
    command: ["sh", "-c", "secret-tool lookup service \"$1\" >/dev/null 2>&1", "sh", root.service]
    onExited: code => root.saved = code === 0
  }
  Process {
    id: store
    property string value: ""
    command: ["sh", "-c", "secret-tool store --label=\"irori $2\" service \"$1\"", "sh", root.service, Plugins.label(root.plugin)]
    stdinEnabled: true
    onStarted: { write(value); stdinEnabled = false; }
    onExited: code => {
      stdinEnabled = true;
      value = "";
      root.notice = code === 0 ? "" : "No keyring";
      if (code === 0) { root.saved = true; root.changed(); }
    }
  }
  Process {
    id: clear
    command: ["secret-tool", "clear", "service", root.service]
    onExited: { root.saved = false; root.changed(); }
  }
}
