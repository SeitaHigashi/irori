import QtQuick
import Quickshell
import qs
import qs.bar

// Month view opened from the date chip in the center island. Week starts on Monday.
// ponytail: no event source yet (the design's "予定" list); add one with a calendar backend.
Popup {
  id: root
  width: 380
  pad: 16
  spacing: 12

  SystemClock { id: clock; precision: SystemClock.Hours }
  readonly property date today: clock.date
  property int offset: 0   // months from the current one
  onOpenChanged: if (open) offset = 0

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
  readonly property color sunday: "#A0392E"

  component NavBtn: Rectangle {
    property int code
    signal clicked()
    width: 30; height: 30; radius: 8
    color: Qt.rgba(0, 0, 0, 0.05)
    Icon { anchors.centerIn: parent; code: parent.code; font.pixelSize: 14 }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
  }

  Item {
    width: parent.width
    height: 40
    Column {
      anchors.verticalCenter: parent.verticalCenter
      spacing: 2
      Label { text: Qt.locale("ja_JP").toString(root.today, "dddd"); font.pixelSize: 12; color: Theme.fgDim }
      Label { text: root.first.getFullYear() + "年" + (root.first.getMonth() + 1) + "月"; font.pixelSize: 18; font.weight: Font.DemiBold }
    }
    Row {
      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
      spacing: 4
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
      model: ["月", "火", "水", "木", "金", "土", "日"]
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
        required property int modelData
        required property int index
        readonly property bool isToday: root.thisMonth && modelData === root.today.getDate()
        width: grid.cell
        height: 36
        radius: 9
        color: isToday ? Theme.accent : "transparent"
        Label {
          anchors.centerIn: parent
          visible: parent.modelData > 0
          text: parent.modelData
          font.pixelSize: 12
          font.weight: parent.isToday ? Font.DemiBold : Font.Normal
          color: parent.isToday ? "white" : parent.index % 7 === 6 ? root.sunday : parent.index % 7 === 5 ? Theme.accent : Theme.fg
        }
      }
    }
  }
}
