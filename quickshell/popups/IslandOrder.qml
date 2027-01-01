pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.bar

// Settings > Islands: one column per island, side by side like the bar, listing the elements
// placed there in the order the bar shows them. Elements have no island of their own: drag a
// row by its grip to reorder it, or into another column to put it on that island. Drag a row
// below the columns into "Not on an island" to take it off the islands; drag a row from there
// into a column to put it on an island (written to Config once, on drop). Workspaces, Now
// playing, Dashboard button, REC, Power and Clock are ordinary rows like every other element.
// "+ Separator" under a column adds a hairline at its end (any number; × removes one). One
// Reset restores the builtin initial layout (plugin elements and separators end up not on an
// island). Each column lists its island in the order the bar shows it: with edge islands
// "Vertical" the right island's column is reversed, like bar/UtilityBlock.qml.
Item {
  id: root
  readonly property var groups: ["left", "center", "right"]
  readonly property var titles: ["LEFT", "CENTER", "RIGHT"]

  readonly property int gap: 14
  readonly property real colW: (width - 2 * gap) / 3
  readonly property int hintH: 22    // the hint line
  readonly property int head0: hintH + 30   // + the column titles
  readonly property int rowH: 34
  readonly property int addH: 36    // the "+ Separator" button under each column
  readonly property int poolHeadH: 26
  property var temp: null       // the three island lists while a row is dragged
  property string dragName: ""
  // Columns shown bottom-up: the right one while the edge islands are vertical (UtilityBlock reverses it).
  function flipped(g) { return g === "right" && Config.s.edgeLayout === "Vertical"; }
  function list(g) { return temp ? temp[g] : Config.ordered(g); }
  readonly property var lists: ({ "left": list("left"), "center": list("center"), "right": list("right") })
  // Elements placed on no island (in a stable order). Separators are never here.
  readonly property var pool: {
    const placed = lists.left.concat(lists.center, lists.right);
    return Config.islandNames.filter(n => !placed.includes(n));
  }
  // Every element once (plugin elements and the user's separators included). Elements keep their
  // stable order so dragging a separator does not rebuild its delegate.
  readonly property var all: {
    const seps = [];
    for (const g of groups)
      for (const n of lists[g])
        if (Config.isSeparator(n) && !seps.includes(n)) seps.push(n);
    seps.sort((a, b) => Number(a.slice(10)) - Number(b.slice(10)));
    return Config.islandNames.concat(seps);
  }
  function size(g) { return lists[g].length; }
  readonly property int maxRows: Math.max(0, ...groups.map(g => size(g)))
  readonly property int poolRows: Math.max(1, Math.ceil(pool.length / 3))
  readonly property int poolHeadY: head0 + maxRows * rowH + addH
  readonly property int poolTop: poolHeadY + poolHeadH
  implicitHeight: poolTop + poolRows * rowH + 8

  Label {
    width: parent.width - reset.width - 8
    height: root.hintH
    verticalAlignment: Text.AlignTop
    elide: Text.ElideRight
    text: "Drag the grip to reorder, into another column to put it on that island, or below to take it off the islands."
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

  SectionLabel {
    x: 0
    y: root.poolHeadY
    height: root.poolHeadH - 4
    verticalAlignment: Text.AlignBottom
    text: "Not on an island"
  }
  Label {
    visible: root.pool.length === 0 && !root.dragName
    x: 0
    y: root.poolTop
    width: root.width
    height: root.rowH
    verticalAlignment: Text.AlignVCenter
    text: "Drag a row here to take it off the islands."
    font.pixelSize: Theme.textSm
    color: Theme.fgDim
  }

  Repeater {
    model: root.all
    Item {
      id: row
      required property string modelData
      readonly property bool sep: Config.isSeparator(modelData)
      readonly property string group: root.groups.find(g => root.lists[g].includes(modelData)) ?? ""
      readonly property int col: root.groups.indexOf(group)
      readonly property bool inPool: group === ""
      // Position in the island's order, then in the column (flipped: bottom-up). Unplaced rows sit in
      // the three-column grid under the islands.
      readonly property int slot: {
        if (inPool) return root.pool.indexOf(modelData);
        const l = root.lists[group];
        const i = l.indexOf(modelData);
        return root.flipped(group) ? l.length - 1 - i : i;
      }
      readonly property bool dragging: grip.drag.active
      function homeX() {
        if (row.inPool) return (Math.max(0, row.slot) % 3) * (root.colW + root.gap);
        return row.col * (root.colW + root.gap);
      }
      function homeY() {
        if (row.inPool) return root.poolTop + Math.floor(Math.max(0, row.slot) / 3) * root.rowH;
        return root.head0 + row.slot * root.rowH;
      }
      width: root.colW
      height: root.rowH
      x: homeX()
      y: homeY()
      z: dragging ? 2 : 0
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
        code: 0xF01DD   // drag-vertical
        font.pixelSize: Theme.iconLg
        color: Theme.fgDim
      }
      // allow-raw: drag handle
      MouseArea {
        id: grip
        width: 22
        height: parent.height
        cursorShape: row.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        drag.target: row
        drag.minimumX: 0
        drag.maximumX: root.width - root.colW
        drag.minimumY: root.head0
        drag.maximumY: root.height - root.rowH
        onPositionChanged: {
          if (!drag.active) return;
          root.dragName = row.modelData;
          const inPool = row.y + row.height / 2 >= root.poolTop;
          if (inPool && row.sep) { root.temp = null; return; }
          const cur = { "left": Config.ordered("left"), "center": Config.ordered("center"), "right": Config.ordered("right") };
          for (const k of root.groups) cur[k] = cur[k].filter(n => n !== row.modelData);
          if (!inPool) {
            // Target column: the one under the row's centre.
            const g = root.groups[Math.max(0, Math.min(2, Math.floor((row.x + root.colW / 2 + root.gap / 2) / (root.colW + root.gap))))];
            const d = Math.round((row.y - root.head0) / root.rowH);   // the column slot under the row
            const n = cur[g].length + 1;   // the column's rows with this one in it
            const at = Math.max(0, Math.min(cur[g].length, root.flipped(g) ? n - 1 - d : d));
            cur[g].splice(at, 0, row.modelData);
          }
          if (!root.temp || root.groups.some(k => cur[k].join() !== root.temp[k].join())) root.temp = cur;
        }
        onReleased: {
          const name = row.modelData;
          if (root.temp) {
            const g = root.groups.find(k => root.temp[k].includes(name));
            if (g) {
              const changed = root.groups.some(k => root.temp[k].join() !== Config.ordered(k).join());
              if (changed) Config.moveItem(name, g, root.temp[g].indexOf(name));
            } else if (!row.sep && Config.placeOf(name) !== "") {
              Config.unplace(name);
            }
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
        width: parent.width - x - (row.sep ? 28 : 0)
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: row.sep ? "Separator" : Plugins.label(row.modelData)
        font.pixelSize: Theme.textMd
        font.weight: Font.Medium
        color: Theme.fg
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