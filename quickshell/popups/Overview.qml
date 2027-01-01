pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import Quickshell.Wayland
import qs
import qs.bar
import qs.services
import qs.state

// Workspace overview: a card per workspace of this monitor (as many as the left island shows), each
// window drawn where it sits, from one ScreencopyView frame taken when the panel opens (live: false).
// Everything is in a Loader on `open`, so closing drops the captures; nothing runs while it is shut.
// Opened by the active workspace dot, `qs ipc call overview toggle` or ALT+O (VM). A card goes to
// its workspace, a thumbnail focuses its window; Esc closes. Mouse (design doc: Overview): × or middle
// click closes a window, dragging a thumbnail onto a card moves it there, "+" on an empty card goes there
// and opens the launcher.
Popup {
  id: root
  signal closeRequested()
  required property HyprlandMonitor monitor
  property real screenW: 1920   // logical size of this monitor
  property real screenH: 1080
  sizeKey: "overview"
  readonly property var list: Workspaces.forMonitor(monitor?.name)
  // One more, empty, card when every workspace is in use.
  readonly property int count: list.length + (list.every(w => w.used) ? 1 : 0)
  readonly property int gridCols: Math.max(1, Math.min(count, 6))
  readonly property real cardW: (width - 2 * pad - (gridCols - 1) * 8) / gridCols
  readonly property int cardH: Math.round(cardW * screenH / screenW)
  readonly property real k: cardW / screenW

  // A thumbnail being dragged: { addr, from, item, x, y } (x, y in the cards' grid); target = card id under it.
  property var drag: null
  property int target: 0
  // Window positions come from hyprctl clients (lastIpcObject); refresh them once per opening.
  onOpenChanged: { drag = null; if (open) { Hyprland.refreshToplevels(); keys.forceActiveFocus(); } }
  function cancel() { drag = null; target = 0; }
  function drop() {
    if (drag && target && target !== drag.from) Hypr.moveWindow(drag.addr, target);
    cancel();
  }
  // After a close or a move only the layout is read again.
  Connections {
    target: Hyprland
    enabled: root.open
    function onRawEvent(event) {
      if (["closewindow", "movewindowv2", "openwindow", "changefloatingmode"].includes(event.name)) Hyprland.refreshToplevels();
    }
  }

  Loader {
    id: keys
    active: root.open
    width: parent.width
    Keys.onEscapePressed: if (root.drag) root.cancel(); else root.closeRequested()
    sourceComponent: Flickable {
      id: scroll
      width: root.width - 2 * root.pad
      height: root.height - 2 * root.pad
      contentHeight: cards.height
      contentWidth: width
      clip: true
      interactive: contentHeight > height
      boundsBehavior: Flickable.StopAtBounds
      Grid {
      id: cards
      columns: root.gridCols
      spacing: 8
      Repeater {
        model: root.count

        Column {
          id: card
          required property int index
          readonly property int wsId: index + 1
          readonly property HyprlandWorkspace ws: Hyprland.workspaces.values.find(w => w.id === wsId) ?? null
          readonly property var wins: ws?.toplevels.values ?? []
          readonly property bool current: root.monitor?.activeWorkspace?.id === wsId
          spacing: 6

          Rectangle {
            width: root.cardW
            height: root.cardH
            radius: Theme.radiusMd
            clip: true
            color: card.wins.length ? Theme.ink(0.18) : "transparent"
            readonly property bool dropping: !!root.drag && root.target === card.wsId
            border.width: card.current || dropping ? 2 : 1
            border.color: card.current || dropping ? Theme.accent : Theme.ink(card.wins.length ? 0.1 : 0.25)

            Label {
              visible: !card.wins.length
              anchors.centerIn: parent
              text: card.wsId
              font.pixelSize: Theme.textXl
              font.weight: Font.DemiBold
              color: Theme.ink(0.3)
            }
            HoverHandler { id: cardOver }
            StateLayer { area: cardHit }
            // allow-raw: workspace card
            MouseArea {
              id: cardHit
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: { const id = card.wsId; root.closeRequested(); Workspaces.goLater(id); }
            }
            PillButton {
              visible: !card.wins.length && !root.drag && cardOver.hovered
              anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 }
              height: 22
              text: "+"
              onClicked: {
                Workspaces.go(card.wsId);
                BarState.panel("launcher", "open", root.monitor?.name ?? "");
              }
            }

            Repeater {
              // The ObjectModel itself: a close or move leaves the other thumbnails (and their captures) alone.
              model: card.ws?.toplevels ?? null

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
                readonly property string addr: "0x" + modelData.address
                opacity: root.drag?.addr === addr ? 0.3 : 1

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
                // A close or a move retiles the rest: take their frame again once the new size has been drawn.
                onSizeChanged: retake.restart()
                // shortcut: a fixed wait (under ~1s the screencopy fails in the VM); retry on failure if it shows up elsewhere.
                Timer { id: retake; interval: 1000; onTriggered: shot.captureFrame() }
                StateLayer { area: winHit }
                // allow-raw: window thumbnail
                MouseArea {
                  id: winHit
                  anchors.fill: parent
                  cursorShape: root.drag ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                  acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                  preventStealing: true
                  property point from
                  property bool dragged: false
                  onPressed: mouse => { from = Qt.point(mouse.x, mouse.y); dragged = false; }
                  onPositionChanged: mouse => {
                    if (!(mouse.buttons & Qt.LeftButton) || (dragged && !root.drag)) return;   // cancelled by Esc
                    if (!dragged && Math.hypot(mouse.x - from.x, mouse.y - from.y) < 6) return;
                    dragged = true;
                    const p = mapToItem(cards, mouse.x, mouse.y);
                    root.drag = { addr: win.addr, from: card.wsId, item: win, x: p.x - from.x, y: p.y - from.y };
                    const hit = cards.childAt(p.x, p.y);
                    root.target = hit?.wsId ?? 0;
                  }
                  onReleased: if (dragged) root.drop()
                  onClicked: mouse => {
                    if (dragged) return;
                    if (mouse.button === Qt.MiddleButton) { if (Config.s.winMiddle) Hypr.closeWindow(win.addr); return; }
                    Hypr.focusWindow(win.addr);
                    root.closeRequested();
                  }
                }
                HoverHandler { id: over }
                IconButton {
                  visible: over.hovered && !root.drag
                  anchors { top: parent.top; right: parent.right; margins: 2 }
                  size: 16; iconSize: Theme.iconSm
                  color: Theme.card   // readable over a dark thumbnail
                  code: 0xF0156
                  tip: "Close"
                  onClicked: Hypr.closeWindow(win.addr)
                }
              }
            }
          }
          Label {
            leftPadding: 2
            text: card.wsId + (card.wins.length ? "  · " + card.wins.length : "")
            font.pixelSize: Theme.textSm
            font.weight: Font.DemiBold
            color: card.current ? Theme.accent : Theme.fg
          }
        }
      }
      }
    }
  }

  // The dragged thumbnail under the pointer, over every card.
  ShaderEffectSource {
    parent: root
    visible: !!root.drag
    sourceItem: root.drag?.item ?? null
    x: root.pad + (root.drag?.x ?? 0)
    y: root.pad + (root.drag?.y ?? 0)
    width: sourceItem?.width ?? 0
    height: sourceItem?.height ?? 0
  }
}
