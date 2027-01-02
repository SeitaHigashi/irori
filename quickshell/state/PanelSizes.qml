pragma Singleton
import QtQuick
import Quickshell
import qs

// Standard panel/widget sizes in grid cells (cols × rows; Theme.widgetW / Theme.widgetH). One table for the
// panels, Dashboard cards and the host a widget runs in (an island, Dashboard, later the Background).
// Plugin panels declare "size": "1x3" in plugin.json, plus optional "minSize" / "maxSize"; their part carries
// cols / rows / minCols / minRows / maxCols / maxRows. Built-ins may add the same bounds; anything omitted is
// the whole grid (1-3 columns × 1-8 rows). Dashboard cards and desktop widgets clamp saved sizes with
// clampSize() / of().
// Dashboard is a host for the widgets it shows and is intentionally not listed here.
Singleton {
  id: root
  readonly property int gridCols: 3
  readonly property int gridRows: 8
  // Each built-in carries recommended resize bounds for its content: lists can shrink to roughly two
  // rows, media keeps room for its artwork, fixed prompts / full-screen panels stay locked, and wide
  // displays cap their columns.
  readonly property var builtins: ({
    "overview": { cols: 3, rows: 2, minCols: 2, maxCols: 3, minRows: 1, maxRows: 4 },
    "alttab": { cols: 1, rows: 3, minCols: 1, maxCols: 3, minRows: 3, maxRows: 3 },
    "picker": { cols: 2, rows: 6, minCols: 2, maxCols: 3, minRows: 3, maxRows: 8 },
    "launcher": { cols: 1, rows: 4, minCols: 1, maxCols: 2, minRows: 2, maxRows: 8 },
    "calendar": { cols: 1, rows: 4, minCols: 1, maxCols: 2, minRows: 4, maxRows: 8 },
    "clipboard": { cols: 1, rows: 4, minCols: 1, maxCols: 2, minRows: 2, maxRows: 8 },
    "media": { cols: 1, rows: 4, minCols: 1, maxCols: 2, minRows: 3, maxRows: 8 },
    "battery": { cols: 1, rows: 3, minCols: 1, maxCols: 2, minRows: 3, maxRows: 5 },
    "capture": { cols: 1, rows: 2, minCols: 1, maxCols: 2, minRows: 2, maxRows: 4 },
    "settings": { cols: 2, rows: 7, minCols: 2, maxCols: 2, minRows: 7, maxRows: 7 },
    "control": { cols: 1, rows: 5, minCols: 1, maxCols: 2, minRows: 3, maxRows: 8 },
    "power": { cols: 1, rows: 3, minCols: 1, maxCols: 1, minRows: 3, maxRows: 3 },
    "traymenu": { cols: 1, rows: 4, minCols: 1, maxCols: 3, minRows: 2, maxRows: 8 },
    "winmenu": { cols: 1, rows: 3, minCols: 1, maxCols: 3, minRows: 3, maxRows: 6 },
    "notif": { cols: 1, rows: 4, minCols: 1, maxCols: 2, minRows: 2, maxRows: 8 },
    "rec": { cols: 1, rows: 2, minCols: 1, maxCols: 1, minRows: 2, maxRows: 2 },
    "polkit": { cols: 1, rows: 3, minCols: 1, maxCols: 1, minRows: 3, maxRows: 3 },
    "toolconfirm": { cols: 1, rows: 4, minCols: 1, maxCols: 1, minRows: 4, maxRows: 4 },
    "sharepicker": { cols: 1, rows: 3, minCols: 1, maxCols: 1, minRows: 3, maxRows: 3 },
    // Full-screen keybind overlay; sized to the grid like the other panels.
    "keyhelp": { cols: 3, rows: 7, minCols: 3, maxCols: 3, minRows: 7, maxRows: 7 }
  })
  function num(v, fallback) { const n = Number(v); return Number.isFinite(n) ? Math.round(n) : fallback; }
  function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }
  // { cols, rows, minCols, minRows, maxCols, maxRows, autoSize } in grid cells, always valid and ordered.
  function of(name) {
    const b = builtins[name];
    const p = b ? null : Plugins.part(name);
    const src = b ?? {
      cols: p?.cols ?? 1, rows: p?.rows ?? 4,
      minCols: p?.minCols, minRows: p?.minRows, maxCols: p?.maxCols, maxRows: p?.maxRows,
      autoSize: p?.autoSize === true
    };
    let minCols = clamp(num(src.minCols, 1), 1, root.gridCols);
    let maxCols = clamp(num(src.maxCols, root.gridCols), 1, root.gridCols);
    if (minCols > maxCols) { const t = minCols; minCols = maxCols; maxCols = t; }
    let minRows = clamp(num(src.minRows, 1), 1, root.gridRows);
    let maxRows = clamp(num(src.maxRows, root.gridRows), 1, root.gridRows);
    if (minRows > maxRows) { const t = minRows; minRows = maxRows; maxRows = t; }
    return {
      cols: clamp(num(src.cols, 1), minCols, maxCols),
      rows: clamp(num(src.rows, 4), minRows, maxRows),
      minCols: minCols, minRows: minRows, maxCols: maxCols, maxRows: maxRows,
      autoSize: src.autoSize === true
    };
  }
  function clampSize(name, cols, rows) {
    const s = of(name);
    return {
      cols: clamp(num(cols, s.cols), s.minCols, s.maxCols),
      rows: clamp(num(rows, s.rows), s.minRows, s.maxRows)
    };
  }
}
