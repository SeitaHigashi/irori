import QtQuick
import qs
import qs.bar
import qs.services

// One notification: app letter, app / age, summary, body, first action + Dismiss; close (card only) and copy
// at the top right. Used by the notification panel (card look) and the toast (flat).
Item {
  id: root
  required property var notif
  property bool card: true
  signal done(var n)   // n was acted on or dismissed (passed along: `notif` may already be rebound)

  readonly property var action: notif?.actions.find(a => a.identifier !== "default") ?? null
  readonly property var defaultAction: notif?.actions.find(a => a.identifier === "default") ?? null

  property bool copied: false   // shows a check on the copy button for a moment

  width: parent?.width ?? 0
  implicitHeight: row.implicitHeight + (card ? 20 : 0)

  Rectangle {
    visible: root.card
    anchors.fill: parent
    radius: Theme.radiusLg
    color: Theme.card
    border.color: Theme.ink(0.06)
  }
  // Clicking the body runs the default action (usually "focus the app"); on a toast it also
  // closes it, the only way out of a critical toast without actions.
  // allow-raw: whole card runs the default action
  MouseArea {
    anchors.fill: parent
    cursorShape: root.defaultAction ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: { const n = root.notif; root.defaultAction?.invoke(); root.done(n); }
  }

  Row {
    id: row
    x: root.card ? 10 : 0
    y: root.card ? 10 : 0
    width: parent.width - 2 * x
    spacing: 10
    Rectangle {
      width: 30; height: 30; radius: Theme.radiusSm
      color: Theme.ink(0.07)
      Label {
        anchors.centerIn: parent
        text: (root.notif?.appName || root.notif?.summary || "?").charAt(0).toUpperCase()
        font.pixelSize: Theme.textLg
        font.weight: Font.DemiBold
      }
    }
    Column {
      width: row.width - 40 - side.width - 10
      spacing: 2
      Item {
        width: parent.width
        height: 14
        Label { text: root.notif?.appName ?? ""; font.pixelSize: Theme.textSm; color: Theme.fgDim }
        Label { anchors.right: parent.right; text: root.notif ? Notifications.ago(root.notif) : ""; font.pixelSize: Theme.textSm; color: Theme.fgDim }
      }
      Label { width: parent.width; elide: Text.ElideRight; text: root.notif?.summary ?? ""; font.pixelSize: Theme.textLg; font.weight: Font.DemiBold }
      Label {
        visible: text !== ""
        width: parent.width
        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight
        textFormat: Text.PlainText
        text: root.notif?.body ?? ""
        font.pixelSize: Theme.textMd
        color: Theme.dim(0.7)
      }
      Row {
        visible: root.action !== null
        topPadding: 6
        spacing: 6
        Btn { text: root.action?.text ?? ""; primary: true; onClicked: { const n = root.notif; root.action.invoke(); root.done(n); } }
        Btn { text: "Dismiss"; onClicked: { const n = root.notif; n.dismiss(); root.done(n); } }
      }
    }
    // Close above copy; side by side on a card with no body or action, which is too short for the column.
    Grid {
      id: side
      columns: root.card && !root.notif?.body && root.action === null ? 2 : 1
      layoutDirection: Qt.RightToLeft   // close stays at the corner
      spacing: 2
      IconButton { visible: root.card; flat: true; size: 24; iconSize: Theme.iconSm; code: 0xF0156; tip: "Dismiss"; onClicked: root.notif.dismiss() }   // close
      IconButton {
        flat: true
        size: 24
        iconSize: Theme.iconSm
        tip: "Copy text"
        code: root.copied ? 0xF012C : 0xF018F   // check / content-copy
        iconColor: root.copied ? Theme.accent : Theme.fgDim
        onClicked: { Notifications.copy(root.notif); root.copied = true; copiedTimer.restart(); }
      }
    }
  }
  Timer { id: copiedTimer; interval: 1500; onTriggered: root.copied = false }
  onNotifChanged: { copied = false; copiedTimer.stop(); }

  component Btn: Rectangle {
    property string text
    property bool primary: false
    signal clicked()
    width: lbl.implicitWidth + 24
    height: 28
    radius: Theme.radiusSm
    color: primary ? Theme.accent : Theme.subtle
    StateLayer { area: hit; accent: parent.primary }
    Label { id: lbl; anchors.centerIn: parent; text: parent.text; font.pixelSize: Theme.textMd; font.weight: parent.primary ? Font.Medium : Font.Normal; color: parent.primary ? Theme.onAccent : Theme.fg }
    // allow-raw: local Btn: 28px action button
    MouseArea { id: hit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
  }
}
