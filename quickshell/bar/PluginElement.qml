import QtQuick
import qs
import qs.state

// A plugin's island element, loaded by bar/Element.qml for a "<id>/<name>" slot.
// Shown like built-in parts: it is loaded only while placed on an island (Settings > Islands),
// in the island's full (not Peek) form, and the plugin's own `shown` (default true). Sized by the plugin, capped to the island:
// at most 240px wide (40px in the Vertical column) and the island row's height.
// With a `panel` in plugin.json a click anywhere the plugin doesn't handle toggles it.
Item {
  id: el
  required property string key
  required property Island island
  readonly property bool vertical: island.vertical
  readonly property bool shown: !island.compact && !island.recOnly
    && part.ready && (part.item?.shown ?? true)

  implicitWidth: Math.min(part.implicitWidth, vertical ? 40 : 240)
  implicitHeight: Math.min(part.implicitHeight, vertical ? 120 : Theme.islandHeight)
  clip: true

  // allow-raw: wraps a plugin's island item
  MouseArea {
    anchors.fill: parent
    enabled: !!part.part?.panel
    hoverEnabled: !!part.api.panel
    cursorShape: Qt.PointingHandCursor
    onClicked: part.api.togglePanel()
    // Hover open (as Element's Btn): report the panel under the pointer after the event loop turns.
    onContainsMouseChanged: {
      const over = containsMouse, p = part.api.panel;
      Qt.callLater(() => { el.island.hoverPanel = over ? p : (el.island.hoverPanel === p ? "" : el.island.hoverPanel); });
    }
  }
  PluginPart {
    id: part
    key: el.key
    width: el.implicitWidth
    height: el.implicitHeight
    api.island: el.island.name   // where it is placed now (Settings > Islands can move it)
    api.monitor: el.island.monitorName
    api.active: el.island.show && el.shown
    api.compact: el.island.compact
    api.vertical: el.vertical
    readonly property string sheet: BarState.sheetFor(api.panel)
    api.panelOpen: !!api.panel && (el.island.popup === api.panel || (!!sheet && BarState.sheets[el.island.monitorName]?.key === sheet))
  }
}
