pragma Singleton
import QtQuick
import Quickshell

// Windows version of services/AppIcons.qml: the port finds the app's icon itself (Shell icons).
Singleton {
  function url(icon) { return Quickshell.iconPath(icon, true); }
}
