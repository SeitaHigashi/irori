pragma Singleton
import QtQuick
import Quickshell

// Windows version of services/Ime.qml: the port can't read the IME's state, so the indicator stays hidden.
Singleton {
  property int viewers: 0
  readonly property bool present: false
  readonly property bool active: false
  function toggle() {}
}
