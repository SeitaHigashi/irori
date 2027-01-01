import QtQuick
import Quickshell
import qs
import qs.bar
import qs.popups
import qs.services

ShellRoot {
  Polkit {}   // one agent, shown on the focused monitor
  SharePicker {}   // xdph's screen-share picker (scripts/irori-share-picker), on the focused monitor
  ToolConfirm {}   // AI tool calls that need a yes, shown on the focused monitor
  AiMcp {}   // the AI tools over MCP on a socket (off until Settings > AI tools)
  KeyHelp {}   // keybind list while Super is held (Hyprland long_press -> keyhelp open)
  // The automation engine: runs from login, not only while Settings > Automations is open.
  QtObject { readonly property var engine: Automation }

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
        id: bar
        screen: perScreen.modelData
        triggerHovered: trigger.hovered
        triggerX: trigger.hoverX
        sideL: sideL.visible && sideL.hovered
        sideR: sideR.visible && sideR.hovered
      }
      Desktop { screen: perScreen.modelData }   // right click on the wallpaper
      Widgets { screen: perScreen.modelData }   // desktop widgets behind the windows
      Sheet { screen: perScreen.modelData }   // plugins' bottom island
      WaveSliver { screen: perScreen.modelData; want: bar.sliver; minWidth: bar.centerMin }
      Repaint { screen: perScreen.modelData }
    }
  }
}
