pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs
import qs.popups

// Island hanging from the top screen edge: square top, rounded bottom, concave fillets where
// it meets an edge. edge: 0 = free (center), -1 / 1 = flush with the left / right screen edge.
// `panels` holds popups; the open one extends the island downward under a hairline.
Item {
  id: island
  property bool show: true
  property string monitorName: ""   // for plugin elements (api.monitor)
  property int edge: 0
  property int leftPad: 12
  property int rightPad: 12
  property alias spacing: row.spacing
  default property alias content: row.data
  readonly property alias contentRow: row   // InfoBlock reorders its children
  property alias panels: holder.data
  readonly property alias panelHolder: holder   // Bar reparents a moved button's panel here
  // Shared by the elements (bar/Element.qml), whichever island they are placed in.
  property string name: ""          // "left" / "center" / "right"
  property string popup: ""         // Bar.popup, to light up the matching button
  property bool compact: false      // Peek's short form: buttons and indicators hide
  property bool recOnly: false      // right island hidden while recording: REC, clock and power only
  property bool vertical: false     // Edge islands "Vertical" (left / right): elements in their column form
  property bool wallpaperHover: false
  property string hoverPanel: ""    // the panel of the element button under the pointer (Hover open "All panels")
  property var ownParts: ({})       // elements only this island builds (Workspaces, Now playing): name -> Component
  signal panelRequested(string name)   // an element's button: toggle that panel
  signal wallpaperHovered()
  signal trayMenuRequested(var item)
  // Click on the row's empty space (not on a button): edge islands toggle their main panel
  // (left: Overview, right: Control Center). The center island leaves it off.
  signal clicked()
  property bool rowClick: false

  readonly property Item openPanel: {
    for (const p of holder.children) if (p.open) return p;
    return null;
  }
  property int rowHeight: Theme.islandHeight   // toast / OSD / polkit put their whole content in the row
  // A plugin's held panel in place of the row (api.hold with row): the row is hidden, the panel is the island.
  property bool rowHidden: false
  readonly property int rowH: rowHidden && openPanel ? 0 : rowHeight
  property int fillet: 14
  // Edge islands "Vertical": the open panel sits beside the column (left of the right island's,
  // right of the left island's), not under it.
  property bool panelBeside: false
  readonly property bool side: panelBeside && openPanel !== null
  // Audio wave (Visualizer.vals, 0..1): with 2+ values and no open panel (or a resting one) the bottom edge ripples
  // downward by up to waveAmp px; the ends are pinned by a sine envelope so the corners stay put.
  property var wave: []
  property real waveAmp: 5
  readonly property bool waving: wave.length > 1 && (!openPanel || openPanel["resting"] === true) && edge === 0
  readonly property real rowWidth: rowH ? row.implicitWidth + leftPad + rightPad : 0
  property real minWidth: 0   // Center island width "1/3 screen"; the row stays centered

  // `side` can update after openPanel goes null, so each branch reads openPanel through a guard.
  readonly property real panelW: openPanel ? openPanel.width : 0
  // Pin of the open panel (Bar.pin, -1 = none shown: a plugin's resting panel, or no panel): a 24px strip
  // above the panel holds the PinButton at its right end, so it never lands on a panel's own header.
  property int pin: -1
  signal pinClicked()
  property bool hoverOpen: false   // the open panel's hover open (Config.hoverOn), shown left of the pin
  signal hoverClicked()
  readonly property int pinH: pin >= 0 && openPanel !== null && openPanel["resting"] !== true ? 24 : 0
  readonly property real panelH: openPanel ? openPanel.implicitHeight + pinH : 0
  // The width the island is heading for (`width` animates towards it): Bar compares these to tell
  // whether an open panel covers another island, so nothing flickers while a panel grows.
  readonly property real targetWidth: Math.ceil(side ? rowWidth + panelW + 1 : Math.max(rowWidth, panelW, minWidth))   // whole px: a fractional width left the fillet half over the outline
  width: targetWidth
  height: side ? Math.max(rowH, panelH) : rowH + (openPanel ? panelH + (rowH ? 1 : 0) : 0)
  Behavior on width { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }
  Behavior on height { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }

  y: show ? 0 : -height - fillet - 2
  opacity: show ? 1 : 0
  Behavior on y { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }
  Behavior on opacity { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }

  function wavePath() {
    const W = width, H = height, N = wave.length, r = Math.min(Theme.islandRadius, H / 2);
    const x0 = r, st = (W - 2 * r) / (N - 1);
    const p = wave.map((v, i) => [x0 + i * st, H + v * waveAmp * Math.sin(Math.PI * i / (N - 1))]);
    let d = `M 0 -2 L 0 ${H - r} Q 0 ${H} ${x0} ${H}`;
    for (let i = 1; i < N; i++)
      d += ` Q ${p[i - 1][0]} ${p[i - 1][1]} ${(p[i - 1][0] + p[i][0]) / 2} ${(p[i - 1][1] + p[i][1]) / 2}`;
    return d + ` L ${p[N - 1][0]} ${p[N - 1][1]} Q ${W} ${H} ${W} ${H - r} L ${W} -2 Z`;
  }

  // The surface pieces overlap by 1px to hide outlines at their joins. Drawn translucent, each
  // overlap doubled the alpha into a bright seam at the fillets, so they are painted opaque in one
  // layer and the surface alpha is applied to the layer as a whole.
  readonly property color solid: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 1)
  Item {
    x: -island.fillet
    width: island.width + 2 * island.fillet
    height: island.height + Math.max(island.fillet, island.waveAmp) + 2
    opacity: Theme.surface.a
    layer.enabled: true
    Item {
      x: island.fillet
        // Top edge (and the flush side) pushed off-screen so only the free corners are rounded.
        Rectangle {
          visible: !island.waving
          readonly property int r: Theme.islandRadius + (island.openPanel ? 4 : 0)
          x: island.edge === -1 ? -r : 0
          y: -r
          width: island.width + (island.edge !== 0 ? r : 0)
          height: island.height + r
          radius: r
          color: island.solid
          border.color: Theme.outline
          border.width: 1
        }

        // Waving: the same surface drawn as one path whose bottom edge follows `wave`.
        Shape {
          visible: island.waving
          preferredRendererType: Shape.CurveRenderer
          ShapePath {
            fillColor: island.solid
            strokeColor: Theme.outline
            strokeWidth: 1
            PathSvg { path: island.waving ? island.wavePath() : "" }
          }
        }

        // Concave corner: a 14px box minus a quarter circle, drawn as a thick ring clipped to the box.
        // mirror false: circle centered at the box's bottom-left, so the fill hugs the top-right corner.
        component Fillet: Item {
          property bool mirror: false
          width: island.fillet
          height: island.fillet
          clip: true
          Rectangle {
            readonly property int f: island.fillet
            readonly property int b: island.fillet   // > f*(sqrt2-1), so the ring covers the whole box
            x: (parent.mirror ? f : 0) - (f + b)
            y: f - (f + b)
            width: 2 * (f + b)
            height: width
            radius: f + b
            color: "transparent"
            border.width: b
            border.color: island.solid
          }
        }
        // Each overlaps the island by 1px to hide its outline where the two surfaces join.
        Fillet { visible: island.edge !== -1; x: 1 - width }                          // top, left of the island
        Fillet { visible: island.edge !== 1; x: island.width - 1; mirror: true }       // top, right of the island
        Fillet { visible: island.edge === -1; y: island.height - 1; mirror: true }     // below, along the left edge
        // At a fractional scale (1.25) the clip box above starts half a pixel into the layer and its first
        // column, the screen's left edge, came out empty: a 1px gap under the island. A copy 1px to the left
        // (its own lost column is off-screen) fills that column along the curve, and adds nothing at scale 1.
        Fillet { visible: island.edge === -1; x: -1; y: island.height - 1; mirror: true }
        Fillet { visible: island.edge === 1; x: island.width - width; y: island.height - 1 }
    }
  }

  // Clicks on the island's own surface never fall through to what is behind it (the outside-click
  // layer, Settings' dim): empty space in an open panel does nothing. Below the row and the panels.
  // allow-raw: swallows clicks on the island surface
  MouseArea { z: -2; anchors.fill: parent }
  // The row strip (above the panel's hairline, or the column when the panel opens beside it).
  // allow-raw: row strip: empty space opens the island's panel
  MouseArea {
    z: -1
    enabled: island.rowClick
    x: island.side && island.edge !== -1 ? island.width - island.rowWidth : 0
    width: island.side ? island.rowWidth : island.width
    height: island.rowH
    cursorShape: Qt.PointingHandCursor
    onClicked: island.clicked()
  }

  Row {
    id: row
    visible: island.rowH > 0
    height: island.rowHeight
    x: island.edge === 1 ? island.width - island.rightPad - implicitWidth
     : island.edge === -1 ? island.leftPad
     : Math.round((island.width - island.rowWidth) / 2) + island.leftPad
    spacing: 8
  }

  Rectangle {
    visible: island.openPanel !== null && island.rowH > 0
    x: !island.side ? 0 : island.edge === -1 ? island.rowWidth : island.width - island.rowWidth - 1
    y: island.side ? 0 : island.rowH
    width: island.side ? 1 : island.width
    height: island.side ? island.height : 1
    color: Theme.outline
  }
  Item {
    id: holder
    x: island.side && island.edge === -1 ? island.rowWidth + 1 : 0
    y: (island.side ? 0 : island.rowH ? island.rowH + 1 : 0) + island.pinH
    width: island.side ? island.width - island.rowWidth - 1 : island.width
    height: island.height - y
    clip: true
  }
  PinButton {
    visible: island.pinH > 0
    level: Math.max(0, island.pin)
    x: holder.x + holder.width - width - 8
    y: holder.y - island.pinH + 4
    onClicked: island.pinClicked()
  }
  HoverButton {
    visible: island.pinH > 0
    on: island.hoverOpen
    x: holder.x + holder.width - 2 * width - 12
    y: holder.y - island.pinH + 4
    onClicked: island.hoverClicked()
  }
}
