import QtQuick
import qs
import qs.bar
import qs.services

// Opened from the REC chip in the right island while recording.
Popup {
  id: root
  signal closeRequested()
  sizeKey: "rec"
  spacing: 12

  Row {
    spacing: 10
    Label { id: big; text: Capture.clock; font.family: Theme.mono; font.pixelSize: Theme.textDisplay; font.weight: Font.Medium }
    Label {
      anchors.baseline: big.baseline
      text: [Capture.area, Capture.resolution.replace("x", "×"), Capture.sizeText].join(" · ")
      font.pixelSize: Theme.textMd
      color: Theme.dim(0.6)
    }
  }
  Label {
    width: parent.width
    elide: Text.ElideMiddle
    text: Capture.path.replace(/^\/home\/[^/]+/, "~")
    font.family: Theme.mono
    font.pixelSize: Theme.textSm
    color: Theme.dim(0.6)
  }
  // ponytail: shows what is being recorded; wf-recorder can't switch devices mid-recording.
  // The design's live toggle needs muting wf-recorder's Pipewire stream.
  Row {
    width: parent.width
    spacing: 8
    Toggle { width: (parent.width - 8) / 2; enabled: false; text: "System audio"; on: Capture.audio }
    Toggle { width: (parent.width - 8) / 2; enabled: false; text: "Microphone"; on: Capture.mic && !Capture.audio }
  }
  Rectangle {
    width: parent.width
    height: 40
    radius: Theme.radiusMd
    color: Theme.danger
    StateLayer { area: hit; accent: true }
    Label { anchors.centerIn: parent; text: "Stop and save"; font.pixelSize: Theme.textLg; font.weight: Font.DemiBold; color: Theme.onAccent }
    // allow-raw: 40px full-width action; no shared widget this size
    MouseArea { id: hit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.closeRequested(); Capture.stop(); } }
  }
}
