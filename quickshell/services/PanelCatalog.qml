pragma Singleton
import QtQuick
import Quickshell
import qs

// Panels that can be shown as a card (Dashboard) or a desktop widget: the built-in ones below and
// plugin panels an island element opens. Shared by popups/Dashboard.qml and bar/Widgets.qml.
Singleton {
  id: root
  readonly property var builtins: ({ calendar: "Calendar", media: "Now playing", notif: "Notifications", clipboard: "Clipboard", capture: "Capture" })
  readonly property var pluginKeys: {
    const openers = Plugins.keys("island").map(e => Plugins.part(e).panel);
    return Plugins.keys("panel").filter(k => openers.includes(k));
  }
  readonly property var placeable: Object.keys(builtins).concat(pluginKeys)
  // Natural widths and rough heights for the built-ins (bar/Widgets.qml uses the height before a panel has loaded).
  readonly property var widths: ({ calendar: 380, media: 360, notif: 380, clipboard: 480, capture: 440 })
  readonly property var heights: ({ calendar: 470, media: 490, notif: 360, clipboard: 420, capture: 190 })

  function isBuiltin(name) { return builtins[name] !== undefined }
  function width(name) { return widths[name] ?? 380 }
  function height(name) { return heights[name] ?? 320 }
  function label(name) {
    if (builtins[name]) return builtins[name];
    const p = Plugins.part(name);
    const title = Plugins.plugin(p?.plugin ?? "")?.name ?? name;
    return pluginKeys.filter(k => Plugins.part(k).plugin === p?.plugin).length > 1 ? title + " · " + p.name : title;
  }
  function source(name) { return builtins[name] ? "irori" : Plugins.part(name)?.plugin ?? ""; }
}