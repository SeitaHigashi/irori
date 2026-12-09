pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Wallpaper -> accent via matugen; persisted in ~/.cache/qs-theme.json.
Singleton {
  id: root

  readonly property string accent: store.auto ? store.accent : store.manualAccent
  property alias auto: store.auto
  property alias wallpaper: store.wallpaper
  readonly property bool visualizer: store.visualizer
  readonly property var targets: store.targets   // ThemeSync target name -> on

  // Preview for the picker: primary/container of the highlighted wallpaper, not yet applied.
  property string previewPath: ""
  property string previewPrimary: ""
  property string previewContainer: ""

  function preview(path) {
    previewPath = path;
    previewPrimary = previewContainer = "";
    gen.command = ["sh", "-c",
      // matugen 4 asks which source color to use unless --source-color-index is given (no tty here).
      'matugen image "$1" --json hex --dry-run --source-color-index 0 -m light'
      + ' | jq -r ".colors.primary.light.color, .colors.primary_container.light.color"',
      "sh", path];
    gen.running = true;
  }

  function apply(path) {
    swww.command = ["awww", "img", path, "--transition-type", "fade", "--transition-duration", "0.6"];
    swww.running = true;
    store.wallpaper = path;
    if (path === previewPath && previewPrimary) commit();
    else { pendingCommit = true; preview(path); }
  }

  property bool pendingCommit: false
  function commit() {
    store.accent = previewPrimary;
    pendingCommit = false;
    file.writeAdapter();
    ThemeSync.run();
  }

  function setAuto(on) { store.auto = on; file.writeAdapter(); }
  function setVisualizer(on) { store.visualizer = on; file.writeAdapter(); }
  function setTarget(name, on) {
    store.targets = Object.assign({}, store.targets, { [name]: on });
    file.writeAdapter();
  }

  Process {
    id: gen
    stdout: StdioCollector {
      onStreamFinished: {
        const [p, c] = text.trim().split("\n");
        if (!/^#[0-9a-fA-F]{6}$/.test(p ?? "")) { console.warn("matugen: unexpected output", text); return; }
        root.previewPrimary = p;
        root.previewContainer = c;
        if (root.pendingCommit) root.commit();
      }
    }
  }

  Process { id: swww }

  FileView {
    id: file
    path: Quickshell.env("HOME") + "/.cache/qs-theme.json"
    printErrors: false   // missing on first run; writeAdapter() creates it
    JsonAdapter {
      id: store
      property bool auto: true
      property string accent: "#3D5A80"
      property string manualAccent: "#3D5A80"   // used when auto is off
      property string wallpaper: ""
      property bool visualizer: true
      property var targets: ({ "Hyprland borders": true, "GTK": true, "Qt": true, "Terminal": true, "Neovim": true, "VS Code": false })
    }
  }
}
