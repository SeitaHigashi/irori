pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.bar

// Segmented control: equal-width options on a tinted track, the selected one raised.
Rectangle {
  id: root
  property var options: []
  property string value: ""
  property var enabledFor: name => true
  signal picked(string name)

  width: parent?.width ?? 0
  height: 36
  radius: 9
  color: Qt.rgba(0, 0, 0, 0.05)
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
        height: 30
        radius: 7
        opacity: avail ? 1 : 0.4
        color: on ? "white" : "transparent"
        border.color: on ? Qt.rgba(0, 0, 0, 0.12) : "transparent"
        Label { anchors.centerIn: parent; text: parent.modelData; font.pixelSize: 12; font.weight: Font.Medium; color: parent.on ? Theme.fg : Qt.rgba(0, 0, 0, 0.6) }
        MouseArea { anchors.fill: parent; enabled: parent.avail; cursorShape: Qt.PointingHandCursor; onClicked: root.picked(parent.modelData) }
      }
    }
  }
}
