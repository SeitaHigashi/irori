import Quickshell
import QtQuick

PanelWindow {
  anchors { top: true; left: true; right: true }
  implicitHeight: 32
  color: "#1e1e2e"

  Text {
    anchors.centerIn: parent
    color: "#cdd6f4"
    text: "qs-dev"
  }
}
