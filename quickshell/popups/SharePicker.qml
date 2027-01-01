pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.bar
import qs.state

// Screen-share picker: xdg-desktop-portal-hyprland runs scripts/irori-share-picker for every screen share
// (Cast, browsers, meeting apps), which calls `pick` here with the screens and windows and waits on a FIFO.
// A dimmed layer on the focused monitor with the dialog hanging from the top center, like Polkit.
// Share writes "screen:<output>" / "window:<handle>" to the FIFO; Cancel / Esc writes an empty line.
PanelWindow {
  id: win
  property string fifo: ""
  property var screens: []    // [{ name, w, h }]
  property var windows: []    // [{ handle, cls, title }]
  property string tab: "Screen"
  // One selection per tab; Share sends the one of the tab in view.
  property string selScreen: ""   // "screen:<name>"
  property string selWindow: ""   // "window:<handle>"
  readonly property string sel: tab === "Screen" ? selScreen : selWindow
  readonly property bool active: fifo !== ""

  screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
  visible: active
  anchors { top: true; bottom: true; left: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  color: Qt.rgba(0, 0, 0, 0.25)
  WlrLayershell.namespace: "qs-sharepicker"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  onVisibleChanged: BarState.takeKeys(win, visible)

  // XDPH_OUTPUT_SHARING_LIST: "<len>:<name>:<x>:<y>:<w>:<h>;" per output (the name is length-prefixed).
  function parseScreens(s) {
    const out = [];
    let i = 0;
    while (i < s.length) {
      const c = s.indexOf(":", i);
      if (c < 0) break;
      const n = parseInt(s.slice(i, c));
      if (!(n > 0)) break;
      const name = s.substr(c + 1, n);
      const end = s.indexOf(";", c + 1 + n);
      const f = s.slice(c + 2 + n, end < 0 ? s.length : end).split(":");
      out.push({ name, w: parseInt(f[2]), h: parseInt(f[3]) });
      if (end < 0) break;
      i = end + 1;
    }
    return out;
  }
  // XDPH_WINDOW_SHARING_LIST: "<handle>[HC>]<class>[HT>]<title>[HE>]<address>[HA>]" per window.
  function parseWindows(s) {
    return s.split("[HA>]").filter(e => e.includes("[HC>]") && e.includes("[HT>]")).map(e => {
      const [handle, rest] = e.split("[HC>]");
      const [cls, rest2] = rest.split("[HT>]");
      return { handle, cls, title: rest2.split("[HE>]")[0] };
    });
  }

  function answer(v) {
    if (!fifo) return;
    Quickshell.execDetached(["sh", "-c", "printf '%s\\n' \"$2\" > \"$1\"", "sh", fifo, v]);
    fifo = "";
  }

  IpcHandler {
    target: "sharepicker"
    function pick(fifo: string, outputs: string, windows: string): string {
      win.answer("");   // a newer request replaces one still open
      win.screens = win.parseScreens(outputs);
      win.windows = win.parseWindows(windows);
      win.tab = "Screen";
      win.selScreen = win.screens.length === 1 ? "screen:" + win.screens[0].name : "";
      win.selWindow = "";
      win.fifo = fifo;
      return "ok";
    }
  }

  onActiveChanged: if (active) keys.forceActiveFocus()
  Item {
    id: keys
    focus: true
    Keys.onEscapePressed: win.answer("")
    Keys.onReturnPressed: if (win.sel) win.answer(win.sel)
    Keys.onEnterPressed: if (win.sel) win.answer(win.sel)
  }

  readonly property var panelSize: PanelSizes.of("sharepicker")
  Island {
    solidSurface: true
    x: Math.round((parent.width - width) / 2)
    rowHeight: Theme.widgetH(win.panelSize.rows)
    leftPad: Theme.panelPad
    rightPad: Theme.panelPad

    Column {
      id: col
      // Design exception: modal dialogs keep their content vertically centered inside the grid box.
      y: Math.max(0, Math.round((parent.height - implicitHeight) / 2))
      width: Theme.widgetW(win.panelSize.cols) - 2 * Theme.panelPad
      spacing: 14

      Label { text: "Share your screen"; font.pixelSize: Theme.textXl; font.weight: Font.DemiBold }

      Segmented {
        width: 220
        options: ["Screen", "Window"]
        value: win.tab
        enabledFor: n => n === "Screen" || win.windows.length > 0
        onPicked: n => win.tab = n
      }

      ScrollColumn {
        visible: win.tab === "Screen"
        width: parent.width
        spacing: 0
        maxHeight: 150
        Grid {
          width: parent.width
          columns: 2
          spacing: 10
          Repeater {
            model: win.screens
            Rectangle {
              id: card
              required property var modelData
              readonly property string key: "screen:" + modelData.name
              width: (col.width - 10) / 2
              height: 64
              radius: Theme.radiusLg
              color: Theme.ink(cma.pressed ? 0.14 : cma.containsMouse ? 0.08 : 0.04)
              border.width: 2
              border.color: win.sel === key ? Theme.accent : "transparent"
              Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; code: 0xF0379; font.pixelSize: Theme.iconLg; color: win.sel === card.key ? Theme.accent : Theme.fg }   // monitor
              Column {
                x: 44
                width: parent.width - x - 10
                anchors.verticalCenter: parent.verticalCenter
                Label { width: parent.width; elide: Text.ElideRight; text: card.modelData.name; font.pixelSize: Theme.textMd; font.weight: Font.DemiBold }
                Label { width: parent.width; elide: Text.ElideRight; text: card.modelData.w + "×" + card.modelData.h; font.family: Theme.mono; font.pixelSize: Theme.textSm; color: Theme.fgDim }
              }
              // allow-raw: picker card, click selects / double-click shares
              MouseArea {
                id: cma
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: win.selScreen = card.key
                onDoubleClicked: win.answer(card.key)
              }
            }
          }
        }
      }

      ScrollColumn {
        visible: win.tab === "Window"
        width: parent.width
        maxHeight: 150
        Repeater {
          model: win.windows
          Rectangle {
            id: wrow
            required property var modelData
            readonly property string key: "window:" + modelData.handle
            width: col.width
            height: 44
            radius: Theme.radiusMd
            color: wma.pressed ? Theme.ink(0.14) : win.sel === key ? Theme.subtle : wma.containsMouse ? Theme.ink(0.08) : "transparent"
            border.width: win.sel === key ? 2 : 0
            border.color: Theme.accent
            // The app's icon when the theme has it, else a neutral app glyph (never the missing-icon checkerboard).
            readonly property string iconSrc: Quickshell.iconPath(DesktopEntries.heuristicLookup(modelData.cls)?.icon ?? "", true)
            IconImage {
              visible: wrow.iconSrc !== ""
              x: 10
              anchors.verticalCenter: parent.verticalCenter
              implicitSize: 22
              source: wrow.iconSrc
            }
            Icon { visible: wrow.iconSrc === ""; x: 10; anchors.verticalCenter: parent.verticalCenter; code: 0xF05AF; font.pixelSize: Theme.iconLg; color: Theme.fgDim }   // window (the launcher's window glyph)
            Column {
              x: 42
              width: parent.width - 52
              anchors.verticalCenter: parent.verticalCenter
              Label { width: parent.width; elide: Text.ElideRight; text: wrow.modelData.title || wrow.modelData.cls; font.pixelSize: Theme.textMd; font.weight: Font.DemiBold }
              Label { width: parent.width; elide: Text.ElideRight; text: wrow.modelData.cls; font.pixelSize: Theme.textSm; color: Theme.fgDim }
            }
            // allow-raw: list row, click selects / double-click shares
            MouseArea {
              id: wma
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: win.selWindow = wrow.key
              onDoubleClicked: win.answer(wrow.key)
            }
          }
        }
      }

      Row {
        anchors.right: parent.right
        spacing: 8
        PillButton { height: 36; pad: 28; fontSize: Theme.textLg; text: "Cancel"; onClicked: win.answer("") }
        PillButton { height: 36; pad: 32; fontSize: Theme.textLg; primary: true; enabled: win.sel !== ""; opacity: enabled ? 1 : 0.4; text: "Share"; onClicked: win.answer(win.sel) }
      }
    }
  }
}
