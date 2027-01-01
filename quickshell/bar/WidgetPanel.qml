pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.bar
import qs.popups
import qs.services

// One Panel hosted as a desktop widget (bar/Widgets.qml): the panel itself, unchanged, on the same solid
// surface as an open panel. Built-in panels keep their own width and padding; plugin panels use the
// panel width rules (260–560px, 14px padding unless `flush`). `live` turns the panel on: when false the
// panel's QML is destroyed, its `open` is false and a plugin part's api.active is false, so timers and
// processes stop while widgets are paused or under a fullscreen window.
Item {
  id: root
  required property string name
  required property string monitorName
  property bool live: true
  signal settingsRequested()

  readonly property bool builtin: PanelCatalog.isBuiltin(name)
  readonly property string pluginId: Plugins.part(name)?.plugin ?? ""
  readonly property var pluginPart: pluginHost.item?.item ?? null
  readonly property bool pluginFlush: root.pluginPart?.flush === true
  readonly property int pluginPad: root.pluginFlush ? 0 : 14
  readonly property real pluginW: {
    const raw = (root.pluginPart?.implicitWidth || root.pluginPart?.width || 0) + 2 * root.pluginPad;
    return Math.round(Math.max(root.pluginFlush ? 0 : 260, Math.min(560, raw)));
  }
  readonly property bool ready: root.builtin
    ? builtinLoader.status === Loader.Ready && builtinLoader.item !== null
    : pluginHost.status === Loader.Ready && (pluginHost.item?.ready ?? false)

  implicitWidth: root.builtin ? (builtinLoader.item?.width ?? 0) : (root.live ? root.pluginW : 0)
  implicitHeight: root.builtin ? (builtinLoader.item?.implicitHeight ?? 0)
    : (root.live ? Math.round(root.pluginPad * 2 + pluginCol.implicitHeight) : 0)
  width: implicitWidth
  height: implicitHeight

  function componentFor(name) {
    return ({ calendar: calendarCard, media: mediaCard, notif: notifCard, clipboard: clipboardCard, capture: captureCard })[name] ?? null;
  }

  Rectangle {
    anchors.fill: parent
    radius: Theme.radiusLg
    color: Theme.panel
    border.color: Theme.outline
    border.width: 1
  }

  Loader {
    id: builtinLoader
    active: root.live && root.builtin
    sourceComponent: root.builtin ? root.componentFor(root.name) : null
    Connections {
      target: builtinLoader.item
      ignoreUnknownSignals: true
      // A desktop widget is persistent: closing actions inside a panel (copy in the clipboard, a
      // screenshot, a capture) must not remove it.
      function onCloseRequested() {}
      function onSettingsRequested() { root.settingsRequested(); }
    }
  }
  Component { id: calendarCard; Calendar { open: root.live } }
  Component { id: mediaCard; MediaPlayer { open: root.live } }
  Component { id: notifCard; NotificationCenter { open: root.live } }
  Component { id: clipboardCard; Clipboard { open: root.live } }
  Component { id: captureCard; CapturePanel { open: root.live } }

  Column {
    id: pluginCol
    visible: !root.builtin && root.live
    x: root.pluginPad
    y: root.pluginPad
    width: Math.max(0, root.width - 2 * root.pluginPad)
    spacing: 10
    Loader {
      id: pluginHost
      width: parent.width
      active: root.live && !root.builtin
      sourceComponent: pluginComp
      onStatusChanged: if (status === Loader.Error && root.pluginId) Plugins.report(root.name, Plugins.part(root.name)?.url ?? "")
    }
    Repeater {
      model: Undo.plugins[root.pluginId] ? [Undo.plugins[root.pluginId]] : []
      UndoBar {
        required property var modelData
        width: parent.width
        job: modelData
        text: modelData.text
      }
    }
  }
  Component {
    id: pluginComp
    PluginPart {
      id: pluginPart
      key: root.name
      width: pluginHost.width
      api.island: "desktop"
      api.monitor: root.monitorName
      api.active: root.live
    }
  }
}