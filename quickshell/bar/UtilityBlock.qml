pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.services

// Right (default order; Settings > Islands reorders all but REC and power): [REC] privacy dot, tray, IME, network, bluetooth (if on), volume, battery (if any), clock,
// bell, power. Click on the island toggles the Control Center; bell / power / REC open their panels.
// While recording the island stays up; with the bar hidden it shows only REC, the clock and power.
// No Stop there: reaching for it hovers the island, which expands it and swaps in the REC chip;
// stopping is "Stop and save" in the REC panel.
// Edge islands "Vertical": the same items in one column, reversed so power stays at the corner,
// values under their icons, and the panels open to the left of the column.
Island {
  id: root
  signal powerClicked()
  signal bellClicked()
  signal recClicked()
  signal trayMenuRequested(var item)
  property string popup: ""     // Bar.popup, to light up the matching button
  property bool recOnly: false
  readonly property bool vertical: Config.s.edgeLayout === "Vertical"

  readonly property color red: Theme.danger

  edge: 1
  leftPad: vertical ? 4 : Capture.recording && !recOnly ? 4 : 14
  rightPad: vertical ? 4 : 3
  rowHeight: vertical ? grid.implicitHeight : Theme.islandHeight
  panelBeside: vertical
  rowClick: true   // empty space in the row toggles the Control Center

  SystemClock { id: clock; precision: SystemClock.Minutes }
  Viewer { target: Ime; active: root.show && !root.recOnly && Config.island("Input method") }

  component IconBtn: Rectangle {
    property int code
    property bool on: false
    signal clicked()
    width: 26; height: 26; radius: 9
    color: on ? Theme.accent : Theme.subtle
    Icon { anchors.centerIn: parent; code: parent.code; font.pixelSize: 14; color: parent.on ? Theme.onAccent : Theme.fg }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
  }
  // Icon + value: side by side, or the value under the icon in the column.
  component Pair: Grid {
    property alias code: ic.code
    property alias text: lbl.text
    property alias tint: ic.color   // icon color (default Theme.fg)
    property alias textColor: lbl.color
    columns: root.vertical ? 1 : 2
    spacing: root.vertical ? 1 : 6
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter
    Icon { id: ic }
    Label {
      id: lbl
      width: root.vertical ? Math.min(implicitWidth, 40) : implicitWidth
      elide: Text.ElideRight
      horizontalAlignment: Text.AlignHCenter
      font.pixelSize: root.vertical ? 11 : 12
    }
  }

  Grid {
    id: grid
    anchors.verticalCenter: parent.verticalCenter
    columns: root.vertical ? 1 : 99
    width: root.vertical ? 40 : implicitWidth
    topPadding: root.vertical ? 6 : 0
    bottomPadding: root.vertical ? 6 : 0
    spacing: root.vertical ? 10 : 14
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter

    // One Loader per element, in the user's order (Settings > Islands; REC first, power last),
    // reversed in the column. A new order rebuilds the Loaders; nothing is reparented.
    Repeater {
      model: root.vertical ? root.slots.slice().reverse() : root.slots
      Loader {
        required property string modelData
        sourceComponent: root.parts[modelData] ?? null
        visible: item?.shown ?? false   // each part sets `shown`
        // A plugin element ("<id>/<name>") is a PluginElement instead.
        Component.onCompleted: if (!root.parts[modelData]) setSource(Qt.resolvedUrl("PluginElement.qml"), { key: modelData, island: root })
      }
    }
  }

  readonly property var slots: ["REC"].concat(Config.ordered("right"), ["Power"])
  readonly property var parts: ({
    "REC": partRec,
    "Stay awake": partStayAwake,
    "Privacy indicators": partPrivacyIndicators,
    "System tray": partSystemTray,
    "Input method": partInputMethod,
    "Network": partNetwork,
    "Bluetooth": partBluetooth,
    "Volume": partVolume,
    "Battery": partBattery,
    "Clock": partClock,
    "Notifications": partNotifications,
    "Power": partPower
  })

  // Recording: bare "● REC mm:ss" while hidden, a chip opening the details when shown.
  Component {
    id: partRec
    Rectangle {
      id: rec
      property bool shown: Capture.recording
      readonly property bool chip: !root.recOnly
      readonly property bool open: root.popup === "rec"
      width: root.vertical ? 40 : recRow.implicitWidth + (chip ? 20 : 0)
      height: root.vertical ? recRow.implicitHeight + 10 : 26
      radius: 9
      color: !chip ? "transparent" : open ? root.red : Qt.rgba(0.69, 0.23, 0.18, 0.12)
      Grid {
        id: recRow
        anchors.centerIn: parent
        columns: root.vertical ? 1 : 3
        spacing: root.vertical ? 2 : 6
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        Rectangle { width: 8; height: 8; radius: 4; color: rec.open ? Theme.onAccent : root.red }
        Label { text: "REC"; font.pixelSize: root.vertical ? 11 : 12; font.weight: Font.DemiBold; color: rec.open ? Theme.onAccent : root.red }
        Label { text: Capture.clock; font.family: Theme.mono; font.pixelSize: root.vertical ? 11 : 12; font.weight: Font.Medium; color: rec.open ? Theme.onAccent : root.red }
      }
      MouseArea { anchors.fill: parent; enabled: parent.chip; cursorShape: Qt.PointingHandCursor; onClicked: root.recClicked() }
    }
  }

  // Stay Awake: a cup while idle is inhibited (only while the island is shown, never a peek).
  Component {
    id: partStayAwake
    Icon {
      property bool shown: !root.recOnly && Controls.inhibit && Config.island("Stay awake")
      code: 0xF0176
      color: Theme.accent
    }
  }

  // Privacy: orange = microphone in use, red = camera / screen share. REC replaces it.
  Component {
    id: partPrivacyIndicators
    Row {
      property bool shown: !Capture.recording && (Privacy.mic || Privacy.video) && Config.island("Privacy indicators")
      spacing: 4
      Rectangle { visible: Privacy.mic; width: 8; height: 8; radius: 4; color: "#D9822B" }
      Rectangle { visible: Privacy.video; width: 8; height: 8; radius: 4; color: root.red }
    }
  }

  Component {
    id: partSystemTray
    Tray { property bool shown: !root.recOnly && items.length > 0 && Config.island("System tray"); vertical: root.vertical; onMenuRequested: i => root.trayMenuRequested(i) }
  }

  Component {
    id: partInputMethod
    Rectangle {
      property bool shown: !root.recOnly && Ime.present && Config.island("Input method")
      width: 20; height: 20; radius: 5
      color: "transparent"
      border.color: Theme.ink(0.3)
      Label { anchors.centerIn: parent; text: Ime.active ? "あ" : "A"; font.pixelSize: 11; font.weight: Font.DemiBold }
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Ime.toggle() }
    }
  }

  Component {
    id: partNetwork
    Pair {
      property bool shown: !root.recOnly && Config.island("Network")
      code: !Network.connected ? 0xF092D
          : !Network.isWifi ? 0xF0200
          : [0xF091F, 0xF0922, 0xF0925, 0xF0928][Math.min(3, Math.floor(Network.strength / 25))]
      text: Network.label
    }
  }

  Component {
    id: partBluetooth
    Icon {
      property bool shown: !root.recOnly && Controls.btOn && Config.island("Bluetooth")
      code: Controls.btDevice ? 0xF00B1 : 0xF00AF
    }
  }

  Component {
    id: partVolume
    Pair {
      property bool shown: !root.recOnly && Config.island("Volume")
      code: Audio.muted ? 0xF075F : Audio.percent < 34 ? 0xF057F : Audio.percent < 67 ? 0xF0580 : 0xF057E
      text: Audio.ready ? Audio.percent + "%" : "—"
    }
  }

  Component {
    id: partBattery
    Pair {
      property bool shown: !root.recOnly && Battery.present && Config.island("Battery")
      // Low battery mode: a leaf in place of the battery glyph, both in the accent.
      code: LowBattery.active ? 0xF032A : 0xF0079
      tint: LowBattery.active ? Theme.accent : Theme.fg
      textColor: tint
      text: Battery.percent + "%"
    }
  }

  Component {
    id: partClock
    Label {
      property bool shown: true
      text: Qt.formatDateTime(clock.date, "HH:mm")
      font.family: Theme.mono
      font.pixelSize: 12
      font.weight: Font.Medium
    }
  }

  Component {
    id: partNotifications
    IconBtn {
      property bool shown: !root.recOnly && Config.island("Notifications")
      code: 0xF009A
      on: root.popup === "notif"
      onClicked: root.bellClicked()
      Rectangle {
        visible: Notifications.unread > 0
        x: parent.width - width - 2
        y: 2
        width: Math.max(14, badge.implicitWidth + 6); height: 14; radius: 7
        color: Theme.accent
        Label { id: badge; anchors.centerIn: parent; text: Notifications.unread; font.pixelSize: 9; font.weight: Font.Bold; color: Theme.onAccent }
      }
    }
  }

  Component {
    id: partPower
    IconBtn { property bool shown: true; code: 0xF0425; on: root.popup === "power"; onClicked: root.powerClicked() }
  }
}
