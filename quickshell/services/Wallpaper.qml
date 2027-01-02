pragma Singleton
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import qs
import "files.js" as Files

Singleton {
  readonly property string dir: Config.expand(Config.s.wallpaperDir)   // Settings > Appearance

  readonly property FolderListModel model: FolderListModel {
    folder: Files.url(Wallpaper.dir)
    nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp"]
    showDirs: false
  }
}
