import QtQuick

// Short-lived notes on list rows ("Couldn't connect"), by key; all clear 4 s after the last one was set.
QtObject {
  id: root
  property var map: ({})
  function set(key, text) {
    const n = Object.assign({}, map);
    if (text) n[key] = text; else delete n[key];
    map = n;
    if (text) timer.restart();
  }
  readonly property Timer timer: Timer { interval: 4000; onTriggered: root.map = ({}) }
}
