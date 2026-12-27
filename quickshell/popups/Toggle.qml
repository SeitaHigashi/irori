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
  color: on ? Theme.accent : Theme.subtle
  Label { anchors.centerIn: parent; text: root.text; font.pixelSize: Theme.textMd; color: root.on ? Theme.onAccent : Theme.fg }
  MouseArea { anchors.fill: parent; enabled: root.enabled; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
