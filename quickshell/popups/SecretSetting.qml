import QtQuick
import qs
import qs.bar
import qs.services

// A plugin's `secret` setting: stored by services/Secrets.qml as `irori-<plugin id>`. The value is
// write-only here (never shown); the plugin's State gets secretChanged() so it reads it itself.
Row {
  id: root
  required property string plugin
  property bool saved: false
  property string notice: ""
  signal escapePressed()
  spacing: 6

  readonly property string service: "irori-" + plugin
  Component.onCompleted: Secrets.read(service, v => root.saved = v !== "")
  function changed() { Plugins.stateOf(plugin)?.secretChanged?.(); }
  function save(v) {
    v = v.trim();
    if (!v) return;
    Secrets.save(service, "irori " + Plugins.label(plugin), v, ok => {
      root.notice = ok ? "" : "No keyring";
      if (ok) { root.saved = true; root.changed(); }
    });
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
    onClicked: Secrets.clear(root.service, () => { root.saved = false; root.changed(); })
  }
}
