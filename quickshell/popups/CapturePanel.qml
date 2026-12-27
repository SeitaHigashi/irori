import QtQuick
import qs
import qs.bar
import qs.services

// Screenshot / Record from the capture button in the center island (also Print).
Popup {
  id: root
  signal closeRequested()
  width: 440
  spacing: 12

  property string mode: "Screenshot"
  property string area: "Region"
  readonly property bool isRec: mode === "Record"

  Segmented { options: ["Screenshot", "Record"]; value: root.mode; onPicked: n => root.mode = n }
  Segmented { options: ["Region", "Window", "Screen"]; value: root.area; onPicked: n => root.area = n }
  Row {
    visible: root.isRec
    width: parent.width
    spacing: 8
    Toggle { width: (parent.width - 8) / 2; text: "System audio"; on: Capture.audio; onClicked: Capture.audio = !Capture.audio }
    Toggle { width: (parent.width - 8) / 2; text: "Microphone"; on: Capture.mic; onClicked: Capture.mic = !Capture.mic }
  }
  Item {
    width: parent.width
    height: 16
    Label { text: root.isRec ? "~/Videos/Recordings" : Config.s.shotDir; font.family: Theme.mono; font.pixelSize: Theme.textMd; color: Theme.dim(0.6) }
    Label { anchors.right: parent.right; text: "Copy to clipboard"; font.pixelSize: Theme.textMd; color: Theme.dim(0.6) }
  }
  Rectangle {
    width: parent.width
    height: 40
    radius: Theme.radiusMd
    color: root.isRec ? Theme.danger : Theme.accent
    StateLayer { area: hit; accent: true }
    Label { anchors.centerIn: parent; text: (root.isRec ? "Start recording · " : "Capture · ") + root.area; font.pixelSize: Theme.textLg; font.weight: Font.DemiBold; color: Theme.onAccent }
    // allow-raw: 40px full-width action; no shared widget this size
    MouseArea {
      id: hit
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: {
        root.closeRequested();
        if (root.isRec) Capture.record(root.area); else Capture.screenshot(root.area);
      }
    }
  }
}
