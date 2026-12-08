pragma Singleton
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell

Singleton {
  readonly property string dir: Quickshell.env("HOME") + "/Pictures/wallpapers"

  readonly property FolderListModel model: FolderListModel {
    folder: "file://" + Wallpaper.dir
    nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp"]
    showDirs: false
  }
}
