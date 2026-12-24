import QtQuick
import qs

// A plugin's own settings QML (plugin.json `settingsPage`), under its rows in Settings. Created only
// while its page is on screen; it gets `api` like a panel does.
Item {
  id: root
  required property string plugin
  required property string url
  property bool active: false
  implicitHeight: active && loader.item ? loader.item.implicitHeight : 0
  height: implicitHeight

  Loader {
    id: loader
    width: parent.width
    onStatusChanged: if (status === Loader.Error) Plugins.report(root.plugin, root.url)
  }
  PluginApi { id: api; pluginId: root.plugin; island: "settings"; active: root.active }

  function load() { loader.source = ""; if (active && url) loader.setSource(url, { api }); }
  onActiveChanged: load()
  onUrlChanged: load()
  Component.onCompleted: load()
}
