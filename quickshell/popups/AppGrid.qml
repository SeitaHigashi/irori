pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.bar
import qs.services

// The launcher before typing (design doc: all apps): "Pinned" (without pins, the 6 most used) then every
// app A–Z, 6 per row. Click opens, right click: Open / Pin / the app's own actions; drag reorders pins.
Item {
  id: root
  signal launch(var entry)
  property int sel: 0
  property var menu: null     // { entry, x, y }: an app's menu
  readonly property int cols: 6
  readonly property real cellW: Math.floor(width / cols)
  readonly property int cellH: 74

  readonly property var all: [...DesktopEntries.applications.values].filter(a => !a.noDisplay).sort((a, b) => a.name.localeCompare(b.name))
  readonly property var pins: Config.s.pinnedApps.map(id => all.find(a => a.id === id)).filter(a => a)
  readonly property var lead: pins.length ? pins
    : all.filter(a => AppUsage.score(a.id) > 0).sort((a, b) => AppUsage.score(b.id) - AppUsage.score(a.id)).slice(0, cols)
  readonly property var flat: lead.concat(all)
  // Flat indices by grid line, for up / down across the two sections.
  readonly property var lines: {
    const out = [];
    for (const [from, n] of [[0, lead.length], [lead.length, all.length]])
      for (let i = 0; i < n; i += cols) out.push(Array.from({ length: Math.min(cols, n - i) }, (_, k) => from + i + k));
    return out;
  }

  implicitHeight: Math.max(Math.min(500, col.implicitHeight), menu ? box.height : 0)

  function move(dx, dy) {
    menu = null;
    if (!flat.length) return;
    if (dx) sel = (sel + dx + flat.length) % flat.length;
    if (dy) {
      const l = lines.findIndex(r => r.includes(sel));
      const next = lines[Math.max(0, Math.min(lines.length - 1, l + dy))];
      sel = next[Math.min(next.length - 1, lines[l].indexOf(sel))];
    }
    const cell = sel < lead.length ? head.itemAt(sel) : rest.itemAt(sel - lead.length);
    if (!cell) return;
    const y = cell.mapToItem(col, 0, 0).y;
    if (y < scroll.contentY) scroll.contentY = Math.max(0, y - 20);
    else if (y + cell.height > scroll.contentY + scroll.height) scroll.contentY = y + cell.height - scroll.height;
  }
  function run() { if (flat[sel]) launch(flat[sel]); }
  function reset() { sel = 0; menu = null; scroll.contentY = 0; }

  function isPinned(id) { return Config.s.pinnedApps.includes(id); }
  function togglePin(id) {
    Config.set("pinnedApps", isPinned(id) ? Config.s.pinnedApps.filter(x => x !== id) : Config.s.pinnedApps.concat([id]));
  }
  // Drop a dragged pin at the cell under (x, y) of the pinned grid.
  function movePin(id, x, y) {
    const to = Math.max(0, Math.min(pins.length - 1, Math.floor(y / cellH) * cols + Math.max(0, Math.min(cols - 1, Math.floor(x / cellW)))));
    const list = pins.map(a => a.id).filter(x => x !== id);
    list.splice(to, 0, id);
    Config.set("pinnedApps", list);
  }

  component Cell: Item {
    id: cell
    required property var modelData
    required property int index
    property int at: index      // place in `flat`
    property bool draggable: false
    width: root.cellW
    height: root.cellH
    z: hit.dragging ? 2 : 0
    Rectangle {
      id: face
      width: parent.width
      height: parent.height
      radius: Theme.radiusMd
      color: root.sel === cell.at || hit.dragging ? Theme.accentContainer : "transparent"
      AppIcon { anchors.horizontalCenter: parent.horizontalCenter; y: 8; size: 36; icon: cell.modelData.icon; name: cell.modelData.name }
      Label {
        x: 4; y: 52
        width: parent.width - 8
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: cell.modelData.name
        font.pixelSize: Theme.textSm
      }
    }
    // allow-raw: app tile: click, right click, drag to reorder pins
    MouseArea {
      id: hit
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      preventStealing: cell.draggable
      property point from
      property bool dragging: false
      onEntered: if (!root.menu) root.sel = cell.at
      onPressed: mouse => { from = Qt.point(mouse.x, mouse.y); dragging = false; }
      onPositionChanged: mouse => {
        if (!cell.draggable || !(mouse.buttons & Qt.LeftButton)) return;
        if (!dragging && Math.hypot(mouse.x - from.x, mouse.y - from.y) < 6) return;
        dragging = true;
        face.x = mouse.x - from.x;
        face.y = mouse.y - from.y;
      }
      onReleased: mouse => {
        if (!dragging) return;
        const p = mapToItem(head.parent, mouse.x, mouse.y);
        face.x = 0; face.y = 0;
        root.movePin(cell.modelData.id, p.x, p.y);
      }
      onClicked: mouse => {
        if (dragging) return;
        if (mouse.button === Qt.RightButton) {
          const p = mapToItem(root, mouse.x, mouse.y);
          root.sel = cell.at;
          root.menu = { entry: cell.modelData, x: p.x, y: p.y };
        } else root.launch(cell.modelData);
      }
    }
  }

  Flickable {
    id: scroll
    width: parent.width
    height: root.height > 0 ? root.height : Math.min(500, col.implicitHeight)
    contentHeight: col.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    onContentYChanged: root.menu = null
    Column {
      id: col
      width: parent.width
      spacing: 4
      SectionLabel { visible: root.lead.length > 0; leftPadding: 4; text: root.pins.length ? "PINNED" : "FREQUENT" }
      Grid {
        columns: root.cols
        Repeater {
          id: head
          model: root.lead
          Cell { draggable: root.pins.length > 0 }
        }
      }
      SectionLabel { leftPadding: 4; topPadding: 4; text: "ALL APPS" }
      Grid {
        columns: root.cols
        Repeater {
          id: rest
          model: root.all
          Cell { at: root.lead.length + index }
        }
      }
    }
  }

  // An app's menu, at the pointer, kept inside the panel. A click elsewhere in the grid closes it.
  // allow-raw: outside click closes the app menu
  MouseArea { anchors.fill: parent; visible: !!root.menu; acceptedButtons: Qt.AllButtons; onClicked: root.menu = null }
  Rectangle {
    id: box
    visible: !!root.menu
    width: 200
    height: items.implicitHeight + 20
    x: Math.max(0, Math.min(root.menu?.x ?? 0, root.width - width))
    y: Math.max(0, Math.min(root.menu?.y ?? 0, root.height - height))
    radius: Theme.radiusLg
    color: Theme.card
    border.color: Theme.outline
    // allow-raw: swallows clicks on the menu's own surface
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    Column {
      id: items
      x: 10; y: 10
      width: parent.width - 20
      MenuRow { text: "Open"; onClicked: root.launch(root.menu.entry) }
      MenuRow {
        text: root.menu && root.isPinned(root.menu.entry.id) ? "Unpin" : "Pin to top"
        onClicked: { root.togglePin(root.menu.entry.id); root.menu = null; }
      }
      Repeater {
        model: root.menu?.entry.actions ?? []
        MenuRow {
          required property var modelData
          text: modelData.name
          onClicked: { const a = modelData, e = root.menu.entry; AppUsage.record(e.id); Hypr.launch(a.command, e.workingDirectory); root.launch(null); }
        }
      }
    }
  }
}
