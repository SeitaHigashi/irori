pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Bluetooth
import qs
import qs.bar
import qs.services

// Control Center page behind the Bluetooth tile's ›: paired devices (click: connect / disconnect)
// and nearby ones (click: pair, trust, connect). The adapter discovers only while `active`.
Column {
  id: root
  property bool active: false
  signal back()
  spacing: 10

  readonly property var bt: Controls.bt
  Binding {
    when: root.bt !== null
    target: root.bt
    property: "discovering"
    value: root.active && Controls.btOn
    restoreMode: Binding.RestoreNone
  }

  readonly property var devices: bt?.devices.values ?? []
  // A name BlueZ made up from the address ("AA-BB-…") is no name.
  function named(d) { return d.name && !/^([0-9A-F]{2}[:-]){5}[0-9A-F]{2}$/i.test(d.name); }
  readonly property var mine: devices.filter(d => d.paired || d.bonded)
    .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))
  readonly property var nearby: devices.filter(d => !d.paired && !d.bonded && named(d))
    .sort((a, b) => a.name.localeCompare(b.name))
  // What the Repeaters show: replaced only when the order changes (a new array rebuilds every row),
  // and held while a pairing question is up so its PIN field isn't rebuilt under the typing.
  property var shownMine: []
  property var shownNear: []
  function sync() {
    if (BtAgent.prompt) return;
    const key = l => l.map(d => d.address).join();
    if (key(mine) !== key(shownMine)) shownMine = mine;
    if (key(nearby) !== key(shownNear)) shownNear = nearby;
  }
  onMineChanged: sync()
  onNearbyChanged: sync()
  Connections {
    target: BtAgent
    function onPromptChanged() { root.sync(); if (!BtAgent.prompt && root.active) root.forceActiveFocus(); }
  }
  Component.onCompleted: sync()
  // Leaving the page ends a pairing in progress (its agent lives only for it).
  onActiveChanged: if (active) forceActiveFocus(); else BtAgent.cancel()
  // Esc cancels a pairing question (its PIN field takes it), then goes back.
  Keys.onEscapePressed: { if (BtAgent.prompt) BtAgent.cancel(); else root.back(); }

  // Short-lived notes on a row ("Couldn't pair"), by address.
  property var notes: ({})
  function note(addr, text) {
    const n = Object.assign({}, notes);
    if (text) n[addr] = text; else delete n[addr];
    notes = n;
    if (text) noteTimer.restart();
  }
  Timer { id: noteTimer; interval: 4000; onTriggered: root.notes = ({}) }

  // Devices we started pairing / connecting, by address, so their end can be told apart from a failure.
  property var pairing: ({})
  function choose(d) {
    note(d.address, "");
    if (d.pairing || d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting) return;
    if (d.paired || d.bonded) { d.connected = !d.connected; return; }
    pairing = Object.assign({}, pairing, { [d.address]: true });
    BtAgent.pair(d);
  }
  function pairEnded(d) {
    const p = Object.assign({}, pairing);
    delete p[d.address];
    pairing = p;
  }

  function icon(d) {
    const i = d.icon || "";
    return i.includes("headset") || i.includes("headphone") ? 0xF02CB
      : i.includes("audio") ? 0xF04C3                 // speaker
      : i.includes("mouse") ? 0xF037D
      : i.includes("keyboard") ? 0xF030C
      : i.includes("gaming") || i.includes("joystick") ? 0xF0297
      : i.includes("phone") ? 0xF011C
      : i.includes("computer") ? 0xF0322
      : 0xF00AF;                                       // bluetooth
  }

  PageHeader {
    width: parent.width
    title: "Bluetooth"
    on: Controls.btOn
    onBack: root.back()
    onToggled: Controls.setBt(!Controls.btOn)
  }

  Label {
    visible: !root.bt || !Controls.btOn
    width: parent.width
    topPadding: 6
    bottomPadding: 6
    horizontalAlignment: Text.AlignHCenter
    text: !root.bt ? "No adapter" : "Bluetooth is off"
    font.pixelSize: 12
    color: Theme.fgDim
  }

  component Heading: Row {
    property alias text: lbl.text
    property bool busy: false
    spacing: 6
    Label { id: lbl; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 0.66; color: Theme.fgDim }
    Spinner { visible: parent.busy; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }
  }

  Flickable {
    visible: !!root.bt && Controls.btOn
    width: parent.width
    height: Math.min(list.implicitHeight, 380)
    contentHeight: list.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    Column {
      id: list
      width: parent.width
      spacing: 2

      Heading { visible: root.shownMine.length > 0; text: "MY DEVICES"; bottomPadding: 4 }
      Repeater {
        model: root.shownMine
        DeviceRow { mine: true }
      }
      Item { visible: root.shownMine.length > 0; width: 1; height: 8 }
      Heading { text: "NEARBY"; busy: root.bt?.discovering ?? false; bottomPadding: 4 }
      Label {
        visible: root.shownNear.length === 0
        x: 10
        height: 30
        text: "Searching…"
        font.pixelSize: 12
        color: Theme.fgDim
      }
      Repeater {
        model: root.shownNear
        DeviceRow { mine: false }
      }
    }
  }

  component DeviceRow: Rectangle {
    id: row
    required property var modelData
    property bool mine
    readonly property var d: modelData
    readonly property bool busy: d.pairing || d.state === BluetoothDeviceState.Connecting
      || d.state === BluetoothDeviceState.Disconnecting
    readonly property var prompt: BtAgent.device === d ? BtAgent.prompt : null
    width: list.width
    height: (mine ? 40 : 36) + (prompt ? promptBox.height : 0)
    radius: 9
    color: prompt || hover.hovered || (mine && d.connected) ? Qt.rgba(0, 0, 0, 0.04) : "transparent"

    Connections {
      target: row.d
      // Pairing ended: paired → trust it and connect; otherwise it failed (or was cancelled).
      function onPairingChanged() {
        if (row.d.pairing || !root.pairing[row.d.address]) return;
        root.pairEnded(row.d);
        if (row.d.paired) { row.d.trusted = true; row.d.connect(); }
        else if (!BtAgent.cancelled) root.note(row.d.address, "Couldn't pair");
      }
      function onStateChanged() {
        if (row.d.state === BluetoothDeviceState.Disconnected && row.wasConnecting) root.note(row.d.address, "Couldn't connect");
        row.wasConnecting = row.d.state === BluetoothDeviceState.Connecting;
      }
    }
    property bool wasConnecting: false

    HoverHandler { id: hover }
    MouseArea {
      width: parent.width
      height: row.mine ? 40 : 36
      cursorShape: Qt.PointingHandCursor
      onClicked: root.choose(row.d)
    }

    Item {
      width: parent.width
      height: row.mine ? 40 : 36
      Icon {
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        code: root.icon(row.d)
        font.pixelSize: 15
        color: row.mine && row.d.connected ? Theme.accent : row.mine ? Theme.fg : Theme.fgDim
      }
      Column {
        x: 36
        width: parent.width - x - right.width - 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1
        Label {
          width: parent.width
          elide: Text.ElideRight
          text: row.d.name
          font.pixelSize: 12
          font.weight: row.mine || row.prompt ? Font.DemiBold : Font.Normal
        }
        Label {
          visible: row.mine
          width: parent.width
          elide: Text.ElideRight
          text: (row.d.connected ? "Connected" : "Not connected")
            + (row.d.connected && row.d.batteryAvailable ? " · " + Math.round(row.d.battery * 100) + "%" : "")
          font.pixelSize: 11
          color: Theme.fgDim
        }
      }
      Row {
        id: right
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        spacing: 8
        Spinner { visible: row.busy; anchors.verticalCenter: parent.verticalCenter }
        TextButton {
          visible: row.mine && hover.hovered && !row.busy
          text: "Forget"
          onClicked: row.d.forget()
        }
        Label {
          readonly property string t: root.notes[row.d.address]
            ?? (row.d.pairing ? "Pairing…"
            : row.d.state === BluetoothDeviceState.Connecting ? "Connecting…"
            : row.d.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…" : "")
          visible: t !== ""
          anchors.verticalCenter: parent.verticalCenter
          text: t
          font.pixelSize: 11
          color: root.notes[row.d.address] ? Theme.danger : Theme.accent
        }
      }
    }

    // What BlueZ asks while pairing (see BtAgent): confirm / show a code, or ask for a PIN.
    Column {
      id: promptBox
      visible: !!row.prompt
      x: 36
      y: row.mine ? 40 : 36
      width: parent.width - x - 10
      spacing: 10
      bottomPadding: 12
      onVisibleChanged: if (visible && row.prompt?.kind === "pin") { pinInput.text = ""; pinInput.forceActiveFocus(); }

      Label {
        width: parent.width
        wrapMode: Text.WordWrap
        text: !row.prompt ? ""
          : row.prompt.kind === "confirm" ? "Does " + row.d.name + " show this code?"
          : row.prompt.kind === "type" ? "Type this code on " + row.d.name + ", then press Enter."
          : row.prompt.kind === "show" ? "Enter this PIN on " + row.d.name + "."
          : "Enter the PIN for " + row.d.name + " (often 0000)."
        font.pixelSize: 12
        color: Qt.rgba(0, 0, 0, 0.72)
      }
      Text {
        visible: !!row.prompt && row.prompt.kind !== "pin"
        // 6-digit passkeys read in two groups; PINs as they are.
        text: { const c = row.prompt?.code ?? ""; return c.length === 6 ? c.slice(0, 3) + " " + c.slice(3) : c; }
        font.family: Theme.mono
        font.pixelSize: 26
        font.weight: Font.Medium
        font.letterSpacing: 4
        color: Theme.fg
      }
      Rectangle {
        visible: row.prompt?.kind === "pin"
        width: parent.width
        height: 30
        radius: 8
        color: "white"
        border.color: pinInput.activeFocus ? Theme.accent : Qt.rgba(0, 0, 0, 0.14)
        TextInput {
          id: pinInput
          x: 8
          width: parent.width - 16
          anchors.verticalCenter: parent.verticalCenter
          clip: true
          maximumLength: 16
          font.family: Theme.mono
          font.pixelSize: 13
          color: Theme.fg
          onAccepted: if (text) BtAgent.answer(text)
          Keys.onEscapePressed: BtAgent.cancel()
        }
      }
      Row {
        anchors.right: parent.right
        spacing: 6
        TextButton { height: 26; text: "Cancel"; onClicked: BtAgent.cancel() }
        TextButton {
          visible: row.prompt?.kind === "confirm" || row.prompt?.kind === "pin"
          height: 26
          text: "Pair"
          filled: true
          enabled: row.prompt?.kind !== "pin" || pinInput.text.length > 0
          onClicked: BtAgent.answer(row.prompt.kind === "pin" ? pinInput.text : "yes")
        }
      }
    }
  }
}
