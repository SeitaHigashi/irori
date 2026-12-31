pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs

// Quickshell is the notification daemon (don't run mako / dunst / swaync: same D-Bus name).
// History = server.trackedNotifications; `toast` is the one shown in the top-right corner.
Singleton {
  id: root
  // Every notification the daemon receives, before Do Not Disturb keeps it out of the toast.
  signal received(var n)

  readonly property bool dnd: Config.s.dnd
  function setDnd(on) { Config.set("dnd", on); }
  property int unread: 0
  property var toast: null
  property var queue: []
  // Arrival times by id; the spec carries no timestamp.
  property var times: ({})

  // Newest first, without the ones a "Clear all" is about to dismiss.
  readonly property var list: [...server.trackedNotifications.values].filter(n => !Undo.notifications.items.includes(n)).reverse()

  function ago(n) {
    const s = (Date.now() - (times[n.id] ?? Date.now())) / 1000;
    return s < 60 ? "now" : s < 3600 ? Math.floor(s / 60) + "m" : s < 86400 ? Math.floor(s / 3600) + "h" : Math.floor(s / 86400) + "d";
  }
  function markRead() { unread = 0; }
  // Puts "App: Summary" + the body on the clipboard as plain text (for pasting into an AI chat etc.).
  // wl-copy runs only on demand and stays only to serve the selection, like any copy.
  function copy(n) {
    const head = [n.appName, n.summary].filter(s => s).join(": ");
    const text = [head, n.body].filter(s => s).join("\n");
    if (text) Quickshell.execDetached(["wl-copy", "--", text]);
  }
  function clearAll() { Undo.notifications.start(list); }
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
      root.received(n);
      // History limit: drop the oldest beyond it.
      const all = server.trackedNotifications.values;
      for (let i = 0; i < all.length - Config.s.history; i++) all[i].dismiss();
      // DND keeps it in the panel only; critical still pops unless "Allow critical when quiet" is off.
      if (root.dnd && !(Config.s.critical && n.urgency === NotificationUrgency.Critical)) return;
      if (!root.toast) root.toast = n;
      else root.queue = root.queue.concat([n]);
      n.closed.connect(() => {
        if (root.toast === n) root.nextToast();
        else root.queue = root.queue.filter(q => q !== n);
      });
    }
  }
}
