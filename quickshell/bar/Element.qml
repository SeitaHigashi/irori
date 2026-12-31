pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.services
import qs.popups

// One island element by name, built the same way in whichever island it is placed (Settings > Islands
// can move buttons and indicators between islands). Each part has two forms: the row form, and the
// column form (40px wide, values under their icons) when the island is a Vertical edge column
// (`island.vertical`). Peek (`island.compact`) and the hidden recording strip (`island.recOnly`) hide
// everything except what the island itself keeps (the clock and power while recording).
// Buttons ask the island for their panel (`island.panelRequested`); Bar opens it in that island.
// A plugin element ("<id>/<name>") is a PluginElement instead. A separator ("Separator#<n>") is a hairline.
Loader {
  id: el
  required property string name
  required property Island island
  readonly property bool vertical: island.vertical
  // Peek and the recording strip hide buttons and indicators.
  readonly property bool reduced: island.compact || island.recOnly
  visible: item?.shown ?? false   // each part sets `shown`
  sourceComponent: Config.isSeparator(name) ? partSeparator : island.ownParts[name] ?? parts[name] ?? null
  Component.onCompleted: if (!Config.isSeparator(name) && !island.ownParts[name] && !parts[name]) setSource(Qt.resolvedUrl("PluginElement.qml"), { key: name, island: island })

  readonly property var parts: ({
    "Windows": partWindows,
    "Monitor name": partMonitor,
    "Dashboard button": partDashboard,
    "Wallpaper button": partWallpaper,
    "Launcher button": partLauncher,
    "Clipboard button": partClipboard,
    "Capture button": partCapture,
    "Date and calendar": partDate,
    "REC": partRec,
    "Stay awake": partStayAwake,
    "Privacy indicators": partPrivacy,
    "System tray": partTray,
    "Input method": partIme,
    "Network": partNetwork,
    "Bluetooth": partBluetooth,
    "Volume": partVolume,
    "Battery": partBattery,
    "Clock": partClock,
    "Notifications": partNotifications,
    "Power": partPower
  })

  // 26px button: an icon, or an icon + label in the row form (the date). In the column form the
  // label goes under the icon (see partDate).
  component Btn: Rectangle {
    id: btn
    property bool on: false
    property int code
    property string text: ""
    property string tip: ""     // for icon-only buttons; none where hover open brings up the panel anyway
    property string panel: ""   // the panel it opens: with hover open on for it, resting on the button opens it (Island.hoverPanel)
    signal clicked()
    width: text ? lbl.implicitWidth + 30 : 26
    height: 26
    radius: Theme.radiusMd
    color: on ? Theme.accent : Theme.subtle
    StateLayer { area: hit; accent: btn.on; tip: btn.panel && (Config.s.hoverPanels?.[btn.panel] ?? btn.panel === "picker") ? "" : btn.tip }
    Row {
      anchors.centerIn: parent
      spacing: 6
      Icon { code: btn.code; font.pixelSize: btn.text ? Theme.iconSm : Theme.iconMd; color: btn.on ? Theme.onAccent : Theme.fg; anchors.verticalCenter: parent.verticalCenter }
      Label { id: lbl; visible: !!btn.text; text: btn.text; font.pixelSize: Theme.textMd; font.weight: Font.Medium; color: btn.on ? Theme.onAccent : Theme.fg; anchors.verticalCenter: parent.verticalCenter }
    }
    // allow-raw: island button; bar items are not panel widgets
    MouseArea {
      id: hit
      anchors.fill: parent
      // Hover is tracked on buttons that open a panel (Bar.hoverOn decides); the write waits for the event loop, so a
      // button that appears under the pointer as the bar reveals doesn't feed back into Bar.held while it changes.
      cursorShape: Qt.PointingHandCursor
      onClicked: btn.clicked()
      onContainsMouseChanged: {
        const over = containsMouse;
        Qt.callLater(() => { el.island.hoverPanel = over ? btn.panel : (el.island.hoverPanel === btn.panel ? "" : el.island.hoverPanel); });
      }
    }
  }
  // Icon + value: side by side, or the value under the icon in the column.
  component Pair: Grid {
    property alias code: ic.code
    property alias text: lbl.text
    property alias tint: ic.color   // icon color (default Theme.fg)
    property alias textColor: lbl.color
    columns: el.vertical ? 1 : 2
    spacing: el.vertical ? 1 : 6
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter
    Icon { id: ic }
    Label {
      id: lbl
      width: el.vertical ? Math.min(implicitWidth, 40) : implicitWidth
      elide: Text.ElideRight
      horizontalAlignment: Text.AlignHCenter
      font.pixelSize: el.vertical ? Theme.textSm : Theme.textMd
    }
  }

  // Separator: drawn only between two shown elements, and only once in a run of separators (the
  // first after a shown element). Reads the siblings' visibility only, never another separator's.
  function sepDrawn() {
    const kids = el.parent ? Array.from(el.parent.children) : [];
    const at = kids.indexOf(el);
    if (at < 0) return false;
    const named = k => typeof k.name === "string" && k.name !== "";
    let before = false;
    for (let i = at - 1; i >= 0 && !before; i--) {
      if (!named(kids[i])) continue;
      if (Config.isSeparator(kids[i].name)) return false;
      before = kids[i].visible;
    }
    if (!before) return false;
    for (let i = at + 1; i < kids.length; i++)
      if (named(kids[i]) && !Config.isSeparator(kids[i].name) && kids[i].visible) return true;
    return false;
  }
  // 1×16 line with 6px either side; a 16×1 line in the column.
  Component {
    id: partSeparator
    Item {
      property bool shown: !el.reduced && el.sepDrawn()
      width: el.vertical ? 16 : 13
      height: el.vertical ? 13 : 16
      Rectangle {
        anchors.centerIn: parent
        width: el.vertical ? 16 : 1
        height: el.vertical ? 1 : 16
        color: Theme.ink(0.12)
      }
    }
  }

  Component {
    id: partWindows
    WindowList { property bool shown: !el.reduced && windows.length > 0 && Config.island("Windows"); island: el.island }
  }

  // Turned 90° in the column, where it would not fit across.
  Component {
    id: partMonitor
    Item {
      property bool shown: !el.reduced && Config.island("Monitor name")
      width: el.vertical ? monName.implicitHeight : monName.implicitWidth + 4
      height: el.vertical ? monName.implicitWidth + 4 : monName.implicitHeight
      Label {
        id: monName
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: el.vertical ? 0 : 2   // the old 4px left padding
        rotation: el.vertical ? 90 : 0
        text: el.island.monitorName
        font.family: Theme.mono
        font.pixelSize: Theme.textSm
        color: Theme.fgDim
      }
    }
  }

  Component { id: partDashboard; Btn { property bool shown: !el.reduced && Config.island("Dashboard button"); code: 0xF056E; panel: "dashboard"; tip: "Dashboard"; on: el.island.popup === "dashboard"; onClicked: el.island.panelRequested("dashboard") } }
  Component {
    id: partWallpaper
    Btn {
      property bool shown: !el.reduced && Config.island("Wallpaper button")
      code: 0xF02E9
      tip: "Wallpaper"
      panel: "picker"
      on: el.island.popup === "picker"
      onClicked: el.island.panelRequested("picker")
    }
  }
  Component { id: partLauncher; Btn { property bool shown: !el.reduced && Config.island("Launcher button"); code: 0xF0349; panel: "launcher"; tip: "Search"; on: el.island.popup === "launcher"; onClicked: el.island.panelRequested("launcher") } }
  Component { id: partClipboard; Btn { property bool shown: !el.reduced && Config.island("Clipboard button"); code: 0xF014C; panel: "clipboard"; tip: "Clipboard"; on: el.island.popup === "clipboard"; onClicked: el.island.panelRequested("clipboard") } }
  Component { id: partCapture; Btn { property bool shown: !el.reduced && Config.island("Capture button"); code: 0xF0100; panel: "capture"; tip: "Capture"; on: el.island.popup === "capture"; onClicked: el.island.panelRequested("capture") } }

  // Date: "Sat 12/13" in the button, or a calendar button with "12/13" under it in the column.
  Component {
    id: partDate
    Column {
      property bool shown: !el.reduced && Config.island("Date and calendar")
      spacing: 1
      SystemClock { id: dclock; precision: SystemClock.Minutes }
      Btn {
        anchors.horizontalCenter: parent.horizontalCenter
        code: 0xF00F0
        text: el.vertical ? "" : Qt.locale("en_US").toString(dclock.date, "ddd M/d")
        panel: "calendar"
        on: el.island.popup === "calendar"
        onClicked: el.island.panelRequested("calendar")
      }
      Label {
        visible: el.vertical
        anchors.horizontalCenter: parent.horizontalCenter
        text: Qt.locale("en_US").toString(dclock.date, "M/d")
        font.pixelSize: Theme.textSm
      }
    }
  }

  // Recording: bare "● REC mm:ss" while hidden, a chip opening the details when shown (right island only).
  Component {
    id: partRec
    Rectangle {
      id: rec
      property bool shown: Capture.recording
      readonly property bool chip: !el.island.recOnly
      readonly property bool open: el.island.popup === "rec"
      width: el.vertical ? 40 : recRow.implicitWidth + (chip ? 20 : 0)
      height: el.vertical ? recRow.implicitHeight + 10 : 26
      radius: Theme.radiusMd
      color: !chip ? "transparent" : open ? Theme.danger : Qt.rgba(0.69, 0.23, 0.18, 0.12)
      Grid {
        id: recRow
        anchors.centerIn: parent
        columns: el.vertical ? 1 : 3
        spacing: el.vertical ? 2 : 6
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        Rectangle { width: 8; height: 8; radius: 4; color: rec.open ? Theme.onAccent : Theme.danger }
        Label { text: "REC"; font.pixelSize: el.vertical ? Theme.textSm : Theme.textMd; font.weight: Font.DemiBold; color: rec.open ? Theme.onAccent : Theme.danger }
        Label { text: Capture.clock; font.family: Theme.mono; font.pixelSize: el.vertical ? Theme.textSm : Theme.textMd; font.weight: Font.Medium; color: rec.open ? Theme.onAccent : Theme.danger }
      }
      // allow-raw: REC chip in the island row
      MouseArea { id: recHit; anchors.fill: parent; enabled: rec.chip; cursorShape: Qt.PointingHandCursor; onClicked: el.island.panelRequested("rec") }
      StateLayer { area: recHit; accent: rec.open }
    }
  }

  // Stay Awake: a cup while idle is inhibited (only while the island is shown, never a peek).
  Component {
    id: partStayAwake
    Icon {
      property bool shown: !el.reduced && Controls.inhibit && Config.island("Stay awake")
      code: 0xF0176
      color: Theme.accent
    }
  }

  // Privacy: orange = microphone in use, red = camera / screen share. REC replaces it.
  Component {
    id: partPrivacy
    Grid {
      property bool shown: !el.island.compact && !Capture.recording && (Privacy.mic || Privacy.video) && Config.island("Privacy indicators")
      columns: el.vertical ? 1 : 2
      spacing: 4
      Rectangle { visible: Privacy.mic; width: 8; height: 8; radius: 4; color: "#D9822B" }
      Rectangle { visible: Privacy.video; width: 8; height: 8; radius: 4; color: Theme.danger }
    }
  }

  Component {
    id: partTray
    Tray { property bool shown: !el.reduced && items.length > 0 && Config.island("System tray"); vertical: el.vertical; onMenuRequested: i => el.island.trayMenuRequested(i) }
  }

  Component {
    id: partIme
    Rectangle {
      property bool shown: !el.reduced && Ime.present && Config.island("Input method")
      width: 20; height: 20; radius: Theme.radiusXs
      color: "transparent"
      border.color: Theme.ink(0.3)
      // Ime polls fcitx5 only while an island shows it.
      Viewer { target: Ime; active: el.island.show && !el.reduced && Config.island("Input method") }
      Label { anchors.centerIn: parent; text: Ime.active ? "あ" : "A"; font.pixelSize: Theme.textSm; font.weight: Font.DemiBold }
      // allow-raw: input method box in the island row
      MouseArea { id: imeHit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Ime.toggle() }
      StateLayer { area: imeHit; tip: "Switch input method" }
    }
  }

  Component {
    id: partNetwork
    Pair {
      property bool shown: !el.reduced && Config.island("Network")
      code: !Network.connected ? 0xF092D
          : !Network.isWifi ? 0xF0200
          : [0xF091F, 0xF0922, 0xF0925, 0xF0928][Math.min(3, Math.floor(Network.strength / 25))]
      text: Network.label
    }
  }

  Component {
    id: partBluetooth
    Icon {
      property bool shown: !el.reduced && Controls.btOn && Config.island("Bluetooth")
      code: Controls.btDevice ? 0xF00B1 : 0xF00AF
    }
  }

  Component {
    id: partVolume
    Item {
      property bool shown: !el.reduced && Config.island("Volume")
      implicitWidth: vol.implicitWidth
      implicitHeight: vol.implicitHeight
      Pair {
        id: vol
        // Speaker with 0 / 1 / 2 waves by level. Muted: a cross, the number kept but dimmed (width stays).
        code: Audio.muted ? 0xF075F : Audio.percent < 34 ? 0xF057F : Audio.percent < 67 ? 0xF0580 : 0xF057E
        text: Audio.ready ? Audio.percent + "%" : "—"
        textColor: Audio.muted ? Theme.fgDim : Theme.fg
      }
      // allow-raw: volume in the island row, click mutes, wheel changes the volume
      MouseArea {
        id: volHit
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Audio.toggleMute()
        property int turned: 0   // touchpads send small steps: collected into notches
        onWheel: wheel => {
          wheel.accepted = true
          turned -= wheel.angleDelta.y;
          const n = Math.trunc(turned / 120);
          if (!n) return;
          turned -= n * 120;
          Audio.setVolume(Audio.percent - 5 * n);
        }
      }
      Halo { area: volHit; tip: Audio.muted ? "Unmute" : "Mute" }
    }
  }

  // Battery: a horizontal cell filled to the real charge, then the number. A bolt while charging;
  // <= 20% while discharging turns cell and number to the danger colour; low battery mode puts a leaf
  // before the cell (row form) and draws both in the accent. Redrawn only when UPower reports a change.
  Component {
    id: partBattery
    Item {
      property bool shown: !el.reduced && Battery.present && Config.island("Battery")
      implicitWidth: batt.implicitWidth
      implicitHeight: batt.implicitHeight
      // Filled while its panel is open.
      Rectangle {
        anchors { fill: parent; leftMargin: -6; rightMargin: -6; topMargin: -4; bottomMargin: -4 }
        radius: Theme.radiusSm
        color: Theme.subtle
        visible: el.island.popup === "battery"
      }
      Grid {
        id: batt
        readonly property bool low: Battery.percent <= 20 && !Battery.charging && !LowBattery.active
        readonly property color tint: LowBattery.active ? Theme.accent : low ? Theme.danger : Theme.fg
        columns: el.vertical ? 1 : 2
        spacing: el.vertical ? 3 : 6   // the 12px cell sits lower in its line than a 15px glyph: 3px matches the others' gap
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        Row {
          spacing: 2   // the leaf stays out of the 40px column, where the accent alone marks the mode
          Icon { visible: LowBattery.active && !el.vertical; code: 0xF032A; color: Theme.accent; font.pixelSize: Theme.iconSm; anchors.verticalCenter: parent.verticalCenter }
          Item {
            width: 23; height: 12
            anchors.verticalCenter: parent.verticalCenter
            Rectangle {
              width: 20; height: 12; radius: 3
              color: "transparent"
              border.width: 1.5
              border.color: batt.tint
            }
            Rectangle { x: 20.5; y: 4; width: 2; height: 4; radius: 1; color: batt.tint }
            Rectangle {
              x: 3; y: 3; height: 6; radius: 1.5
              width: Math.max(1.5, 14 * Math.min(100, Battery.percent) / 100)
              color: batt.tint
            }
          }
          Icon { visible: Battery.charging; code: 0xF140B; font.pixelSize: Theme.iconSm; anchors.verticalCenter: parent.verticalCenter }
        }
        Label {
          text: Battery.percent + "%"
          color: batt.tint
          font.pixelSize: el.vertical ? Theme.textSm : Theme.textMd
          font.weight: batt.low || LowBattery.active ? Font.DemiBold : Font.Normal
        }
      }
      // allow-raw: battery in the island row, opens its panel
      MouseArea {
        id: battHit
        anchors { fill: parent; leftMargin: -6; rightMargin: -6; topMargin: -4; bottomMargin: -4 }
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: el.island.panelRequested("battery")
        onContainsMouseChanged: {
          const over = containsMouse;
          Qt.callLater(() => { el.island.hoverPanel = over ? "battery" : (el.island.hoverPanel === "battery" ? "" : el.island.hoverPanel); });
        }
      }
      Halo { area: battHit }
    }
  }

  // The clock stays in the right island's recording strip; Peek hides it like the rest.
  Component {
    id: partClock
    Label {
      property bool shown: !el.island.compact
      SystemClock { id: clock; precision: SystemClock.Minutes }
      text: Qt.formatDateTime(clock.date, "HH:mm")
      font.family: Theme.mono
      font.pixelSize: el.vertical ? Theme.textSm : Theme.textMd
      font.weight: Font.Medium
    }
  }

  Component {
    id: partNotifications
    Btn {
      property bool shown: !el.reduced && Config.island("Notifications")
      code: 0xF009A
      tip: "Notifications"
      panel: "notif"
      on: el.island.popup === "notif"
      onClicked: el.island.panelRequested("notif")
      Rectangle {
        visible: Notifications.unread > 0
        x: parent.width - width - 2
        y: 2
        width: Math.max(14, badge.implicitWidth + 6); height: 14; radius: 7
        color: Theme.accent
        Label { id: badge; anchors.centerIn: parent; text: Notifications.unread; font.pixelSize: Theme.textXs; font.weight: Font.Bold; color: Theme.onAccent }
      }
    }
  }

  Component {
    id: partPower
    Btn { property bool shown: true; code: 0xF0425; panel: "power"; tip: "Power"; on: el.island.popup === "power"; onClicked: el.island.panelRequested("power") }
  }
}
