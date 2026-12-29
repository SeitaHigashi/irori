import QtQuick
import QtQuick.Window
import qs
import qs.services

// Tab focus ring (design doc: focus): Tab / Shift+Tab walk the open panel's controls top to bottom,
// Enter / Space click, ← → move a slider or a segmented control. Loaded (by Bar, Sheet) only after a Tab; a pointer
// move takes it away. A text field keeps its own keys.
Item {
  id: root
  property var bar: null
  property Item island: null        // the island showing the panel
  property Item target: null
  property int index: 0
  property Item restore: null       // what had the keyboard (a panel's search field)
  property rect box
  property Item scroller: null   // the nested list holding the target; the frame follows it as it scrolls
  Connections { target: root.scroller; function onContentYChanged() { root.place(); } }

  focus: true

  function list() {
    // Surfaces that hold other targets (the island, a panel's click catcher) are not controls.
    // The island's own row and surfaces are not the panel's controls.
    const inRow = it => { for (let p = it; p; p = p.parent) if (p === island.contentRow) return true; return false; };
    const all = Targets.collect(island, root, false)
      .filter(t => t.item !== restore && t.item.parent !== island && !inRow(t.item));
    return all.filter(t => !(t.item instanceof MouseArea && t.item.cursorShape === Qt.ArrowCursor))
      .sort((a, b) => Math.round((a.r.y + a.r.h / 2) / 12) - Math.round((b.r.y + b.r.h / 2) / 12) || a.r.x - b.r.x);
  }
  function start(d) {
    restore = Window.activeFocusItem;
    move(d);
  }
  function move(d) {
    const all = list();
    if (!all.length) { back(); return; }
    let i = all.findIndex(t => t.item === target);
    i = i < 0 ? (d > 0 ? 0 : all.length - 1) : i + d;
    // Shift+Tab before the first one goes back to the search field.
    if (i < 0 && (restore instanceof TextInput)) { back(); return; }
    select(all, (i + all.length) % all.length);
  }
  function select(all, i) {
    index = i;
    target = all[i].item;
    island.reveal(target);
    revealNested();
    if (target instanceof TextInput || target instanceof TextEdit) target.forceActiveFocus();
    else forceActiveFocus();
    place();
  }
  // A list inside the panel (lyric lines) scrolls its own target into view. The outermost one of a bar island is
  // the island's scroller, which reveal() handles.
  function revealNested() {
    const lists = [];
    for (let p = target.parent; p && p !== island; p = p.parent) if (p.clip && p.contentY !== undefined) lists.push(p);
    if (island.contentRow) lists.pop();
    scroller = lists[0] ?? null;
    for (const list of lists) {
      const y = target.mapToItem(list, 0, 0).y;
      if (y < 0) list.contentY += y - 8;
      else if (y + target.height > list.height) list.contentY += y + target.height - list.height + 8;
    }
  }
  function place() {
    if (!target) return;
    const p = target.mapToItem(root, 0, 0);
    box = Qt.rect(p.x, p.y, target.width, target.height);
  }
  // Give the keyboard back, pass on the key that ended the ring, and go away.
  function back(key, text, modifiers) {
    if (restore && restore.visible) restore.forceActiveFocus();
    if (key !== undefined) bar.sendKey(key, text, modifiers);
    bar.tabbing = false;
  }
  function settleSoon() { settle.restart(); }

  // After an action the panel may rebuild or resize: find the ring's place again.
  Timer {
    id: settle
    interval: Theme.motionSlow + 40
    onTriggered: {
      const all = root.list();
      if (!all.length) { root.back(); return; }
      const i = all.findIndex(t => t.item === root.target);
      root.select(all, i >= 0 ? i : Math.min(root.index, all.length - 1));
    }
  }

  Keys.onPressed: event => {
    const k = event.key;
    if (k === Qt.Key_Tab || k === Qt.Key_Backtab || [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta].includes(k)) return;   // Bar handles Tab
    event.accepted = true;
    if (!target) return;
    if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) { if (!target.noClick) bar.sendClick(target); return; }   // noClick: a slider, ← → only
    if ((k === Qt.Key_Left || k === Qt.Key_Right) && typeof target.step === "function") {
      const d = k === Qt.Key_Right ? 1 : -1;
      const all = list();
      if (target.step(d)) { index = all.findIndex(t => t.item === target) + d; target = null; settle.restart(); }
      return;
    }
    // Anything else (Esc, typing) is for whoever had the keyboard.
    back(k, event.text, event.modifiers);
  }

  Rectangle {
    visible: !!root.target && root.target.visible
    x: root.box.x - 4
    y: root.box.y - 4
    width: root.box.width + 8
    height: root.box.height + 8
    radius: (root.target?.parent?.radius ?? Theme.radiusSm) + 4
    color: "transparent"
    border.color: Theme.accent
    border.width: 2
  }
}
