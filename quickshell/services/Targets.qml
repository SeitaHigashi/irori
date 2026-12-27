pragma Singleton
import QtQuick
import Quickshell

// What can be clicked in an item tree (hint mode and the Tab focus ring): visible, enabled MouseAreas
// and text fields, found by walking the tree, so nothing has to opt in.
Singleton {
  id: root

  function rectIn(it, scope) {
    const p = it.mapToItem(scope, 0, 0);
    return { x: p.x, y: p.y, w: it.width, h: it.height };
  }
  function cut(a, b) {
    const x = Math.max(a.x, b.x), y = Math.max(a.y, b.y);
    return { x, y, w: Math.min(a.x + a.w, b.x + b.w) - x, h: Math.min(a.y + a.h, b.y + b.h) - y };
  }
  function clickable(it) {
    if (it instanceof MouseArea) return it.enabled && it.visible;
    if (it instanceof TextInput || it instanceof TextEdit) return it.enabled && !it.readOnly;
    return false;
  }
  // { item, r (its rect in scope), v (the visible part) } for every target under `scope`, leaving out `skip`.
  // `clipped`: false keeps the ones scrolled out of view (the focus ring scrolls them in).
  function collect(scope, skip, clipped) {
    const found = [];
    const walk = (it, clipR) => {
      if (it === skip || !it.visible || it.opacity < 0.01 || it.width < 0 || it.height < 0) return;
      let c = clipR;
      if (it.clip && clipped) c = cut(c, rectIn(it, scope));
      if (c.w <= 0 || c.h <= 0) return;
      if (clickable(it) && it.width > 0 && it.height > 0) {
        const r = rectIn(it, scope);
        const v = cut(r, c);
        if (v.w > 0 && v.h > 0) found.push({ item: it, r, v });
      }
      for (const ch of it.children) walk(ch, c);
    };
    walk(scope, { x: -1e6, y: -1e6, w: 2e6, h: 2e6 });
    return found;
  }
}
