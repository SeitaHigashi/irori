//@ pragma UseQApplication
// UseQApplication: tray menus (SystemTrayItem.display) are platform menus.
import QtQuick
import Quickshell
import qs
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
      // Edge islands "Vertical": the side edges reveal the left / right island.
      Trigger { id: sideL; edge: "left"; screen: perScreen.modelData; visible: Config.s.edgeLayout === "Vertical" }
      Trigger { id: sideR; edge: "right"; screen: perScreen.modelData; visible: Config.s.edgeLayout === "Vertical" }
      Bar {
        screen: perScreen.modelData
        triggerHovered: trigger.hovered
        triggerX: trigger.hoverX
        sideL: sideL.visible && sideL.hovered
        sideR: sideR.visible && sideR.hovered
      }
    }
  }
}
