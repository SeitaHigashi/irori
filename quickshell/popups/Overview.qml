pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import Quickshell.Wayland
import qs
import qs.bar
import qs.services

// Workspace overview: a card per workspace of this monitor (as many as the left island shows), each
// window drawn where it sits, from one ScreencopyView frame taken when the panel opens (live: false).
// Everything is in a Loader on `open`, so closing drops the captures; nothing runs while it is shut.
// Opened by the active workspace dot, `qs ipc call overview toggle` or ALT+O (VM). A card goes to
// its workspace, a thumbnail focuses its window; Esc closes.
Popup {
  id: root
  signal closeRequested()
  required property HyprlandMonitor monitor
  property real screenW: 1920   // logical size of this monitor
  property real screenH: 1080
  readonly property int cardW: 176
  readonly property int cardH: Math.round(cardW * screenH / screenW)
  readonly property real k: cardW / screenW
  readonly property var ids: Workspaces.forMonitor(monitor?.name).map(w => w.id)
  width: ids.length * cardW + (ids.length - 1) * 8 + 2 * pad

  // Window positions come from hyprctl clients (lastIpcObject); refresh them once per opening.
  onOpenChanged: if (open) { Hyprland.refreshToplevels(); keys.forceActiveFocus(); }

  Loader {
    id: keys
    active: root.open
    width: parent.width
    Keys.onEscapePressed: root.closeRequested()
    sourceComponent: Row {
      spacing: 8
      Repeater {
        model: root.ids

        Column {
          id: card
          required property int modelData
          readonly property HyprlandWorkspace ws: Hyprland.workspaces.values.find(w => w.id === modelData) ?? null
          readonly property var wins: ws?.toplevels.values ?? []
          readonly property bool current: root.monitor?.activeWorkspace?.id === modelData
          spacing: 6

          Rectangle {
            width: root.cardW
            height: root.cardH
            radius: Theme.radiusMd
            clip: true
            color: card.wins.length ? Theme.ink(0.18) : "transparent"
            border.width: card.current ? 2 : 1
            border.color: card.current ? Theme.accent : Theme.ink(card.wins.length ? 0.1 : 0.25)

            Label {
              visible: !card.wins.length
              anchors.centerIn: parent
              text: card.modelData
              font.pixelSize: Theme.textXl
              font.weight: Font.DemiBold
              color: Theme.ink(0.3)
            }
            StateLayer { area: cardHit }
            // allow-raw: workspace card
            MouseArea {
              id: cardHit
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: { Workspaces.go(card.modelData); root.closeRequested(); }
            }

            Repeater {
              model: card.wins

              Rectangle {
                id: win
                required property HyprlandToplevel modelData
                readonly property var ipc: modelData.lastIpcObject
                readonly property var at: ipc?.at ?? [0, 0]
                readonly property var size: ipc?.size ?? [0, 0]
                visible: size[0] > 0
                x: Math.round((at[0] - (root.monitor?.x ?? 0)) * root.k)
                y: Math.round((at[1] - (root.monitor?.y ?? 0)) * root.k)
                width: Math.max(8, Math.round(size[0] * root.k))
                height: Math.max(8, Math.round(size[1] * root.k))
                radius: 3
                clip: true
                color: Theme.card

                Label {
                  visible: !shot.hasContent
                  x: 4; y: 3
                  width: parent.width - 8
                  elide: Text.ElideRight
                  text: win.ipc?.class ?? ""
                  font.pixelSize: Theme.textXs
                  color: Theme.fgDim
                }
                ScreencopyView {
                  id: shot
                  anchors.fill: parent
                  captureSource: win.modelData.wayland
                  live: false
                }
                StateLayer { area: winHit }
                // allow-raw: window thumbnail
                MouseArea {
                  id: winHit
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    Hypr.focusWindow(win.ipc?.address);
                    root.closeRequested();
                  }
                }
              }
            }
          }
          Label {
            leftPadding: 2
            text: card.modelData + (card.wins.length ? "  · " + card.wins.length : "")
            font.pixelSize: Theme.textSm
            font.weight: Font.DemiBold
            color: card.current ? Theme.accent : Theme.fg
          }
        }
      }
    }
  }
}
