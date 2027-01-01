pragma Singleton
import QtQuick
import Quickshell
import qs

// "Clear" with a way back (design doc: undo): what was listed at the click leaves the panel at once and is
// deleted 5 s later, unless Undo. Lives here so closing the panel doesn't cut it short; if irori stops in
// between, everything stays.
Singleton {
  id: root
  component Job: QtObject {
    id: job
    property var items: []       // waiting to be deleted
    property string text         // the plugin jobs' bar words
    property bool hovered: false // the pointer on the bar pauses the countdown
    property real remain: 1
    property var commit: list => {}
    // "Reset" (reset() below): the value it watches, and what Reset left in it.
    property var read: () => null
    property string after
    readonly property string now: JSON.stringify(read()) ?? ""
    // Edited by hand after Reset: the offer ends, so Undo can't overwrite the newer layout.
    onNowChanged: if (pending && now !== after) undo()
    readonly property bool pending: items.length > 0

    // Applied at once; Undo puts the old value back. Reset again while pending keeps the first offer.
    function reset(apply, restore) {
      if (pending) return;
      apply();
      after = JSON.stringify(read()) ?? "";
      start([{ restore }]);
    }
    function start(list) { finish(); items = list; if (list.length) countdown.restart(); }
    function undo() { countdown.stop(); items = []; hovered = false; }
    // The bar's Undo: the plugin jobs' items say how to put themselves back.
    function cancel() { const list = items; undo(); for (const e of list) e?.restore?.(); }
    // Committed before the list empties, so the rows don't flash back.
    function finish() { if (items.length) commit(items); undo(); }

    property NumberAnimation countdown: NumberAnimation {
      target: job; property: "remain"; from: 1; to: 0; duration: 5000
      paused: running && job.hovered
      onFinished: job.finish()
    }
  }

  // One job per plugin (api.undo); a second delete commits the first.
  property var plugins: ({})
  property Component jobComponent: Component { Job {} }
  function plugin(id, text, commit, restore) {
    let job = plugins[id];
    if (!job) {
      job = jobComponent.createObject(root, { commit: list => { for (const e of list) if (Plugins.isOn(id)) e.commit(); } });
      plugins = Object.assign({}, plugins, { [id]: job });
    }
    job.text = text;
    job.start([{ commit, restore }]);
  }

  readonly property Job tiles: Job { read: () => [Config.s.order["tiles"], Config.s.controls] }
  readonly property Job dashboard: Job { read: () => Config.s.dashboard }
  // Desktop widget removed (bar/Widgets.qml): Undo puts it back while the edit mode's bar is up.
  readonly property Job widgets: Job { read: () => Config.s.widgets }
  // Deleted automations (Settings > Automations): already removed; Undo puts the rule back at its place.
  readonly property Job automations: Job { commit: list => {} }
  // "Forget" on the Wi-Fi / Bluetooth pages: the saved entry is removed only when the countdown ends.
  readonly property Job wifi: Job { commit: list => { for (const n of list) n?.forget(); } }
  readonly property Job bluetooth: Job { commit: list => { for (const d of list) d?.forget(); } }

  signal clipboardDeleted(var ids)
  readonly property Job clipboard: Job {
    // cliphist delete reads "id<TAB>preview" lines.
    commit: list => {
      Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$@" | cliphist delete', "sh", ...list.map(e => e.id + "\t" + e.text)]);
      root.clipboardDeleted(list.map(e => e.id));
    }
  }
  readonly property Job notifications: Job {
    commit: list => { for (const n of list) n?.dismiss(); }
  }
}
