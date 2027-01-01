pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.services
import qs.state

// Right: the elements placed on it (Settings > Islands; bar/Element.qml; default: REC, the privacy
// dot, tray, IME, network, bluetooth, volume, battery, clock, bell, then power).
// Click on the island's empty space toggles its row panel (default: Control Center); buttons open their panels.
// While recording the island holding REC stays up; with the bar hidden it shows only its REC, clock
// and power. No Stop there: reaching for it hovers the island, which expands it and swaps in the REC
// chip; stopping is "Stop and save" in the REC panel.
// Edge islands "Vertical": the same items in one column, reversed so the bottom item stays at the
// corner, values under their icons, and the panels open to the left of the column.
Island {
  id: root

  name: "right"
  vertical: Config.s.edgeLayout === "Vertical"
  edge: 1
  leftPad: vertical ? 4 : Capture.recording && Config.placeOf("REC") === "right" && !recOnly ? 4 : 14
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

    // One Loader per element, in the user's order, reversed in the column.
    // A new order rebuilds the Loaders; nothing is reparented.
    Repeater {
      model: root.vertical ? Config.ordered("right").slice().reverse() : Config.ordered("right")
      Element {
        required property string modelData
        name: modelData
        island: root
      }
    }
  }
}