pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import qs
import qs.bar
import qs.services

// A window's menu, under the island of the "Windows" element (design doc: window list).
Popup {
  id: root
  property string address: ""   // "0x…"
  signal closeRequested()
  readonly property HyprlandToplevel win: Hyprland.toplevels.values.find(w => "0x" + w.address === address) ?? null
  readonly property var ipc: win?.lastIpcObject
  sizeKey: "winmenu"
  pad: Theme.panelPadList
  spacing: 2
  // floating / pinned / fullscreen come from lastIpcObject: read them again on each opening.
  onOpenChanged: if (open) Hyprland.refreshToplevels()
  onWinChanged: if (open && !win) closeRequested()

  function act(fn, arg) { fn(address, arg); closeRequested(); }

  Label {
    width: parent.width
    height: 28
    leftPadding: 10
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
    text: root.win?.title ?? ""
    font.pixelSize: Theme.textMd
    font.weight: Font.DemiBold
  }
  MenuRow { code: 0xF05AF; text: "Maximize"; checked: root.ipc?.fullscreen === 1; onClicked: root.act(Hypr.maximize) }
  MenuRow { code: 0xF0293; text: "Fullscreen"; checked: root.ipc?.fullscreen === 2; onClicked: root.act(Hypr.fullscreen) }
  MenuRow { code: 0xF05B2; text: "Float"; checked: !!root.ipc?.floating; onClicked: root.act(Hypr.toggleFloat) }
  MenuRow { code: 0xF0403; text: "Show on every workspace"; enabled: !!root.ipc?.floating; checked: !!root.ipc?.pinned; onClicked: root.act(Hypr.togglePin) }
  Label { leftPadding: 10; topPadding: 4; text: "Send to workspace"; font.pixelSize: Theme.textSm; color: Theme.fgDim }
  Flow {
    width: parent.width
    leftPadding: 8
    spacing: 4
    Repeater {
      model: root.open ? Workspaces.forMonitor(root.win?.monitor?.name) : []
      PillButton {
        required property var modelData
        readonly property bool here: root.win?.workspace?.id === modelData.id
        width: 24; height: 24
        text: modelData.id
        primary: here
        onClicked: root.act(Hypr.moveWindow, modelData.id)
      }
    }
    PillButton {
      width: 24; height: 24
      text: "+"
      // The first workspace with no window.
      onClicked: {
        const used = Hyprland.toplevels.values.map(w => w.workspace?.id);
        let id = 1;
        while (used.includes(id)) id++;
        root.act(Hypr.moveWindow, id);
      }
    }
  }
  Divider {}
  MenuRow { code: 0xF0156; text: "Close"; danger: true; onClicked: root.act(Hypr.closeWindow) }
}
