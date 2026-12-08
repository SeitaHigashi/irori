pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Quickshell is the notification daemon (don't run mako / dunst / swaync: same D-Bus name).
// History = server.trackedNotifications; `toast` is the one shown in the top-right corner.
Singleton {
  id: root

  property bool dnd: false
  property int unread: 0
  property var toast: null
  property var queue: []
  // Arrival times by id; the spec carries no timestamp.
  property var times: ({})

  readonly property var list: [...server.trackedNotifications.values].reverse()   // newest first

  function ago(n) {
    const s = (Date.now() - (times[n.id] ?? Date.now())) / 1000;
    return s < 60 ? "now" : s < 3600 ? Math.floor(s / 60) + "m" : s < 86400 ? Math.floor(s / 3600) + "h" : Math.floor(s / 86400) + "d";
  }
  function markRead() { unread = 0; }
  function clearAll() { for (const n of list) n.dismiss(); }
  // Toast closed (timeout, dismiss or action): show the next queued one.
  function nextToast() {
    toast = queue.length ? queue[0] : null;
    queue = queue.slice(1);
  }

  NotificationServer {
    id: server
    keepOnReload: true
    actionsSupported: true
    bodySupported: true
    imageSupported: true
    persistenceSupported: true
    onNotification: n => {
      n.tracked = true;
      root.times = Object.assign({}, root.times, { [n.id]: Date.now() });
      root.unread++;
      // DND keeps it in the panel only; critical still pops.
      if (root.dnd && n.urgency !== NotificationUrgency.Critical) return;
      if (!root.toast) root.toast = n;
      else root.queue = root.queue.concat([n]);
      n.closed.connect(() => {
        if (root.toast === n) root.nextToast();
        else root.queue = root.queue.filter(q => q !== n);
      });
    }
  }
}
