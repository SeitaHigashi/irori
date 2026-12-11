pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets
import qs
import qs.bar

// A tray item's menu (right click on its icon), drawn as a right-island panel instead of a platform menu.
// Submenus add a column on the left (the island grows left); its first row lines up with the parent row.
// The DBusMenu is read only while open: the openers get a null menu when closed.
Item {
  id: root
  property bool open: false
  property var item: null          // SystemTrayItem
  signal closeRequested()

  readonly property int colW: 240
  readonly property int subW: 220
  readonly property int pad: 8
  readonly property int headerH: 30
  readonly property int maxH: 480

  // Open submenus, outermost first: [{ entry, y }] (y = the parent row's top in this panel).
  property var chain: []
  onOpenChanged: { chain = []; if (open) forceActiveFocus(); }
  onItemChanged: chain = []

  function openSub(level, entry, y) {
    if (chain.length > level && chain[level].entry === entry) return;
    chain = chain.slice(0, level).concat([{ entry: entry, y: y }]);
  }
  function closeFrom(level) { if (chain.length > level) chain = chain.slice(0, level); }
  function trigger(entry) { entry.triggered(); closeRequested(); }

  width: colW + chain.length * (subW + 1)
  implicitHeight: {
    let h = pad + headerH;
    for (const c of cols.children) if (c.colBottom !== undefined) h = Math.max(h, c.colBottom);
    return Math.min(h, maxH) + pad;
  }
  height: implicitHeight
  visible: open
  opacity: open ? 1 : 0
  Behavior on opacity { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }

  focus: open
  Keys.onPressed: event => {
    if (event.key === Qt.Key_Escape) { root.closeRequested(); event.accepted = true; }
  }

  readonly property string title: item ? (item.title || item.tooltipTitle || item.id || "") : ""

  // Columns right to left: the app's menu at the right edge, each submenu to the left of its parent.
  Row {
    id: cols
    anchors.right: parent.right
    layoutDirection: Qt.RightToLeft
    Repeater {
      model: root.open && root.item ? root.chain.length + 1 : 0
      Row {
        id: level
        required property int index
        readonly property var handle: index === 0 ? root.item?.menu ?? null : root.chain[index - 1]?.entry ?? null
        readonly property real colTop: index === 0 ? root.pad : root.chain[index - 1]?.y ?? root.pad
        readonly property real colBottom: flick.y + flick.height
        layoutDirection: Qt.RightToLeft
        height: root.height

        QsMenuOpener { id: opener; menu: level.handle }

        Item {
          width: level.index === 0 ? root.colW : root.subW
          height: root.height

          Label {
            visible: level.index === 0
            x: 18
            y: root.pad
            height: root.headerH
            width: parent.width - 2 * x
            text: root.title
            elide: Text.ElideRight
            font.pixelSize: 12
            font.weight: Font.DemiBold
            font.letterSpacing: 0.7
          }

          Flickable {
            id: flick
            x: root.pad
            y: level.index === 0 ? root.pad + root.headerH : level.colTop
            width: parent.width - 2 * root.pad
            height: Math.min(entries.implicitHeight, Math.max(root.maxH - y, 160))
            contentHeight: entries.implicitHeight
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            clip: interactive

            Column {
              id: entries
              width: parent.width
              spacing: 2
              Repeater {
                model: opener.children
                Item {
                  id: entryItem
                  required property var modelData
                  required property int index
                  readonly property var entry: modelData
                  readonly property bool sep: entry.isSeparator
                  // Separators only between items: none first, last or doubled (nm-applet ends on one).
                  readonly property bool dropSep: {
                    if (!sep) return false;
                    const vs = opener.children.values;
                    return index === 0 || index === vs.length - 1 || vs[index - 1].isSeparator;
                  }
                  visible: !dropSep
                  readonly property bool expanded: root.chain.length > level.index && root.chain[level.index].entry === entry
                  readonly property bool checkable: entry.buttonType !== QsMenuButtonType.None
                  width: entries.width
                  height: dropSep ? 0 : sep ? 9 : 32

                  Rectangle {
                    visible: entryItem.sep
                    x: 10; y: 4
                    width: parent.width - 20; height: 1
                    color: Theme.outline
                  }

                  Rectangle {
                    visible: !entryItem.sep
                    anchors.fill: parent
                    radius: 8
                    color: entryItem.entry.enabled && (rowHover.hovered || entryItem.expanded) ? Theme.subtle : "transparent"
                    opacity: entryItem.entry.enabled ? 1 : 0.35

                    // Left slot: check / radio, else ‹ for a submenu, else the entry's icon.
                    Item {
                      x: 6
                      width: 16; height: 16
                      anchors.verticalCenter: parent.verticalCenter
                      Icon {
                        visible: entryItem.checkable && entryItem.entry.buttonType === QsMenuButtonType.CheckBox
                          && entryItem.entry.checkState === Qt.Checked
                        anchors.centerIn: parent
                        code: 0xF012C
                        font.pixelSize: 14
                        color: Theme.accent
                      }
                      Rectangle {
                        visible: entryItem.checkable && entryItem.entry.buttonType === QsMenuButtonType.RadioButton
                          && entryItem.entry.checkState === Qt.Checked
                        anchors.centerIn: parent
                        width: 8; height: 8; radius: 4
                        color: Theme.accent
                      }
                      Icon {
                        visible: !entryItem.checkable && entryItem.entry.hasChildren
                        anchors.centerIn: parent
                        code: 0xF0141
                        font.pixelSize: 14
                        color: Theme.fgDim
                      }
                      IconImage {
                        visible: !entryItem.checkable && !entryItem.entry.hasChildren && entryItem.entry.icon !== ""
                        anchors.fill: parent
                        source: entryItem.entry.icon
                      }
                    }
                    Label {
                      x: 30
                      width: parent.width - x - 10
                      anchors.verticalCenter: parent.verticalCenter
                      text: entryItem.entry.text.replace(/_(?!_)/g, "").replace(/__/g, "_")   // drop mnemonics
                      elide: Text.ElideRight
                    }

                    HoverHandler {
                      id: rowHover
                      enabled: !entryItem.sep
                      onHoveredChanged: {
                        if (!hovered || !entryItem.entry.enabled) return;
                        if (entryItem.entry.hasChildren) root.openSub(level.index, entryItem.entry, entryItem.mapToItem(root, 0, 0).y);
                        else root.closeFrom(level.index);
                      }
                    }
                    MouseArea {
                      anchors.fill: parent
                      enabled: !entryItem.sep && entryItem.entry.enabled
                      cursorShape: Qt.PointingHandCursor
                      onClicked: {
                        if (entryItem.entry.hasChildren) {
                          if (entryItem.expanded) root.closeFrom(level.index);
                          else root.openSub(level.index, entryItem.entry, entryItem.mapToItem(root, 0, 0).y);
                        } else root.trigger(entryItem.entry);
                      }
                    }
                  }
                }
              }
            }
          }
        }

        // Hairline between this column and the one to its left.
        Rectangle {
          visible: level.index < root.chain.length
          width: 1
          height: root.height
          color: Theme.outline
        }
      }
    }
  }
}
