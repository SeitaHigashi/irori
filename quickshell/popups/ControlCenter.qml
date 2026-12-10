pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.UPower
import qs
import qs.bar
import qs.services

// Opened by clicking the right island: quick toggles, volume / brightness, battery, power profile.
// The gear in its header opens irori Settings.
Popup {
  id: root
  signal settingsRequested()
  width: 340
  spacing: 12

  onOpenChanged: if (open) Controls.refreshBrightness()

  component Tile: Rectangle {
    id: tile
    property int code
    property string label
    property string sub
    property bool on
    property bool wide: false
    signal toggled()
    width: wide ? grid.width : (grid.width - grid.spacing) / 2
    height: 48
    radius: 10
    color: on ? Theme.accent : Theme.subtle
    Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; code: tile.code; font.pixelSize: 16; color: tile.on ? "white" : Theme.fg }
    Column {
      x: 38
      width: parent.width - x - 10
      anchors.verticalCenter: parent.verticalCenter
      spacing: 1
      Label { text: tile.label; font.pixelSize: 12; font.weight: Font.DemiBold; color: tile.on ? "white" : Theme.fg }
      Label { width: parent.width; elide: Text.ElideRight; text: tile.sub; font.pixelSize: 11; color: tile.on ? Qt.rgba(1, 1, 1, 0.8) : Theme.fgDim }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tile.toggled() }
  }

  component Slider: Column {
    id: slider
    property string label
    property int code
    property int value
    signal moved(int value)
    width: parent.width
    spacing: 6
    Item {
      width: parent.width
      height: 14
      Label { text: slider.label; font.pixelSize: 11; color: Qt.rgba(0, 0, 0, 0.6) }
      Label { anchors.right: parent.right; text: slider.value + "%"; font.family: Theme.mono; font.pixelSize: 11; color: Qt.rgba(0, 0, 0, 0.6) }
    }
    Item {
      width: parent.width
      height: 14
      Icon { anchors.verticalCenter: parent.verticalCenter; code: slider.code; font.pixelSize: 14 }
      Rectangle {
        id: track
        x: 24
        width: parent.width - x
        height: 6
        radius: 3
        anchors.verticalCenter: parent.verticalCenter
        color: Qt.rgba(0, 0, 0, 0.1)
        Rectangle { width: parent.width * Math.min(1, slider.value / 100); height: parent.height; radius: 3; color: Theme.accent }
      }
      MouseArea {
        x: track.x
        width: track.width
        height: parent.height
        cursorShape: Qt.PointingHandCursor
        function set(mx) { slider.moved(Math.round(Math.max(0, Math.min(1, mx / width)) * 100)); }
        onPressed: mouse => set(mouse.x)
        onPositionChanged: mouse => set(mouse.x)
      }
    }
  }

  Item {
    width: parent.width
    height: 28
    Label { anchors.verticalCenter: parent.verticalCenter; text: "irori"; font.pixelSize: 13; font.weight: Font.DemiBold }
    Rectangle {
      anchors.right: parent.right
      width: 28; height: 28; radius: 8
      color: Theme.subtle
      Icon { anchors.centerIn: parent; code: 0xF0493; font.pixelSize: 14 }
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.settingsRequested() }
    }
  }

  // Tiles: a 2-column grid, then the seventh full width under it, 8px apart like the grid.
  Column {
    width: parent.width
    spacing: 8
    Grid {
      id: grid
      width: parent.width
      columns: 2
      spacing: 8
      Tile {
        code: Controls.wifiOn ? 0xF05A9 : 0xF05AA
        label: "Wi‑Fi"
        on: Controls.wifiOn
        sub: !on ? "Off" : Network.isWifi ? Network.label : "Not connected"
        onToggled: Controls.setWifi(!on)
      }
      Tile {
        code: Controls.btOn ? 0xF00AF : 0xF00B2
        label: "Bluetooth"
        on: Controls.btOn
        sub: !Controls.bt ? "No adapter" : !on ? "Off" : Controls.btDevice || "On"
        onToggled: Controls.setBt(!on)
      }
      Tile {
        code: 0xF0F65
        label: "Do Not Disturb"
        on: Notifications.dnd
        sub: on ? "On" : "Off"
        onToggled: Notifications.setDnd(!on)
      }
      Tile {
        code: 0xF0599
        label: "Night Light"
        on: Controls.night
        sub: on ? Controls.nightK + "K" : "Off"
        onToggled: Controls.night = !on
      }
      Tile {
        code: 0xF001D
        label: "Airplane"
        on: Controls.airplane
        sub: on ? "On" : "Off"
        onToggled: Controls.setAirplane(!on)
      }
      Tile {
        code: Audio.micOn ? 0xF036C : 0xF036D
        label: "Microphone"
        on: Audio.micOn
        sub: !Audio.source ? "No input" : on ? (Audio.source.description || "On") : "Muted"
        onToggled: Audio.setMic(!on)
      }
    }
    // In the Grid it would widen the first column and push the second off the panel.
    Tile {
      wide: true
      code: 0xF0176
      label: "Stay Awake"
      on: Controls.inhibit
      sub: Controls.awake ? "On" : Controls.awakeMedia ? "Playing" : "Off"
      onToggled: Controls.awake = !Controls.awake
    }
  }

  Slider {
    label: "Speakers"
    code: 0xF057E
    value: Audio.percent
    onMoved: v => Audio.setVolume(v)
  }
  Slider {
    visible: Controls.brightness >= 0
    label: "Brightness"
    code: 0xF00DF
    value: Controls.brightness
    onMoved: v => Controls.setBrightness(v)
  }

  Item {
    width: parent.width
    height: 26
    Label { anchors.verticalCenter: parent.verticalCenter; text: "Audio visualizer"; font.pixelSize: 12; font.weight: Font.DemiBold }
    Switch { anchors.right: parent.right; on: Config.s.visualizer; onToggled: Config.set("visualizer", !on) }
  }

  Rectangle { width: parent.width; height: 1; color: Theme.outline }

  Item {
    visible: Battery.present
    width: parent.width
    height: 16
    Label { text: "Battery " + Battery.percent + "%"; font.pixelSize: 12; font.weight: Font.DemiBold }
    Label { anchors.right: parent.right; text: Battery.eta; font.pixelSize: 12; color: Qt.rgba(0, 0, 0, 0.6) }
  }

  Rectangle {
    width: parent.width
    height: 34
    radius: 9
    color: Qt.rgba(0, 0, 0, 0.05)
    Row {
      x: 3
      y: 3
      spacing: 4
      Repeater {
        model: [
          { name: "Saver", profile: PowerProfile.PowerSaver },
          { name: "Balanced", profile: PowerProfile.Balanced },
          { name: "Performance", profile: PowerProfile.Performance }
        ]
        Rectangle {
          required property var modelData
          readonly property bool on: PowerProfiles.profile === modelData.profile
          // power-profiles-daemon may lack Performance (the VM: placeholder driver).
          readonly property bool avail: modelData.profile !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile
          opacity: avail ? 1 : 0.4
          width: (root.width - 2 * root.pad - 6 - 8) / 3
          height: 28
          radius: 7
          color: on ? "white" : "transparent"
          border.color: on ? Qt.rgba(0, 0, 0, 0.12) : "transparent"
          Label {
            anchors.centerIn: parent
            text: parent.modelData.name
            font.pixelSize: 11
            font.weight: Font.Medium
            color: parent.on ? Theme.fg : Qt.rgba(0, 0, 0, 0.6)
          }
          MouseArea { anchors.fill: parent; enabled: parent.avail; cursorShape: Qt.PointingHandCursor; onClicked: PowerProfiles.profile = parent.modelData.profile }
        }
      }
    }
  }
}
