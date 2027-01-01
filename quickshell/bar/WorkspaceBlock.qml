pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.state

// Left: the elements placed on it (Settings > Islands; bar/Element.qml), default the workspace
// dots, window list and monitor name. Edge islands "Vertical" stacks them in one column hanging
// from the top-left corner (the island shape is unchanged) and opens its panels to the right of
// the column.
Island {
  id: root

  name: "left"
  vertical: Config.s.edgeLayout === "Vertical"
  panelBeside: vertical
  edge: -1
  rowClick: Panels.resolvedRow("left") !== ""   // empty space in the row: left island's row panel, like the active dot
  leftPad: vertical ? 9 : 12
  rightPad: vertical ? 9 : 12
  rowHeight: vertical ? grid.implicitHeight : Theme.islandHeight

  // Grid, not Row / Column: one element set for both directions (children carry no anchors).
  Grid {
    id: grid
    anchors.verticalCenter: parent.verticalCenter
    columns: root.vertical ? 1 : 99
    topPadding: root.vertical ? 7 : 0
    bottomPadding: root.vertical ? 10 : 0
    spacing: 6
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter

    // The elements placed here in the user's order (Settings > Islands), one Loader each (a new order
    // rebuilds them).
    Repeater {
      model: Config.ordered("left")
      Element {
        required property string modelData
        name: modelData
        island: root
      }
    }
  }
}