pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.bar

// Settings > Islands: one column per island, side by side like the bar. Drag a row by its grip to
// reorder it, or into another column to move it to that island (written to Config once, on drop);
// the switch shows or hides it. Workspaces and Now playing only reorder within their own island
// (the other columns dim while one is dragged). REC and power are fixed rows, drawn with a lock;
// the clock can move but not hide (the recording strip keeps it). "+ Separator" under a column adds a
// hairline at its end (any number; × removes one). One Reset restores all three (and drops the separators).
// Each column lists its island in the order the bar shows it: with edge islands "Vertical" the right island's
// column is reversed (power at the top, REC at the bottom), like bar/UtilityBlock.qml.
Item {
  id: root
  readonly property var groups: ["left", "center", "right"]
  readonly property var titles: ["LEFT", "CENTER", "RIGHT"]
  readonly property var head: ({ "right": ["REC"] })
  readonly property var tail: ({ "right": ["Power"] })
  readonly property var noSwitch: ["Clock"]

  readonly property int gap: 14
  readonly property real colW: (width - 2 * gap) / 3
  readonly property int hintH: 22    // the hint line
  readonly property int head0: hintH + 30   // + the column titles
  readonly property int rowH: 34
  property var temp: null       // the three lists while a row is dragged
  property string dragName: ""
  // Columns shown bottom-up: the right one while the edge islands are vertical (UtilityBlock reverses it).
  function flipped(g) { return g === "right" && Config.s.edgeLayout === "Vertical"; }
  function list(g) { return temp ? temp[g] : Config.ordered(g); }
  readonly property var lists: ({ "left": list("left"), "center": list("center"), "right": list("right") })
  // Every element once (plugin elements and the user's separators included) plus the fixed rows.
  readonly property var all: ["REC"].concat(Config.defaults.left, Config.defaults.center, Config.defaults.right, ["Power"],
    lists.left, lists.center, lists.right).filter((n, i, a) => a.indexOf(n) === i)
  function size(g) { return (head[g] ?? []).length + lists[g].length + (tail[g] ?? []).length; }
  readonly property int addH: 36    // the "+ Separator" button under each column
  implicitHeight: head0 + Math.max(size("left"), size("center"), size("right")) * rowH + addH

  // Can `name` go to column `g`?
  function allowed(name, g) { return !Config.stay[name] || Config.stay[name] === g; }

  Label {
    width: parent.width - reset.width - 8
    height: root.hintH
    verticalAlignment: Text.AlignTop
    elide: Text.ElideRight
    text: "Drag the grip to reorder, or into another column to move it to that island."
    font.pixelSize: Theme.textSm
    color: Theme.fgDim
  }
  Label {
    id: reset
    anchors.right: parent.right
    height: root.hintH
    verticalAlignment: Text.AlignTop
    text: "Reset"
    font.pixelSize: Theme.textSm
    color: resetArea.containsMouse ? Theme.fg : Theme.fgDim
    // allow-raw: text-only link label
    MouseArea { id: resetArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Config.resetIslands() }
    Halo { area: resetArea }
  }

  Repeater {
    model: 3
    SectionLabel {
      required property int index
      x: index * (root.colW + root.gap)
      y: root.hintH
      height: root.head0 - root.hintH
      verticalAlignment: Text.AlignBottom
      bottomPadding: 4
      opacity: root.dragName && !root.allowed(root.dragName, root.groups[index]) ? 0.35 : 1
      text: root.titles[index]
    }
  }

  Repeater {
    model: 3
    PillButton {
      required property int index
      readonly property string group: root.groups[index]
      visible: !root.dragName
      x: index * (root.colW + root.gap)
      y: root.head0 + root.size(group) * root.rowH + 6
      height: 26
      pad: 20
      fontSize: Theme.textSm
      text: "+ Separator"
      onClicked: Config.addSeparator(group)
    }
  }

  Repeater {
    model: root.all
    Item {
      id: row
      required property string modelData
      readonly property bool locked: modelData === "REC" || modelData === "Power"
      readonly property bool sep: Config.isSeparator(modelData)
      readonly property string group: locked ? "right" : root.groups.find(g => root.lists[g].includes(modelData)) ?? ""
      readonly property int col: root.groups.indexOf(group)
      // Position in the island's order (REC first), then in the column (flipped: bottom-up).
      readonly property int pos: {
        if (!group) return 0;   // not in any island (a plugin being switched off)
        const h = root.head[group] ?? [];
        if (h.includes(modelData)) return h.indexOf(modelData);
        const t = root.tail[group] ?? [];
        if (t.includes(modelData)) return h.length + root.lists[group].length + t.indexOf(modelData);
        return h.length + root.lists[group].indexOf(modelData);
      }
      readonly property int slot: group && root.flipped(group) ? root.size(group) - 1 - pos : pos
      readonly property bool on: locked || Config.island(modelData)
      readonly property bool dragging: grip.drag.active
      function homeX() { return col * (root.colW + root.gap); }
      function homeY() { return root.head0 + slot * root.rowH; }
      visible: col >= 0
      width: root.colW
      height: root.rowH
      x: homeX()
      y: homeY()
      z: dragging ? 2 : 0
      opacity: root.dragName && !dragging && !root.allowed(root.dragName, group) ? 0.35 : 1
      Behavior on x { enabled: !row.dragging; NumberAnimation { duration: Theme.motionBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.moveCurve } }
      Behavior on y { enabled: !row.dragging; NumberAnimation { duration: Theme.motionBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.moveCurve } }

      Rectangle {
        anchors.fill: parent
        visible: row.dragging
        radius: Theme.radiusSm
        color: Theme.card
        border.color: Theme.accent
      }
      Divider { visible: !row.dragging; anchors.bottom: parent.bottom; color: Theme.ink(0.06) }

      Icon {
        x: 2
        anchors.verticalCenter: parent.verticalCenter
        code: row.locked ? 0xF033E : 0xF01DD   // lock / drag-vertical
        font.pixelSize: row.locked ? Theme.iconSm : Theme.iconLg
        color: Theme.fgDim
      }
      // allow-raw: drag handle
      MouseArea {
        id: grip
        width: 22
        height: parent.height
        enabled: !row.locked
        cursorShape: row.locked ? Qt.ArrowCursor : row.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        drag.target: row
        drag.minimumX: 0
        drag.maximumX: root.width - root.colW
        drag.minimumY: root.head0
        drag.maximumY: root.height - root.rowH
        onPositionChanged: {
          if (!drag.active) return;
          root.dragName = row.modelData;
          // Target column: the one under the row's centre, if this element may go there.
          let g = root.groups[Math.max(0, Math.min(2, Math.floor((row.x + root.colW / 2 + root.gap / 2) / (root.colW + root.gap))))];
          if (!root.allowed(row.modelData, g)) g = row.group;
          const cur = { "left": Config.ordered("left"), "center": Config.ordered("center"), "right": Config.ordered("right") };
          for (const k of root.groups) cur[k] = cur[k].filter(n => n !== row.modelData);
          const h = (root.head[g] ?? []).length;
          const d = Math.round((row.y - root.head0) / root.rowH);   // the column slot under the row
          const n = h + cur[g].length + 1 + (root.tail[g] ?? []).length;   // the column's rows with this one in it
          const at = Math.max(0, Math.min(cur[g].length, (root.flipped(g) ? n - 1 - d : d) - h));
          cur[g].splice(at, 0, row.modelData);
          if (!root.temp || root.groups.some(k => cur[k].join() !== root.temp[k].join())) root.temp = cur;
        }
        onReleased: {
          if (root.temp) {
            const g = root.groups.find(k => root.temp[k].includes(row.modelData));
            const changed = root.groups.some(k => root.temp[k].join() !== Config.ordered(k).join());
            if (changed) Config.moveItem(row.modelData, g, root.temp[g].indexOf(row.modelData));
          }
          root.temp = null;
          root.dragName = "";
          row.x = Qt.binding(() => row.homeX());
          row.y = Qt.binding(() => row.homeY());
        }
      }
      // Plugin elements ("<id>/<name>") carry a puzzle mark and their plugin.json name.
      readonly property bool plugin: !!Plugins.part(modelData)
      Icon {
        visible: row.plugin
        x: 26
        anchors.verticalCenter: parent.verticalCenter
        code: 0xF0431   // puzzle
        font.pixelSize: Theme.iconSm
        color: Theme.fgDim
      }
      Label {
        x: row.plugin ? 44 : 26
        width: parent.width - x - (sw.visible ? sw.width + 6 : row.sep ? 28 : 0)
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: row.sep ? "Separator" : Plugins.label(row.modelData)
        font.pixelSize: Theme.textMd
        font.weight: Font.Medium
        color: row.locked || !row.on ? Theme.fgDim : Theme.fg
      }
      Switch {
        id: sw
        visible: !row.locked && !row.sep && !root.noSwitch.includes(row.modelData)
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        on: row.on
        onToggled: Config.setIsland(row.modelData, !on)
      }
      IconButton {
        visible: row.sep && !row.dragging
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        size: 22
        iconSize: Theme.iconSm
        color: "transparent"
        code: 0xF0156   // close
        tip: "Remove separator"
        onClicked: Config.removeSeparator(row.modelData)
      }
    }
  }
}
