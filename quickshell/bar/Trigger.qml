import QtQuick
import Quickshell
import Quickshell.Wayland
import qs

// Invisible strip along a screen edge; hovering it shows the bar. edge "top" (always) or
// "left" / "right" (full height, Edge islands: Vertical only: reveals that side's island).
PanelWindow {
  property string edge: "top"
  readonly property bool side: edge !== "top"
  readonly property alias hovered: hover.hovered
  readonly property real hoverX: hover.point.position.x   // picks the third under Reveal: Per island

  anchors { top: true; bottom: side; left: edge !== "right"; right: edge !== "left" }
  implicitHeight: Theme.triggerHeight
  implicitWidth: Theme.triggerHeight
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: "qs-trigger"
  WlrLayershell.layer: WlrLayer.Overlay   // above fullscreen windows, so hover still works there

  Item {
    anchors.fill: parent
    HoverHandler { id: hover }
  }
}
