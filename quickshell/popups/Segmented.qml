pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.bar

// Segmented control: equal-width options on a tinted track, the selected one raised; options that
// `enabledFor` refuses are dimmed and can't be picked.
Rectangle {
  id: root
  property var options: []
  property string value: ""
  property var enabledFor: name => true
  property int fontSize: Theme.textMd
  signal picked(string name)

  width: parent?.width ?? 0
  height: 36
  radius: 9
  color: Theme.ink(0.05)
  Row {
    x: 3; y: 3
    spacing: 4
    Repeater {
      model: root.options
      Rectangle {
        required property string modelData
        readonly property bool on: root.value === modelData
        readonly property bool avail: root.enabledFor(modelData)
        width: (root.width - 6 - 4 * (root.options.length - 1)) / root.options.length
        height: root.height - 6
        radius: 7
        opacity: avail ? 1 : 0.4
        color: on ? Theme.card : "transparent"
        border.color: on ? Theme.ink(0.12) : "transparent"
        Label { anchors.centerIn: parent; text: parent.modelData; font.pixelSize: root.fontSize; font.weight: Font.Medium; color: parent.on ? Theme.fg : Theme.ink(0.6) }
        MouseArea { anchors.fill: parent; enabled: parent.avail; cursorShape: Qt.PointingHandCursor; onClicked: root.picked(parent.modelData) }
      }
    }
  }
}
