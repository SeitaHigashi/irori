import QtQuick

// One built-in Control Center tile, or with `slider: true` a full-width slider row (Speakers, Brightness) that
// reorders and hides among the tiles. Each lives in its own file in popups/tiles/, which services/CcTiles.qml
// scans, so adding a tile (and its page) touches no shared list. Plugin tiles go through Plugins instead.
QtObject {
  property string name                 // shown label and its key in Config (order.tiles / controls)
  property real order: 0               // default place among the built-in tiles (lower first)
  property int code: 0xF0431           // icon
  property bool on: false
  property string sub: ""
  property string page: ""             // the page its › opens: a file in popups/ without ".qml" ("" = no ›)
  property bool usable: true           // false leaves it out (e.g. the app it needs is not installed)
  // A click on the tile body. Return a page name to open that page instead.
  function toggle() {}

  // Slider rows: `value` 0-100, `moved(v)` on press / drag; `sub` follows the label, `page` gets a ›.
  property bool slider: false
  property int value: 0
  property bool iconClickable: false   // the icon is a button (Speakers: mute)
  function moved(v) {}
  function iconClicked() {}
}
