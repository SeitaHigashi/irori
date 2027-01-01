pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.bar
import qs.services

// Opened from the power button at the right end of the right island.
// Reboot / poweroff need a second press within 5 s; keys L S E R P, Esc closes.
Popup {
  id: root
  signal closeRequested()
  sizeKey: "power"
  pad: Theme.panelPadList
  spacing: 2

  readonly property color danger: Theme.danger
  property string armed: ""

  readonly property var items: [
    { id: "lock", label: "Lock", key: "L", icon: 0xF033E, cmd: ["hyprlock"] },
    { id: "suspend", label: "Suspend", key: "S", icon: 0xF04B2, cmd: ["systemctl", "suspend"] },
    { id: "logout", label: "Log out", key: "E", icon: 0xF0343, cmd: null },
    { id: "reboot", label: "Restart", key: "R", icon: 0xF0709, cmd: ["systemctl", "reboot"], danger: true },
    { id: "poweroff", label: "Shut down", key: "P", icon: 0xF0425, cmd: ["systemctl", "poweroff"], danger: true }
  ]

  function press(it) {
    if (it.danger && armed !== it.id) { armed = it.id; disarm.restart(); return; }
    armed = "";
    closeRequested();
    if (it.cmd) Quickshell.execDetached(it.cmd);
    else Hypr.exit();
  }

  onOpenChanged: { armed = ""; if (open) { uptime.reload(); forceActiveFocus(); } }
  Timer { id: disarm; interval: 5000; onTriggered: root.armed = "" }

  focus: open
  Keys.onPressed: event => {
    if (event.key === Qt.Key_Escape) { root.closeRequested(); event.accepted = true; return; }
    const it = items.find(i => i.key === event.text.toUpperCase());
    if (it) { root.press(it); event.accepted = true; }
  }

  FileView { id: uptime; path: "/proc/uptime" }
  readonly property string uptimeText: {
    const s = parseFloat(uptime.text()) || 0;
    const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
    return "up " + (d ? d + "d " + h + "h" : h ? h + "h " + m + "m" : m + "m");
  }

  Item {
    width: parent.width
    height: 30
    Label {
      x: 10
      anchors.verticalCenter: parent.verticalCenter
      text: "Power"
      font.pixelSize: Theme.textMd
      font.weight: Font.DemiBold
      font.letterSpacing: 0.72
    }
    Label {
      anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
      text: root.uptimeText
      font.family: Theme.mono
      font.pixelSize: Theme.textSm
      color: Theme.fgDim
    }
  }

  Repeater {
    model: root.items

    Rectangle {
      id: row
      required property var modelData
      readonly property bool on: root.armed === modelData.id
      width: parent.width
      height: 40
      radius: Theme.radiusSm
      color: on ? root.danger : "transparent"

      StateLayer { area: hit; accent: row.on }
      Row {
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10
        Icon { width: 20; horizontalAlignment: Text.AlignHCenter; code: row.modelData.icon; color: row.on ? Theme.onAccent : Theme.fg; anchors.verticalCenter: parent.verticalCenter }
        Label { text: row.modelData.label; color: row.on ? Theme.onAccent : Theme.fg; anchors.verticalCenter: parent.verticalCenter }
      }
      Label {
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        text: row.modelData.key
        font.family: Theme.mono
        font.pixelSize: Theme.textSm
        color: row.on ? Theme.onInk(0.8) : Theme.dim(0.5)
      }
      // allow-raw: list row
      MouseArea { id: hit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.press(row.modelData) }
    }
  }

  Rectangle {
    visible: root.armed !== ""
    width: parent.width
    height: note.implicitHeight + 16
    radius: Theme.radiusSm
    color: Qt.rgba(176 / 255, 58 / 255, 46 / 255, 0.1)
    Label {
      id: note
      x: 10
      width: parent.width - 20
      wrapMode: Text.Wrap
      anchors.verticalCenter: parent.verticalCenter
      text: "Press again to " + (root.items.find(i => i.id === root.armed)?.label ?? "")
      font.pixelSize: Theme.textMd
      color: Theme.danger
    }
  }
}
