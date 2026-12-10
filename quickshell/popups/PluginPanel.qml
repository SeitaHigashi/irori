pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.bar

// A plugin's panel in an island (Bar adds one per plugin panel). Its QML is created when the
// panel opens and destroyed once it has faded out, so a closed plugin panel costs nothing.
// Width: the plugin's implicitWidth (or width), kept to 260–560px. `keys` panels get the keyboard and
// close on Esc; the plugin closes it with api.closePanel().
Popup {
  id: root
  required property string key
  required property string monitorName
  signal closeRequested()
  readonly property var part: Plugins.part(key)

  width: Math.round(Math.max(260, Math.min(560, (host.item?.item?.implicitWidth || host.item?.item?.width || 0) + 2 * pad)))
  onOpenChanged: if (open && part?.keys) keys.forceActiveFocus()
  Item { id: keys; width: 0; height: 0; Keys.onEscapePressed: root.closeRequested() }

  Loader {
    id: host
    width: parent.width
    active: root.open || root.opacity > 0
    sourceComponent: PluginPart {
      key: root.key
      width: host.width
      api.island: root.part?.island ?? ""
      api.monitor: root.monitorName
      api.active: root.open
    }
  }
}
