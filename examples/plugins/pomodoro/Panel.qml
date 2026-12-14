import QtQuick

// The Timer panel under the right island: time left, Focus / Break, Start or Pause, Reset.
Column {
  id: root
  required property var api
  readonly property var st: api.state
  readonly property var t: api.theme
  property double now: Date.now()
  width: 272
  spacing: 12

  Timer {
    running: root.api.active && (root.st?.running ?? false)
    interval: 1000
    repeat: true
    triggeredOnStart: true
    onTriggered: root.now = Date.now()
  }

  Item {
    width: parent.width
    height: 20
    Text { text: "Pomodoro"; font.family: root.t.font; font.pixelSize: root.t.textLg; font.weight: Font.DemiBold; color: root.t.fg }
    Text { anchors.right: parent.right; text: "plugin"; font.family: root.t.font; font.pixelSize: root.t.textSm; color: root.t.fgDim }
  }
  Text {
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    text: root.st ? root.st.format(root.st.remaining(root.now)) : ""
    font.family: root.t.mono
    font.pixelSize: root.t.textDisplay
    color: root.t.fg
  }
  // Focus / Break
  Rectangle {
    width: parent.width
    height: 32
    radius: 9
    color: root.t.subtle
    Row {
      anchors.fill: parent
      anchors.margins: 3
      Repeater {
        model: [["focus", "Focus " + (root.st?.focusMin ?? 25)], ["break", "Break " + (root.st?.breakMin ?? 5)]]
        Rectangle {
          required property var modelData
          readonly property bool on: root.st?.mode === modelData[0]
          width: parent.width / 2
          height: parent.height
          radius: 7
          color: on ? root.t.card : "transparent"
          Text {
            anchors.centerIn: parent
            text: parent.modelData[1]
            font.family: root.t.font
            font.pixelSize: root.t.textSm
            font.weight: Font.Medium
            color: parent.on ? root.t.fg : root.t.fgDim
          }
          MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.st?.setMode(parent.modelData[0]) }
        }
      }
    }
  }
  Row {
    width: parent.width
    spacing: 8
    Rectangle {
      width: parent.width - resetBtn.width - parent.spacing
      height: 34
      radius: 9
      color: root.t.accent
      Text {
        anchors.centerIn: parent
        text: root.st?.running ? "Pause" : "Start"
        font.family: root.t.font
        font.pixelSize: root.t.textLg
        font.weight: Font.DemiBold
        color: root.t.onAccent
      }
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.st?.toggle() }
    }
    Rectangle {
      id: resetBtn
      width: 72
      height: 34
      radius: 9
      color: root.t.subtle
      Text { anchors.centerIn: parent; text: "Reset"; font.family: root.t.font; font.pixelSize: root.t.textLg; color: root.t.fg }
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.st?.reset() }
    }
  }
}
