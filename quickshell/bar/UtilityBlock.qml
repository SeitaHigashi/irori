pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.services
import qs.state

// Right: REC first, the elements placed here in the user's order (Settings > Islands; bar/Element.qml;
// default: privacy dot, tray, IME, network, bluetooth, volume, battery, clock, bell), power last.
// Click on the island's empty space toggles its row panel (default: Control Center); buttons open their panels.
// While recording the island stays up; with the bar hidden it shows only REC, the clock and power.
// No Stop there: reaching for it hovers the island, which expands it and swaps in the REC chip;
// stopping is "Stop and save" in the REC panel.
// Edge islands "Vertical": the same items in one column, reversed so power stays at the corner,
// values under their icons, and the panels open to the left of the column.
Island {
  id: root

  name: "right"
  vertical: Config.s.edgeLayout === "Vertical"
  edge: 1
  leftPad: vertical ? 4 : Capture.recording && !recOnly ? 4 : 14
  rightPad: vertical ? 4 : 3
  rowHeight: vertical ? grid.implicitHeight : Theme.islandHeight
  panelBeside: vertical
  rowClick: Panels.resolvedRow("right") !== ""   // empty space in the row: right island's row panel

  Grid {
    id: grid
    anchors.verticalCenter: parent.verticalCenter
    columns: root.vertical ? 1 : 99
    width: root.vertical ? 40 : implicitWidth
    topPadding: root.vertical ? 6 : 0
    bottomPadding: root.vertical ? 6 : 0
    spacing: root.vertical ? 10 : 14
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter

    // One Loader per element, in the user's order (REC first, power last), reversed in the column.
    // A new order rebuilds the Loaders; nothing is reparented.
    Repeater {
      model: root.vertical ? root.slots.slice().reverse() : root.slots
      Element {
        required property string modelData
        name: modelData
        island: root
      }
    }
  }

  readonly property var slots: ["REC"].concat(Config.ordered("right"), ["Power"])
}
