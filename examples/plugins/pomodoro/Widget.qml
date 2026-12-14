import QtQuick

// Right island: timer icon + time left. A click opens the Timer panel (plugin.json "panel").
// The label ticks once a second only while the island is on screen and the timer runs.
Item {
  id: root
  required property var api
  readonly property var st: api.state
  property double now: Date.now()

  implicitWidth: row.implicitWidth + 16
  implicitHeight: 24

  Timer {
    running: root.api.active && (root.st?.running ?? false)
    interval: 1000
    repeat: true
    triggeredOnStart: true
    onTriggered: root.now = Date.now()
  }

  Rectangle {
    anchors.fill: parent
    radius: 7
    color: root.api.panelOpen ? root.api.theme.accent : "transparent"
  }
  Row {
    id: row
    anchors.centerIn: parent
    spacing: 6
    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: String.fromCodePoint(0xF051B)   // timer-outline
      font.family: root.api.theme.mono
      font.pixelSize: root.api.theme.iconMd
      color: root.api.panelOpen ? root.api.theme.onAccent : root.st?.running ? root.api.theme.accent : root.api.theme.fg
    }
    Text {
      visible: !root.api.vertical
      anchors.verticalCenter: parent.verticalCenter
      text: root.st ? root.st.format(root.st.remaining(root.now)) : ""
      font.family: root.api.theme.mono
      font.pixelSize: root.api.theme.textMd
      color: root.api.panelOpen ? root.api.theme.onAccent : root.api.theme.fg
    }
  }
}
