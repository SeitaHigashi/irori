pragma ComponentBehavior: Bound
import QtQuick
import qs.bar
import qs.services

// Picks the host for one desktop widget: a builtin / plugin panel goes through WidgetPanel, while a
// standalone plugin `widget` item gets the frameless-capable PluginWidget host.
Item {
  id: root
  required property string name
  required property string monitorName
  property bool live: true
  property int cols: 0
  property int rows: 0
  signal settingsRequested()

  readonly property bool pluginWidget: PanelCatalog.isWidget(root.name)
  readonly property bool ready: root.pluginWidget ? (widgetLoader.item?.ready ?? false) : (panelLoader.item?.ready ?? false)
  implicitWidth: root.pluginWidget ? (widgetLoader.item?.implicitWidth ?? 0) : (panelLoader.item?.implicitWidth ?? 0)
  implicitHeight: root.pluginWidget ? (widgetLoader.item?.implicitHeight ?? 0) : (panelLoader.item?.implicitHeight ?? 0)
  width: implicitWidth
  height: implicitHeight

  Loader {
    id: panelLoader
    anchors.fill: parent
    active: !root.pluginWidget
    sourceComponent: panelComp
  }
  Loader {
    id: widgetLoader
    anchors.fill: parent
    active: root.pluginWidget
    sourceComponent: widgetComp
  }
  Component {
    id: panelComp
    WidgetPanel {
      name: root.name
      monitorName: root.monitorName
      cols: root.cols
      rows: root.rows
      live: root.live
      onSettingsRequested: root.settingsRequested()
    }
  }
  Component {
    id: widgetComp
    PluginWidget {
      name: root.name
      monitorName: root.monitorName
      cols: root.cols
      rows: root.rows
      live: root.live
    }
  }
}
