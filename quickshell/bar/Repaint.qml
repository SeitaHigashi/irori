import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// A transparent, click-through surface over the whole screen, mapped only while Controls.repaint is
// up (a Night Light toggle). Mapping and unmapping it damage the whole output, so a color matrix
// change shows at once even on panels that only refresh damaged areas. Nothing is drawn.
PanelWindow {
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: "irori-repaint"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  mask: Region {}
  visible: Controls.repaint
}
