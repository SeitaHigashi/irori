import QtQuick
import qs

// One running plugin automation action (services/Automation.qml): builds the action's `source` QML,
// hands it the plugin's api, calls run(config, ctx, reply) and goes away once it has answered, failed
// or timed out. Mirrors PluginToolCall.qml. The caller connects to `finished` before calling start().
QtObject {
  id: call
  required property var def
  required property var config
  required property var ctx
  signal finished(var result)

  property bool done: false
  property var handler: null
  property QtObject api: PluginApi {
    pluginId: call.def ? String(call.def.plugin ?? "") : ""
    active: true
  }
  property Timer timeout: Timer {
    interval: call.def?.timeoutMs ?? 10000
    onTriggered: call.reply({ error: "the action did not answer within " + Math.round((call.def?.timeoutMs ?? 10000) / 1000) + " s" })
  }

  function reply(r) {
    if (done) return;
    done = true;
    timeout.stop();
    finished(r);
    Qt.callLater(() => call.destroy());
  }

  function start() {
    timeout.start();
    const c = Qt.createComponent(def.url);
    if (c.status !== Component.Ready) {
      reply({ error: "the action failed to load: " + String(c.errorString() || "unknown error").trim().split("\n")[0] });
      return;
    }
    handler = c.createObject(call, { api: api });
    if (!handler || typeof handler.run !== "function") {
      reply({ error: "the action has no run(config, ctx, reply)" });
      return;
    }
    try {
      handler.run(config, ctx, function(r) { call.reply(r); });
    } catch (e) {
      reply({ error: String(e) });
    }
  }
}
