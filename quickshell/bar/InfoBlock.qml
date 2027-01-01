pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.services
import qs.state

// Center: the elements placed on it (Settings > Islands; bar/Element.qml), default the wallpaper /
// launcher / clipboard / capture / calendar buttons and the media group (title opens the player),
// in the user's order. Always a row, also under Edge islands "Vertical".
Island {
  id: root

  name: "center"
  rowClick: Panels.resolvedRow("center") !== ""   // empty space in the row: center island's row panel
  leftPad: compact ? 14 : 3
  rightPad: compact ? 14 : 6
  spacing: 4   // between elements; separators (Settings > Islands) carry their own 6px either side

  // On screen (until fully faded out): feeds the wave.
  Viewer { target: Visualizer; active: root.opacity > 0 }

  // One Loader per element, in the user's order: a new order rebuilds them, nothing is reparented.
  Repeater {
    model: root.userOrder
    Element {
      required property string modelData
      anchors.verticalCenter: parent?.verticalCenter
      name: modelData
      island: root
    }
  }

  readonly property var userOrder: Config.ordered("center")
}