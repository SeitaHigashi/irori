import QtQuick
import qs.services

// "Notification arrives": every notification the daemon receives (also while Do Not Disturb is on).
// config.app, when set, keeps notifications whose app name contains it (case-insensitive).
QtObject {
  id: root
  required property var config
  required property var api
  signal triggered(var payload)

  property Connections conn: Connections {
    target: Notifications
    function onReceived(n) {
      const app = String(n.appName ?? "");
      const filter = String(root.config.app ?? "").trim().toLowerCase();
      if (filter && !app.toLowerCase().includes(filter)) return;
      root.triggered({ app: app, summary: String(n.summary ?? ""), body: String(n.body ?? "") });
    }
  }
}
