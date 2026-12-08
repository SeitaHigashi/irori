import QtQuick
import qs
import qs.bar
import qs.services

// Opened by hovering the wallpaper button in the center island (Shown only).
// Clicking a thumbnail applies it at once; Bar closes the picker when the cursor leaves it.
Popup {
  id: root
  readonly property bool hovered: hover.hovered
  HoverHandler { id: hover }
  width: 640
  pad: 18
  spacing: 16

  readonly property color seed: Theme.accent
  readonly property bool genContainer: ThemeGen.auto && ThemeGen.previewPath === ThemeGen.wallpaper && !!ThemeGen.previewContainer
  readonly property color container: genContainer ? ThemeGen.previewContainer : Theme.accentContainer
  readonly property string current: ThemeGen.wallpaper.split("/").pop().replace(/\.[^.]*$/, "") || "なし"

  onOpenChanged: if (open && !ThemeGen.previewPath && ThemeGen.wallpaper) ThemeGen.preview(ThemeGen.wallpaper)

  Item {
    width: parent.width
    height: 18
    Label { text: "壁紙とテーマ"; font.weight: Font.DemiBold; font.letterSpacing: 0.78 }
    Label {
      anchors.right: parent.right
      text: "~/Pictures/wallpapers"
      font.family: Theme.mono
      font.pixelSize: 11
      color: Theme.fgDim
    }
  }

  Grid {
    columns: 4
    spacing: 10
    readonly property real cell: (parent.width - 3 * spacing) / 4

    Repeater {
      model: Wallpaper.model

      Rectangle {
        id: thumb
        required property string filePath
        required property string fileBaseName
        readonly property bool selected: ThemeGen.wallpaper === filePath
        width: parent.cell
        height: 72 + 8 + 22
        radius: 10
        color: "white"
        border.width: 2
        border.color: selected ? root.seed : "transparent"

        Image {
          x: 4; y: 4
          width: parent.width - 8
          height: 72
          source: "file://" + thumb.filePath
          sourceSize.width: 300
          fillMode: Image.PreserveAspectCrop
          asynchronous: true
        }
        Label {
          x: 6
          y: 80
          text: thumb.fileBaseName
          font.pixelSize: 11
          color: "#222222"
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: ThemeGen.apply(thumb.filePath)
        }
      }
    }
  }

  Label {
    visible: Wallpaper.model.count === 0
    text: "~/Pictures/wallpapers に画像がありません"
    font.pixelSize: 12
    color: Theme.fgDim
  }

  Rectangle { width: parent.width; height: 1; color: Theme.outline }

  Item {
    width: parent.width
    height: 36
    Column {
      anchors.verticalCenter: parent.verticalCenter
      spacing: 2
      Label { text: "壁紙からテーマを自動生成"; font.weight: Font.DemiBold }
      Label { text: "matugen で主色を抽出し、白基調のまま差し色だけ変える"; font.pixelSize: 12; color: Qt.rgba(0, 0, 0, 0.6) }
    }
    Rectangle {
      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
      width: 44; height: 26; radius: 13
      color: ThemeGen.auto ? root.seed : Qt.rgba(0, 0, 0, 0.2)
      Rectangle {
        x: ThemeGen.auto ? parent.width - width - 3 : 3
        y: 3
        width: 20; height: 20; radius: 10
        color: "white"
        Behavior on x { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }
      }
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ThemeGen.setAuto(!ThemeGen.auto) }
    }
  }

  Row {
    spacing: 8
    readonly property real cell: (parent.width - 4 * spacing) / 5

    Repeater {
      model: [
        { name: "primary", color: root.seed, val: String(root.seed).toUpperCase() },
        { name: "container", color: root.container, val: root.genContainer ? ThemeGen.previewContainer.toUpperCase() : "accent α.14" },
        { name: "surface", color: Theme.surface, val: "#FFFFFF α.72" },
        { name: "onSurface", color: Theme.fg, val: "#111111" },
        { name: "outline", color: Theme.outline, val: "#000 α.08" }
      ]
      Column {
        required property var modelData
        width: parent.cell
        spacing: 6
        Rectangle { width: parent.width; height: 40; radius: 8; color: parent.modelData.color; border.color: Qt.rgba(0, 0, 0, 0.1) }
        Label { text: parent.modelData.name; font.pixelSize: 11; font.weight: Font.DemiBold }
        Label { text: parent.modelData.val; font.family: Theme.mono; font.pixelSize: 10; color: Qt.rgba(0, 0, 0, 0.6) }
      }
    }
  }

  Rectangle {
    width: parent.width
    height: 42
    radius: 10
    color: Qt.rgba(1, 1, 1, 0.7)
    border.color: Qt.rgba(0, 0, 0, 0.06)
    Row {
      x: 10
      anchors.verticalCenter: parent.verticalCenter
      spacing: 8
      Label { text: "プレビュー"; font.pixelSize: 11; color: Qt.rgba(0, 0, 0, 0.6); anchors.verticalCenter: parent.verticalCenter }
      Rectangle {
        width: 22; height: 22; radius: 11; color: root.seed
        Label { anchors.centerIn: parent; text: "2"; color: "white"; font.pixelSize: 11; font.weight: Font.DemiBold }
      }
      Rectangle {
        width: 22; height: 22; radius: 11; color: Qt.rgba(0, 0, 0, 0.07)
        Label { anchors.centerIn: parent; text: "3"; font.pixelSize: 11; font.weight: Font.DemiBold }
      }
      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 120; height: 3; radius: 2; color: Qt.rgba(0, 0, 0, 0.1)
        Rectangle { width: parent.width * 0.45; height: 3; radius: 2; color: root.seed }
      }
    }
    Label {
      anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
      text: "適用中: " + root.current + " · awww 0.6s fade"
      font.pixelSize: 11
      color: Qt.rgba(0, 0, 0, 0.6)
    }
  }

  Label {
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    text: "サムネイルを選ぶとすぐに壁紙とテーマが切り替わります。カーソルを外すと閉じます"
    font.pixelSize: 11
    color: Qt.rgba(0, 0, 0, 0.6)
  }
}
