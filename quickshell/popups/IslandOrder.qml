pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.bar

// One island's column in Settings > Islands: drag a row by its grip to reorder it within the
// island (written to Config once, on drop), the switch shows or hides it. `head` / `tail` are
// fixed rows (REC, power), drawn with a lock; `noSwitch` rows can move but not hide (Clock).
Item {
  id: root
  property string group
  property string title
  property var head: []
  property var tail: []
  property var noSwitch: []

  readonly property int head0: 30   // the title row
  readonly property int rowH: 34
  property var temp: null   // the order while a row is dragged
  readonly property var list: temp ?? Config.ordered(group)
  readonly property var all: head.concat(Config.defaults[group] ?? [], tail)
  implicitHeight: head0 + all.length * rowH

  Label {
    anchors.bottom: reset.bottom
    bottomPadding: 4
    text: root.title
    font.pixelSize: 11
    font.weight: Font.DemiBold
    font.letterSpacing: 0.66
    color: Theme.fgDim
  }
  Label {
    id: reset
    anchors.right: parent.right
    height: root.head0
    verticalAlignment: Text.AlignBottom
    bottomPadding: 4
    text: "Reset"
    font.pixelSize: 11
    color: resetArea.containsMouse ? Theme.fg : Theme.fgDim
    MouseArea { id: resetArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Config.resetOrder(root.group) }
  }

  Repeater {
    model: root.all
    Item {
      id: row
      required property string modelData
      readonly property bool locked: root.head.includes(modelData) || root.tail.includes(modelData)
      readonly property int slot: root.head.includes(modelData) ? root.head.indexOf(modelData)
        : root.tail.includes(modelData) ? root.head.length + root.list.length + root.tail.indexOf(modelData)
        : root.head.length + root.list.indexOf(modelData)
      readonly property bool on: locked || Config.island(modelData)
      readonly property bool dragging: grip.drag.active
      function home() { return root.head0 + slot * root.rowH; }
      width: root.width
      height: root.rowH
      y: home()
      z: dragging ? 2 : 0
      Behavior on y { enabled: !row.dragging; NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }

      Rectangle {
        anchors.fill: parent
        visible: row.dragging
        radius: 6
        color: "white"
        border.color: Theme.accent
      }
      Rectangle { visible: !row.dragging; anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(0, 0, 0, 0.06) }

      Icon {
        id: gripIcon
        x: 2
        anchors.verticalCenter: parent.verticalCenter
        code: row.locked ? 0xF033E : 0xF01DD   // lock / drag-vertical
        font.pixelSize: row.locked ? 12 : 16
        color: Theme.fgDim
      }
      MouseArea {
        id: grip
        width: 22
        height: parent.height
        enabled: !row.locked
        cursorShape: row.locked ? Qt.ArrowCursor : row.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        drag.target: row
        drag.axis: Drag.YAxis
        drag.minimumY: root.head0 + root.head.length * root.rowH
        drag.maximumY: root.head0 + (root.head.length + root.list.length - 1) * root.rowH
        onPositionChanged: {
          if (!drag.active) return;
          const n = root.list.length;
          const at = Math.max(0, Math.min(n - 1, Math.round((row.y - root.head0) / root.rowH) - root.head.length));
          const o = root.list.filter(x => x !== row.modelData);
          o.splice(at, 0, row.modelData);
          if (o.join() !== root.list.join()) root.temp = o;
        }
        onReleased: {
          if (root.temp && root.temp.join() !== Config.ordered(root.group).join()) Config.setOrder(root.group, root.temp);
          root.temp = null;
          row.y = Qt.binding(() => row.home());
        }
      }
      // Plugin elements ("<id>/<name>") carry a puzzle mark and their plugin.json name.
      readonly property bool plugin: !!Plugins.part(modelData)
      Icon {
        visible: row.plugin
        x: 26
        anchors.verticalCenter: parent.verticalCenter
        code: 0xF0431   // puzzle
        font.pixelSize: 13
        color: Theme.fgDim
      }
      Label {
        x: row.plugin ? 44 : 26
        width: parent.width - x - (sw.visible ? sw.width + 6 : 0)
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: Plugins.label(row.modelData)
        font.pixelSize: 12
        font.weight: Font.Medium
        color: row.locked || !row.on ? Theme.fgDim : Theme.fg
      }
      Switch {
        id: sw
        visible: !row.locked && !root.noSwitch.includes(row.modelData)
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        on: row.on
        onToggled: Config.setIsland(row.modelData, !on)
      }
    }
  }
}
