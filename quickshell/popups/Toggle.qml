import QtQuick
import qs
import qs.bar

// Half-width on/off button (System audio / Microphone).
Rectangle {
  id: root
  property string text
  property bool on: false
  signal clicked()
  height: 34
  radius: Theme.radiusMd
  opacity: enabled ? 1 : 0.4
  color: on ? Theme.accent : Theme.subtle
  StateLayer { area: hit; accent: root.on }
  Label { anchors.centerIn: parent; text: root.text; font.pixelSize: Theme.textMd; color: root.on ? Theme.onAccent : Theme.fg }
  MouseArea { id: hit; anchors.fill: parent; enabled: root.enabled; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
