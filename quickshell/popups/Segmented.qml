pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.bar

// Segmented control: equal-width options on a tinted track, the selected one raised; options that
// `enabledFor` refuses are dimmed and can't be picked; `weak` ones are faint with a dotted underline
// (not recommended, still pickable).
Rectangle {
  id: root
  property var options: []
  property string value: ""
  property var enabledFor: name => true
  property var weak: name => false
  property int fontSize: Theme.textMd
  signal picked(string name)

  width: parent?.width ?? 0
  height: 36
  radius: Theme.radiusMd
  color: Theme.ink(0.05)
  Row {
    x: 3; y: 3
    spacing: 4
    Repeater {
      model: root.options
      Rectangle {
        required property string modelData
        required property int index
        readonly property bool on: root.value === modelData
        readonly property bool avail: root.enabledFor(modelData)
        readonly property bool poor: root.weak(modelData)
        width: (root.width - 6 - 4 * (root.options.length - 1)) / root.options.length
        height: root.height - 6
        radius: Theme.radiusMd - 3
        opacity: avail ? 1 : 0.4
        color: on ? Theme.card : "transparent"
        border.color: on ? Theme.ink(0.12) : "transparent"
        StateLayer { area: hit }
        Label { id: lbl; anchors.centerIn: parent; text: parent.modelData; font.pixelSize: root.fontSize; font.weight: Font.Medium; color: parent.poor ? (parent.on ? Theme.warn : Theme.ink(0.4)) : parent.on ? Theme.fg : Theme.dim(0.6) }
        Row {
          visible: parent.poor
          anchors { horizontalCenter: parent.horizontalCenter; top: lbl.bottom }
          spacing: 2
          Repeater {
            model: 3
            Rectangle { width: 2; height: 1; color: lbl.color }
          }
        }
        MouseArea {
          id: hit
          anchors.fill: parent
          enabled: parent.avail
          cursorShape: Qt.PointingHandCursor
          onClicked: root.picked(parent.modelData)
          // Tab ring ← →: pick the next option.
          function step(d) {
            const o = root.options[parent.index + d];
            if (o === undefined || !root.enabledFor(o)) return false;
            root.picked(o);
            return true;
          }
        }
      }
    }
  }
}
