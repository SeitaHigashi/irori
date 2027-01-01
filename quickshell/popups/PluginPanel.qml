pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import qs
import qs.services
import qs.bar

// A plugin's panel in an island (Bar adds one per plugin panel). Its QML is created when the
// panel opens and destroyed once it has faded out, so a closed plugin panel costs nothing.
// Size: the panel's "size" in plugin.json ("colsxrows", cols 1–3, rows 1–8; default "1x4"); the host gives
// the item the widget's width and height. `keys` panels get the keyboard and close on Esc; the plugin closes
// it with api.closePanel(). A plugin item with `flush: true` gets no padding (it draws its own, e.g. a panel
// that stands in for the row).
Popup {
  id: root
  required property string key
  required property string monitorName
  signal closeRequested()
  readonly property var part: Plugins.part(key)

  readonly property bool busy: host.item?.api?.busy ?? false
  readonly property bool flush: host.item?.item?.flush === true
  readonly property bool undoing: !!Undo.plugins[root.part?.plugin]?.pending
  pad: flush ? 0 : Theme.panelPad
  sizeCols: part?.cols || 1
  sizeRows: part?.rows || 4
  onOpenChanged: if (open && part?.keys) keys.forceActiveFocus()
  // Esc closes every plugin panel: keys the plugin's focused item leaves unaccepted end up here.
  Keys.onEscapePressed: root.closeRequested()
  Item { id: keys; width: 0; height: 0 }

  Loader {
    id: host
    width: parent.width
    height: Math.max(0, root.height - 2 * root.pad - (root.undoing ? 40 + root.spacing : 0))
    active: root.open || root.opacity > 0
    sourceComponent: PluginPart {
      key: root.key
      width: host.width
      height: host.height
      fill: true
      api.island: root.part?.island ?? ""
      api.monitor: root.monitorName
      api.active: root.open
    }
  }
  Repeater {   // api.undo's bar, at the panel's foot
    model: Undo.plugins[root.part?.plugin] ? [Undo.plugins[root.part.plugin]] : []
    UndoBar { required property var modelData; job: modelData; text: modelData.text }
  }
}
