pragma Singleton
import QtQuick
import Quickshell

// vim insert-mode keys for a search field over a list (launcher, clipboard):
// Ctrl+N / Ctrl+P (and the arrows) move, PageDown / PageUp move 5 rows, Ctrl+Y / Enter run,
// Ctrl+E / Ctrl+[ / Esc close, Ctrl+W / Ctrl+U / Ctrl+H edit the field. Plain letters stay text.
// Returns { sel } to move, { act: "run" | "close" }, {} when the key was handled in place, or null.
Singleton {
  function handle(event, input, sel, n) {
    const ctrl = (event.modifiers & Qt.ControlModifier) && !(event.modifiers & (Qt.AltModifier | Qt.MetaModifier));
    const k = event.key;
    const step = d => ({ sel: n ? (sel + d + n) % n : 0 });
    const page = d => ({ sel: n ? Math.max(0, Math.min(n - 1, sel + d)) : 0 });
    if (k === Qt.Key_Escape || (ctrl && (k === Qt.Key_E || k === Qt.Key_BracketLeft))) return { act: "close" };
    if (k === Qt.Key_Return || k === Qt.Key_Enter || (ctrl && k === Qt.Key_Y)) return { act: "run" };
    if (k === Qt.Key_Down || (ctrl && k === Qt.Key_N)) return step(1);
    if (k === Qt.Key_Up || (ctrl && k === Qt.Key_P)) return step(-1);
    if (k === Qt.Key_PageDown) return page(5);
    if (k === Qt.Key_PageUp) return page(-5);
    if (!ctrl) return null;
    const cur = input.cursorPosition;
    if (input.selectedText !== "" && (k === Qt.Key_H || k === Qt.Key_W)) { input.remove(input.selectionStart, input.selectionEnd); return {}; }
    if (k === Qt.Key_H) { if (cur > 0) input.remove(cur - 1, cur); return {}; }
    if (k === Qt.Key_U) { input.remove(0, cur); return {}; }
    if (k === Qt.Key_W) {
      const t = input.text;
      let i = cur;
      while (i > 0 && /\s/.test(t[i - 1])) i--;
      const word = i > 0 && /\w/.test(t[i - 1]);
      while (i > 0 && !/\s/.test(t[i - 1]) && /\w/.test(t[i - 1]) === word) i--;
      input.remove(i, cur);
      return {};
    }
    return null;
  }
}
