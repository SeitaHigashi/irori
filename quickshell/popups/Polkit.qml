import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import qs
import qs.bar

// Polkit agent (don't run hyprpolkitagent alongside). A dimmed full-screen layer on the focused
// monitor with the prompt hanging from the top center; Enter authenticates, Esc cancels.
PanelWindow {
  id: win
  readonly property var flow: agent.flow
  readonly property bool active: agent.isActive && flow !== null

  screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
  visible: active
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  color: Qt.rgba(0, 0, 0, 0.25)
  WlrLayershell.namespace: "qs-polkit"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

  PolkitAgent { id: agent }

  onActiveChanged: if (active) { input.text = ""; input.forceActiveFocus(); }
  function submit() { if (win.flow?.isResponseRequired) win.flow.submit(input.text); input.text = ""; }

  Island {
    x: Math.round((parent.width - width) / 2)
    rowHeight: col.implicitHeight + 38
    leftPad: 18
    rightPad: 18

    Column {
      id: col
      y: 20
      width: 384
      spacing: 14

      Row {
        spacing: 12
        Rectangle {
          width: 36; height: 36; radius: 10
          color: Theme.accent
          Icon { anchors.centerIn: parent; code: 0xF033E; font.pixelSize: 16; color: Theme.onAccent }
        }
        Column {
          width: col.width - 48
          spacing: 4
          Label { text: "Authentication required"; font.pixelSize: 15; font.weight: Font.DemiBold }
          Label { width: parent.width; wrapMode: Text.Wrap; text: win.flow?.message ?? ""; font.pixelSize: 12; color: Theme.ink(0.65) }
        }
      }

      Column {
        width: parent.width
        spacing: 6
        Label {
          text: "Password for " + (win.flow?.selectedIdentity?.displayName ?? Quickshell.env("USER"))
          font.pixelSize: 12
          font.weight: Font.DemiBold
        }
        Rectangle {
          width: parent.width
          height: 40
          radius: 9
          color: Theme.onAccent
          border.width: 2
          border.color: win.flow?.failed ? Theme.danger : Theme.accent
          TextInput {
            id: input
            x: 12
            width: parent.width - 24
            anchors.verticalCenter: parent.verticalCenter
            echoMode: win.flow?.responseVisible ? TextInput.Normal : TextInput.Password
            font.family: Theme.font
            font.pixelSize: 14
            color: Theme.fg
            Keys.onReturnPressed: win.submit()
            Keys.onEnterPressed: win.submit()
            Keys.onEscapePressed: win.flow?.cancelAuthenticationRequest()
          }
        }
        Label {
          visible: text !== ""
          text: win.flow?.failed ? "Wrong password, try again" : (win.flow?.supplementaryMessage ?? "")
          font.pixelSize: 11
          color: win.flow?.failed || win.flow?.supplementaryIsError ? Theme.danger : Theme.fgDim
        }
      }

      Label { text: win.flow?.actionId ?? ""; font.family: Theme.mono; font.pixelSize: 11; color: Theme.fgDim }

      Row {
        anchors.right: parent.right
        spacing: 8
        Rectangle {
          width: cancelLbl.implicitWidth + 28; height: 36; radius: 9
          color: Theme.subtle
          Label { id: cancelLbl; anchors.centerIn: parent; text: "Cancel"; font.pixelSize: 13 }
          MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.flow?.cancelAuthenticationRequest() }
        }
        Rectangle {
          width: authLbl.implicitWidth + 32; height: 36; radius: 9
          color: Theme.accent
          Label { id: authLbl; anchors.centerIn: parent; text: "Authenticate"; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.onAccent }
          MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.submit() }
        }
      }
    }
  }
}
