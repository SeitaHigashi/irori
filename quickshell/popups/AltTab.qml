pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.bar
import qs.services

// The Alt+Tab panel (design doc: Alt+Tab): an icon per window in one row, the selected one shown large
// below with its title and workspace. Only that one window is captured (ScreencopyView, live: false).
// It never takes the keyboard (Hyprland's binds drive services/Switcher.qml); a click picks a window.
Popup {
  id: root
  property real screenW: 1920
  sizeKey: "alttab"
  readonly property int cell: 56
  readonly property int gap: 6
  readonly property int thumbW: 336
  readonly property int thumbH: 196
  readonly property var wins: Switcher.windows
  readonly property var sel: wins[Switcher.index] ?? null
  readonly property real rowW: wins.length * (cell + gap) - gap
  readonly property real listW: Math.min(root.width - 2 * root.pad, Math.max(thumbW, Math.min(rowW, screenW - 160)))
  spacing: 12

  function entry(w) { return DesktopEntries.heuristicLookup(w?.wayland?.appId ?? w?.lastIpcObject?.class ?? ""); }
  function workspaceName(w) {
    const n = w?.workspace?.name ?? "";
    if (!n.startsWith("special:")) return n;
    const s = n.slice(8);
    return s.charAt(0).toUpperCase() + s.slice(1);
  }

  ListView {
    id: icons
    anchors.horizontalCenter: parent.horizontalCenter
    width: Math.min(root.rowW, root.listW)
    height: root.cell
    orientation: ListView.Horizontal
    spacing: root.gap
    clip: true
    interactive: contentWidth > width
    model: root.wins
    currentIndex: Switcher.index
    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

    delegate: Rectangle {
      id: item
      required property var modelData
      required property int index
      readonly property var app: root.entry(modelData)
      readonly property string icon: app?.icon ? AppIcons.url(app.icon) : ""
      width: root.cell
      height: root.cell
      radius: Theme.radiusLg
      color: index === Switcher.index ? Theme.accentContainer : "transparent"
      border.width: index === Switcher.index ? 2 : 0
      border.color: Theme.accent

      Image {
        id: img
        anchors.centerIn: parent
        width: 40; height: 40
        sourceSize: Qt.size(80, 80)
        source: item.icon
        visible: status === Image.Ready
      }
      Rectangle {
        anchors.centerIn: parent
        visible: !img.visible
        width: 40; height: 40
        radius: Theme.radiusMd
        color: Theme.card
        Label {
          anchors.centerIn: parent
          text: (item.app?.name ?? item.modelData.wayland?.appId ?? "?").charAt(0).toUpperCase()
          font.pixelSize: Theme.textXl
          font.weight: Font.DemiBold
        }
      }
      Rectangle {
        anchors { right: parent.right; bottom: parent.bottom; margins: 2 }
        width: ws.implicitWidth + 8
        height: ws.implicitHeight
        radius: Theme.radiusXs
        color: Theme.card
        border.width: 1
        border.color: Theme.outline
        Label {
          id: ws
          anchors.centerIn: parent
          text: root.workspaceName(item.modelData).charAt(0)
          font.pixelSize: Theme.textXs
          font.weight: Font.DemiBold
        }
      }
      StateLayer { area: cellHit }
      // allow-raw: switcher icon cell
      MouseArea {
        id: cellHit
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Switcher.commit(item.index)
      }
    }
  }

  Column {
    anchors.horizontalCenter: parent.horizontalCenter
    width: root.thumbW
    spacing: 8

    Item {
      width: parent.width
      height: title.implicitHeight
      Label {
        id: title
        width: parent.width - badge.width - 8
        elide: Text.ElideRight
        text: root.sel?.title ?? ""
        font.weight: Font.DemiBold
      }
      Rectangle {
        id: badge
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: badgeText.implicitWidth + 12
        height: badgeText.implicitHeight + 2
        radius: Theme.radiusXs
        color: Theme.subtle
        Label {
          id: badgeText
          anchors.centerIn: parent
          text: root.workspaceName(root.sel)
          font.pixelSize: Theme.textXs
          font.weight: Font.DemiBold
        }
      }
    }

    Item {
      width: parent.width
      height: root.thumbH
      // The app's icon until the frame arrives (or when the window can't be captured).
      Image {
        anchors.centerIn: parent
        width: Theme.iconHero; height: Theme.iconHero
        sourceSize: Qt.size(96, 96)
        source: root.entry(root.sel)?.icon ? AppIcons.url(root.entry(root.sel).icon) : ""
        visible: !(shot.item?.hasContent ?? false)
      }
      Loader {
        id: shot
        anchors.centerIn: parent
        // Recreated per window, so an earlier window's frame never shows under the new title.
        property var target: root.open ? root.sel?.wayland ?? null : null
        onTargetChanged: { active = false; active = !!target; }
        sourceComponent: ScreencopyView {
          captureSource: shot.target
          constraintSize: Qt.size(root.thumbW, root.thumbH)
          live: false
        }
      }
    }
  }
}
