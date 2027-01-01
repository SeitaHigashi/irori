pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.bar
import qs.services

// Month view opened from the date chip in the center island. Week starts on Monday.
// Dots and the day list come from calendar plugins (Plugins.calendarEvents); the gear opens their settings.
Popup {
  id: root
  signal settingsRequested()
  sizeKey: "calendar"
  spacing: 12

  SystemClock { id: clock; precision: SystemClock.Hours }
  readonly property date today: clock.date
  property int offset: 0   // months from the current one
  property date sel: today
  onOpenChanged: {
    Plugins.calendarViews += open ? 1 : -1;
    if (open) { offset = 0; sel = today; }
  }
  Component.onDestruction: if (open) Plugins.calendarViews--
  function key(d) { return Qt.formatDate(d, "yyyy-MM-dd"); }
  readonly property var selEvents: Plugins.calendarEvents[key(sel)] ?? []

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

  component NavBtn: IconButton { size: 30; color: Theme.ink(0.05) }


  Item {
    width: parent.width
    height: 40
    Column {
      anchors.verticalCenter: parent.verticalCenter
      spacing: 2
      Label { text: Qt.locale("en_US").toString(root.today, "dddd"); font.pixelSize: Theme.textMd; color: Theme.fgDim }
      Label { text: Qt.locale("en_US").toString(root.first, "MMMM yyyy"); font.pixelSize: Theme.textXl; font.weight: Font.DemiBold }
    }
    Row {
      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
      spacing: 4
      NavBtn { tip: "Settings"; code: 0xF0493; onClicked: root.settingsRequested() }
      NavBtn { tip: "Previous month"; code: 0xF0141; onClicked: root.offset-- }
      NavBtn { tip: "Next month"; code: 0xF0142; onClicked: root.offset++ }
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
        font.pixelSize: Theme.textSm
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
        readonly property bool hasEvents: modelData > 0 && (Plugins.calendarEvents[root.key(day)]?.length ?? 0) > 0
        width: grid.cell
        height: 36
        radius: Theme.radiusMd
        color: isToday ? Theme.accent : picked ? Theme.accentContainer : "transparent"
        Label {
          anchors.centerIn: parent
          visible: cell.modelData > 0
          text: cell.modelData
          font.pixelSize: Theme.textMd
          font.weight: cell.isToday || cell.picked ? Font.DemiBold : Font.Normal
          color: cell.isToday ? Theme.onAccent : cell.picked ? Theme.fg : cell.index % 7 === 6 ? root.sunday : cell.index % 7 === 5 ? Theme.accent : Theme.fg
        }
        // Event dot, under the number without moving it.
        Rectangle {
          anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 }
          visible: cell.hasEvents
          width: 4; height: 4; radius: 2
          color: cell.isToday ? Theme.onAccent : Theme.accent
        }
        // allow-raw: day cell in the month grid
        MouseArea { id: dayHit; anchors.fill: parent; enabled: cell.modelData > 0; cursorShape: Qt.PointingHandCursor; onClicked: root.sel = cell.day }
        StateLayer { area: dayHit; accent: cell.isToday }
      }
    }
  }

  Divider {}
  Label { text: Qt.locale("en_US").toString(root.sel, "MMM d"); font.pixelSize: Theme.textMd; font.weight: Font.DemiBold }
  ScrollColumn {
    width: parent.width
    spacing: 12
    maxHeight: Math.max(24, root.height - 2 * root.pad - 40 - grid.height - 1 - 15 - 4 * root.spacing)
    Repeater {
      model: root.selEvents
      Row {
        required property var modelData
        spacing: 10
        Rectangle { width: 3; height: 28; radius: 2; color: Theme.accent }
        Label { width: 50; anchors.verticalCenter: parent.verticalCenter; text: parent.modelData.t; font.family: Theme.mono; font.pixelSize: Theme.textMd; color: Theme.dim(0.6) }
        Label { width: root.width - 2 * root.pad - 63; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: parent.modelData.title; font.pixelSize: Theme.textMd }
      }
    }
    Label {
      visible: root.selEvents.length === 0
      text: Plugins.calendarPlugins.length ? "No events" : "No events · turn on a calendar plugin with the gear"
      font.pixelSize: Theme.textMd
      color: Theme.fgDim
    }
  }
}
