pragma Singleton
import QtQuick
import Quickshell
import qs
import qs.state

// Panels that can be shown as a card (Dashboard) or a desktop widget: the built-in ones below and
// plugin panels an island element opens. Shared by popups/Dashboard.qml and bar/Widgets.qml.
Singleton {
  id: root
  readonly property var builtins: ({ calendar: "Calendar", media: "Now playing", notif: "Notifications", clipboard: "Clipboard", capture: "Capture" })
  readonly property var pluginKeys: {
    const openers = Plugins.keys("island").map(e => Plugins.part(e).panel);
    return Plugins.keys("panel").filter(k => openers.includes(k));
  }
  readonly property var widgetKeys: Plugins.keys("widget")
  // Dashboard cards are panels only; desktop widgets can also use standalone `widget` items.
  readonly property var placeable: Object.keys(builtins).concat(pluginKeys)
  readonly property var desktop: Object.keys(builtins).concat(pluginKeys, widgetKeys)
  // Grid box sizes come from PanelSizes (380x100 grid, width/height include padding).
  function isBuiltin(name) { return builtins[name] !== undefined }
  function isWidget(name) { return Plugins.part(name)?.kind === "widget" }
  function width(name) { return Theme.widgetW(PanelSizes.of(name).cols) }
  function height(name) { return Theme.widgetH(PanelSizes.of(name).rows) }
  function label(name) {
    if (builtins[name]) return builtins[name];
    const p = Plugins.part(name);
    const title = Plugins.plugin(p?.plugin ?? "")?.name ?? name;
    const same = pluginKeys.concat(widgetKeys).filter(k => Plugins.part(k)?.plugin === p?.plugin);
    return same.length > 1 ? title + " · " + p.name : title;
  }
  function source(name) { return builtins[name] ? "irori" : Plugins.part(name)?.plugin ?? ""; }
}