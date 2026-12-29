pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import qs
import qs.popups
import qs.services

// Left: workspaces + monitor name, and any element moved here (Settings > Islands; bar/Element.qml).
// Edge islands "Vertical" stacks them in one column hanging from the top-left corner (the island shape
// is unchanged) and opens its panels to the right of the column; Peek's "prev → active" turns downward.
Island {
  id: root
  signal overviewClicked()
  required property HyprlandMonitor monitor
  property int prevWs: 0
  readonly property var list: Workspaces.forMonitor(monitor?.name)

  name: "left"
  ownParts: ({ "Workspaces": partWorkspaces })
  vertical: Config.s.edgeLayout === "Vertical"
  panelBeside: vertical
  edge: -1
  rowClick: true   // empty space in the row toggles the Overview, like the active dot
  onClicked: overviewClicked()
  leftPad: vertical ? 9 : 12
  rightPad: vertical ? 9 : 12
  rowHeight: vertical ? grid.implicitHeight : Theme.islandHeight

  // Grid, not Row / Column: one element set for both directions (children carry no anchors).
  Grid {
    id: grid
    anchors.verticalCenter: parent.verticalCenter
    columns: root.vertical ? 1 : 99
    topPadding: root.vertical ? 7 : 0
    bottomPadding: root.vertical ? 10 : 0
    spacing: 6
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter

    // The elements placed here in the user's order (Settings > Islands), one Loader each (a new order
    // rebuilds them); Peek's "prev → active" follows them (only one set shows at a time).
    Repeater {
      model: Config.ordered("left")
      Element {
        required property string modelData
        name: modelData
        island: root
      }
    }

    Label {
      visible: root.compact
      text: root.prevWs
      font.pixelSize: Theme.textMd
      color: Theme.fgDim
    }
    Icon { visible: root.compact; code: root.vertical ? 0xF0045 : 0xF0054; font.pixelSize: Theme.iconSm }
    Rectangle {
      visible: root.compact
      width: 22; height: 22; radius: 11
      color: Theme.accent
      Label {
        anchors.centerIn: parent
        text: root.monitor?.activeWorkspace?.id ?? ""
        font.pixelSize: Theme.textSm
        font.weight: Font.DemiBold
        color: Theme.onAccent
      }
    }
  }

  Component {
    id: partWorkspaces
    Grid {
      property bool shown: !root.compact && Config.island("Workspaces")
      columns: root.vertical ? 1 : 99
      spacing: 6
      horizontalItemAlignment: Grid.AlignHCenter
      verticalItemAlignment: Grid.AlignVCenter
      Repeater {
        model: root.compact || !Config.island("Workspaces") ? [] : root.list

        Rectangle {
          required property var modelData
          width: 22; height: 22; radius: 11
          color: modelData.active ? Theme.accent : modelData.used ? Theme.ink(0.07) : "transparent"
          border.width: 1
          border.color: modelData.active ? Theme.accent : modelData.used ? "transparent" : Theme.ink(0.25)

          Label {
            anchors.centerIn: parent
            text: parent.modelData.id
            font.pixelSize: Theme.textSm
            font.weight: Font.DemiBold
            color: parent.modelData.active ? Theme.onAccent : parent.modelData.used ? Theme.fg : Theme.fgDim
          }
          StateLayer { area: dotHit; accent: parent.modelData.active }
          // allow-raw: workspace dot in the island row
          MouseArea {
            id: dotHit
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            // The active dot opens the workspace overview; the others switch as before.
            onClicked: parent.modelData.active ? root.overviewClicked() : Workspaces.go(parent.modelData.id)
          }
        }
      }
    }
  }
}
