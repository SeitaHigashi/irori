import QtQuick
import qs
import qs.services
import qs.popups

// Newest notification, hanging from the top-right corner. Toast duration from Config (critical stays) with a
// countdown bar; hovering pauses it. Timing out only hides the toast: it stays in the panel.
Island {
  id: root
  solidSurface: true
  property bool active: true   // false = this screen doesn't show toasts right now
  property bool waiting: false  // covered by an open panel: hidden with the countdown paused until it closes
  readonly property var notif: Notifications.toast
  readonly property bool critical: notif?.urgency === 2   // NotificationUrgency.Critical
  readonly property int timeoutMs: Config.s.toast
  readonly property bool hovered: hover.hovered

  edge: 1
  leftPad: 14
  rightPad: 14
  rowHeight: col.implicitHeight + 24
  show: active && notif !== null

  onNotifChanged: { remaining = 1; if (notif && !critical) countdown.restart(); else countdown.stop(); }
  property real remaining: 1
  NumberAnimation on remaining {
    id: countdown
    running: false
    paused: running && (hover.hovered || root.waiting)
    from: 1; to: 0
    duration: root.timeoutMs
    onFinished: Notifications.nextToast()
  }
  HoverHandler { id: hover }

  Column {
    id: col
    y: 12
    width: 332
    spacing: 10
    NotificationCard {
      notif: root.notif
      card: false
      onDone: n => { if (Notifications.toast === n) Notifications.nextToast(); }
    }
    Rectangle {
      visible: !root.critical
      x: 40
      width: parent.width - 40
      height: 3
      radius: 2
      color: Theme.ink(0.08)
      Rectangle { width: parent.width * root.remaining; height: 3; radius: 2; color: Theme.accent }
    }
  }
}
