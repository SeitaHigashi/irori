pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets
import qs
import qs.bar
import qs.state

// A tray item's menu (right click on its icon), drawn as a right-island panel instead of a platform menu.
// Submenus add a column on the left (the island grows left), from the top, headed by the submenu's name.
// The DBusMenu is read only while open: the openers get a null menu when closed.
Item {
  id: root
  property bool open: false
  property var item: null          // SystemTrayItem
  signal closeRequested()

  readonly property var panelSize: PanelSizes.of("traymenu")
  readonly property int pad: Theme.panelPadList
  readonly property int headerH: 30
  // The panel keeps 1-3 grid columns (default 1); deeper submenus squeeze the columns to stay within 3.
  readonly property int columnCount: root.chain.length + 1
  readonly property real columnW: (root.width - Theme.widgetGap * (root.columnCount - 1)) / root.columnCount

  // Open submenus, outermost first.
  property var chain: []
  onOpenChanged: { chain = []; pending = null; switchTimer.stop(); if (open) forceActiveFocus(); }
  onItemChanged: chain = []

  function openSub(level, entry) {
    if (chain.length > level && chain[level] === entry) return;
    chain = chain.slice(0, level).concat([entry]);
  }
  function closeFrom(level) { if (chain.length > level) chain = chain.slice(0, level); }
  // Pointer over a row. With a submenu open at this level, another row takes over only after the
  // pointer rests on it, so a diagonal move toward the submenu column doesn't close it on the way.
  property var pending: null   // { level, entry }
  function hoverRow(level, entry) {
    switchTimer.stop();
    pending = null;
    const settle = chain.length > level && chain[level] !== entry;
    if (!settle) { apply(level, entry); return; }
    pending = { level: level, entry: entry };
    switchTimer.restart();
  }
  function leaveRow(entry) { if (pending && pending.entry === entry) { switchTimer.stop(); pending = null; } }
  function apply(level, entry) {
    if (entry.hasChildren) openSub(level, entry);
    else closeFrom(level);
  }
  Timer {
    id: switchTimer
    interval: 200
    onTriggered: { if (root.pending) root.apply(root.pending.level, root.pending.entry); root.pending = null; }
  }
  // DBusMenu labels mark mnemonics with _ (a literal _ is __).
  function plain(t) { return t.replace(/__/g, "\u0000").replace(/_/g, "").replace(/\u0000/g, "_"); }
  function trigger(entry) { entry.triggered(); closeRequested(); }

  width: Theme.widgetW(Math.min(3, root.columnCount))
  height: Theme.widgetH(panelSize.rows)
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
        readonly property var handle: index === 0 ? root.item?.menu ?? null : root.chain[index - 1] ?? null
        layoutDirection: Qt.RightToLeft
        height: root.height

        QsMenuOpener { id: opener; menu: level.handle }

        Item {
          width: root.columnW
          height: root.height

          Label {
            x: 18
            y: root.pad
            height: root.headerH
            width: parent.width - 2 * x
            text: level.index === 0 ? root.title : root.plain(level.handle?.text ?? "")
            color: level.index === 0 ? Theme.fg : Theme.fgDim
            elide: Text.ElideRight
            font.pixelSize: Theme.textMd
            font.weight: Font.DemiBold
            font.letterSpacing: 0.7
          }

          Flickable {
            id: flick
            x: root.pad
            y: root.pad + root.headerH
            width: parent.width - 2 * root.pad
            height: Math.max(0, root.height - root.pad - root.headerH - root.pad)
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
                  readonly property bool expanded: root.chain.length > level.index && root.chain[level.index] === entry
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
                    radius: Theme.radiusSm
                    color: rowHit.pressed ? Theme.ink(0.14) : entryItem.entry.enabled && (rowHover.hovered || entryItem.expanded) ? Theme.subtle : "transparent"
                    opacity: entryItem.entry.enabled ? 1 : 0.4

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
                        font.pixelSize: Theme.iconMd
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
                        font.pixelSize: Theme.iconMd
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
                      text: root.plain(entryItem.entry.text)
                      elide: Text.ElideRight
                    }

                    HoverHandler {
                      id: rowHover
                      enabled: !entryItem.sep
                      onHoveredChanged: {
                        if (!hovered) { root.leaveRow(entryItem.entry); return; }
                        if (entryItem.entry.enabled) root.hoverRow(level.index, entryItem.entry);
                      }
                    }
                    // allow-raw: menu row
                    MouseArea {
                      id: rowHit
                      anchors.fill: parent
                      enabled: !entryItem.sep && entryItem.entry.enabled
                      cursorShape: Qt.PointingHandCursor
                      onClicked: {
                        if (entryItem.entry.hasChildren) {
                          if (entryItem.expanded) root.closeFrom(level.index);
                          else root.openSub(level.index, entryItem.entry);
                        } else root.trigger(entryItem.entry);
                      }
                    }
                  }
                }
              }
            }
          }
        }

        // Hairline in the gap between this column and the one to its left.
        Item {
          visible: level.index < root.chain.length
          width: Theme.widgetGap
          height: root.height
          Rectangle { anchors.centerIn: parent; width: 1; height: parent.height; color: Theme.outline }
        }
      }
    }
  }
}
