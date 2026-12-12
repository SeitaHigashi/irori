pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.bar
import qs.services

// Month view opened from the date chip in the center island. Week starts on Monday.
// Dots and the day list come from NotionCalendar; the gear opens its settings.
Popup {
  id: root
  signal settingsRequested()
  width: 380
  pad: 16
  spacing: 12

  SystemClock { id: clock; precision: SystemClock.Hours }
  readonly property date today: clock.date
  property int offset: 0   // months from the current one
  property date sel: today
  onOpenChanged: if (open) { offset = 0; sel = today; if (LowBattery.pauseSync) NotionCalendar.sync(); }
  function key(d) { return Qt.formatDate(d, "yyyy-MM-dd"); }
  readonly property var selEvents: NotionCalendar.events[key(sel)] ?? []

  readonly property date first: new Date(today.getFullYear(), today.getMonth() + offset, 1)
  readonly property var cells: {
    const y = first.getFullYear(), m = first.getMonth();
    const lead = (first.getDay() + 6) % 7, days = new Date(y, m + 1, 0).getDate();
    const out = [];
    for (let i = 0; i < lead; i++) out.push(0);
    for (let d = 1; d <= days; d++) out.push(d);
    while (out.length % 7) out.push(0);
    return out;
  }
  readonly property bool thisMonth: offset === 0
  readonly property color sunday: Theme.danger

  component NavBtn: Rectangle {
    property int code
    signal clicked()
    width: 30; height: 30; radius: 8
    color: Theme.ink(0.05)
    Icon { anchors.centerIn: parent; code: parent.code; font.pixelSize: 14 }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
  }

  Item {
    width: parent.width
    height: 40
    Column {
      anchors.verticalCenter: parent.verticalCenter
      spacing: 2
      Label { text: Qt.locale("en_US").toString(root.today, "dddd"); font.pixelSize: 12; color: Theme.fgDim }
      Label { text: Qt.locale("en_US").toString(root.first, "MMMM yyyy"); font.pixelSize: 18; font.weight: Font.DemiBold }
    }
    Row {
      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
      spacing: 4
      NavBtn { code: 0xF0493; onClicked: root.settingsRequested() }
      NavBtn { code: 0xF0141; onClicked: root.offset-- }
      NavBtn { code: 0xF0142; onClicked: root.offset++ }
    }
  }

  Grid {
    id: grid
    columns: 7
    spacing: 2
    readonly property real cell: (parent.width - 6 * spacing) / 7
    Repeater {
      model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
      Label {
        required property string modelData
        required property int index
        width: grid.cell
        horizontalAlignment: Text.AlignHCenter
        text: modelData
        font.pixelSize: 11
        color: index === 5 ? Theme.accent : index === 6 ? root.sunday : Theme.fgDim
      }
    }
    Repeater {
      model: root.cells
      Rectangle {
        id: cell
        required property int modelData
        required property int index
        readonly property date day: new Date(root.first.getFullYear(), root.first.getMonth(), modelData)
        readonly property bool isToday: root.thisMonth && modelData === root.today.getDate()
        readonly property bool picked: modelData > 0 && root.key(day) === root.key(root.sel)
        readonly property bool hasEvents: modelData > 0 && (NotionCalendar.events[root.key(day)]?.length ?? 0) > 0
        width: grid.cell
        height: 36
        radius: 9
        color: isToday ? Theme.accent : picked ? Theme.accentContainer : "transparent"
        Column {
          anchors.centerIn: parent
          visible: cell.modelData > 0
          spacing: 2
          Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: cell.modelData
            font.pixelSize: 12
            font.weight: cell.isToday || cell.picked ? Font.DemiBold : Font.Normal
            color: cell.isToday ? Theme.onAccent : cell.picked ? Theme.fg : cell.index % 7 === 6 ? root.sunday : cell.index % 7 === 5 ? Theme.accent : Theme.fg
          }
          Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 4; height: 4; radius: 2
            color: !cell.hasEvents ? "transparent" : cell.isToday ? Theme.onAccent : Theme.accent
          }
        }
        MouseArea { anchors.fill: parent; enabled: cell.modelData > 0; cursorShape: Qt.PointingHandCursor; onClicked: root.sel = cell.day }
      }
    }
  }

  Rectangle { width: parent.width; height: 1; color: Theme.outline }
  Label { text: Qt.locale("en_US").toString(root.sel, "MMM d"); font.pixelSize: 12; font.weight: Font.DemiBold }
  Repeater {
    model: root.selEvents
    Row {
      required property var modelData
      spacing: 10
      Rectangle { width: 3; height: 28; radius: 2; color: Theme.accent }
      Label { width: 50; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.t; font.family: Theme.mono; font.pixelSize: 12; color: Theme.ink(0.6) }
      Label { width: root.width - 2 * root.pad - 63; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: parent.modelData.title; font.pixelSize: 12 }
    }
  }
  Label {
    visible: root.selEvents.length === 0
    text: NotionCalendar.settings.dbId ? "No events" : "No events · connect Notion with the gear"
    font.pixelSize: 12
    color: Theme.fgDim
  }
}
