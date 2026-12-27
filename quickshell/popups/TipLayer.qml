import QtQuick
import QtQuick.Window
import qs
import qs.bar
import qs.services

// The window's tooltip, loaded only while showing: 4px below its button, above when there is no room,
// pushed in from the screen edges. Takes no clicks.
Loader {
  id: root
  anchors.fill: parent
  z: 1001
  active: Tip.shown && !!Tip.item && Tip.item.visible && Tip.item.Window.window === root.Window.window
  sourceComponent: Item {
    Rectangle {
      readonly property Item at: Tip.item
      readonly property point p: at ? at.mapToItem(parent, at.width / 2, 0) : Qt.point(0, 0)
      readonly property real below: p.y + (at?.height ?? 0) + 4
      x: Math.round(Math.max(4, Math.min(parent.width - width - 4, p.x - width / 2)))
      y: Math.round(below + height > parent.height ? p.y - height - 4 : below)
      width: label.implicitWidth + 16
      height: 24
      radius: Theme.radiusSm
      color: Theme.fg
      Label { id: label; anchors.centerIn: parent; text: Tip.text; font.pixelSize: Theme.textSm; color: Theme.card }
      NumberAnimation on opacity { from: 0; to: 1; duration: Theme.motionFast; easing.type: Easing.OutCubic }
    }
  }
}
