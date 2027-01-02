pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.state

// One plugin `widget` item hosted as a desktop widget (bar/Widgets.qml): standalone, with no panel or
// island opener. The host is transparent by default only with `frameless: true`; otherwise it draws the
// same card as a panel widget. The item gets its declared grid box, or its content size with `autoSize`.
Item {
  id: root
  required property string name
  required property string monitorName
  property bool live: true
  property int cols: 0   // grid size from the host (0 = the item's default size)
  property int rows: 0

  readonly property var partInfo: Plugins.part(root.name)
  readonly property string pluginId: root.partInfo?.plugin ?? ""
  readonly property bool frameless: root.partInfo?.frameless === true
  readonly property bool autoSize: root.partInfo?.autoSize === true
  readonly property var panelSize: PanelSizes.of(root.name)
  readonly property int gridCols: root.cols > 0 ? root.cols : root.panelSize.cols
  readonly property int gridRows: root.rows > 0 ? root.rows : root.panelSize.rows
  readonly property int pad: root.frameless ? 0 : Theme.panelPad
  readonly property var pluginPart: pluginHost.item?.item ?? null
  readonly property real rawContentW: root.pad * 2 + (root.pluginPart?.implicitWidth || root.pluginPart?.width || 0)
  readonly property real rawContentH: root.pad * 2 + (root.pluginPart?.implicitHeight || root.pluginPart?.height || 0)
  readonly property real contentW: Math.round(Math.max(root.frameless ? 0 : 260, Math.min(560, root.rawContentW)))
  readonly property real contentH: Math.round(root.rawContentH)
  readonly property bool ready: pluginHost.status === Loader.Ready && (pluginHost.item?.ready ?? false)

  implicitWidth: root.live ? (root.autoSize ? root.contentW : Theme.widgetW(root.gridCols)) : 0
  implicitHeight: root.live ? (root.autoSize ? root.contentH : Theme.widgetH(root.gridRows)) : 0
  width: implicitWidth
  height: implicitHeight

  Rectangle {
    visible: !root.frameless
    anchors.fill: parent
    radius: Theme.radiusLg
    color: Theme.panel
    border.color: Theme.outline
    border.width: 1
  }

  Item {
    id: body
    x: root.pad
    y: root.pad
    width: Math.max(0, root.width - 2 * root.pad)
    height: root.autoSize ? Math.max(0, root.contentH - 2 * root.pad) : Math.max(0, root.height - 2 * root.pad)
    Loader {
      id: pluginHost
      width: body.width
      height: root.autoSize ? implicitHeight : body.height
      active: root.live
      sourceComponent: pluginComp
      onStatusChanged: if (status === Loader.Error && root.pluginId) Plugins.report(root.name, root.partInfo?.url ?? "")
    }
  }
  Component {
    id: pluginComp
    PluginPart {
      key: root.name
      width: pluginHost.width
      height: root.autoSize ? implicitHeight : pluginHost.height
      fill: !root.autoSize
      api.island: "desktop"
      api.monitor: root.monitorName
      api.active: root.live
    }
  }
}
