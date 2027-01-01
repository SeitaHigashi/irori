import QtQuick
import qs

// One live trigger for one enabled automation (services/Automation.qml's Instantiator creates it).
// Built-in definitions hold a Component (AutomationCore); plugin definitions hold the file URL from
// plugin.json. Either way the trigger object gets { config, api } and emits triggered(payload);
// plugin triggers also get a PluginApi (api.state and the rest of the plugin API). Recreated whenever
// the automation or its trigger config changes.
QtObject {
  id: host
  required property var def
  required property var config
  signal fired(var payload)

  property string error: ""
  property QtObject api: PluginApi {
    pluginId: host.def ? String(host.def.plugin ?? "") : ""
    active: true
  }
  property QtObject created: null

  function start() {
    if (created) return;
    if (!def) { error = "missing trigger"; return; }
    const builtin = def.plugin === "irori" || !def.plugin;
    let comp = def.component ?? null;
    if (!comp) {
      if (typeof def.url !== "string" || !def.url) { error = "the trigger has no source"; return; }
      comp = Qt.createComponent(def.url);
      if (comp.status !== Component.Ready) {
        error = "the trigger failed to load: " + String(comp.errorString() || "unknown error").trim().split("\n")[0];
        console.warn("Automation: " + def.key + ": " + error);
        return;
      }
    }
    created = comp.createObject(host, { config: config, api: builtin ? null : api });
    if (!created) { error = "the trigger could not be created"; return; }
    if (!created.triggered) { error = "the trigger has no triggered(payload) signal"; return; }
    created.triggered.connect(function(payload) { host.fired(payload ?? {}); });
    // A stateful trigger exposes `active`; tell the host the current state right away so a rule
    // enabled while the condition already holds starts, and one that does not holds nothing.
    if (def.state === true) host.fired({ active: !!created.active, initial: true });
  }
}
