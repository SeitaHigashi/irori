pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import qs
import qs.services

// Left: workspaces + monitor name. Edge islands "Vertical" stacks them in one column hanging from
// the top-left corner (the island shape is unchanged); Peek's "prev → active" turns downward.
Island {
  id: root
  signal overviewClicked()
  required property HyprlandMonitor monitor
  property bool compact: false   // Peek: "prev → active"
  property int prevWs: 0
  readonly property var list: Workspaces.forMonitor(monitor?.name)
  readonly property bool vertical: Config.s.edgeLayout === "Vertical"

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

    // Workspaces and the monitor name in the user's order (Settings > Islands), one Loader each;
    // Peek's "prev → active" follows them (only one set shows at a time).
    Repeater {
      model: Config.ordered("left")
      Loader {
        required property string modelData
        sourceComponent: root.parts[modelData] ?? null
        visible: item?.shown ?? false   // each part sets `shown`
        // A plugin element ("<id>/<name>") is a PluginElement instead.
        Component.onCompleted: if (!root.parts[modelData]) setSource(Qt.resolvedUrl("PluginElement.qml"), { key: modelData, island: root })
      }
    }

    Label {
      visible: root.compact
      text: root.prevWs
      font.pixelSize: 12
      color: Theme.fgDim
    }
    Icon { visible: root.compact; code: root.vertical ? 0xF0045 : 0xF0054; font.pixelSize: 12 }
    Rectangle {
      visible: root.compact
      width: 22; height: 22; radius: 11
      color: Theme.accent
      Label {
        anchors.centerIn: parent
        text: root.monitor?.activeWorkspace?.id ?? ""
        font.pixelSize: 11
        font.weight: Font.DemiBold
        color: "white"
      }
    }
  }

  readonly property var parts: ({ "Workspaces": partWorkspaces, "Monitor name": partMonitor })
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
          color: modelData.active ? Theme.accent : modelData.used ? Qt.rgba(0, 0, 0, 0.07) : "transparent"
          border.width: 1
          border.color: modelData.active ? Theme.accent : modelData.used ? "transparent" : Qt.rgba(0, 0, 0, 0.25)

          Label {
            anchors.centerIn: parent
            text: parent.modelData.id
            font.pixelSize: 11
            font.weight: Font.DemiBold
            color: parent.modelData.active ? "white" : parent.modelData.used ? "#222222" : Theme.fgDim
          }
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            // The active dot opens the workspace overview; the others switch as before.
            onClicked: parent.modelData.active ? root.overviewClicked() : Workspaces.go(parent.modelData.id)
          }
        }
      }
    }
  }
  // Turned 90° in the column, where it would not fit across.
  Component {
    id: partMonitor
    Item {
      property bool shown: !root.compact && Config.island("Monitor name")
      width: root.vertical ? monName.implicitHeight : monName.implicitWidth + 4
      height: root.vertical ? monName.implicitWidth + 4 : monName.implicitHeight
      Label {
        id: monName
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: root.vertical ? 0 : 2   // the old 4px left padding
        rotation: root.vertical ? 90 : 0
        text: root.monitor?.name ?? ""
        font.family: Theme.mono
        font.pixelSize: 11
        color: Theme.fgDim
      }
    }
  }
}
