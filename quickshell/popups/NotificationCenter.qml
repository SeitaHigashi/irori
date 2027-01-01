import QtQuick
import qs
import qs.bar
import qs.services

// Opened from the bell in the right island: history (newest first), DND, Clear all.
Popup {
  id: root
  sizeKey: "notif"
  spacing: 10

  onOpenChanged: if (open) Notifications.markRead()

  component Chip: Rectangle {
    property string text
    property bool on: false
    signal clicked()
    width: lbl.implicitWidth + 20
    height: 26
    radius: Theme.radiusSm
    color: on ? Theme.accent : Theme.subtle
    StateLayer { area: hit; accent: parent.on }
    Label { id: lbl; anchors.centerIn: parent; text: parent.text; font.pixelSize: Theme.textSm; color: parent.on ? Theme.onAccent : Theme.fg }
    // allow-raw: local Chip; no shared chip yet
    MouseArea { id: hit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
  }

  Item {
    width: parent.width
    height: 26
    Row {
      anchors.verticalCenter: parent.verticalCenter
      spacing: 8
      Label { text: "Notifications"; font.pixelSize: Theme.textLg; font.weight: Font.DemiBold }
      Label { anchors.baseline: parent.children[0].baseline; text: Notifications.list.length + " new"; font.pixelSize: Theme.textSm; color: Theme.fgDim }
    }
    Row {
      anchors.right: parent.right
      spacing: 8
      Chip { text: "Do Not Disturb"; on: Notifications.dnd; onClicked: Notifications.setDnd(!Notifications.dnd) }
      Chip { text: "Clear all"; onClicked: Notifications.clearAll() }
    }
  }

  ScrollColumn {
    width: parent.width
    spacing: 10
    maxHeight: root.height - 2 * root.pad - 26 - root.spacing - (Undo.notifications.pending ? 40 + root.spacing : 0)
    Repeater {
      model: Notifications.list.slice(0, 6)
      NotificationCard { required property var modelData; notif: modelData }
    }
    Label {
      visible: Notifications.list.length === 0
      width: parent.width
      topPadding: 24
      bottomPadding: 24
      horizontalAlignment: Text.AlignHCenter
      text: "No notifications"
      font.pixelSize: Theme.textMd
      color: Theme.fgDim
    }
  }

  UndoBar {
    readonly property int n: job.items.length
    job: Undo.notifications
    text: n === 1 ? "1 notification cleared" : n + " notifications cleared"
  }
}
