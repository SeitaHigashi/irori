pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Networking as QsNet
import qs
import qs.bar
import qs.services

// Control Center page behind the Wi‑Fi tile's ›: networks (connected, saved, others; strongest
// first) and a password row for a secured network that isn't saved. NetworkManager scans only
// while `active` (the page is shown in an open Control Center); the list follows its D‑Bus signals.
Column {
  id: root
  property bool active: false
  signal back()
  spacing: 10

  readonly property var dev: Network.wifi
  Binding {
    when: root.dev !== null
    target: root.dev
    property: "scannerEnabled"
    value: root.active && Controls.wifiOn
    restoreMode: Binding.RestoreNone
  }
  // Esc closes the password row (its field takes it), then goes back.
  Keys.onEscapePressed: root.back()
  onActiveChanged: if (active) forceActiveFocus(); else { pwFor = ""; pwError = ""; gaveUp = false; }

  // In range (or connected), named, connected first, then saved, then the rest; strongest first in each.
  readonly property var nets: {
    const l = (dev?.networks.values ?? []).filter(n => n.name && (n.connected || n.signalStrength > 0));
    const rank = n => n.connected ? 0 : n.known ? 1 : 2;
    return l.sort((a, b) => rank(a) - rank(b) || b.signalStrength - a.signalStrength);
  }
  // What the Repeater shows: replaced only when the order changes (a new array rebuilds every row),
  // and held while a password row is open so the field isn't rebuilt under the typing.
  property var shown: []
  function sync() {
    if (pwFor) return;
    if (nets.map(n => n.name).join("\n") !== shown.map(n => n.name).join("\n")) shown = nets;
  }
  onNetsChanged: sync()
  onPwForChanged: { sync(); if (!pwFor && active) forceActiveFocus(); }
  Component.onCompleted: sync()

  // The network whose password row is open ("" = none) and its error line.
  property string pwFor: ""
  property string pwError: ""
  // Short-lived notes on a row ("Couldn't connect"), by network name.
  property var notes: ({})
  function note(name, text) {
    const n = Object.assign({}, notes);
    if (text) n[name] = text; else delete n[name];
    notes = n;
    if (text) noteTimer.restart();
  }
  Timer { id: noteTimer; interval: 4000; onTriggered: root.notes = ({}) }

  function isPsk(n) {
    const s = n.security;
    return s === QsNet.WifiSecurityType.WpaPsk || s === QsNet.WifiSecurityType.Wpa2Psk || s === QsNet.WifiSecurityType.Sae;
  }
  // A saved open network reads Unknown (its profile has no security section): no lock for it.
  function isOpen(n) { const s = n.security; return s === QsNet.WifiSecurityType.Open || s === QsNet.WifiSecurityType.Owe || s === QsNet.WifiSecurityType.Unknown; }
  function isEnterprise(n) { return !isOpen(n) && !isPsk(n) && n.security !== QsNet.WifiSecurityType.Unknown; }

  function choose(n) {
    if (n.connected || n.stateChanging) return;
    note(n.name, "");
    if (isEnterprise(n)) return;
    if (n.known || isOpen(n)) { pwFor = ""; n.connect(); return; }
    pwError = "";
    pwFor = pwFor === n.name ? "" : n.name;
  }
  function submit(n, psk) {
    if (!psk) return;
    pwError = "";
    submitted = n.name;
    n.connectWithPsk(psk);
  }
  property string submitted: ""   // the network last sent a password from its row
  // Failure from the password row: "Wrong password" (NoSecrets) wins over the generic one.
  function failed(n) {
    if (pwFor === n.name) { if (submitted === n.name && !pwError) pwError = "Couldn't connect"; }
    else note(n.name, "Couldn't connect");
  }

  // Nothing found after a while (or the adapter is unavailable): say so instead of "Searching…".
  property bool gaveUp: false
  Timer { running: root.active && Controls.wifiOn && root.shown.length === 0; interval: 15000; onTriggered: root.gaveUp = true }
  onShownChanged: if (shown.length) gaveUp = false

  PageHeader {
    width: parent.width
    title: "Wi‑Fi"
    on: Controls.wifiOn
    onBack: root.back()
    onToggled: Controls.setWifi(!Controls.wifiOn)
  }

  Label {
    visible: !Controls.wifiOn || !root.dev || root.shown.length === 0
    width: parent.width
    topPadding: 6
    bottomPadding: 6
    horizontalAlignment: Text.AlignHCenter
    text: !root.dev ? "No Wi‑Fi adapter" : !Controls.wifiOn ? "Wi‑Fi is off" : root.gaveUp ? "No networks found" : "Searching…"
    font.pixelSize: 12
    color: Theme.fgDim
  }

  Flickable {
    visible: Controls.wifiOn && root.shown.length > 0
    width: parent.width
    height: Math.min(list.implicitHeight, 360)
    contentHeight: list.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    Column {
      id: list
      width: parent.width
      spacing: 2

      Repeater {
        model: root.shown
        Rectangle {
          id: row
          required property var modelData
          readonly property var n: modelData
          readonly property bool pw: root.pwFor === n.name
          readonly property bool busy: n.stateChanging
          readonly property bool ent: root.isEnterprise(n)
          readonly property int bars: Math.max(1, Math.ceil(n.signalStrength * 4))
          property bool connecting: false
          width: list.width
          height: 36 + (pw ? pwBox.height : 0)
          radius: 9
          color: pw || hover.hovered ? Qt.rgba(0, 0, 0, 0.04) : "transparent"

          Connections {
            target: row.n
            // Wrong or missing password: (re)open the password row with the error.
            function onConnectionFailed(reason) {
              if (reason === QsNet.ConnectionFailReason.NoSecrets && root.isPsk(row.n)) {
                root.note(row.n.name, "");
                root.pwError = root.pwFor === row.n.name ? "Wrong password" : "";
                root.pwFor = row.n.name;
              } else {
                root.failed(row.n);
              }
            }
            function onConnectedChanged() { if (row.n.connected && root.pwFor === row.n.name) root.pwFor = ""; }
            // An attempt that ends unconnected without a reason (e.g. no DHCP answer) is a failure too.
            function onStateChanged() {
              if (row.n.state === QsNet.ConnectionState.Connecting) row.connecting = true;
              else if (row.connecting && !row.n.stateChanging) {
                row.connecting = false;
                if (!row.n.connected) Qt.callLater(root.failed, row.n);
              }
            }
          }

          HoverHandler { id: hover }
          MouseArea {
            width: parent.width
            height: 36
            cursorShape: row.ent || row.n.connected ? Qt.ArrowCursor : Qt.PointingHandCursor
            onClicked: root.choose(row.n)
          }

          Item {
            width: parent.width
            height: 36
            Icon {
              x: 10
              anchors.verticalCenter: parent.verticalCenter
              code: [0xF091F, 0xF0922, 0xF0925, 0xF0928][row.bars - 1]   // wifi-strength-1..4
              font.pixelSize: 15
            }
            Label {
              x: 36
              width: parent.width - x - right.width - 16
              anchors.verticalCenter: parent.verticalCenter
              elide: Text.ElideRight
              text: row.n.name
              font.pixelSize: 12
              font.weight: row.n.connected ? Font.DemiBold : Font.Normal
            }
            Row {
              id: right
              anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
              spacing: 8
              Spinner { visible: row.busy; anchors.verticalCenter: parent.verticalCenter }
              // Hover actions: Disconnect on the connected network, Forget on saved ones.
              TextButton {
                visible: hover.hovered && !row.busy && row.n.connected
                text: "Disconnect"
                onClicked: row.n.disconnect()
              }
              TextButton {
                visible: hover.hovered && !row.busy && row.n.known
                text: "Forget"
                onClicked: { if (root.pwFor === row.n.name) root.pwFor = ""; row.n.forget(); }
              }
              Label {
                readonly property string t: root.notes[row.n.name]
                  ?? (row.busy ? (row.n.connected ? "Disconnecting…" : "Connecting…")
                  : hover.hovered && (row.n.connected || row.n.known) ? ""
                  : row.n.connected ? "Connected" : row.ent ? "Enterprise" : row.n.known ? "Saved" : "")
                visible: t !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: t
                font.pixelSize: 11
                color: root.notes[row.n.name] ? Theme.danger : row.n.connected && !row.busy ? Theme.accent : Theme.fgDim
              }
              Icon {
                visible: !root.isOpen(row.n)
                anchors.verticalCenter: parent.verticalCenter
                code: 0xF033E   // lock
                font.pixelSize: 12
                color: Theme.fgDim
              }
            }
          }

          // Password row: Enter connects, Esc closes it (then Esc goes back a page).
          Column {
            id: pwBox
            visible: row.pw
            x: 36
            y: 36
            width: parent.width - x - 10
            spacing: 8
            bottomPadding: 10
            onVisibleChanged: if (visible) { pwInput.text = ""; pwInput.forceActiveFocus(); }

            Rectangle {
              width: parent.width
              height: 30
              radius: 8
              color: "white"
              border.color: root.pwError ? Theme.danger : pwInput.activeFocus ? Theme.accent : Qt.rgba(0, 0, 0, 0.14)
              TextInput {
                id: pwInput
                x: 8
                width: parent.width - 16 - showBtn.width - 6
                anchors.verticalCenter: parent.verticalCenter
                clip: true
                echoMode: showBtn.shown ? TextInput.Normal : TextInput.Password
                font.family: Theme.mono
                font.pixelSize: 12
                color: Theme.fg
                onAccepted: root.submit(row.n, text)
                Keys.onEscapePressed: root.pwFor = ""
              }
              TextButton {
                id: showBtn
                property bool shown: false
                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                text: shown ? "Hide" : "Show"
                onClicked: shown = !shown
              }
            }
            Label {
              visible: root.pwError !== ""
              text: root.pwError
              font.pixelSize: 11
              color: Theme.danger
            }
            Row {
              anchors.right: parent.right
              spacing: 6
              TextButton { height: 26; text: "Cancel"; onClicked: root.pwFor = "" }
              TextButton {
                height: 26
                text: "Connect"
                filled: true
                enabled: pwInput.text.length >= 8 && !row.busy
                onClicked: root.submit(row.n, pwInput.text)
              }
            }
          }
        }
      }
    }
  }
}
