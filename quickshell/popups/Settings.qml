pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.bar
import qs.services
import qs.state

// irori Settings: the large panel the center island grows into (820×780 with its row), opened
// from the Control Center gear. Sections on the left, rows on the right; every change is written
// to Config at once. Esc or the × closes it.
Item {
  id: root
  property bool open: false
  signal closeRequested()
  signal panelRequested(string name)   // "picker" (Appearance link row), "control-edit" (Islands)

  width: 820
  property real fitHeight: 100000   // Island: the usable height below the row (shrinks on short screens)
  implicitHeight: Math.min(780 - Theme.islandHeight - 1, fitHeight)
  height: implicitHeight
  visible: open
  opacity: open ? 1 : 0
  Behavior on opacity { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }

  property string sec: "General"
  // Settings > AI tools: the groups unfolded now; all fold again once Settings closes.
  property var openGroups: ({})
  // Launcher search: every page and row to jump to (head and text rows left out).
  readonly property var searchIndex: {
    const out = [];
    for (const sec of Object.keys(sections)) {
      out.push({ sec: sec, label: sec, hint: "", page: true });
      for (const r of sections[sec]) if (r.t !== "head" && r.t !== "text") out.push({ sec: sec, label: r.label, hint: r.hint ?? "", page: false });
    }
    for (const p of Plugins.found) if (Plugins.hasSettings(p.id)) {
      out.push({ sec: "Plugins", label: p.name, hint: "", page: true, plugin: p.id });
      for (const r of pluginSettingRows(p)) if (r.type !== "head") out.push({ sec: "Plugins › " + p.name, label: r.label, hint: r.hint, page: false, plugin: p.id });
    }
    return out;
  }
  // Show page `sec` (a name in `sections`; others are ignored); a row `label` on it blinks for a moment.
  property string flash: ""
  function jump(name, label, plugin) {
    if (plugin) name = "Plugins";   // search rows call their section "Plugins › <name>"
    if (!(name in sections)) return;
    sec = name;
    pluginId = plugin ?? "";
    pickIsland = "";
    flash = label ?? "";
    if (flash) flashTimer.restart();
  }
  // Settings > Plugins: the plugin whose page is shown ("" = the list).
  property string pluginId: ""
  // Settings > Islands: the island whose row panel is being chosen ("" = the Islands page).
  property string pickIsland: ""
  readonly property var pickTitles: ({ left: "Left island row", center: "Center island row", right: "Right island row" })
  function pickTitle(island) { return root.pickTitles[island] ?? ""; }
  readonly property var plugin: sec === "Plugins" && Plugins.hasSettings(pluginId) ? Plugins.plugin(pluginId) : null
  readonly property var pluginRows: plugin ? pluginSettingRows(plugin).map(r => pluginRow(plugin.id, r)).filter(r => r) : []
  // The plugin's rows, after irori's own "Show in launcher" for one that adds to the launcher.
  function pluginSettingRows(p) {
    if (!p.launcher) return p.settings;
    const k = p.launcher.keyword;
    return [{ type: "switch", key: "showInLauncher", label: "Show in launcher", def: true,
      hint: k ? "Its results, and search with \"" + k + " \"" : "Its results appear as you type" }].concat(p.settings);
  }
  function pluginRow(p, r) {
    const out = { p, k: r.key, label: r.label, hint: r.hint, def: r.def };
    if (r.type === "head") return { t: "head", label: r.label };
    if (r.type === "switch") return Object.assign(out, { t: "sw" });
    if (r.type === "text") return Object.assign(out, { t: "str", placeholder: r.placeholder });
    if (r.type === "secret") return Object.assign(out, { t: "secret" });
    if (r.type === "number") return Object.assign(out, { t: "num", min: r.min, max: r.max, step: r.step, unit: r.unit });
    const opts = r.from ? Plugins.options(Plugins.stateOf(p)?.[r.from]) : r.opts;
    return opts.length < 2 ? null : Object.assign(out, { t: "seg", opts });
  }
  function numText(r) {
    const d = (String(r.step).split(".")[1] ?? "").length, v = Number(val(r)).toFixed(d);
    return r.unit === "$" ? "$" + v : r.unit ? v + " " + r.unit : v;
  }
  function stepNum(r, dir) {
    const d = (String(r.step).split(".")[1] ?? "").length;
    put(r, Number(Math.max(r.min, Math.min(r.max, Number(val(r)) + dir * r.step)).toFixed(d)));
  }
  // Segments are equal, so the longest label sets them (7px a character plus padding).
  function segWidth(r) {
    const n = Math.max(0, ...(r.opts ?? []).map(o => String(o[0]).length));
    return (r.opts?.length ?? 0) * (n > 6 ? Math.max(88, n * 7 + 16) : 64);
  }
  // Room a plugin row's control takes, so its label and hint stop short of it.
  function controlWidth(r) { return r.t === "seg" ? segWidth(r) : ({ sw: 44, num: 130, str: 240, secret: 300, pick: 220 })[r.t] ?? 0; }
  Timer { id: flashTimer; interval: 1200; onTriggered: root.flash = "" }
  onOpenChanged: { if (open) keys.forceActiveFocus(); else { openGroups = ({}); pickIsland = ""; } }
  Item { id: keys; focus: true; Keys.onEscapePressed: root.pickIsland ? root.pickIsland = "" : root.closeRequested() }

  readonly property string qsVersion: qsv.text.trim().split(" (")[0].replace(/^Quickshell /, "")
  Process { running: true; command: ["qs", "--version"]; stdout: StdioCollector { id: qsv } }
  FileView { id: host; path: "/proc/sys/kernel/hostname" }

  // Plugin pages (plugin.json `settings`) use the same rows with `p` = the plugin id, plus num, str and secret.
  // Rows: sw = switch on Config key k, seg = segmented [label, value] pairs,
  // dir = editable folder path (Enter or leaving the field saves, Esc reverts),
  // text / link = right-aligned value or button, head = small caps group label.
  function sw(k, label, hint) { return { t: "sw", k, label, hint: hint ?? "" }; }
  function seg(k, label, opts, hint) { return { t: "seg", k, label, opts, hint: hint ?? "" }; }
  function head(label) { return { t: "head", label }; }
  function dir(k, label, hint) { return { t: "dir", k, label, hint: hint ?? "" }; }
  function same(list) { return list.map(x => [String(x), x]); }
  // Low battery measures live in Config.s.lbMeasures (LowBattery.measure); `m` names one instead of `k`.
  function msw(m, label, hint) { return { t: "sw", m, label, hint: hint ?? "" }; }
  function mseg(m, label, opts, hint) { return { t: "seg", m, label, opts, hint: hint ?? "" }; }
  function val(r) { return r.p ? Config.s.pluginSettings[r.p]?.[r.k] ?? r.def : r.m ? LowBattery.measure(r.m) : Config.s[r.k]; }
  function put(r, v) { if (r.p) Plugins.setSetting(r.p, r.k, v); else if (r.m) LowBattery.setMeasure(r.m, v); else Config.set(r.k, v); }
  readonly property var sections: ({
    "General": [
      sw("autoHide", "Auto-hide", "Show islands only on hover or events"),
      seg("reveal", "Reveal", same(["All islands", "Per island"]), "Per island: the top edge is split into thirds"),
      seg("trigger", "Hover trigger", [["1px", 1], ["2px", 2], ["4px", 4]], "Height of the top-edge strip"),
      seg("hideDelay", "Hide delay", [["200ms", 200], ["400ms", 400], ["800ms", 800]]),
      seg("peek", "Peek duration", [["1.5s", 1500], ["2.5s", 2500], ["4s", 4000]], "How long event peeks stay"),
      sw("emptyShow", "Show islands on empty desktop", "Keep all three islands when no window is open"),
      sw("fsSuppress", "Quiet in fullscreen", "No peeks, toasts or visualizer over fullscreen windows"),
      seg("hintChain", "Hint mode after a click", same(["Continue", "Exit"]), "Continue: new labels after each click")
    ],
    "Appearance": [
      sw("themeWall", "Theme from wallpaper", "Accent color generated by matugen"),
      seg("colorMode", "Color mode", same(["Auto", "Light", "Dark"]), "Auto: dark or light from the wallpaper's brightness"),
      seg("opacity", "Surface opacity", [["60%", 0.6], ["72%", 0.72], ["86%", 0.86]]),
      seg("radius", "Corner radius", [["10px", 10], ["14px", 14], ["18px", 18]]),
      seg("motion", "Animation", same(["Reduced", "Normal", "Fast"])),
      seg("contrast", "Contrast", same(["Standard", "High"]), "High: stronger edges and dim text, a more solid surface"),
      seg("edgeLayout", "Edge islands", same(["Horizontal", "Vertical"]), "Vertical: one column each, also revealed from the side edges"),
      seg("centerWidth", "Center island width", same(["Fit", "1/3 screen"]), "Minimum width of the center island and its visualizer"),
      seg("launcherIcons", "Launcher icons", same(["App", "Letter"]), "Letter: the first letter of the name, no colors"),
      dir("wallpaperDir", "Wallpaper folder", "Images shown in the wallpaper panel"),
      sw("wallpaperNames", "Wallpaper file names", "Show file names under the thumbnails in the wallpaper panel"),
      { t: "link", label: "Wallpaper and theme targets", hint: "GTK, Qt, terminal, Neovim, VS Code", value: "Open", panel: "picker" }
    ],
    "Islands": [
      head("ISLAND ROW CLICK"),
      { t: "pick", island: "left", label: "Left island row", hint: "Empty space in the row, and the active workspace dot" },
      { t: "pick", island: "center", label: "Center island row", hint: "Empty space in the row" },
      { t: "pick", island: "right", label: "Right island row", hint: "Empty space in the row" }
    ],   // IslandOrder columns below the rows
    "Mouse & windows": [
      head("WORKSPACES"),
      seg("wsShown", "Workspaces shown", same([3, 5, 7, 10]), "At least this many; one in use past it still shows"),
      head("WINDOW LIST"),
      seg("winScope", "Windows shown", same(["All workspaces", "This workspace"]), "Hide or move the list itself in Islands"),
      seg("winMax", "Most icons", same([4, 6, 8, 12]), "The rest fold into +N"),
      sw("winTitle", "Name of the active window"),
      seg("winButtons", "Buttons on the active window", same(["Both", "Close", "None"])),
      sw("winMiddle", "Middle click closes", "In the window list and the Overview"),
      sw("wheelWin", "Wheel switches window", "Over the window list"),
      head("APP LIST"),
      seg("appsFirst", "Launcher before typing", same(["All apps", "Frequent"]), "Frequent: the eight most used, as a list"),
      head("DESKTOP"),
      sw("deskMenu", "Desktop menu", "Right click on the wallpaper"),
      sw("islandMenu", "Menu on the islands", "Right click on empty space in an island row"),
      sw("wheelWs", "Wheel switches workspace", "Over an island row")
    ],
    "Media & visualizer": [
      sw("visualizer", "Audio visualizer", "Island edge follows the music"),
      seg("vizAmp", "Amplitude", same(["Low", "Medium", "High"])),
      sw("vizSliver", "Sliver when hidden", "Thin wave at the top edge while playing"),
      seg("vizFps", "Frame rate", same([30, 60]), "Lower uses less battery"),
      sw("awakeMedia", "Stay awake while playing", "No screen-off or sleep while media plays")
    ],
    "Battery": [
      head("LOW BATTERY MODE"),
      seg("lbAuto", "Turn on automatically", [["Off", 0], ["10%", 10], ["20%", 20], ["30%", 30]],
        Battery.present ? "When the battery falls to this level on battery power" : "No battery: turn it on from the Control Center"),
      sw("lbCharge", "Turn off when charging", "Plugging in ends the mode, also when turned on by hand"),
      sw("lbWarn", "Critical warning at 5%", "Shown even in Do Not Disturb"),
      head("MEASURES WHILE ON"),
      msw("profile", "Power profile: Saver", "The previous profile comes back afterwards"),
      mseg("dim", "Dim screen to", [["Off", 0], ["50%", 50], ["30%", 30]], "Only lowers; the previous brightness comes back"),
      msw("kbd", "Keyboard backlight off"),
      msw("hypr", "Hyprland effects off", "Blur, shadows and window animations"),
      msw("hz", "Refresh rate 60 Hz", "Built-in display only"),
      msw("viz", "Stop audio visualizer"),
      msw("motion", "Reduced animation", "irori islands and panels"),
      msw("cal", "Pause calendar sync", "Calendar plugins fetch only when the calendar opens")
    ],
    "Notifications": [
      sw("dnd", "Do Not Disturb"),
      sw("critical", "Allow critical when quiet", "Critical notifications always show"),
      seg("toast", "Toast duration", [["3s", 3000], ["5s", 5000], ["8s", 8000]]),
      seg("history", "History limit", same([50, 100, 200]))
    ],
    "Integrations": [
      seg("clipSize", "Clipboard history size", same([100, 200, 500])),
      dir("shotDir", "Screenshot folder")
    ],
    "Automations": [],   // AutomationPage below the rows
    "Plugins": [],   // PluginList below the title
    "AI tools": [],  // ToolList below the title
    "About": [
      { t: "text", label: "Version", value: "irori " + Version.version },
      { t: "text", label: "Quickshell", value: root.qsVersion },
      { t: "text", label: "Config file", value: Config.path.replace(Quickshell.env("HOME"), "~") },
      { t: "text", label: "Host", value: host.text().trim() }
    ]
  })

  // Section list
  Item {
    id: nav
    width: 200
    height: parent.height
    Column {
      x: 10; y: 18
      width: parent.width - 20
      spacing: 2
      Row {
        leftPadding: 10
        bottomPadding: 14
        spacing: 8
        Label { text: "irori"; font.pixelSize: Theme.textXl; font.weight: Font.DemiBold }
        Label { anchors.baseline: parent.children[0].baseline; text: "Settings"; font.pixelSize: Theme.textSm; color: Theme.fgDim }
      }
      Repeater {
        model: Object.keys(root.sections)
        Rectangle {
          required property string modelData
          readonly property bool on: root.sec === modelData
          width: parent.width
          height: 34
          radius: Theme.radiusSm
          color: on ? Theme.accent : "transparent"
          StateLayer { area: hit; accent: parent.on }
          Label {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            text: parent.modelData
            font.pixelSize: Theme.textLg
            font.weight: parent.on ? Font.Medium : Font.Normal
            color: parent.on ? Theme.onAccent : Theme.fg
          }
          // allow-raw: section list row
          MouseArea { id: hit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.pluginId = ""; root.pickIsland = ""; root.sec = parent.modelData; } }
        }
      }
    }
    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.outline }
  }

  // Rows of the current section
  Column {
    x: nav.width + 26
    y: 22
    width: parent.width - x - 26
    spacing: 0
    Item {
      width: parent.width
      height: 40
      IconButton {
        visible: !!root.plugin || !!root.pickIsland
        anchors.verticalCenter: parent.verticalCenter
        size: 30
        color: Theme.ink(0.05)
        code: 0xF0141   // back
        tip: "Back"
        onClicked: { if (root.plugin) root.pluginId = ""; else root.pickIsland = ""; }
      }
      Label {
        x: root.plugin || root.pickIsland ? 40 : 0
        anchors.verticalCenter: parent.verticalCenter
        text: root.plugin?.name ?? (root.pickIsland ? root.pickTitle(root.pickIsland) : root.sec)
        font.pixelSize: Theme.textXl; font.weight: Font.DemiBold
      }
      IconButton {
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        size: 30
        color: Theme.ink(0.05)
        code: 0xF0156   // close
        tip: "Close"
        onClicked: root.closeRequested()
      }
    }

    // The rows scroll once they are taller than the panel (a long list such as AI tools); the title stays.
    ScrollColumn {
      id: contentScroll
      x: -pad
      pad: 6
      width: parent.width + 2 * pad
      spacing: 0
      maxHeight: root.height - 22 - 40 - 20
      Repeater {
        model: root.plugin ? root.pluginRows : root.pickIsland ? [] : root.sections[root.sec]
        Item {
          id: row
          required property var modelData
          readonly property var r: modelData
          readonly property bool isHead: r.t === "head"
          width: parent.width
          height: isHead ? 30 : 50

          // Jumped to from the launcher: the row blinks until Settings.flash clears.
          Rectangle {
            anchors.fill: parent
            radius: Theme.radiusSm
            color: Theme.accent
            opacity: !row.isHead && root.flash !== "" && row.r.label === root.flash ? 0.25 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.animMs } }
          }

          SectionLabel {
            visible: row.isHead
            anchors.bottom: parent.bottom
            bottomPadding: 4
            text: row.r.label
          }
          Column {
            visible: !row.isHead
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - (row.r.p || row.r.t === "pick" ? root.controlWidth(row.r) + 16 : row.r.t === "dir" ? 300 : 240)
            spacing: 2
            Label { text: row.r.label; font.pixelSize: Theme.textLg; font.weight: Font.Medium }
            Label { visible: !!row.r.hint; width: parent.width; elide: Text.ElideRight; text: row.r.hint ?? ""; font.pixelSize: Theme.textSm; color: Theme.fgDim }
          }
          Divider { visible: !row.isHead; anchors.bottom: parent.bottom; color: Theme.ink(0.06) }

          Item {
            id: controls
            anchors.fill: parent
            Switch {
              visible: row.r.t === "sw"
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              on: !!root.val(row.r)
              onToggled: root.put(row.r, !on)
            }
            Segmented {
              visible: row.r.t === "seg"
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              // Long labels ("Per island") get wider segments so the text keeps its padding.
              width: root.segWidth(row.r)
              options: (row.r.opts ?? []).map(o => o[0])
              value: (row.r.opts ?? []).find(o => o[1] === root.val(row.r))?.[0] ?? ""
              onPicked: name => root.put(row.r, row.r.opts.find(o => o[0] === name)[1])
            }
            Label {
              visible: row.r.t === "text"
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              text: row.r.t !== "text" ? "" : row.r.k ? Config.s[row.r.k] : row.r.value ?? ""
              font.family: Theme.mono
              font.pixelSize: Theme.textMd
              color: Theme.dim(0.7)
            }
            Row {
              visible: row.r.t === "num"
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              spacing: 4
              PillButton { text: "−"; pad: 16; height: 26; onClicked: root.stepNum(row.r, -1) }
              Label {
                width: 56; height: 26
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: row.r.t === "num" ? root.numText(row.r) : ""
                font.family: Theme.mono; font.pixelSize: Theme.textMd
              }
              PillButton { text: "+"; pad: 16; height: 26; onClicked: root.stepNum(row.r, 1) }
            }
            Field {
              visible: row.r.t === "str"
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              width: 240
              height: 32
              inset: 10
              placeholder: row.r.placeholder ?? ""
              text: row.r.t === "str" ? String(root.val(row.r)) : ""
              function save() { if (text !== String(root.val(row.r))) root.put(row.r, text); text = Qt.binding(() => String(root.val(row.r))); }
              onEditingFinished: save()
              onEscapePressed: { text = Qt.binding(() => String(root.val(row.r))); keys.forceActiveFocus(); }
            }
            Loader {
              active: row.r.t === "secret"
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              sourceComponent: SecretSetting {
                plugin: row.r.p
                onEscapePressed: keys.forceActiveFocus()
              }
            }
            Field {
              visible: row.r.t === "dir"
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              width: 280
              height: 32
              inset: 10
              text: row.r.t === "dir" ? Config.s[row.r.k] : ""
              function save() {
                const v = text.trim().replace(/(.)\/+$/, "$1");
                if (v && v !== Config.s[row.r.k]) Config.set(row.r.k, v);
                text = Qt.binding(() => Config.s[row.r.k]);
              }
              onEditingFinished: save()
              onEscapePressed: { text = Qt.binding(() => Config.s[row.r.k]); keys.forceActiveFocus(); }
            }
            PillButton {
              visible: row.r.t === "link"
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              text: row.r.value ?? ""
              onClicked: root.panelRequested(row.r.panel)
            }
            PillButton {
              visible: row.r.t === "pick"
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              text: Panels.label(Panels.resolvedRow(row.r.island))
              onClicked: root.pickIsland = row.r.island
            }
          }
        }
      }

      // Settings > Islands: choose the panel opened by clicking an island's empty row.
      Column {
        visible: !!root.pickIsland
        width: parent.width
        spacing: 2
        Label {
          width: parent.width
          topPadding: 4
          bottomPadding: 8
          wrapMode: Text.WordWrap
          text: root.pickIsland === "left"
            ? "Opened by clicking empty space in the left island's row or its active workspace dot."
            : "Opened by clicking empty space in the " + root.pickIsland + " island's row."
          font.pixelSize: Theme.textSm
          color: Theme.fgDim
        }
        Repeater {
          model: root.pickIsland ? [""].concat(Panels.choices(root.pickIsland)) : []
          MenuRow {
            required property string modelData
            width: parent.width
            text: Panels.label(modelData)
            checked: Panels.resolvedRow(root.pickIsland) === modelData
            onClicked: { Config.setRowPanel(root.pickIsland, modelData); root.pickIsland = ""; }
          }
        }
      }

      PluginSettingsPage {
        active: root.open && !!root.plugin?.page
        visible: active
        width: parent.width
        plugin: root.plugin?.id ?? ""
        url: root.plugin?.page ?? ""
      }

      // Islands: one column per island, side by side like the bar; rows move between them.
      IslandOrder {
        visible: root.sec === "Islands" && !root.pickIsland
        width: parent.width
      }
      Item {
        visible: root.sec === "Islands" && !root.pickIsland
        width: parent.width
        height: 56
        Divider { y: 6 }
        Column {
          y: 16
          spacing: 2
          Label { text: "Control Center tiles"; font.pixelSize: Theme.textLg; font.weight: Font.Medium }
          Label { text: "Reorder and hide tiles in the Control Center itself"; font.pixelSize: Theme.textSm; color: Theme.fgDim }
        }
        PillButton { anchors.right: parent.right; y: 18; text: "Edit"; onClicked: root.panelRequested("control-edit") }
      }

      // Plugins: one row per plugin folder, with its parts and an on/off switch (or its error).
      Item {
        visible: root.sec === "Plugins" && !root.plugin
        width: parent.width
        height: 40
        Label {
          width: parent.width - pluginBtns.width - 12
          anchors.verticalCenter: parent.verticalCenter
          wrapMode: Text.WordWrap
          text: Plugins.off ? "IRORI_NO_PLUGINS=1 is set: no plugin is loaded."
            : "Plugins run with your rights. Turn on only ones you trust. " + Plugins.dir.replace(Quickshell.env("HOME"), "~") + "/"
          font.pixelSize: Theme.textSm
          color: Theme.fgDim
        }
        Row {
          id: pluginBtns
          anchors { right: parent.right; verticalCenter: parent.verticalCenter }
          spacing: 6
          Repeater {
            model: [["Open folder", () => Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && xdg-open "$1"', "sh", Plugins.dir])],
                    ["Rescan", () => Plugins.rescan()]]
            PillButton {
              required property var modelData
              text: modelData[0]
              onClicked: modelData[1]()
            }
          }
        }
      }
      Label {
        visible: root.sec === "Plugins" && !root.plugin && !Plugins.off && Plugins.found.length === 0
        topPadding: 12
        text: "No plugins yet. Put one in the folder above and press Rescan."
        font.pixelSize: Theme.textMd
        color: Theme.fgDim
      }
      Repeater {
        model: root.sec === "Plugins" && !root.plugin ? Plugins.found : []
        Item {
          id: prow
          required property var modelData
          readonly property string err: Plugins.errorOf(modelData.id)
          readonly property string parts: {
            const names = { left: "Left island", center: "Center island", right: "Right island" };
            const out = [];
            for (const it of modelData.items) {
              const n = it.kind === "island" ? names[it.island] : it.kind === "tile" ? "Tile" : it.kind === "slider" ? "Slider" : it.kind === "sheet" ? "Bottom island" : "Panel";
              if (!out.includes(n)) out.push(n);
            }
            if (modelData.calendar) out.push("Calendar");
            if (modelData.launcher) out.push("Launcher");
            if (modelData.triggers.length || modelData.actions.length) out.push("Automation");
            return out.join(" · ");
          }
          width: parent.width
          height: 52
          readonly property bool page: Plugins.hasSettings(modelData.id)
          // allow-raw: plugin list row, opens the plugin's settings page
          MouseArea { id: prowHit; anchors.fill: parent; enabled: prow.page; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: root.pluginId = prow.modelData.id }
          Halo { area: prowHit; pad: 0; anchors { leftMargin: -6; rightMargin: -6 } radius: Theme.radiusMd }
          Icon { visible: prow.page; anchors { right: parent.right; rightMargin: 56; verticalCenter: parent.verticalCenter } code: 0xF0142; font.pixelSize: Theme.iconMd; color: Theme.fgDim }
          Icon { anchors.verticalCenter: parent.verticalCenter; code: 0xF0431; font.pixelSize: Theme.iconLg; color: Theme.fgDim }
          Column {
            x: 26
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - 80
            spacing: 2
            Label { text: prow.modelData.name; font.pixelSize: Theme.textLg; font.weight: Font.Medium }
            Label {
              width: parent.width
              elide: Text.ElideRight
              text: prow.err || prow.parts
              font.pixelSize: Theme.textSm
              color: prow.err ? Theme.danger : Theme.fgDim
            }
          }
          Switch {
            visible: !prow.modelData.error && !Plugins.off
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            on: Plugins.isOn(prow.modelData.id)
            onToggled: Plugins.setOn(prow.modelData.id, !on)
          }
          Divider { anchors.bottom: parent.bottom; color: Theme.ink(0.06) }
        }
      }

      // AI tools: what irori and the enabled plugins let an AI call (services/AiTools.qml), and the policy of each.
      Label {
        visible: root.sec === "AI tools"
        width: parent.width
        wrapMode: Text.WordWrap
        bottomPadding: 8
        text: "Tools an AI (irori-agent, other plugins) can call. Auto runs at once, Ask shows a confirm card first, Off hides the tool. A group's buttons set all its tools; ones that can't be undone stay on Ask."
        font.pixelSize: Theme.textSm
        color: Theme.fgDim
      }
      // MCP server (services/AiMcp.qml): the same tools for an outside AI client, over a socket. Off by default.
      Item {
        visible: root.sec === "AI tools"
        width: parent.width
        height: visible ? 58 : 0
        Column {
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width - 70
          spacing: 2
          Label { text: "MCP server"; font.pixelSize: Theme.textMd; font.weight: Font.Medium }
          Label {
            width: parent.width
            elide: Text.ElideRight
            text: "Lets an MCP client use these tools: socat STDIO UNIX-CONNECT:$XDG_RUNTIME_DIR/irori/tools.sock"
            font.pixelSize: Theme.textSm
            color: Theme.fgDim
          }
        }
        Switch {
          anchors { right: parent.right; verticalCenter: parent.verticalCenter }
          on: Config.s.aiMcp === true
          onToggled: Config.set("aiMcp", !on)
        }
        Divider { anchors.bottom: parent.bottom; color: Theme.ink(0.06) }
      }
      Repeater {
        model: root.sec === "AI tools" ? AiTools.groups : []
        Column {
          id: grp
          required property var modelData
          readonly property bool unfolded: root.openGroups[modelData.id] === true
          readonly property string summary: {
            const tools = modelData.tools;
            let out = tools.length === 1 ? "1 tool" : tools.length + " tools";
            for (const p of ["Auto", "Ask", "Off"]) {
              const n = tools.filter(t => AiTools.policyOf(t) === p.toLowerCase()).length;
              if (n) out += " · " + n + " " + p;
            }
            return out;
          }
          width: parent.width
          Item {
            width: parent.width
            height: 58
            Halo { area: groupHit; pad: 0; anchors { leftMargin: -6; rightMargin: 226 } radius: Theme.radiusMd }
            // allow-raw: group header row, folds and unfolds the group
            MouseArea {
              id: groupHit
              anchors { fill: parent; rightMargin: 226 }
              cursorShape: Qt.PointingHandCursor
              onClicked: root.openGroups = Object.assign({}, root.openGroups, { [grp.modelData.id]: !grp.unfolded })
            }
            Icon { anchors.verticalCenter: parent.verticalCenter; code: grp.unfolded ? 0xF0140 : 0xF0142; font.pixelSize: Theme.iconMd; color: Theme.fgDim }
            Column {
              x: 26
              anchors.verticalCenter: parent.verticalCenter
              width: parent.width - x - 226
              spacing: 2
              Label { width: parent.width; elide: Text.ElideRight; text: grp.modelData.name; font.pixelSize: Theme.textLg; font.weight: Font.Medium }
              Label { text: grp.summary; font.pixelSize: Theme.textSm; color: Theme.fgDim }
            }
            Segmented {
              anchors { right: parent.right; verticalCenter: parent.verticalCenter }
              width: 210
              options: ["Auto", "Ask", "Off"]
              value: ({ auto: "Auto", ask: "Ask", off: "Off" })[AiTools.groupPolicy(grp.modelData.tools)] ?? ""
              onPicked: name => AiTools.setGroupPolicy(grp.modelData.tools, name.toLowerCase())
            }
            Divider { anchors.bottom: parent.bottom; color: Theme.ink(0.06) }
          }
          Repeater {
            model: grp.unfolded ? grp.modelData.tools : []
            Item {
              id: trow
              required property var modelData
              readonly property string pol: AiTools.policyOf(modelData)
              readonly property string kind: modelData.annotations?.readOnlyHint === true ? "reads"
                : AiTools.canRemember(modelData) ? "changes things" : "changes things, can't be undone"
              x: 26
              width: grp.width - x
              height: 58
              Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 226
                spacing: 2
                Label { text: trow.modelData.key; font.family: Theme.mono; font.pixelSize: Theme.textMd; font.weight: Font.Medium }
                Label {
                  width: parent.width
                  elide: Text.ElideRight
                  text: trow.kind + " · " + trow.modelData.description
                  font.pixelSize: Theme.textSm
                  color: Theme.fgDim
                }
              }
              Segmented {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: 210
                options: ["Auto", "Ask", "Off"]
                value: trow.pol === "auto" ? "Auto" : trow.pol === "ask" ? "Ask" : "Off"
                onPicked: name => AiTools.setPolicy(trow.modelData.key, name.toLowerCase())
              }
              Divider { anchors.bottom: parent.bottom; color: Theme.ink(0.06) }
            }
          }
        }
      }

      // Automations: list, editor and picker (popups/AutomationPage.qml, services/Automation.qml).
      AutomationPage {
        visible: root.sec === "Automations"
        width: parent.width
        focusSink: keys
        onScrollTopRequested: contentScroll.contentY = 0
      }
    }
  }

  // Deleted automations can be brought back for 5 s from the foot of the panel.
  UndoBar {
    visible: root.open && root.sec === "Automations" && Undo.automations.pending
    z: 10
    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 10 }
    width: 320
    job: Undo.automations
    text: Undo.automations.text
  }
}
