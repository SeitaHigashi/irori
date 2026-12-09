pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Wallpaper -> accent via matugen; persisted in Config (~/.config/irori/settings.json).
Singleton {
  id: root

  readonly property var store: Config.s
  readonly property string accent: store.themeWall ? store.accent : store.manualAccent
  readonly property bool auto: store.themeWall
  readonly property string wallpaper: store.wallpaper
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
    Config.set("wallpaper", path);
    if (path === previewPath && previewPrimary) commit();
    else { pendingCommit = true; preview(path); }
  }

  property bool pendingCommit: false
  function commit() {
    Config.set("accent", previewPrimary);
    pendingCommit = false;
    ThemeSync.run();
  }

  function setAuto(on) { Config.set("themeWall", on); }
  function setTarget(name, on) { Config.set("targets", Object.assign({}, store.targets, { [name]: on })); }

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
}
