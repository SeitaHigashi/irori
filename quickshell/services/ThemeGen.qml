pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "files.js" as Files

// Wallpaper -> accent via matugen, and the colour mode (design doc "Color mode"); persisted in Config
// (~/.config/irori/settings.json).
Singleton {
  id: root

  readonly property var store: Config.s
  readonly property bool auto: store.themeWall
  readonly property string wallpaper: store.wallpaper
  readonly property var targets: store.targets   // ThemeSync target name -> on

  // Light and dark scheme primaries; Theme crossfades between them. A manual accent has no dark
  // scheme, so its dark tone is the same hue lightened.
  readonly property string accentLight: auto ? store.accent : store.manualAccent
  readonly property string accentDark: auto && store.accentDark ? store.accentDark : String(Qt.lighter(accentLight, 1.7))
  readonly property string accent: dark ? accentDark : accentLight

  // Colour mode: Light / Dark, or Auto = the wallpaper's brightness (L* of the mean, measured once
  // per wallpaper and kept in wallLuma). An unmeasured wallpaper stays light until it is measured.
  readonly property string mode: store.colorMode
  readonly property bool lumaKnown: !!wallpaper && store.wallLuma?.path === wallpaper
  readonly property real luma: lumaKnown ? store.wallLuma.l : 100
  readonly property bool dark: mode === "Dark" || (mode === "Auto" && luma < 50)
  function setMode(m) { Config.set("colorMode", m); }
  onDarkChanged: syncSoon()

  // Preview for the picker: primary/container of the highlighted wallpaper, not yet applied.
  property string previewPath: ""
  property string previewPrimaryLight: ""
  property string previewPrimaryDark: ""
  property string previewContainerLight: ""
  property string previewContainerDark: ""
  readonly property string previewPrimary: dark ? previewPrimaryDark : previewPrimaryLight
  readonly property string previewContainer: dark ? previewContainerDark : previewContainerLight

  function preview(path) {
    previewPath = path;
    previewPrimaryLight = previewPrimaryDark = previewContainerLight = previewContainerDark = "";
    gen.command = ["sh", "-c",
      // matugen 4 asks which source color to use unless --source-color-index is given (no tty here).
      'matugen image "$1" --json hex --dry-run --source-color-index 0 -m light'
      + ' | jq -r ".colors.primary.light.color, .colors.primary_container.light.color,'
      + ' .colors.primary.dark.color, .colors.primary_container.dark.color"',
      "sh", path];
    gen.running = true;
  }

  function apply(path) {
    swww.command = ["awww", "img", path, "--transition-type", "fade", "--transition-duration", "0.6"];
    swww.running = true;
    Config.set("wallpaper", path);
    if (path === previewPath && previewPrimaryLight) commit();
    else { pendingCommit = true; preview(path); }
  }

  property bool pendingCommit: false
  function commit() {
    Config.set("accent", previewPrimaryLight);
    Config.set("accentDark", previewPrimaryDark);
    pendingCommit = false;
    syncSoon();
  }

  function setAuto(on) { Config.set("themeWall", on); }
  function setTarget(name, on) { Config.set("targets", Object.assign({}, store.targets, { [name]: on })); }

  // One ThemeSync run per change: a wallpaper switch can flip the mode (once measured) and commit the
  // accent close together, so wait for the measurement and coalesce.
  function syncSoon() { syncDelay.restart(); }
  Timer { id: syncDelay; interval: 50; onTriggered: if (!quant.measuring) ThemeSync.run(); }

  // Brightness: Quickshell's quantizer on a 64px copy, 8 colours, only while a wallpaper is unmeasured.
  ColorQuantizer {
    id: quant
    readonly property bool measuring: root.mode === "Auto" && !!root.wallpaper && !root.lumaKnown
    source: measuring ? Files.url(root.wallpaper) : ""
    depth: 3
    rescaleSize: 64
    onColorsChanged: {
      if (!measuring || !colors.length) return;
      const lin = c => c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
      let sum = 0;
      for (const c of colors) {
        const y = 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
        sum += y > 0.008856 ? 116 * Math.cbrt(y) - 16 : 903.3 * y;
      }
      const l = Math.round(sum / colors.length);
      Config.set("wallLuma", { path: root.wallpaper, l: l });
      root.syncSoon();
    }
  }

  Process {
    id: gen
    stdout: StdioCollector {
      onStreamFinished: {
        const [p, c, pd, cd] = text.trim().split("\n");
        if (!/^#[0-9a-fA-F]{6}$/.test(p ?? "")) { console.warn("matugen: unexpected output", text); return; }
        root.previewPrimaryLight = p;
        root.previewContainerLight = c;
        root.previewPrimaryDark = pd ?? "";
        root.previewContainerDark = cd ?? "";
        if (root.pendingCommit) root.commit();
      }
    }
  }

  Process { id: swww }
}
