import QtQuick
import qs
import qs.state

// Panel content that an Island shows below its row while `open` (see Island.panels).
// Every panel is a widget on the shared grid (design doc: panel sizes): `sizeKey` names its default cols × rows
// in PanelSizes; a host (an island, a Dashboard card, later the Background) may override sizeCols/sizeRows or
// bind width/height directly. The content fills that box; content that grows (lists) scrolls inside it.
Item {
  id: root
  property bool open: false
  property bool resting: false   // open only as a plugin's held panel (api.hold): the island keeps its wave
  property string sizeKey: ""    // built-in panel name in PanelSizes ("" = host-sized, e.g. Dashboard, a plugin)
  readonly property var panelSize: sizeKey ? PanelSizes.of(sizeKey) : ({ cols: 0, rows: 0 })
  property int sizeCols: panelSize.cols
  property int sizeRows: panelSize.rows
  property int pad: Theme.panelPad
  default property alias content: col.data
  property alias spacing: col.spacing

  width: sizeCols > 0 ? Theme.widgetW(sizeCols) : 0
  height: sizeRows > 0 ? Theme.widgetH(sizeRows) : implicitHeight
  implicitWidth: width
  implicitHeight: col.implicitHeight + 2 * pad
  visible: open
  opacity: open ? 1 : 0
  Behavior on opacity { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }

  Column {
    id: col
    x: root.pad
    y: root.pad
    width: root.width - 2 * root.pad
    spacing: 10
  }
}
