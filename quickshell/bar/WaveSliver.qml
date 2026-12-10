import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// Hidden bar + playing: a 288×3 sliver of the center island keeps waving at the top center.
// It is its own small click-through window: inside the full-width bar window every cava frame
// redrew (and the compositor re-blurred) the whole 560px-tall surface.
PanelWindow {
  id: win
  property bool want: false   // Bar.sliver
  property real minWidth: 0   // Bar.centerMin

  anchors.top: true   // only top: the layer surface is centered horizontally
  implicitWidth: island.width + 2 * island.fillet + 2
  implicitHeight: island.rowHeight + island.waveAmp + island.fillet + 4
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: "qs-bar"   // same blur rule as the islands
  WlrLayershell.layer: WlrLayer.Overlay
  mask: Region {}
  // Stays mapped until the slide-up has faded out.
  visible: island.show || island.opacity > 0

  Island {
    id: island
    x: Math.round((win.width - width) / 2)
    leftPad: 144
    rightPad: 144
    minWidth: win.minWidth
    rowHeight: 3
    fillet: 4
    waveAmp: 8
    wave: Visualizer.vals
    show: win.want && Visualizer.vals.length > 1
  }
}
