pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Launch history for the launcher's "Frequent" list: { "<desktop id>": { n: launches, t: last ms } }
// in ~/.cache/irori/launcher.json. Read once at startup, written only when something launches.
Singleton {
  id: root

  // Launch count fading with age: half every 14 days.
  function score(id) {
    const u = store.apps[id];
    if (!u) return 0;
    return u.n * Math.pow(0.5, (Date.now() - u.t) / (14 * 86400000));
  }

  function record(id) {
    if (!id) return;
    const a = Object.assign({}, store.apps);
    a[id] = { n: (a[id]?.n ?? 0) + 1, t: Date.now() };
    store.apps = a;
    file.writeAdapter();
  }

  FileView {
    id: file
    path: Config.cacheDir + "/launcher.json"
    printErrors: false   // missing until the first launch
    JsonAdapter {
      id: store
      property var apps: ({})
    }
  }
}
