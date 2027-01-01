import QtQuick
import qs

// Hosts one plugin part (Plugins.part(key)): loads its QML with an `api` (PluginApi) and reports a
// load error to Plugins (Settings > Plugins shows it). Island elements, panels and tiles use it.
Item {
  id: host
  required property string key
  readonly property var part: Plugins.part(key)
  readonly property alias item: loader.item
  readonly property bool ready: loader.status === Loader.Ready
  property alias api: api
  property bool fill: false   // panel host: give the plugin item the widget's width and height

  implicitWidth: loader.item?.implicitWidth ?? 0
  implicitHeight: loader.item?.implicitHeight ?? 0

  PluginApi {
    id: api
    pluginId: host.part?.plugin ?? ""
    partName: host.part?.name ?? ""
    panel: host.part?.panel ?? ""
  }
  Loader {
    id: loader
    anchors.fill: parent
    onStatusChanged: if (status === Loader.Error) Plugins.report(host.key, host.part.url)
    onLoaded: if (host.fill && item) {
      item.width = Qt.binding(() => host.width);
      item.height = Qt.binding(() => host.height);
    }
  }
  Component.onCompleted: if (part) loader.setSource(part.url, { api })
}
