pragma Singleton
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import "files.js" as Files

// Built-in Control Center tiles and sliders: every file in popups/tiles/ (a CcTile), sorted by `order`.
// Config.builtins.tiles takes its names from here, ControlCenter its state.
Singleton {
  id: root
  property var tiles: []
  readonly property var names: tiles.filter(t => !t.slider).map(t => t.name)
  readonly property var sliderNames: tiles.filter(t => t.slider).map(t => t.name)   // Speakers, Brightness
  function get(name) { return tiles.find(t => t.name === name) ?? null; }

  readonly property FolderListModel files: FolderListModel {
    folder: Files.url(Quickshell.shellDir + "/popups/tiles")
    nameFilters: ["*.qml"]
    showDirs: false
    onStatusChanged: if (status === FolderListModel.Ready) root.load()
  }
  function load() {
    for (const t of tiles) t.destroy();
    const out = [];
    for (let i = 0; i < files.count; i++) {
      const c = Qt.createComponent(files.get(i, "fileUrl"));
      const t = c.status === Component.Ready ? c.createObject(root) : null;
      if (t) out.push(t);
      else console.warn("CcTiles:", c.errorString());
    }
    tiles = out.sort((a, b) => a.order - b.order);
  }
}
