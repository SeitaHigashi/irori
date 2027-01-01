import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Polkit
import qs
import qs.bar
import qs.state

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
  onVisibleChanged: BarState.takeKeys(win, visible)

  PolkitAgent { id: agent }

  onActiveChanged: if (active) { input.text = ""; input.forceActiveFocus(); }
  function submit() { if (win.flow?.isResponseRequired) win.flow.submit(input.text); input.text = ""; }

  readonly property var panelSize: PanelSizes.of("polkit")
  Island {
    solidSurface: true
    x: Math.round((parent.width - width) / 2)
    rowHeight: Theme.widgetH(win.panelSize.rows)
    leftPad: Theme.panelPad
    rightPad: Theme.panelPad

    Column {
      id: col
      // Design exception: modal dialogs keep their content vertically centered inside the grid box.
      y: Math.max(0, Math.round((parent.height - implicitHeight) / 2))
      width: Theme.widgetW(win.panelSize.cols) - 2 * Theme.panelPad
      spacing: 14

      Row {
        spacing: 12
        Rectangle {
          width: 36; height: 36; radius: Theme.radiusMd
          color: Theme.accent
          Icon { anchors.centerIn: parent; code: 0xF033E; font.pixelSize: Theme.iconLg; color: Theme.onAccent }
        }
        Column {
          width: col.width - 48
          spacing: 4
          Label { text: "Authentication required"; font.pixelSize: Theme.textXl; font.weight: Font.DemiBold }
          Label { width: parent.width; wrapMode: Text.Wrap; text: win.flow?.message ?? ""; font.pixelSize: Theme.textMd; color: Theme.dim(0.65) }
        }
      }

      Column {
        width: parent.width
        spacing: 6
        Label {
          text: "Password for " + (win.flow?.selectedIdentity?.displayName ?? Quickshell.env("USER"))
          font.pixelSize: Theme.textMd
          font.weight: Font.DemiBold
        }
        Rectangle {
          width: parent.width
          height: 40
          radius: Theme.radiusMd
          color: Theme.onAccent
          border.width: 2
          border.color: win.flow?.failed ? Theme.danger : Theme.accent
          // allow-raw: password line inside the dialog's own card
          TextInput {
            id: input
            x: 12
            width: parent.width - 24
            anchors.verticalCenter: parent.verticalCenter
            echoMode: win.flow?.responseVisible ? TextInput.Normal : TextInput.Password
            font.family: Theme.font
            font.pixelSize: Theme.textLg
            color: Theme.fg
            Keys.onReturnPressed: win.submit()
            Keys.onEnterPressed: win.submit()
            Keys.onEscapePressed: win.flow?.cancelAuthenticationRequest()
          }
        }
        Label {
          visible: text !== ""
          text: win.flow?.failed ? "Wrong password, try again" : (win.flow?.supplementaryMessage ?? "")
          font.pixelSize: Theme.textSm
          color: win.flow?.failed || win.flow?.supplementaryIsError ? Theme.danger : Theme.fgDim
        }
      }

      Label { width: parent.width; elide: Text.ElideRight; text: win.flow?.actionId ?? ""; font.family: Theme.mono; font.pixelSize: Theme.textSm; color: Theme.fgDim }

      Row {
        anchors.right: parent.right
        spacing: 8
        PillButton { height: 36; pad: 28; fontSize: Theme.textLg; text: "Cancel"; onClicked: win.flow?.cancelAuthenticationRequest() }
        PillButton { height: 36; pad: 32; fontSize: Theme.textLg; primary: true; text: "Authenticate"; onClicked: win.submit() }
      }
    }
  }
}
