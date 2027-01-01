pragma Singleton
import QtQuick
import Quickshell
import qs

// Standard panel/widget sizes in grid cells (cols × rows; Theme.widgetW / Theme.widgetH). One table for the
// panels, Dashboard cards and the host a widget runs in (an island, Dashboard, later the Background).
// Plugin panels declare "size": "1x3" in plugin.json; their part carries cols/rows.
// Dashboard is a host for the widgets it shows and is intentionally not listed here.
Singleton {
  id: root
  readonly property var builtins: ({
    "overview": { cols: 3, rows: 2 },
    "alttab": { cols: 1, rows: 3 },
    "picker": { cols: 2, rows: 6 },
    "launcher": { cols: 1, rows: 4 },
    "calendar": { cols: 1, rows: 4 },
    "clipboard": { cols: 1, rows: 4 },
    "media": { cols: 1, rows: 4 },
    "battery": { cols: 1, rows: 3 },
    "capture": { cols: 1, rows: 2 },
    "settings": { cols: 2, rows: 7 },
    "control": { cols: 1, rows: 5 },
    "power": { cols: 1, rows: 3 },
    "traymenu": { cols: 1, rows: 4 },
    "winmenu": { cols: 1, rows: 3 },
    "notif": { cols: 1, rows: 4 },
    "rec": { cols: 1, rows: 2 },
    "polkit": { cols: 1, rows: 3 },
    "toolconfirm": { cols: 1, rows: 4 },
    "sharepicker": { cols: 1, rows: 3 },
    // Full-screen keybind overlay; sized to the grid like the other panels.
    "keyhelp": { cols: 3, rows: 7 }
  })
  function of(name) {
    if (builtins[name]) return builtins[name];
    const p = Plugins.part(name);
    return { cols: p?.cols || 1, rows: p?.rows || 4 };
  }
}
