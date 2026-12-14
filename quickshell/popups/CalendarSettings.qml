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

  component Input: Field {
    height: 38
    radius: 9
    inset: 12
    onAccepted: root.save()
    onEscapePressed: root.backRequested()
  }
  component FieldLabel: Label { font.pixelSize: Theme.textMd; font.weight: Font.DemiBold }
  component Btn: PillButton { height: 36; radius: 9; pad: primary ? 32 : 28; fontSize: Theme.textLg }

  Item {
    width: parent.width
    height: 30
    IconButton {
      visible: !root.embedded
      size: 30
      color: Theme.ink(0.05)
      code: 0xF0141   // chevron-left
      onClicked: root.backRequested()
    }
    Label { x: root.embedded ? 0 : 40; anchors.verticalCenter: parent.verticalCenter; text: root.embedded ? "Notion calendar" : "Notion"; font.pixelSize: root.embedded ? Theme.textLg : Theme.textXl; font.weight: Font.DemiBold }
    Rectangle {
      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
      width: statusLbl.implicitWidth + 16; height: 22; radius: 11
      color: NotionCalendar.connected ? Qt.rgba(0.18, 0.49, 0.31, 0.14) : Theme.subtle
      Label {
        id: statusLbl
        anchors.centerIn: parent
        text: NotionCalendar.connected ? "Connected" : NotionCalendar.status.startsWith("error") ? NotionCalendar.status.replace("error: ", "") : "Not connected"
        font.pixelSize: Theme.textSm
        font.weight: Font.DemiBold
        color: NotionCalendar.connected ? Theme.ok : Theme.ink(0.6)
      }
    }
  }

  Column {
    width: parent.width
    spacing: 6
    FieldLabel { text: "Integration token" }
    Input {
      id: token
      placeholder: NotionCalendar.hasToken ? "Saved · type to replace" : "ntn_..."
      echoMode: root.reveal ? TextInput.Normal : TextInput.Password
      rightInset: 34
      IconButton {
        anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
        radius: 7
        color: Theme.ink(0.05)
        code: root.reveal ? 0xF0209 : 0xF0208   // eye-off / eye
        onClicked: root.reveal = !root.reveal
      }
    }
  }
  Column {
    width: parent.width
    spacing: 6
    FieldLabel { text: "Database ID" }
    Input { id: dbId; placeholder: "32-character database ID" }
  }
  Row {
    width: parent.width
    spacing: 10
    Column {
      width: (parent.width - 10) / 2
      spacing: 6
      FieldLabel { text: "Date property" }
      Input { id: dateProp; mono: false }
    }
    Column {
      width: (parent.width - 10) / 2
      spacing: 6
      FieldLabel { text: "Title property" }
      Input { id: titleProp; mono: false }
    }
  }
  Column {
    width: parent.width
    spacing: 6
    FieldLabel { text: "Sync every" }
    Segmented { options: ["1 min", "5 min", "15 min", "1 h"]; value: root.interval; onPicked: n => root.interval = n }
  }
  Row {
    anchors.right: parent.right
    spacing: 8
    Btn { text: "Test"; onClicked: root.test() }
    Btn { text: "Save"; primary: true; onClicked: root.save() }
  }
}
