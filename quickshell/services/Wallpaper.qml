pragma Singleton
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import qs

Singleton {
  readonly property string dir: Config.expand(Config.s.wallpaperDir)   // Settings > Appearance

  readonly property FolderListModel model: FolderListModel {
    folder: "file://" + Wallpaper.dir
    nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp"]
    showDirs: false
  }
}
