import QtQuick
import qs
import qs.bar
import qs.services

// One notification: app letter, app / age, summary, body, first action + Dismiss.
// Used by the notification panel (card look) and the toast (flat).
Item {
  id: root
  required property var notif
  property bool card: true
  signal done(var n)   // n was acted on or dismissed (passed along: `notif` may already be rebound)

  readonly property var action: notif?.actions.find(a => a.identifier !== "default") ?? null
  readonly property var defaultAction: notif?.actions.find(a => a.identifier === "default") ?? null

  width: parent?.width ?? 0
  implicitHeight: row.implicitHeight + (card ? 20 : 0)

  Rectangle {
    visible: root.card
    anchors.fill: parent
    radius: 10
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
      width: 30; height: 30; radius: 8
      color: Theme.ink(0.07)
      Label {
        anchors.centerIn: parent
        text: (root.notif?.appName || root.notif?.summary || "?").charAt(0).toUpperCase()
        font.pixelSize: Theme.textLg
        font.weight: Font.DemiBold
      }
    }
    Column {
      width: row.width - 40 - (root.card ? 34 : 0)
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
        color: Theme.ink(0.7)
      }
      Row {
        visible: root.action !== null
        topPadding: 6
        spacing: 6
        Btn { text: root.action?.text ?? ""; primary: true; onClicked: { const n = root.notif; root.action.invoke(); root.done(n); } }
        Btn { text: "Dismiss"; onClicked: { const n = root.notif; n.dismiss(); root.done(n); } }
      }
    }
    Rectangle {
      visible: root.card
      width: 24; height: 24; radius: 6
      color: closeHover.hovered ? Theme.subtle : "transparent"
      Icon { anchors.centerIn: parent; code: 0xF0156; font.pixelSize: Theme.iconSm; color: Theme.fgDim }
      HoverHandler { id: closeHover }
      // allow-raw: 24px hover-only close; no shared widget this size
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.notif.dismiss() }
    }
  }

  component Btn: Rectangle {
    property string text
    property bool primary: false
    signal clicked()
    width: lbl.implicitWidth + 24
    height: 28
    radius: 7
    color: primary ? Theme.accent : Theme.subtle
    Label { id: lbl; anchors.centerIn: parent; text: parent.text; font.pixelSize: Theme.textMd; font.weight: parent.primary ? Font.Medium : Font.Normal; color: parent.primary ? Theme.onAccent : Theme.fg }
    // allow-raw: local Btn: 28px action button
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
  }
}
