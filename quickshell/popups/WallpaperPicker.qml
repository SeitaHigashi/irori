pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import qs
import qs.bar
import qs.services
import "../services/files.js" as Files

// Opened by hovering the wallpaper button in the center island (Shown only).
// Clicking a thumbnail applies it at once; Bar closes the picker when the cursor leaves it.
Popup {
  id: root
  readonly property bool hovered: hover.hovered
  HoverHandler { id: hover }
  sizeKey: "picker"
  spacing: 12

  readonly property color seed: Theme.accent
  readonly property bool genContainer: ThemeGen.auto && ThemeGen.previewPath === ThemeGen.wallpaper && !!ThemeGen.previewContainer
  readonly property color container: genContainer ? ThemeGen.previewContainer : Theme.accentContainer
  readonly property bool names: Config.s.wallpaperNames
  readonly property string current: ThemeGen.wallpaper.split("/").pop().replace(/\.[^.]*$/, "") || "none"

  onOpenChanged: {
    if (!open) return;
    if (!ThemeGen.previewPath && ThemeGen.wallpaper) ThemeGen.preview(ThemeGen.wallpaper);
    // Start at the row of the current wallpaper.
    const i = Wallpaper.model.indexOf(Files.url(ThemeGen.wallpaper));
    if (i >= 0) thumbs.positionViewAtIndex(i, GridView.Contain);
    else thumbs.positionViewAtBeginning();
  }

  ScrollColumn {
    id: content
    width: parent.width
    spacing: 12
    maxHeight: root.height - 2 * root.pad
    Item {
      width: parent.width
      height: 18
      Label { text: "Wallpaper"; font.weight: Font.DemiBold; font.letterSpacing: 0.78 }
      Label {
        anchors.right: parent.right
        text: Config.s.wallpaperDir + (Wallpaper.model.count ? " · " + Wallpaper.model.count + " images" : "")
        font.family: Theme.mono
        font.pixelSize: Theme.textSm
        color: Theme.fgDim
      }
    }

    // 4 columns, at most 3 rows on screen; past 12 images only this strip scrolls (wheel / drag).
    // GridView builds just the visible rows + one row either side, and nothing moves while idle.
    Item {
      id: strip
      readonly property int rows: Math.min(3, Math.ceil(thumbs.count / 4))
      readonly property bool scrolls: thumbs.count > 12
      width: parent.width
      height: Math.max(0, rows * thumbs.cellHeight - 10)
      visible: thumbs.count > 0

      HoverHandler { id: stripHover }

      GridView {
        id: thumbs
        anchors.fill: parent
        anchors.rightMargin: -10   // the last column's spacing falls outside, so cells stay (w - 30) / 4 wide
        cellWidth: (strip.width + 10) / 4
        cellHeight: 72 + 8 + (root.names ? 22 : 0) + 10
        clip: true
        interactive: strip.scrolls
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: cellHeight
        model: Wallpaper.model
        layer.enabled: strip.scrolls && !atYEnd
        layer.effect: MultiEffect {
          maskEnabled: true
          maskSource: fadeMask
          maskThresholdMin: 0.5   // with spread 1 the 0..1 mask alpha maps across the whole range
          maskSpreadAtMin: 1
        }

        delegate: Rectangle {
          id: thumb
          required property string filePath
          required property string fileBaseName
          readonly property bool selected: ThemeGen.wallpaper === filePath
          width: thumbs.cellWidth - 10
          height: 72 + 8 + (root.names ? 22 : 0)
          radius: Theme.radiusMd
          color: Theme.card
          border.width: 2
          border.color: selected ? root.seed : "transparent"

          Image {
            x: 4; y: 4
            width: parent.width - 8
            height: 72
            source: Files.url(thumb.filePath)
            sourceSize.width: 300
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
          }
          Label {
            visible: root.names
            x: 6
            y: 80
            width: parent.width - 12
            elide: Text.ElideRight
            text: thumb.fileBaseName
            font.pixelSize: Theme.textSm
            color: Theme.fg
          }
          StateLayer { area: thumbHit }
          // allow-raw: wallpaper thumbnail
          MouseArea {
            id: thumbHit
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: ThemeGen.apply(thumb.filePath)
          }
        }
      }

      // More below: the last 16px of the strip fade out (an alpha mask, so it blends with the
      // translucent surface). The layer exists only while there is more below.
      Item {
        id: fadeMask
        width: thumbs.width
        height: thumbs.height
        visible: false
        layer.enabled: thumbs.layer.enabled
        Rectangle { width: parent.width; height: parent.height - 16; color: "black" }
        Rectangle {
          y: parent.height - 16
          width: parent.width
          height: 16
          gradient: Gradient {
            GradientStop { position: 0; color: "black" }
            GradientStop { position: 1; color: "transparent" }
          }
        }
      }

      // 3px scroll bar in the panel padding, only while scrolling or hovered.
      Rectangle {
        x: strip.width + 6
        width: 3
        radius: 1.5
        color: Theme.ink(0.25)
        visible: strip.scrolls && (stripHover.hovered || thumbs.moving)
        height: Math.max(16, strip.height * thumbs.visibleArea.heightRatio)
        y: Math.min(strip.height - height, strip.height * thumbs.visibleArea.yPosition)
      }
    }

    Label {
      visible: Wallpaper.model.count === 0
      text: "No images in " + Config.s.wallpaperDir
      font.pixelSize: Theme.textMd
      color: Theme.fgDim
    }

    Divider {}

    Item {
      width: parent.width
      height: 36
      Label { anchors.verticalCenter: parent.verticalCenter; text: "Theme from wallpaper"; font.weight: Font.DemiBold }
      Switch { anchors { right: parent.right; verticalCenter: parent.verticalCenter } on: ThemeGen.auto; onToggled: ThemeGen.setAuto(!on) }
    }

    Row {
      id: swatches
      spacing: 8
      readonly property real cell: (parent.width - 4 * spacing) / 5

      Repeater {
        model: [
          { name: "primary", color: root.seed, val: String(root.seed).toUpperCase() },
          { name: "container", color: root.container, val: root.genContainer ? ThemeGen.previewContainer.toUpperCase() : "accent α.14" },
          { name: "surface", color: Theme.surface, val: (Theme.dark ? "#16161A α" : "#FFFFFF α") + Config.s.opacity.toFixed(2).slice(1) },
          { name: "onSurface", color: Theme.fg, val: Theme.dark ? "#F2F2F2" : "#111111" },
          { name: "outline", color: Theme.outline, val: Theme.dark ? "#FFF α.10" : "#000 α.08" }
        ]
        Column {
          required property var modelData
          width: swatches.cell
          spacing: 6
          Rectangle { width: parent.width; height: 40; radius: Theme.radiusSm; color: parent.modelData.color; border.color: Theme.ink(0.1) }
          Label { text: parent.modelData.name; font.pixelSize: Theme.textSm; font.weight: Font.DemiBold }
          Label { text: parent.modelData.val; font.family: Theme.mono; font.pixelSize: Theme.textXs; color: Theme.dim(0.6) }
        }
      }
    }

    // Where else the scheme goes (ThemeSync); Shell is always on. Toggling a target re-runs the sync.
    Column {
      width: parent.width
      spacing: 8
      Label { text: "Apply to"; font.pixelSize: Theme.textMd; font.weight: Font.DemiBold }
      Flow {
        width: parent.width
        spacing: 6
        Repeater {
          model: ThemeSync.names
          Rectangle {
            required property string modelData
            readonly property bool on: ThemeSync.on(modelData)
            width: chip.implicitWidth + 24; height: 28; radius: 14
            color: on ? root.seed : "transparent"
            border.color: on ? root.seed : Theme.ink(0.2)
            Label { id: chip; anchors.centerIn: parent; text: parent.modelData; font.pixelSize: Theme.textMd; color: parent.on ? Theme.onAccent : Theme.fg }
            StateLayer { area: applyHit; accent: parent.on }
            // allow-raw: Apply to chip; no shared chip yet
            MouseArea {
              id: applyHit
              anchors.fill: parent
              enabled: parent.modelData !== "Shell"
              cursorShape: Qt.PointingHandCursor
              onClicked: { ThemeGen.setTarget(parent.modelData, !parent.on); ThemeSync.run(); }
            }
          }
        }
      }
    }

    Rectangle {
      width: parent.width
      height: 42
      radius: Theme.radiusMd
      color: Theme.card
      border.color: Theme.ink(0.06)
      Row {
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        Label { text: "Preview"; font.pixelSize: Theme.textSm; color: Theme.dim(0.6); anchors.verticalCenter: parent.verticalCenter }
        Rectangle {
          width: 22; height: 22; radius: 11; color: root.seed
          Label { anchors.centerIn: parent; text: "2"; color: Theme.onAccent; font.pixelSize: Theme.textSm; font.weight: Font.DemiBold }
        }
        Rectangle {
          width: 22; height: 22; radius: 11; color: Theme.ink(0.07)
          Label { anchors.centerIn: parent; text: "3"; font.pixelSize: Theme.textSm; font.weight: Font.DemiBold }
        }
        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: 120; height: 3; radius: 2; color: Theme.ink(0.1)
          Rectangle { width: parent.width * 0.45; height: 3; radius: 2; color: root.seed }
        }
      }
      Label {
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        visible: root.names
        text: root.current
        font.pixelSize: Theme.textSm
        color: Theme.dim(0.6)
      }
    }
  }

}
