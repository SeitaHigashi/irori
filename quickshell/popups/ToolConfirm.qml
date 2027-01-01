import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.bar
import qs.state
import qs.services

// Confirm card for an AI tool call that needs a yes (services/AiTools.qml): hangs from the top center of the
// focused monitor with the tool, who asked and the arguments. Enter = this time only (after 1 s without a key), Esc = deny. Shown only
// while a call waits; the keyboard is grabbed then, like the Polkit prompt.
PanelWindow {
  id: win
  readonly property var ask: AiTools.asks[0] ?? null

  screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
  visible: ask !== null
  anchors { top: true; left: true; right: true }
  implicitHeight: island.height + 32
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  mask: Region { item: island }
  WlrLayershell.namespace: "qs-toolconfirm"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: ask ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  onVisibleChanged: BarState.takeKeys(win, visible)

  onAskChanged: if (ask) { keys.forceActiveFocus(); quiet.restart(); }
  // The card takes the keyboard without warning: Enter allows only after 1 s with no key, counted from the card too.
  Timer { id: quiet; interval: 1000 }
  function enter() { if (quiet.running) quiet.restart(); else answer("once"); }
  function answer(choice) { if (ask) AiTools.answer(ask.id, choice); }
  readonly property string argsText: {
    const t = ask && Object.keys(ask.args).length ? JSON.stringify(ask.args, null, 1) : "";
    return t.length > 400 ? t.slice(0, 400) + " …" : t;
  }

  Item {
    id: keys
    Keys.onReturnPressed: win.enter()
    Keys.onEnterPressed: win.enter()
    Keys.onPressed: quiet.restart()
    Keys.onEscapePressed: win.answer("deny")
  }

  readonly property var panelSize: PanelSizes.of("toolconfirm")
  Island {
    id: island
    solidSurface: true
    x: Math.round((parent.width - width) / 2)
    show: win.ask !== null
    rowHeight: Theme.widgetH(win.panelSize.rows)
    leftPad: Theme.panelPad
    rightPad: Theme.panelPad

    Column {
      id: col
      // Design exception: modal dialogs keep their content vertically centered inside the grid box.
      y: Math.max(0, Math.round((parent.height - implicitHeight) / 2))
      width: Theme.widgetW(win.panelSize.cols) - 2 * Theme.panelPad
      spacing: 12

      Row {
        spacing: 12
        Rectangle {
          width: 36; height: 36; radius: Theme.radiusMd
          color: Theme.accent
          Icon { anchors.centerIn: parent; code: 0xF06A9; font.pixelSize: Theme.iconLg; color: Theme.onAccent }
        }
        Column {
          width: col.width - 48
          spacing: 3
          Label {
            width: parent.width
            wrapMode: Text.Wrap
            text: (win.ask?.caller || "An AI client") + " wants to run"
            font.pixelSize: Theme.textMd
            color: Theme.fgDim
          }
          Label {
            width: parent.width
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            text: win.ask?.def.title ?? ""
            font.pixelSize: Theme.textXl; font.weight: Font.DemiBold
          }
        }
      }

      Label {
        width: parent.width
        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight
        text: win.ask?.def.description ?? ""
        font.pixelSize: Theme.textSm
        color: Theme.fgDim
      }
      Rectangle {
        visible: win.argsText !== ""
        width: parent.width
        height: argLabel.implicitHeight + 16
        radius: Theme.radiusMd
        color: Theme.card
        Label {
          id: argLabel
          x: 10; y: 8
          width: parent.width - 20
          wrapMode: Text.Wrap
          maximumLineCount: 8
          elide: Text.ElideRight
          text: win.argsText
          font.family: Theme.mono
          font.pixelSize: Theme.textSm
          color: Theme.fg
        }
      }
      Label {
        visible: AiTools.asks.length > 1
        text: (AiTools.asks.length - 1) + " more waiting"
        font.pixelSize: Theme.textSm
        color: Theme.fgDim
      }

      Row {
        anchors.right: parent.right
        spacing: 8
        PillButton { height: 36; pad: 24; fontSize: Theme.textLg; text: "Deny"; onClicked: win.answer("deny") }
        PillButton {
          visible: win.ask !== null && AiTools.canRemember(win.ask.def)
          height: 36; pad: 24; fontSize: Theme.textLg
          text: "Don't ask again"
          onClicked: win.answer("always")
        }
        PillButton { height: 36; pad: 32; fontSize: Theme.textLg; primary: true; text: "Allow once"; opacity: quiet.running ? 0.4 : 1; onClicked: win.answer("once") }
      }
    }
  }
}
