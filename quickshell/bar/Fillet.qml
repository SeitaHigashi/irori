import QtQuick

// Concave corner where an island meets a screen edge: a box minus a quarter circle, drawn as a thick ring
// clipped to the box. The circle's center is the box's bottom-left corner, so the fill hugs the top-right one;
// `mirror` flips it left-right, `flip` top-bottom.
Item {
  id: root
  property bool mirror: false
  property bool flip: false
  property int size: 14
  property color color
  width: size
  height: size
  clip: true
  Rectangle {
    readonly property int f: root.size
    readonly property int b: root.size   // > f*(sqrt2-1), so the ring covers the whole box
    x: (root.mirror ? f : 0) - (f + b)
    y: (root.flip ? 0 : f) - (f + b)
    width: 2 * (f + b)
    height: width
    radius: f + b
    color: "transparent"
    border.width: b
    border.color: root.color
  }
}
