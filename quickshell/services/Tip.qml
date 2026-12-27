pragma Singleton
import QtQuick
import Quickshell

// Which tooltip is up (design doc: tooltips): the pointer rests 0.5 s on a button, or moves on to the next
// one within 0.3 s. popups/TipLayer.qml in each window draws it.
Singleton {
  id: root
  property Item item: null
  property string text: ""
  property bool shown: false
  property double hiddenAt: 0

  function enter(it, t) {
    if (!t) return;
    item = it;
    text = t;
    if (Date.now() - hiddenAt < 300) shown = true;
    else delay.restart();
  }
  function leave(it) {
    if (item !== it) return;
    if (shown) hiddenAt = Date.now();
    delay.stop();
    shown = false;
    item = null;
  }
  function press(it) { leave(it); hiddenAt = 0; }   // a click hides it until the pointer leaves

  Timer { id: delay; interval: 500; onTriggered: root.shown = true }
}
