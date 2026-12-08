import QtQuick
import Quickshell
import qs.bar

ShellRoot {
  Variants {
    model: Quickshell.screens

    Scope {
      id: perScreen
      required property var modelData

      Trigger { id: trigger; screen: perScreen.modelData }
      Bar { screen: perScreen.modelData; triggerHovered: trigger.hovered }
    }
  }
}
