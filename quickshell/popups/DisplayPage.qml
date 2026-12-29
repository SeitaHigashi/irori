pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.bar
import qs.services

// Control Center page behind the Display tile's ›: the mode for the external monitors, where each
// extended one sits next to the built-in or which display a mirror copies, and the connected displays. Changes go through Display.
Column {
  id: root
  property bool active: false
  signal back()
  spacing: 10

  Keys.onEscapePressed: root.back()
  onActiveChanged: if (active) { forceActiveFocus(); Display.refresh(); }

  PageHeader {
    width: parent.width
    title: "Display"
    hasSwitch: false
    onBack: root.back()
  }

  SectionLabel { text: "MODE" }
  Column {
    width: parent.width
    spacing: 2
    Repeater {
      model: [
        { mode: "extend", hint: "Side by side", code: 0xF037A },
        { mode: "mirror", hint: "Same picture", code: 0xF0191 },
        { mode: "external", hint: "Built-in off", code: 0xF0379 },
        { mode: "internal", hint: "External off", code: 0xF0322 }
      ]
      Rectangle {
        id: mrow
        required property var modelData
        readonly property bool sel: Display.mode === modelData.mode
        width: parent.width
        height: 36
        radius: Theme.radiusMd
        color: ma.pressed ? Theme.ink(0.14) : sel ? Theme.subtle : ma.containsMouse ? Theme.ink(0.08) : "transparent"
        Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; code: mrow.modelData.code; font.pixelSize: Theme.iconLg; color: mrow.sel ? Theme.accent : Theme.fg }
        Label {
          x: 36
          anchors.verticalCenter: parent.verticalCenter
          text: Display.modeNames[mrow.modelData.mode]
          font.pixelSize: Theme.textMd
          font.weight: mrow.sel ? Font.DemiBold : Font.Normal
        }
        Label {
          anchors { right: parent.right; rightMargin: mrow.sel ? 32 : 10; verticalCenter: parent.verticalCenter }
          text: mrow.modelData.hint
          font.pixelSize: Theme.textSm
          color: Theme.fgDim
        }
        Icon { visible: mrow.sel; anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } code: 0xF012C; font.pixelSize: Theme.iconMd; color: Theme.accent }   // check
        // allow-raw: list row
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Display.set(mrow.modelData.mode) }
      }
    }
  }

  // Extend: one picker per external, the built-in in the middle and a slot on each side.
  SectionLabel { visible: Display.mode === "extend"; text: "ARRANGEMENT" }
  Repeater {
    model: Display.mode === "extend" ? Display.externals.filter(m => !m.disabled) : []
    Rectangle {
      id: arr
      required property var modelData
      readonly property string side: Display.sideOf(modelData)
      width: root.width
      height: 150
      radius: Theme.radiusMd
      color: Theme.ink(0.04)
      readonly property real cx: width / 2
      Rectangle {
        x: arr.cx - 31; y: 50; width: 62; height: 40; radius: Theme.radiusXs
        color: Theme.ink(0.12)
        Label { anchors.centerIn: parent; text: Display.internal?.name ?? ""; font.pixelSize: Theme.textXs; color: Theme.fgDim }
      }
      Repeater {
        model: [
          { side: "up", x: -31, y: 6, w: 62, h: 38 },
          { side: "down", x: -31, y: 96, w: 62, h: 38 },
          { side: "left", x: -116, y: 46, w: 78, h: 48 },
          { side: "right", x: 38, y: 46, w: 78, h: 48 }
        ]
        Rectangle {
          id: slot
          required property var modelData
          readonly property bool sel: arr.side === modelData.side
          x: arr.cx + modelData.x; y: modelData.y; width: modelData.w; height: modelData.h; radius: Theme.radiusXs
          color: sel ? Theme.accent : sm.pressed ? Theme.ink(0.14) : sm.containsMouse ? Theme.ink(0.06) : "transparent"
          border.width: sel ? 0 : 1.5
          border.color: Theme.ink(0.2)
          Column {
            anchors.centerIn: parent
            Label { visible: slot.sel; anchors.horizontalCenter: parent.horizontalCenter; text: arr.modelData.name; font.pixelSize: Theme.textXs; font.weight: Font.DemiBold; color: Theme.onAccent }
            Label {
              anchors.horizontalCenter: parent.horizontalCenter
              text: Display.sideNames[slot.modelData.side]
              font.pixelSize: Theme.textXs
              color: slot.sel ? Theme.onInk(0.8) : Theme.fgDim
            }
          }
          // allow-raw: monitor slot in the arrangement
          MouseArea { id: sm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (!slot.sel) Display.setSide(arr.modelData, slot.modelData.side) }
        }
      }
    }
  }

  // Mirror: the display whose picture the others show.
  SectionLabel { visible: Display.mode === "mirror"; text: "MIRROR FROM" }
  Segmented {
    visible: Display.mode === "mirror"
    options: Display.monitors.map(m => m.name)
    value: Display.source?.name ?? ""
    onPicked: name => { if (name !== value) Display.setSource(Display.monitors.find(m => m.name === name)); }
  }

  SectionLabel { text: "DISPLAYS" }
  Column {
    width: parent.width
    spacing: 2
    Repeater {
      model: Display.monitors
      Item {
        id: drow
        required property var modelData
        readonly property var m: modelData
        readonly property bool builtin: m === Display.internal
        width: parent.width
        height: 40
        Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; code: drow.builtin ? 0xF0322 : 0xF0379; font.pixelSize: Theme.iconLg; color: drow.m.disabled ? Theme.fgDim : Theme.fg }
        Column {
          x: 36
          width: parent.width - x - modeLbl.implicitWidth - 20
          anchors.verticalCenter: parent.verticalCenter
          spacing: 1
          Label { text: drow.m.name; font.pixelSize: Theme.textMd; font.weight: Font.DemiBold; color: drow.m.disabled ? Theme.fgDim : Theme.fg }
          Label {
            width: parent.width
            elide: Text.ElideRight
            text: [drow.builtin ? "Built-in" : [drow.m.make, drow.m.model].filter(s => s && s !== "Unknown").join(" ") || drow.m.description,
                   drow.m.disabled ? "Off" : Display.mirrorName(drow.m) ? "Mirrors " + Display.mirrorName(drow.m) : drow.m.scale + "×"].filter(s => s).join(" · ")
            font.pixelSize: Theme.textSm
            color: Theme.fgDim
          }
        }
        Label {
          id: modeLbl
          anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
          text: drow.m.width + "×" + drow.m.height + "@" + Math.round(drow.m.refreshRate)
          font.family: Theme.mono
          font.pixelSize: Theme.textSm
          color: Theme.fgDim
        }
      }
    }
  }
}
