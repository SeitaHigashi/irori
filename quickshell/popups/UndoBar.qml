import QtQuick
import qs
import qs.bar

// The foot of a panel after "Clear": what happened, Undo, and the time left. Colours swapped, like a tooltip.
Rectangle {
  id: root
  required property var job   // services/Undo.qml
  property string text
  visible: job.pending
  width: parent?.width ?? 0
  height: 40
  radius: Theme.radiusMd
  color: Theme.fg
  HoverHandler { onHoveredChanged: root.job.hovered = hovered }
  Label { x: 12; width: parent.width - 100; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: root.text; font.pixelSize: Theme.textMd; color: Theme.card }
  Rectangle {
    anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
    width: undo.implicitWidth + 24
    height: 28
    radius: Theme.radiusSm
    color: "transparent"
    StateLayer { area: hit; accent: true }
    Label { id: undo; anchors.centerIn: parent; text: "Undo"; font.pixelSize: Theme.textMd; font.weight: Font.DemiBold; color: Theme.card }
    // allow-raw: button on the swapped-colour bar; no shared button has those colours
    MouseArea { id: hit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.job.cancel() }
  }
  Rectangle {
    anchors { bottom: parent.bottom; bottomMargin: 2 }
    x: 12
    height: 2
    radius: 1
    width: (parent.width - 24) * root.job.remain
    color: Theme.accent
  }
}
