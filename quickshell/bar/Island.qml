pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import QtQuick.Window
import qs
import qs.popups

// Island hanging from the top screen edge: square top, rounded bottom, concave fillets where
// it meets an edge. edge: 0 = free (center), -1 / 1 = flush with the left / right screen edge.
// `panels` holds popups; the open one extends the island downward under a hairline.
Item {
  id: island
  property bool show: true
  property string monitorName: ""   // for plugin elements (api.monitor)
  property var monitor: null       // HyprlandMonitor of this bar (Workspaces, prevWs)
  property int prevWs: 0           // Peek's prev workspace (Workspaces compact form)
  property int edge: 0
  property int leftPad: 12
  property int rightPad: 12
  property alias spacing: row.spacing
  default property alias content: row.data
  readonly property alias contentRow: row   // the elements' row
  property alias panels: holder.data
  readonly property alias panelHolder: holder   // Bar reparents a moved button's panel here
  // Shared by the elements (bar/Element.qml), whichever island they are placed in.
  property string name: ""          // "left" / "center" / "right"
  property string popup: ""         // Bar.popup, to light up the matching button
  property bool compact: false      // Peek's short form: buttons and indicators hide
  property bool recOnly: false      // while recording with the bar hidden: REC, Clock, Power only
  property bool vertical: false     // Edge islands "Vertical" (left / right): elements in their column form
  property string hoverPanel: ""    // the panel of the element button under the pointer (Hover open "All panels")
  signal panelRequested(string name)   // an element's button: toggle that panel
  signal trayMenuRequested(var item)
  signal windowMenuRequested(string address)
  // Click on the row's empty space (not on a button): edge islands toggle their main panel
  // (left: Overview, right: Control Center). The center island leaves it off.
  signal clicked()
  property bool rowClick: false
  signal menuRequested(point at)   // right click on the row's empty space (window coordinates)
  signal wheeled(int steps)        // one per wheel notch over the row; down is positive

  readonly property Item openPanel: {
    for (const p of holder.children) if (p.open) return p;
    return null;
  }
  property int rowHeight: Theme.islandHeight   // toast / OSD / polkit put their whole content in the row
  // A plugin's held panel in place of the row (api.hold with row): the row is hidden, the panel is the island.
  property bool rowHidden: false
  readonly property int rowH: rowHidden && openPanel ? 0 : rowHeight
  property bool solidSurface: openPanel !== null   // Theme.panelAlpha; toast and dialogs set it
  property real alpha: solidSurface ? Theme.panelAlpha : Theme.surface.a
  Behavior on alpha { NumberAnimation { duration: Theme.motionSlow; easing.type: Easing.OutCubic } }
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
  property bool hoverOpen: false   // the open panel's hover open (Bar.hoverOn), shown left of the pin
  signal hoverClicked()
  property bool canExpand: false   // the open panel's plugin has a bottom island for it (plugin.json "sheet")
  signal expandClicked()
  readonly property int pinH: pin >= 0 && openPanel !== null && openPanel["resting"] !== true ? 24 : 0
  // Panel taller than the screen (design doc: panels taller than the screen): the body stops at the usable height
  // (monitor height - the body's top - 16px) and scrolls; the row and the pin strip stay. A panel with a
  // `fitHeight` property (Settings) is given that height and shrinks itself instead of scrolling as a whole.
  readonly property real bodyTop: (side ? 0 : rowH ? rowH + 1 : 0) + pinH
  readonly property real bodyMax: Screen.height > 0 ? Math.max(120, Screen.height - bodyTop - 16) : 100000
  readonly property real panelH: openPanel ? Math.min(openPanel.height, bodyMax) + pinH : 0
  Binding {
    target: island.openPanel; property: "fitHeight"; value: island.bodyMax
    when: island.openPanel !== null && island.openPanel["fitHeight"] !== undefined
  }
  // The width the island is heading for (`width` animates towards it): Bar compares these to tell
  // whether an open panel covers another island, so nothing flickers while a panel grows.
  readonly property real targetWidth: Math.ceil(side ? rowWidth + panelW + 1 : Math.max(rowWidth, panelW, minWidth))   // whole px: a fractional width left the fillet half over the outline
  width: targetWidth
  height: side ? Math.max(rowH, panelH) : rowH + (openPanel ? panelH + (rowH ? 1 : 0) : 0)
  Behavior on width { NumberAnimation { duration: Theme.motionSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.moveCurve } }
  Behavior on height { NumberAnimation { duration: Theme.motionSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.moveCurve } }

  y: show ? 0 : -height - fillet - 2
  opacity: show ? 1 : 0
  Behavior on y { NumberAnimation { duration: Theme.motionSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.moveCurve } }
  Behavior on opacity { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }

  // Scrolls an item of an overflowing panel into view (keyboard focus, the Tab ring).
  function reveal(it) {
    if (!it || !scroller.over) return;
    for (let p = it; p; p = p.parent) if (p === holder) {
      const r = it.mapToItem(holder, 0, 0);
      const view = Math.max(scroller.height, bodyMax - Theme.islandRadius - 4);   // full size: the island may still be growing
      if (r.y < scroller.contentY) scroller.contentY = Math.max(0, r.y - 8);
      else if (r.y + it.height > scroller.contentY + view)
        scroller.contentY = Math.min(scroller.contentHeight - view, r.y + it.height - view + 8);
      return;
    }
  }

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
    opacity: island.alpha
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

        // Each overlaps the island by 1px to hide its outline where the two surfaces join.
        Fillet { color: island.solid; size: island.fillet; visible: island.edge !== -1; x: 1 - width }                          // top, left of the island
        Fillet { color: island.solid; size: island.fillet; visible: island.edge !== 1; x: island.width - 1; mirror: true }       // top, right of the island
        Fillet { color: island.solid; size: island.fillet; visible: island.edge === -1; y: island.height - 1; mirror: true }     // below, along the left edge
        // At a fractional scale (1.25) the clip box above starts half a pixel into the layer and its first
        // column, the screen's left edge, came out empty: a 1px gap under the island. A copy 1px to the left
        // (its own lost column is off-screen) fills that column along the curve, and adds nothing at scale 1.
        Fillet { color: island.solid; size: island.fillet; visible: island.edge === -1; x: -1; y: island.height - 1; mirror: true }
        Fillet { color: island.solid; size: island.fillet; visible: island.edge === 1; x: island.width - width; y: island.height - 1 }
    }
  }

  // Clicks on the island's own surface never fall through to what is behind it (the outside-click
  // layer, Settings' dim): empty space in an open panel does nothing. Below the row and the panels.
  // allow-raw: swallows clicks on the island surface
  MouseArea { z: -2; anchors.fill: parent }
  // The row strip (above the panel's hairline, or the column when the panel opens beside it).
  // allow-raw: row strip: empty space opens the island's panel, right click the menu, wheel switches workspace
  MouseArea {
    z: -1
    acceptedButtons: (island.rowClick ? Qt.LeftButton : Qt.NoButton) | Qt.RightButton
    property int turned: 0   // touchpads send small steps: collected into notches
    x: island.side && island.edge !== -1 ? island.width - island.rowWidth : 0
    width: island.side ? island.rowWidth : island.width
    height: island.rowH
    cursorShape: island.rowClick ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: mouse => {
      if (mouse.button === Qt.RightButton) island.menuRequested(mapToItem(null, mouse.x, mouse.y));
      else island.clicked();
    }
    onWheel: wheel => {
      turned -= wheel.angleDelta.y;
      const n = Math.trunc(turned / 120);
      if (!n) return;
      turned -= n * 120;
      island.wheeled(n);
    }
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
  Flickable {
    id: scroller
    x: island.side && island.edge === -1 ? island.rowWidth + 1 : 0
    y: island.bodyTop
    width: island.side ? island.width - island.rowWidth - 1 : island.width
    // Overflowing: stop above the rounded bottom so the fade and the content never cover the corners / outline.
    height: island.height - y - (over ? Theme.islandRadius + 4 : 0)
    clip: true
    contentWidth: width
    contentHeight: holder.height
    boundsBehavior: Flickable.StopAtBounds
    readonly property bool over: island.openPanel !== null && island.openPanel.height > island.bodyMax + 0.5
    layer.enabled: over
    layer.effect: MultiEffect {
      maskEnabled: true
      maskSource: fadeMask
      maskThresholdMin: 0.5   // with spread 1 the ramp is smoothstep(0, 1, mask alpha); 0 left it a hard cut
      maskSpreadAtMin: 1
    }
    interactive: over
    readonly property bool atTop: contentY <= 0.5
    readonly property bool atEnd: contentY >= contentHeight - height - 0.5
    Connections {
      target: island
      function onOpenPanelChanged() { scroller.contentY = 0; }
    }
    Item {
      id: holder
      readonly property int edge: island.edge   // Bar.alignX
      width: scroller.width
      height: island.openPanel ? Math.max(island.openPanel.height, scroller.height) : scroller.height
    }
    // Keyboard focus moved inside the panel to an item out of view: scroll it in.
    Connections {
      target: scroller.Window.window
      enabled: scroller.over
      function onActiveFocusItemChanged() { island.reveal(scroller.Window.activeFocusItem); }
    }
  }
  // Overflow cues: the content itself fades out over 16px on the side with more of it (an alpha mask on the
  // scroll area, layered only while it overflows), and a 3px bar while scrolling or hovered (gone after 1s).
  Item {
    id: fadeMask
    visible: false
    layer.enabled: scroller.over
    width: scroller.width; height: scroller.height
    readonly property real t: 16 / Math.max(32, height)
    Rectangle {
      anchors.fill: parent
      gradient: Gradient {
        GradientStop { position: 0; color: Qt.rgba(0, 0, 0, scroller.atTop ? 1 : 0) }
        GradientStop { position: fadeMask.t; color: "black" }
        GradientStop { position: 1 - fadeMask.t; color: "black" }
        GradientStop { position: 1; color: Qt.rgba(0, 0, 0, scroller.atEnd ? 1 : 0) }
      }
    }
  }
  HoverHandler { id: scrollHover; enabled: scroller.over }
  Timer { id: barHide; interval: 1000 }
  Rectangle {
    readonly property bool active: scroller.moving || scrollHover.hovered
    onActiveChanged: if (!active) barHide.restart()
    visible: scroller.over
    opacity: active || barHide.running ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.animMs } }
    width: 3; radius: 1.5
    color: Theme.ink(0.35)
    x: scroller.x + scroller.width - 5
    height: Math.max(24, scroller.height * scroller.height / Math.max(1, scroller.contentHeight))
    y: scroller.y + (scroller.height - height) * (scroller.contentY / Math.max(1, scroller.contentHeight - scroller.height))
  }
  PinButton {
    visible: island.pinH > 0
    level: Math.max(0, island.pin)
    x: scroller.x + scroller.width - width - 8
    y: scroller.y - island.pinH + 4
    onClicked: island.pinClicked()
  }
  HoverButton {
    visible: island.pinH > 0
    on: island.hoverOpen
    x: scroller.x + scroller.width - 2 * width - 12
    y: scroller.y - island.pinH + 4
    onClicked: island.hoverClicked()
  }
  IconButton {
    visible: island.pinH > 0 && island.canExpand
    flat: true
    size: 22
    tip: "Expand"
    code: 0xF0616   // arrow-expand
    x: scroller.x + scroller.width - 3 * width - 16
    y: scroller.y - island.pinH + 4
    onClicked: island.expandClicked()
  }
}
