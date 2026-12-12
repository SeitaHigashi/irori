pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.bar

// Clipboard history (cliphist), from the center island button or Super+V.
// Type to filter, ↑↓ to move, Enter copies the entry back, Esc closes.
Popup {
  id: root
  signal closeRequested()
  width: 480
  pad: 10
  spacing: 6

  property var entries: []   // { id, text, kind }
  property int sel: 0
  readonly property string q: input.text.trim().toLowerCase()
  readonly property var rows: (q ? entries.filter(e => e.text.toLowerCase().includes(q)) : entries).slice(0, 8)
  onRowsChanged: sel = 0

  onOpenChanged: if (open) { input.text = ""; sel = 0; list.running = true; input.forceActiveFocus(); }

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
    radius: 9
    color: Theme.ink(0.05)
    Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; code: 0xF0349; font.pixelSize: 16; color: Theme.fgDim }
    TextInput {
      id: input
      x: 38
      width: parent.width - 38 - 64
      anchors.verticalCenter: parent.verticalCenter
      font.family: Theme.font
      font.pixelSize: 14
      color: Theme.fg
      Text { visible: !input.text; text: "Search clipboard"; font: input.font; color: Theme.fgDim }
      Keys.onPressed: event => {
        const n = root.rows.length;
        if (event.key === Qt.Key_Escape) root.closeRequested();
        else if (event.key === Qt.Key_Down) root.sel = n ? (root.sel + 1) % n : 0;
        else if (event.key === Qt.Key_Up) root.sel = n ? (root.sel + n - 1) % n : 0;
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.copy(root.sel);
        else return;
        event.accepted = true;
      }
    }
    Rectangle {
      anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter }
      width: clearLbl.implicitWidth + 20; height: 26; radius: 7
      color: Theme.subtle
      Label { id: clearLbl; anchors.centerIn: parent; text: "Clear"; font.pixelSize: 11 }
      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: { Quickshell.execDetached(["cliphist", "wipe"]); root.entries = []; }
      }
    }
  }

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
      radius: 9
      color: on ? Theme.accent : "transparent"
      Rectangle {
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 44; height: 18; radius: 5
        color: row.on ? Theme.onInk(0.2) : Theme.subtle
        Label { anchors.centerIn: parent; text: row.modelData.kind; font.pixelSize: 10; font.weight: Font.DemiBold; color: row.on ? Theme.onAccent : Theme.fg }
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
        font.pixelSize: 12
        color: row.on ? Theme.onAccent : Theme.fg
      }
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
    font.pixelSize: 12
    color: Theme.fgDim
  }
}
