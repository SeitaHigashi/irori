import QtQuick
import qs.services

// "Audio output changes": the default sink changed (headphones plugged in, a device picked, output gone).
QtObject {
  id: root
  required property var config
  required property var api
  signal triggered(var payload)

  property var last: null
  Component.onCompleted: last = Audio.sink
  property Connections conn: Connections {
    target: Audio
    function onSinkChanged() {
      if (Audio.sink === root.last) return;
      root.last = Audio.sink;
      root.triggered({ device: Audio.label(Audio.sink) });
    }
  }
}
