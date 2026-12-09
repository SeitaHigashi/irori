//@ pragma UseQApplication
// UseQApplication: tray menus (SystemTrayItem.display) are platform menus.
import QtQuick
import Quickshell
import qs.bar
import qs.popups

ShellRoot {
  Polkit {}   // one agent, shown on the focused monitor

  Variants {
    model: Quickshell.screens

    Scope {
      id: perScreen
      required property var modelData

      Trigger { id: trigger; screen: perScreen.modelData }
      Bar { screen: perScreen.modelData; triggerHovered: trigger.hovered; triggerX: trigger.hoverX }
    }
  }
}
