import QtQuick
import Quickshell
import Quickshell.Wayland
import qs

// Invisible strip along the top edge; hovering it shows the bar.
PanelWindow {
  readonly property alias hovered: hover.hovered
  readonly property real hoverX: hover.point.position.x   // picks the third under Reveal: Per island

  anchors { top: true; left: true; right: true }
  implicitHeight: Theme.triggerHeight
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: "qs-trigger"
  WlrLayershell.layer: WlrLayer.Overlay   // above fullscreen windows, so hover still works there

  Item {
    anchors.fill: parent
    HoverHandler { id: hover }
  }
}
