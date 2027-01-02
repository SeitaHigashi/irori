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
// that stands in for the row); `frameless: true` acts like flush for a transparent form. A special display can opt out of the grid with `"autoSize": true` in
// plugin.json: it sizes to its own content (implicitWidth, 260–560px or up to 60% of the screen while held,
// and implicitHeight, as the lyrics strip has always done). Otherwise the panel keeps its grid size, even
// when held by api.hold.
Popup {
  id: root
  required property string key
  required property string monitorName
  signal closeRequested()
  readonly property var part: Plugins.part(key)

  readonly property bool busy: host.item?.api?.busy ?? false
  readonly property bool frameless: root.part?.frameless === true
  readonly property bool flush: host.item?.item?.flush === true || root.frameless
  readonly property bool undoing: !!Undo.plugins[root.part?.plugin]?.pending
  // Only an explicit exception ("autoSize": true in plugin.json) takes its own content size, not the grid.
  readonly property bool contentSized: root.part?.autoSize === true
  readonly property real contentWidth: Math.round(Math.max(root.flush ? 0 : 260, Math.min(
    root.resting ? Math.max(560, Screen.width * 0.6) : 560,
    (host.item?.item?.implicitWidth || host.item?.item?.width || 0) + 2 * root.pad)))
  pad: root.flush ? 0 : Theme.panelPad
  sizeCols: part?.cols || 1
  sizeRows: part?.rows || 4
  width: root.contentSized ? root.contentWidth : Theme.widgetW(root.sizeCols)
  height: root.contentSized ? root.implicitHeight : Theme.widgetH(root.sizeRows)
  onOpenChanged: if (open && part?.keys) keys.forceActiveFocus()
  // Esc closes every plugin panel: keys the plugin's focused item leaves unaccepted end up here.
  Keys.onEscapePressed: root.closeRequested()
  Item { id: keys; width: 0; height: 0 }

  Loader {
    id: host
    width: parent.width
    height: root.contentSized ? implicitHeight
      : Math.max(0, root.height - 2 * root.pad - (root.undoing ? 40 + root.spacing : 0))
    active: root.open || root.opacity > 0
    sourceComponent: PluginPart {
      key: root.key
      width: host.width
      height: root.contentSized ? implicitHeight : host.height
      fill: !root.contentSized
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
