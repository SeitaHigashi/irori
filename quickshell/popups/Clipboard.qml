pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.bar
import qs.services

// Clipboard history (cliphist), from the center island button or Super+V.
// Type to filter, ↑↓ or Ctrl+N/P to move, Enter or Ctrl+Y copies the entry back, Esc closes (vim keys: ListKeys.qml).
Popup {
  id: root
  signal closeRequested()
  sizeKey: "clipboard"
  pad: Theme.panelPadList
  spacing: 6

  property var entries: []   // { id, text, kind }
  property int sel: 0
  readonly property string q: input.text.trim().toLowerCase()
  // Without the ones a "Clear" is about to delete.
  readonly property var kept: { const gone = new Set(Undo.clipboard.items.map(e => e.id)); return entries.filter(e => !gone.has(e.id)); }
  readonly property var rows: (q ? kept.filter(e => e.text.toLowerCase().includes(q)) : kept).slice(0, 8)
  onRowsChanged: sel = 0
  onSelChanged: Qt.callLater(revealSel)
  function revealSel() {
    if (listScroll.contentHeight <= listScroll.height) return;
    const top = root.sel * 46;
    const maxY = Math.max(0, listScroll.contentHeight - listScroll.height);
    if (top < listScroll.contentY) listScroll.contentY = Math.min(top, maxY);
    else if (top + 40 > listScroll.contentY + listScroll.height) listScroll.contentY = Math.max(0, Math.min(maxY, top + 40 - listScroll.height));
  }

  onOpenChanged: if (open) { input.text = ""; sel = 0; list.running = true; input.forceActiveFocus(); }

  Connections {
    target: Undo
    function onClipboardDeleted(ids) { const gone = new Set(ids); root.entries = root.entries.filter(e => !gone.has(e.id)); }
  }
  function kindOf(t) {
    if (/^\[\[ binary data .*(png|jpe?g|webp|gif|bmp)/.test(t)) return "Image";
    if (/^\[\[ binary data/.test(t)) return "Data";
    if (/^https?:\/\/\S+$/.test(t)) return "Link";
    if (/^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(t)) return "Color";
    return "Text";
  }
  function pretty(e) {
    const m = e.text.match(/^\[\[ binary data (.*) \]\]$/);
    return m ? "Image " + m[1] : e.text;
  }
  function copy(i) {
    const r = rows[i];
    if (!r) return;
    Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", r.id]);
    closeRequested();
  }

  Process {
    id: list
    // Trims the history to "Clipboard history size" (newest first) before listing it.
    command: ["sh", "-c", 'cliphist list | tail -n +$(($1 + 1)) | cliphist delete; cliphist list', "sh", String(Config.s.clipSize)]
    stdout: StdioCollector {
      onStreamFinished: root.entries = text.split("\n").filter(l => l).map(l => {
        const tab = l.indexOf("\t");
        const t = l.slice(tab + 1);
        return { id: l.slice(0, tab), text: t, kind: root.kindOf(t) };
      })
    }
  }

  Rectangle {
    width: parent.width
    height: 40
    radius: Theme.radiusMd
    color: Theme.ink(0.05)
    Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; code: 0xF0349; font.pixelSize: Theme.iconLg; color: Theme.fgDim }
    // allow-raw: launcher-style search line with icon and list keys, not a card field
    TextInput {
      id: input
      x: 38
      width: parent.width - 38 - 64
      anchors.verticalCenter: parent.verticalCenter
      font.family: Theme.font
      font.pixelSize: Theme.textLg
      color: Theme.fg
      Text { visible: !input.text; text: "Search clipboard"; font: input.font; color: Theme.fgDim }
      Keys.onPressed: event => {
        const r = ListKeys.handle(event, input, root.sel, root.rows.length);
        if (!r) return;
        if (r.act === "close") root.closeRequested();
        else if (r.act === "run") root.copy(root.sel);
        else if (r.sel !== undefined) root.sel = r.sel;
        event.accepted = true;
      }
    }
    PillButton {
      anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter }
      height: 26
      radius: Theme.radiusSm
      pad: 20
      fontSize: Theme.textSm
      text: "Clear"
      onClicked: Undo.clipboard.start(root.kept)
    }
  }

  ScrollColumn {
    id: listScroll
    width: parent.width
    spacing: 6
    maxHeight: root.height - 2 * root.pad - 40 - root.spacing - (Undo.clipboard.pending ? 40 + root.spacing : 0)
    Repeater {
      model: root.rows
      Rectangle {
        id: row
        required property var modelData
        required property int index
        readonly property bool on: index === root.sel
        // Colors and things that look like shell commands are set in mono, as in the design.
        readonly property bool mono: modelData.kind === "Color" || /^(sudo|nix|git|hyprctl|systemctl|cd|ls|cat|ssh) |--|\||&&/.test(modelData.text)
        width: parent.width
        height: 40
        radius: Theme.radiusMd
        color: on ? Theme.accent : "transparent"
        Rectangle {
          x: 10
          anchors.verticalCenter: parent.verticalCenter
          width: 44; height: 18; radius: Theme.radiusXs
          color: row.on ? Theme.onInk(0.2) : Theme.subtle
          Label { anchors.centerIn: parent; text: row.modelData.kind; font.pixelSize: Theme.textXs; font.weight: Font.DemiBold; color: row.on ? Theme.onAccent : Theme.fg }
        }
        Label {
          x: 64
          width: parent.width - 64 - 10
          anchors.verticalCenter: parent.verticalCenter
          elide: Text.ElideRight
          maximumLineCount: 1
          textFormat: Text.PlainText
          text: root.pretty(row.modelData).replace(/\s+/g, " ")
          font.family: row.mono ? Theme.mono : Theme.font
          font.pixelSize: Theme.textMd
          color: row.on ? Theme.onAccent : Theme.fg
        }
        // allow-raw: list row
        MouseArea {
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onEntered: root.sel = row.index
          onClicked: root.copy(row.index)
        }
      }
    }
    Label {
      visible: root.rows.length === 0
      width: parent.width
      topPadding: 20
      bottomPadding: 20
      horizontalAlignment: Text.AlignHCenter
      text: root.q ? "No matches" : "Clipboard is empty"
      font.pixelSize: Theme.textMd
      color: Theme.fgDim
    }
  }

  UndoBar { job: Undo.clipboard; text: "Clipboard cleared" }
}
