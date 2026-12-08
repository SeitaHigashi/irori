import QtQuick
import Quickshell
import qs
import qs.bar

// App launcher in the center island (Super, or the search button).
// "> cmd" runs a shell command, "= expr" evaluates arithmetic (Enter copies the result).
Popup {
  id: root
  signal closeRequested()
  width: 480
  pad: 10
  spacing: 6

  property int sel: 0
  readonly property string q: input.text.trim()
  readonly property string mode: q.startsWith(">") ? "cmd" : q.startsWith("=") ? "calc" : "app"

  // ponytail: plain substring match, name hits first; add frecency if the list gets long.
  readonly property var apps: {
    const all = [...DesktopEntries.applications.values].filter(a => !a.noDisplay);
    const s = q.toLowerCase();
    if (!s) return all.sort((a, b) => a.name.localeCompare(b.name)).slice(0, 8);
    const hit = all.filter(a => a.name.toLowerCase().includes(s));
    const more = all.filter(a => !hit.includes(a)
      && ((a.genericName + " " + a.comment + " " + a.keywords.join(" ")).toLowerCase().includes(s)));
    return hit.sort((a, b) => a.name.toLowerCase().indexOf(s) - b.name.toLowerCase().indexOf(s)).concat(more).slice(0, 8);
  }
  readonly property string calc: {
    if (mode !== "calc") return "";
    const e = q.slice(1).replace(/\^/g, "**");
    if (!/^[\d\s+\-*/%().]*$/.test(e) || !e.trim()) return "";
    try { const v = Function("return (" + e + ")")(); return Number.isFinite(v) ? String(+v.toPrecision(12)) : ""; }
    catch (_) { return ""; }
  }
  readonly property var rows: mode === "cmd" ? (q.length > 1 ? [{ name: q.slice(1).trim(), desc: "シェルで実行", letter: ">" }] : [])
    : mode === "calc" ? (calc ? [{ name: calc, desc: "Enter でコピー", letter: "=" }] : [])
    : apps.map(a => ({ name: a.name, desc: a.genericName || a.comment || "", letter: a.name.charAt(0), entry: a }))

  onRowsChanged: sel = 0
  onOpenChanged: if (open) { input.text = ""; sel = 0; input.forceActiveFocus(); }

  function run(i) {
    const r = rows[i];
    if (!r) return;
    if (mode === "cmd") Quickshell.execDetached(["sh", "-c", r.name]);
    else if (mode === "calc") Quickshell.clipboardText = r.name;
    else r.entry.execute();
    closeRequested();
  }

  Rectangle {
    width: parent.width
    height: 40
    radius: 9
    color: Qt.rgba(0, 0, 0, 0.05)
    Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; code: 0xF0349; font.pixelSize: 16; color: Theme.fgDim }
    TextInput {
      id: input
      x: 38
      width: parent.width - 38 - 50
      anchors.verticalCenter: parent.verticalCenter
      font.family: Theme.font
      font.pixelSize: 14
      color: Theme.fg
      selectByMouse: true
      Text {
        visible: !input.text
        text: "アプリを検索"
        font: input.font
        color: Theme.fgDim
      }
      Keys.onPressed: event => {
        const n = root.rows.length;
        if (event.key === Qt.Key_Escape) root.closeRequested();
        else if (event.key === Qt.Key_Down) root.sel = n ? (root.sel + 1) % n : 0;
        else if (event.key === Qt.Key_Up) root.sel = n ? (root.sel + n - 1) % n : 0;
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.run(root.sel);
        else if ((event.modifiers & Qt.AltModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) root.run(event.key - Qt.Key_1);
        else return;
        event.accepted = true;
      }
    }
    Label { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: "Super"; font.family: Theme.mono; font.pixelSize: 11; color: Theme.fgDim }
  }

  Repeater {
    model: root.rows
    Rectangle {
      id: rowItem
      required property var modelData
      required property int index
      readonly property bool on: index === root.sel
      width: parent.width
      height: 48
      radius: 9
      color: on ? Theme.accent : "transparent"
      Rectangle {
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 30; height: 30; radius: 8
        color: rowItem.on ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(0, 0, 0, 0.07)
        Label { anchors.centerIn: parent; text: rowItem.modelData.letter; font.pixelSize: 13; font.weight: Font.DemiBold; color: rowItem.on ? "white" : Theme.fg }
      }
      Column {
        x: 52
        width: parent.width - 52 - 70
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Label { width: parent.width; elide: Text.ElideRight; text: rowItem.modelData.name; font.pixelSize: 13; font.weight: Font.Medium; color: rowItem.on ? "white" : Theme.fg }
        Label { visible: text !== ""; width: parent.width; elide: Text.ElideRight; text: rowItem.modelData.desc; font.pixelSize: 11; color: rowItem.on ? Qt.rgba(1, 1, 1, 0.8) : Theme.fgDim }
      }
      Label {
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        text: rowItem.on ? "Enter" : rowItem.index < 9 ? "Alt+" + (rowItem.index + 1) : ""
        font.family: Theme.mono
        font.pixelSize: 11
        color: rowItem.on ? Qt.rgba(1, 1, 1, 0.8) : Theme.fgDim
      }
      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        onEntered: root.sel = rowItem.index
        onClicked: root.run(rowItem.index)
      }
    }
  }

  Label {
    visible: root.rows.length === 0 && root.q !== ""
    leftPadding: 4
    text: root.mode === "calc" ? "計算式を入力" : root.mode === "cmd" ? "実行するコマンドを入力" : "見つかりません"
    font.pixelSize: 12
    color: Theme.fgDim
  }

  Item {
    width: parent.width
    height: 20
    Row {
      x: 4
      anchors.bottom: parent.bottom
      spacing: 14
      Repeater {
        model: ["↑↓ 選択", "Enter 起動", "> でコマンド実行", "= で計算"]
        Label { required property string modelData; text: modelData; font.pixelSize: 11; color: Theme.fgDim }
      }
    }
    Label { anchors { right: parent.right; rightMargin: 4; bottom: parent.bottom } text: "Esc 閉じる"; font.pixelSize: 11; color: Theme.fgDim }
  }
}
