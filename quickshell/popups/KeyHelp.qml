import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.bar
import qs.state

// Keybind list while Super is held (design doc: keybind list on holding Super). Hyprland decides the
// long press (`long_press = true` -> `keyhelp open`) and calls `keyhelp release <tap>` on Super release:
// shown -> close only, else run the tap action (leader / launcher). irori keeps no timer of its own.
// The list is `hyprctl binds -j`, read once per show: binds with Super in the current submap, grouped by
// the "Category: text" description (Hyprland's `description` bind flag); without one the category is
// guessed from the dispatcher. Never takes the keyboard; any compositor event (a Super chord that ran)
// closes it.
PanelWindow {
  id: win
  property bool shown: false
  property var groups: []   // [{ name, rows: [{ keys, text }] }]

  readonly property var order: ["Apps", "Windows", "Focus & move", "Workspaces", "irori", "Hardware keys", "Other"]
  readonly property int superMask: 64

  screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
  visible: shown || panel.opacity > 0
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  mask: Region {}   // clicks pass through
  WlrLayershell.namespace: "qs-keyhelp"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

  function show() { reader.running = true; }
  function hide() { shown = false; }
  function release(tap) {
    if (shown || reader.running) { reader.running = false; hide(); return; }
    if (tap === "leader") BarState.leaderRequested(BarState.focused());
    else if (tap === "launcher") BarState.request("launcher");
  }

  IpcHandler {
    target: "keyhelp"
    function open(): void { win.show(); }
    function close(): void { win.hide(); }
    function toggle(): void { if (win.shown) win.hide(); else win.show(); }
    function release(tap: string): void { win.release(tap); }
  }

  Connections {
    target: Hyprland
    enabled: win.shown
    function onRawEvent(event) {
      if (["workspace", "workspacev2", "activespecial", "openwindow", "closewindow", "fullscreen",
           "changefloatingmode", "movewindow", "movewindowv2", "pin"].includes(event.name)) win.hide();
    }
  }

  Process {
    id: reader
    command: ["sh", "-c", "hyprctl submap; echo; hyprctl binds -j"]
    stdout: StdioCollector {
      onStreamFinished: {
        const nl = text.indexOf("\n");
        let binds;
        try { binds = JSON.parse(text.slice(nl + 1)); } catch (e) { console.warn("KeyHelp: " + e); return; }
        const sub = text.slice(0, nl).trim();
        win.groups = win.build(binds, sub === "default" ? "" : sub);
        win.shown = true;
      }
    }
  }

  // ---- building the list ----
  function keyName(k) {
    const m = { "mouse:272": "Drag", "mouse:273": "Right drag", "mouse_down": "Scroll down", "mouse_up": "Scroll up",
                "return": "Return", "space": "Space", "tab": "Tab", "left": "←", "right": "→", "up": "↑", "down": "↓" };
    const l = String(k).toLowerCase();
    return m[l] ?? (k.length === 1 ? k.toUpperCase() : k);
  }
  function mods(mask) {
    const out = [];
    if (mask & 64) out.push("Super");
    if (mask & 4) out.push("Ctrl");
    if (mask & 8) out.push("Alt");
    if (mask & 1) out.push("Shift");
    return out;
  }
  // Hyprland's Lua binds report the dispatcher as "HL.Dispatcher(<name>)" and no readable argument.
  function dispName(b) { return String(b.dispatcher ?? "").replace(/^HL\.Dispatcher\((.*)\)$/, "$1"); }
  function guess(b) {
    const d = dispName(b) + " " + (b.arg ?? "");
    if (/qs ipc/.test(d)) return "irori";
    if (/^XF86/.test(b.key)) return "Hardware keys";
    if (/workspace|special/.test(d)) return "Workspaces";
    if (/focus|move/.test(d)) return "Focus & move";
    if (/window|close|kill|fullscreen|float|pin|exit|cycle|drag|resize/.test(d)) return "Windows";
    if (/exec/.test(d)) return "Apps";
    return "Other";
  }
  function fallback(b) {
    const n = dispName(b).replace(/_/g, " ");
    const a = String(b.arg ?? "");
    const t = (n === "exec cmd" ? "Run" : n) + (a && !/^\d+$/.test(a) ? " " + a : "");
    return t.charAt(0).toUpperCase() + t.slice(1);
  }
  function build(binds, sub) {
    const byText = {};
    const list = [];
    for (const b of binds) {
      if (!(b.modmask & superMask) || (b.submap ?? "") !== sub) continue;
      if (/^super_[lr]$/i.test(b.key)) continue;   // Super itself (this list, the tap action)
      const desc = b.has_description ? String(b.description) : "";
      if (desc === "-") continue;
      let cat, txt;
      const i = desc.indexOf(":");
      if (i > 0) { cat = desc.slice(0, i).trim(); txt = desc.slice(i + 1).trim(); }
      else { cat = guess(b); txt = desc || fallback(b); }
      const id = cat + "\u0000" + txt;
      if (!byText[id]) { byText[id] = { cat, text: txt, mods: mods(b.modmask), keys: [] }; list.push(byText[id]); }
      byText[id].keys.push({ mods: mods(b.modmask).join("+"), key: keyName(b.key) });
    }
    const cats = {};
    for (const r of list) {
      // Same modifiers: "Super + 1 … 0" / "Super + H J K L"; otherwise each chord in full.
      const ms = [...new Set(r.keys.map(k => k.mods))];
      let keys;
      if (ms.length === 1) {
        const ks = r.keys.map(k => k.key);
        const tail = ks.length > 4 && ks.every(k => /^\d$/.test(k)) ? ks[0] + " … " + ks[ks.length - 1] : ks.join(" ");
        keys = ms[0].split("+").join(" + ") + " + " + tail;
      } else keys = r.keys.map(k => k.mods.split("+").join(" + ") + " + " + k.key).join(" / ");
      (cats[r.cat] = cats[r.cat] ?? []).push({ keys, text: r.text });
    }
    const names = Object.keys(cats).sort((a, b) => {
      const ia = order.indexOf(a), ib = order.indexOf(b);
      return (ia < 0 ? 99 : ia) - (ib < 0 ? 99 : ib) || a.localeCompare(b);
    });
    return names.map(n => ({ name: n, rows: cats[n] }));
  }

  // Two columns, filled by row count so they come out about even.
  readonly property var columns: {
    const total = groups.reduce((s, g) => s + g.rows.length + 2, 0);
    const a = [], b = [];
    let n = 0;
    for (const g of groups) { (n < total / 2 ? a : b).push(g); n += g.rows.length + 2; }
    return [a, b];
  }

  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(0, 0, 0, 0.25)
    opacity: panel.opacity
  }

  Rectangle {
    id: panel
    anchors.centerIn: parent
    width: Math.min(parent.width - 80, cols.implicitWidth + 64)
    height: Math.min(parent.height - 80, body.implicitHeight + 48)
    radius: 18
    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Theme.panelAlpha)
    border.width: 1
    border.color: Theme.outline
    clip: true
    opacity: win.shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }

    Column {
      id: body
      x: 32
      y: 24
      spacing: 16

      Item {
        width: cols.implicitWidth
        height: title.implicitHeight
        Label { id: title; text: "Keybinds"; font.pixelSize: Theme.textXl; font.weight: Font.DemiBold }
        Label {
          anchors { right: parent.right; baseline: title.baseline }
          text: "Release Super to close"
          font.pixelSize: Theme.textSm
          color: Theme.fgDim
        }
      }

      Row {
        id: cols
        spacing: 40
        Repeater {
          model: win.columns
          Column {
            required property var modelData
            spacing: 18
            Repeater {
              model: modelData
              Column {
                required property var modelData
                spacing: 4
                SectionLabel { text: modelData.name.toUpperCase(); color: Theme.accent }
                Repeater {
                  model: modelData.rows
                  Row {
                    required property var modelData
                    spacing: 12
                    height: 28
                    Item {
                      width: Math.max(190, chip.width)
                      height: parent.height
                      Rectangle {
                        id: chip
                        anchors.verticalCenter: parent.verticalCenter
                        width: keyText.implicitWidth + 16
                        height: 22
                        radius: Theme.radiusSm
                        color: Theme.card
                        border.width: 1
                        border.color: Theme.outline
                        Label {
                          id: keyText
                          anchors.centerIn: parent
                          text: modelData.keys
                          font.family: Theme.mono
                          font.pixelSize: Theme.textSm
                        }
                      }
                    }
                    Label {
                      anchors.verticalCenter: parent.verticalCenter
                      text: modelData.text
                      font.pixelSize: Theme.textMd
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
