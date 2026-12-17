import QtQuick

// One running plugin tool call (services/AiTools.qml): builds the tool's `source` QML for the call, hands it
// the plugin's api, calls run(args, reply) and goes away once it has answered, failed or timed out.
// Nothing of a tool exists between calls.
QtObject {
  id: call
  required property var def
  required property var args
  signal finished(var result)

  property bool done: false
  property var handler: null
  property var api: PluginApi { pluginId: call.def.plugin; partName: call.def.name }
  property Timer timeout: Timer {
    interval: call.def.timeoutMs
    running: true
    onTriggered: call.reply({ error: "the tool did not answer within " + (call.def.timeoutMs / 1000) + " s" })
  }

  function reply(r) {
    if (done) return;
    done = true;
    timeout.stop();
    finished(r);
    Qt.callLater(() => call.destroy());
  }

  Component.onCompleted: {
    const c = Qt.createComponent(def.url);
    if (c.status !== Component.Ready) { reply({ error: "the tool failed to load: " + c.errorString().trim().split("\n")[0] }); return; }
    handler = c.createObject(call, { api: api });
    if (!handler || typeof handler.run !== "function") { reply({ error: "the tool has no run(args, reply)" }); return; }
    try { handler.run(args, r => call.reply(r)); } catch (e) { reply({ error: String(e) }); }
  }
}
