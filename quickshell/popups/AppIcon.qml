import QtQuick
import Quickshell.Widgets
import qs
import qs.bar
import qs.services

// An app's own icon ("Launcher icons": App), else the first letter of its name on a tile.
Item {
  id: root
  property string icon: ""    // the desktop entry's Icon=
  property string name: ""
  property int size: 30
  property color tile: Theme.ink(0.07)
  property color fg: Theme.fg
  width: size
  height: size
  IconImage {
    id: img
    anchors.fill: parent
    visible: status === Image.Ready
    source: Config.s.launcherIcons === "App" && root.icon ? AppIcons.url(root.icon) : ""
  }
  Rectangle {
    visible: !img.visible
    anchors.fill: parent
    radius: Math.min(Theme.radiusSm, root.size / 3)
    color: root.tile
    Label { anchors.centerIn: parent; text: root.name.charAt(0).toUpperCase(); font.pixelSize: root.size > 24 ? Theme.textLg : Theme.textXs; font.weight: Font.DemiBold; color: root.fg }
  }
}
