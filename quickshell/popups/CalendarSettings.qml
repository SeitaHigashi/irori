pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.bar
import qs.services

// Notion connection for the calendar, shown in irori Settings > Integrations (embedded: no back
// button, Save stays put). Test = GET the database, Save = store the settings (+ a newly typed
// token in libsecret) and sync.
Popup {
  id: root
  signal backRequested()
  property bool embedded: false
  width: 420
  pad: 16
  spacing: 14

  readonly property var cfg: NotionCalendar.settings
  property bool reveal: false
  property string interval: "5 min"

  onOpenChanged: if (open) {
    token.text = "";
    reveal = false;
    dbId.text = cfg.dbId;
    dateProp.text = cfg.dateProp;
    titleProp.text = cfg.titleProp;
    interval = cfg.interval;
    dbId.focusInput();
  }

  function save() {
    NotionCalendar.configure({ dbId: dbId.text.trim(), dateProp: dateProp.text.trim() || "Date", titleProp: titleProp.text.trim() || "Name", interval: interval });
    if (token.text) NotionCalendar.saveToken(token.text.trim());
    else NotionCalendar.sync();
    if (!embedded) backRequested();
  }
  function test() {
    // the test reads the DB id from the settings env
    NotionCalendar.configure({ dbId: dbId.text.trim(), dateProp: cfg.dateProp, titleProp: cfg.titleProp, interval: cfg.interval });
    NotionCalendar.test(token.text.trim());
  }

  component Field: Rectangle {
    id: field
    property alias text: ti.text
    property int echoMode: TextInput.Normal
    property int rightInset: 0   // room for a trailing button
    property bool mono: true
    function focusInput() { ti.forceActiveFocus(); }
    property string placeholder: ""
    width: parent.width
    height: 38
    radius: 9
    color: "white"
    border.color: ti.activeFocus ? Theme.accent : Qt.rgba(0, 0, 0, 0.14)
    TextInput {
      id: ti
      x: 12
      width: parent.width - 24 - parent.rightInset
      anchors.verticalCenter: parent.verticalCenter
      clip: true
      echoMode: parent.echoMode
      font.family: parent.mono ? Theme.mono : Theme.font
      font.pixelSize: parent.mono ? 12 : 13
      color: Theme.fg
      selectByMouse: true
      Keys.onReturnPressed: root.save()
      Keys.onEscapePressed: root.backRequested()
      Text { visible: !ti.text; text: field.placeholder; font: ti.font; color: Qt.rgba(0, 0, 0, 0.4) }
    }
  }
  component Caption: Label { font.pixelSize: 12; font.weight: Font.DemiBold }
  component Btn: Rectangle {
    property string text
    property bool primary: false
    signal clicked()
    width: lbl.implicitWidth + (primary ? 32 : 28)
    height: 36
    radius: 9
    color: primary ? Theme.accent : Theme.subtle
    Label { id: lbl; anchors.centerIn: parent; text: parent.text; font.pixelSize: 13; font.weight: parent.primary ? Font.DemiBold : Font.Normal; color: parent.primary ? "white" : Theme.fg }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
  }

  Item {
    width: parent.width
    height: 30
    Rectangle {
      visible: !root.embedded
      width: 30; height: 30; radius: 8
      color: Qt.rgba(0, 0, 0, 0.05)
      Icon { anchors.centerIn: parent; code: 0xF0141; font.pixelSize: 14 }
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.backRequested() }
    }
    Label { x: root.embedded ? 0 : 40; anchors.verticalCenter: parent.verticalCenter; text: root.embedded ? "Notion calendar" : "Notion"; font.pixelSize: root.embedded ? 13 : 16; font.weight: Font.DemiBold }
    Rectangle {
      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
      width: statusLbl.implicitWidth + 16; height: 22; radius: 11
      color: NotionCalendar.connected ? Qt.rgba(0.18, 0.49, 0.31, 0.14) : Theme.subtle
      Label {
        id: statusLbl
        anchors.centerIn: parent
        text: NotionCalendar.connected ? "Connected" : NotionCalendar.status.startsWith("error") ? NotionCalendar.status.replace("error: ", "") : "Not connected"
        font.pixelSize: 11
        font.weight: Font.DemiBold
        color: NotionCalendar.connected ? "#1F5E3A" : Qt.rgba(0, 0, 0, 0.6)
      }
    }
  }

  Column {
    width: parent.width
    spacing: 6
    Caption { text: "Integration token" }
    Field {
      id: token
      placeholder: NotionCalendar.hasToken ? "Saved · type to replace" : "ntn_..."
      echoMode: root.reveal ? TextInput.Normal : TextInput.Password
      rightInset: 34
      Rectangle {
        anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
        width: 28; height: 28; radius: 7
        color: Qt.rgba(0, 0, 0, 0.05)
        Icon { anchors.centerIn: parent; code: root.reveal ? 0xF0209 : 0xF0208; font.pixelSize: 14 }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.reveal = !root.reveal }
      }
    }
  }
  Column {
    width: parent.width
    spacing: 6
    Caption { text: "Database ID" }
    Field { id: dbId; placeholder: "32-character database ID" }
  }
  Row {
    width: parent.width
    spacing: 10
    Column {
      width: (parent.width - 10) / 2
      spacing: 6
      Caption { text: "Date property" }
      Field { id: dateProp; mono: false }
    }
    Column {
      width: (parent.width - 10) / 2
      spacing: 6
      Caption { text: "Title property" }
      Field { id: titleProp; mono: false }
    }
  }
  Column {
    width: parent.width
    spacing: 6
    Caption { text: "Sync every" }
    Segmented { options: ["1 min", "5 min", "15 min", "1 h"]; value: root.interval; onPicked: n => root.interval = n }
  }
  Row {
    anchors.right: parent.right
    spacing: 8
    Btn { text: "Test"; onClicked: root.test() }
    Btn { text: "Save"; primary: true; onClicked: root.save() }
  }
}
