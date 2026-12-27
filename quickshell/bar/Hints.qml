pragma ComponentBehavior: Bound
import QtQuick
import qs

// Keyboard hint mode (design doc: keyboard control (hint mode)): labels every clickable item in the bar
// window and clicks the one whose label is typed. Nothing opts in: the item tree under `scope` is walked
// for visible, enabled MouseAreas and text fields, and the click is a real (synthetic) mouse event, so
// handlers that read mouse.button / x / y behave as with the pointer. Loaded by Bar only while on.
Item {
  id: root
  property var bar: null      // the Bar window (hinting, popup, hover)
  property Item scope: null   // what to scan: the bar's content item
  property var targets: []    // { label, x, y (label centre, in scope), item, px, py (click point, in item) }
  property string typed: ""
  property int frac: 0        // 1..10: click at frac/10 of the width (digit typed before a label)
  property Item restoreFocus: null
  property var clicker: null
  readonly property string chars: "asdfghjkl"

  focus: true
  function start() {
    restoreFocus = Window.activeFocusItem;
    forceActiveFocus();
    scanTimer.restart();
  }
  function finish(closePanel) {
    if (closePanel) bar.popup = "";
    // Give the keyboard back to what had it (a panel's search field) unless something else took it.
    const f = activeFocus && restoreFocus && restoreFocus.visible ? restoreFocus : null;
    // A panel left open stays up like one opened over IPC, until the pointer has been over the bar.
    if (bar.popup) bar.remoteOpen = !bar.pointerInside;
    bar.hinting = false;   // unloads this item
    if (f) f.forceActiveFocus();
  }
  // A text field took the keyboard (one we clicked, a panel's search): done, the keys are for it.
  // Anything else (a page that handles Esc / arrows) gets it back when the mode ends.
  onActiveFocusChanged: {
    if (activeFocus || !bar?.hinting) return;
    const f = Window.activeFocusItem;
    if (f instanceof TextInput || f instanceof TextEdit) { finish(false); return; }
    if (f) restoreFocus = f;
    Qt.callLater(() => { if (bar?.hinting) forceActiveFocus(); });
  }

  // Wait for the islands / a panel to finish moving before measuring.
  Timer { id: scanTimer; interval: Theme.motionSlow + 40; onTriggered: root.scan() }

  function rectIn(it) {
    const p = it.mapToItem(scope, 0, 0);
    return { x: p.x, y: p.y, w: it.width, h: it.height };
  }
  function cut(a, b) {
    const x = Math.max(a.x, b.x), y = Math.max(a.y, b.y);
    return { x, y, w: Math.min(a.x + a.w, b.x + b.w) - x, h: Math.min(a.y + a.h, b.y + b.h) - y };
  }
  function inside(r, x, y) { return x >= r.x && x < r.x + r.w && y >= r.y && y < r.y + r.h; }
  function clickable(it) {
    if (it instanceof MouseArea)
      return it.enabled && it.acceptedButtons !== Qt.NoButton && !it.drag.target;
    if (it instanceof TextInput || it instanceof TextEdit) return it.enabled && !it.readOnly;
    return false;
  }

  function scan() {
    const found = [];
    const all = { x: 0, y: 0, w: scope.width, h: scope.height };
    const walk = (it, clipR) => {
      if (it === root || !it.visible || it.opacity < 0.01 || it.width < 0 || it.height < 0) return;
      let c = clipR;
      if (it.clip) c = cut(c, rectIn(it));
      if (c.w <= 0 || c.h <= 0) return;
      if (clickable(it) && it.width > 0 && it.height > 0) {
        const r = rectIn(it);
        const v = cut(r, c);
        // Full-window layers (outside-click catcher) are left to Esc.
        if (v.w > 0 && v.h > 0 && !(r.w >= scope.width * 0.9 && r.h >= scope.height * 0.9))
          found.push({ item: it, r, v });
      }
      for (const ch of it.children) walk(ch, c);
    };
    walk(scope, all);

    const out = [];
    for (const t of found) {
      // Targets lying inside this one (smaller, within its bounds): this one is their parent surface.
      const inner = found.filter(o => o !== t && o.r.w * o.r.h < t.r.w * t.r.h
        && o.v.x >= t.r.x - 1 && o.v.y >= t.r.y - 1 && o.v.x + o.v.w <= t.r.x + t.r.w + 1 && o.v.y + o.v.h <= t.r.y + t.r.h + 1);
      let x = t.v.x + t.v.w / 2, y = t.v.y + t.v.h / 2;
      if (inner.length) {
        // A surface that only catches clicks (no pointer cursor) over other targets: not a target.
        if (t.item instanceof MouseArea && t.item.cursorShape === Qt.ArrowCursor) continue;
        // A parent (an island row's free space): the free point nearest its centre.
        const pt = freePoint(t.v, inner);
        if (!pt) continue;
        x = pt.x; y = pt.y;
      }
      // The label hangs over the target's top-left corner (Vimium style), so the target itself stays readable;
      // a parent's label starts at its free point.
      const lx = inner.length ? x - 2 : t.v.x - 4, ly = inner.length ? y - 8 : t.v.y - 4;
      out.push({ item: t.item, x, y, lx: Math.max(0, Math.min(scope.width - 30, lx)), ly: Math.max(0, ly),
                 w: t.r.w, px: x - t.r.x, py: y - t.r.y });
    }
    out.sort((a, b) => Math.round(a.y / 12) - Math.round(b.y / 12) || a.x - b.x);
    const n = Math.min(out.length, chars.length * chars.length);
    for (let i = 0; i < n; i++)
      out[i].label = n <= chars.length ? chars[i] : chars[Math.floor(i / chars.length)] + chars[i % chars.length];
    targets = out.slice(0, n);
    typed = "";
    frac = 0;
    if (!targets.length) finish(false);
  }
  function freePoint(v, inner) {
    const step = 4, cx = v.x + v.w / 2, cy = v.y + v.h / 2;
    let best = null, bd = 1e9;
    for (let y = v.y + step; y < v.y + v.h - step / 2; y += step)
      for (let x = v.x + step; x < v.x + v.w - step / 2; x += step) {
        // Room for the label (about 26px wide, to the right of the point) clear of the children's.
        if (inner.some(o => x >= o.v.x - 30 && x < o.v.x + o.v.w + 6 && y >= o.v.y - 3 && y < o.v.y + o.v.h + 3)) continue;
        const d = Math.abs(x - cx) + Math.abs(y - cy) * 4;
        if (d < bd) { bd = d; best = { x, y }; }
      }
    return best;
  }

  function click(t, right) {
    if (!clicker) {
      try { clicker = Qt.createQmlObject("import QtTest; TestEvent {}", root); } catch (e) { clicker = false; }
    }
    const px = frac > 0 ? Math.min(t.w - 1, t.w * frac / 10) : t.px;
    const before = bar.popup;
    const wasHover = bar.pointerInside;
    if (clicker) {
      clicker.mouseClick(t.item, px, t.py, right ? Qt.RightButton : Qt.LeftButton, Qt.NoModifier, -1);
      // Qt now thinks the pointer is where we clicked: move it off again unless it really is over the bar.
      if (!wasHover) clicker.mouseMove(scope, -100, -100, -1, Qt.NoButton, Qt.NoModifier);
    } else if (t.item instanceof MouseArea) {
      t.item.clicked(null);   // no QtTest: handlers that read `mouse` won't work
    } else {
      t.item.forceActiveFocus();
    }
    targets = [];
    typed = "";
    frac = 0;
    // The click closed the open panel, or one click is all (Settings > General): done.
    if (!bar.hinting) return;
    if ((before !== "" && bar.popup === "") || Config.s.hintChain === "Exit") finish(false);
    else scanTimer.restart();
  }

  Keys.onPressed: event => {
    event.accepted = true;
    if (event.key === Qt.Key_Escape) { finish(true); return; }
    if (event.key === Qt.Key_Backspace) {
      if (typed) typed = typed.slice(0, -1); else frac = 0;
      return;
    }
    if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9 && !typed) {
      frac = event.key === Qt.Key_0 ? 10 : event.key - Qt.Key_0;
      return;
    }
    const ch = event.text.toLowerCase();
    const right = !!(event.modifiers & Qt.ShiftModifier) || event.text !== ch;
    if (ch.length !== 1 || !chars.includes(ch)) return;
    const next = typed + ch;
    const hits = targets.filter(t => t.label.startsWith(next));
    if (!hits.length) return;
    if (hits.length === 1 && hits[0].label === next) click(hits[0], right);
    else typed = next;
  }

  Repeater {
    model: root.targets
    Rectangle {
      required property var modelData
      readonly property bool match: modelData.label.startsWith(root.typed)
      visible: match
      x: Math.round(modelData.lx)
      y: Math.round(modelData.ly)
      width: txt.implicitWidth + 10
      height: 17
      radius: Theme.radiusXs
      color: Theme.accent
      border.color: Qt.rgba(1, 1, 1, 0.5)
      border.width: 1
      Text {
        id: txt
        anchors.centerIn: parent
        textFormat: Text.StyledText
        text: "<font color='#88ffffff'>" + root.typed + "</font>" + parent.modelData.label.slice(root.typed.length)
        color: "white"
        font.family: Theme.mono
        font.pixelSize: Theme.textSm
        font.weight: Font.Bold
      }
    }
  }

  // Digit typed: which fraction of the width the next label clicks.
  Rectangle {
    visible: root.frac > 0
    x: Math.round((root.width - width) / 2)
    y: 40
    width: fracTxt.implicitWidth + 16
    height: 22
    radius: Theme.radiusSm
    color: Theme.accent
    Text {
      id: fracTxt
      anchors.centerIn: parent
      text: (root.frac * 10) + "%"
      color: "white"
      font.family: Theme.mono
      font.pixelSize: Theme.textMd
      font.weight: Font.Bold
    }
  }
}
