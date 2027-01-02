pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import qs
import qs.bar
import qs.services
import qs.state

// Center island panel that shows other panels as cards (design doc: Dashboard). The pencil turns on edit
// mode: cards collapse to name tiles that are dragged, resized (columns and rows within PanelSizes limits),
// removed and added. Card contents exist only while the Dashboard is open and not being edited.
Popup {
  id: root
  required property string monitorName
  signal closeRequested()
  signal calendarSettingsRequested()
  signal typed(string ch)   // a character no card took: the launcher starts with it

  readonly property int colW: Theme.widgetCol
  readonly property int gap: Theme.widgetGap
  readonly property int tileH: 48
  readonly property var placeable: PanelCatalog.placeable
  function label(name) { return PanelCatalog.label(name); }
  function source(name) { return PanelCatalog.source(name); }

  // Saved as { columns, cards: [{ name, col, span, rows }] }; span is the width in columns and rows is the
  // height in rows (both clamped to PanelSizes' min/max). Cards of switched-off plugins stay in the list.
  readonly property var saved: Config.s.dashboard ?? ({})
  readonly property var cards: saved.cards ?? [{ name: "calendar", col: 0, span: 1 }, { name: "media", col: 1, span: 1 }, { name: "notif", col: 1, span: 1 }]
  readonly property int maxCols: Math.max(1, Math.min(3, Math.floor((Screen.width - 2 * pad - 40 + gap) / (colW + gap))))
  readonly property int columns: Math.max(1, Math.min(maxCols, saved.columns ?? 2))
  function save(list, cols) { Config.set("dashboard", { columns: cols ?? saved.columns ?? 2, cards: list }); }
  function reset() {
    const old = Config.s.dashboard;
    Undo.dashboard.reset(() => Config.set("dashboard", {}), () => Config.set("dashboard", old));
  }
  function colRange(name, n) {
    const s = PanelSizes.of(name);
    const max = Math.max(1, Math.min(n, s.maxCols));
    const min = Math.max(1, Math.min(max, s.minCols));
    return { min: min, max: max };
  }
  function rowRange(name) {
    const s = PanelSizes.of(name);
    return { min: s.minRows, max: s.maxRows };
  }
  function fit(c, n) {
    const s = PanelSizes.of(c.name);
    const cr = colRange(c.name, n), rr = rowRange(c.name);
    const wantSpan = Number(c.span ?? c.cols ?? s.cols);
    const wantRows = Number(c.rows ?? s.rows);
    const span = Math.max(cr.min, Math.min(cr.max, Number.isFinite(wantSpan) ? Math.round(wantSpan) : s.cols));
    const rows = Math.max(rr.min, Math.min(rr.max, Number.isFinite(wantRows) ? Math.round(wantRows) : s.rows));
    const wantCol = Number(c.col ?? 0);
    return {
      name: c.name,
      col: Math.max(0, Math.min(Number.isFinite(wantCol) ? Math.round(wantCol) : 0, n - span)),
      span: span, rows: rows
    };
  }

  // Every card gets its declared grid size (PanelSizes) by default; its saved span / rows override it
  // within the panel's min/max bounds.
  function sizeOf(name) { return PanelSizes.of(name); }
  function bestSpan(name) { return Math.min(3, Math.max(1, sizeOf(name).cols)); }

  property bool editing: false
  property var temp: null   // shown cards while one is dragged
  readonly property var shown: (temp ?? cards.filter(c => placeable.includes(c.name))).map(c => fit(c, columns))

  // Each card goes under everything above it in the columns it covers.
  function layout(list) {
    const bottom = Array(columns).fill(0);
    const rects = {};
    for (const c of list) {
      const y = Math.max(...bottom.slice(c.col, c.col + c.span));
      const rows = c.rows ?? sizeOf(c.name).rows;
      const h = editing ? tileH : Theme.widgetH(rows);
      rects[c.name] = { x: c.col * (colW + gap), y: y, w: c.span * (colW + gap) - gap, h: h, span: c.span, rows: rows };
      if (h > 0) for (let i = c.col; i < c.col + c.span; i++) bottom[i] = y + h + gap;
    }
    return { rects: rects, bottom: bottom, height: Math.max(0, ...bottom.map(b => b - gap)) };
  }
  readonly property var placed: layout(shown)

  function update(name, change) { save(cards.map(c => c.name === name ? fit(Object.assign({}, c, change), columns) : c)); }
  function remove(name) { save(cards.filter(c => c.name !== name)); }
  function add(name) {
    const col = placed.bottom.indexOf(Math.min(...placed.bottom));
    const s = root.sizeOf(name);
    save(cards.concat([fit({ name: name, col: col, span: s.cols, rows: s.rows }, columns)]));
  }
  function dragTo(name, x, y) {
    const me = shown.find(c => c.name === name);
    const moved = { name: name, col: Math.max(0, Math.min(columns - me.span, Math.round(x / (colW + gap)))), span: me.span, rows: me.rows };
    const rest = shown.filter(c => c.name !== name);
    const r = layout(rest).rects;
    const at = rest.findIndex(c => c.col < moved.col + moved.span && moved.col < c.col + c.span && r[c.name].y + tileH / 2 > y);
    rest.splice(at < 0 ? rest.length : at, 0, moved);
    if (JSON.stringify(rest) !== JSON.stringify(shown)) temp = rest;
  }
  function commit() {
    if (!temp) return;
    const queue = temp.slice();
    save(cards.map(c => placeable.includes(c.name) ? queue.shift() : c));
    temp = null;
  }

  width: Theme.widgetW(columns) + 2 * pad
  spacing: 10
  readonly property bool busy: {
    if (editing) return true;
    for (let i = 0; i < repeater.count; i++) if (repeater.itemAt(i)?.busy) return true;
    return false;
  }
  // Cards may grab the keyboard as they are built (clipboard, AI chat): take it back, a click gives it to them.
  function takeKeys() { if (open) keys.forceActiveFocus(); }
  onOpenChanged: { if (open) Qt.callLater(takeKeys); else { editing = false; temp = null; } }
  onEditingChanged: Qt.callLater(takeKeys)
  // Keys bubble up to here unless a card's text field took them.
  Keys.onPressed: event => {
    const ch = event.text;
    if (editing || ch.length !== 1 || ch <= " " || ch === "\x7f"
        || (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) return;
    event.accepted = true;
    typed(ch);
  }
  Item {
    id: keys
    width: 0; height: 0
    Keys.onEscapePressed: if (root.editing) root.editing = false; else root.closeRequested()
  }

  Item {
    width: parent.width
    height: 28
    Label { anchors.verticalCenter: parent.verticalCenter; text: "Dashboard"; font.pixelSize: Theme.textLg; font.weight: Font.DemiBold }
    Row {
      anchors.right: parent.right
      spacing: 6
      Label {
        visible: !root.editing
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.StyledText
        text: "<b>Type</b> to search  ·  <b>Super</b> hints  ·  <b>Esc</b>"
        font.pixelSize: Theme.textMd
        color: Theme.fgDim
      }
      Label { visible: root.editing && root.maxCols > 1; anchors.verticalCenter: parent.verticalCenter; text: "Columns"; font.pixelSize: Theme.textMd; color: Theme.fgDim }
      Segmented {
        visible: root.editing && root.maxCols > 1
        width: root.maxCols * 30 + 6
        height: 28
        options: ["1", "2", "3"].slice(0, root.maxCols)
        value: String(root.columns)
        onPicked: n => root.save(root.cards.map(c => root.fit(c, Number(n))), Number(n))
      }
      PillButton { visible: root.editing; height: 28; flat: true; pad: 16; text: "Reset"; onClicked: root.reset() }
      PillButton { visible: root.editing; height: 28; primary: true; text: "Done"; onClicked: root.editing = false }
      IconButton { visible: !root.editing; tip: "Edit cards"; code: 0xF03EB; onClicked: root.editing = true }   // pencil
    }
  }

  Item {
    id: area
    width: parent.width
    height: root.placed.height

    Repeater {
      id: repeater
      model: root.placeable
      Item {
        id: cell
        required property string modelData
        readonly property var r: root.placed.rects[modelData]
        readonly property bool here: !!r
        readonly property bool dragging: dragArea.drag.active
        readonly property bool busy: view.item?.busy ?? false
        readonly property bool odd: here && r.span > root.bestSpan(modelData)
        readonly property var builtin: ({ calendar: calendarCard, media: mediaCard, notif: notifCard, clipboard: clipboardCard, capture: captureCard })[modelData]
        visible: here
        x: r?.x ?? 0
        y: r?.y ?? 0
        z: dragging ? 2 : 0
        width: r?.w ?? root.colW
        height: r?.h ?? 0
        Behavior on x { enabled: root.editing && !cell.dragging; NumberAnimation { duration: Theme.motionBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.moveCurve } }
        Behavior on y { enabled: root.editing && !cell.dragging; NumberAnimation { duration: Theme.motionBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.moveCurve } }

        // The card: the panel itself, at the card's width.
        Rectangle { anchors.fill: parent; visible: !root.editing; radius: Theme.radiusLg; color: Theme.ink(0.045) }
        Loader {
          id: view
          width: parent.width
          height: parent.height
          active: cell.here && !root.editing && (root.open || root.opacity > 0)
          sourceComponent: cell.builtin ?? pluginCard
          // Cards are rebuilt when the plugin list changes, and some take the keyboard as they are built.
          onLoaded: Qt.callLater(root.takeKeys)
          Binding { target: view.item; property: "width"; value: cell.width; when: view.item !== null }
          Binding { target: view.item; property: "height"; value: cell.height; when: view.item !== null }
          Connections {
            target: view.item
            ignoreUnknownSignals: true
            function onCloseRequested() { root.closeRequested(); }
            function onSettingsRequested() { root.calendarSettingsRequested(); }
          }
        }

        Component { id: calendarCard; Calendar { property bool live: false; open: live && root.open; Component.onCompleted: live = !root.editing } }
        Component { id: mediaCard; MediaPlayer { property bool live: false; open: live && root.open; Component.onCompleted: live = !root.editing } }
        Component { id: notifCard; NotificationCenter { property bool live: false; open: live && root.open; Component.onCompleted: live = !root.editing } }
        Component { id: clipboardCard; Clipboard { property bool live: false; open: live && root.open; Component.onCompleted: live = !root.editing } }
        Component { id: captureCard; CapturePanel { property bool live: false; open: live && root.open; Component.onCompleted: live = !root.editing } }
        Component {
          id: pluginCard
          PluginPanel {
            property bool live: false
            key: cell.modelData
            monitorName: root.monitorName
            open: live && root.open
            Component.onCompleted: live = true
          }
        }

        Rectangle {
          anchors.fill: parent
          visible: root.editing
          radius: Theme.radiusMd
          color: Theme.subtle
          border.width: 1
          border.color: Theme.ink(0.18)
          Icon { x: 8; anchors.verticalCenter: parent.verticalCenter; code: 0xF01DD; font.pixelSize: Theme.iconMd; color: Theme.fgDim }   // drag-vertical
          Column {
            x: 30
            width: parent.width - x - 10 - (controls.width + 10)
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Label { width: parent.width; elide: Text.ElideRight; text: root.label(cell.modelData); font.pixelSize: Theme.textMd; font.weight: Font.DemiBold }
            Label {
              width: parent.width
              elide: Text.ElideRight
              text: !cell.odd ? root.source(cell.modelData)
                : "Best at " + (root.bestSpan(cell.modelData) > 1 ? "1–" + root.bestSpan(cell.modelData) + " columns" : "1 column")
              font.pixelSize: Theme.textSm
              color: cell.odd ? Theme.warn : Theme.fgDim
            }
          }
        }
        // allow-raw: card tile drag in edit mode
        MouseArea {
          id: dragArea
          anchors.fill: parent
          enabled: root.editing
          preventStealing: true
          cursorShape: cell.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
          drag.target: cell
          drag.minimumX: 0
          drag.maximumX: area.width - cell.width
          drag.minimumY: 0
          drag.maximumY: Math.max(0, area.height - cell.height)
          onPositionChanged: if (drag.active) root.dragTo(cell.modelData, cell.x, cell.y)
          onReleased: {
            root.commit();
            cell.x = Qt.binding(() => cell.r?.x ?? 0);
            cell.y = Qt.binding(() => cell.r?.y ?? 0);
          }
        }
        Row {
          id: controls
          visible: root.editing
          anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
          width: implicitWidth
          height: 28
          spacing: 6
          Segmented {
            id: widths
            visible: root.columns > 1
            width: root.columns * 28 + 6
            height: 28
            fontSize: Theme.textSm
            options: ["1", "2", "3"].slice(0, root.columns)
            value: String(cell.r?.span ?? 1)
            enabledFor: n => {
              const r = root.colRange(cell.modelData, root.columns);
              return Number(n) >= r.min && Number(n) <= r.max;
            }
            weak: n => Number(n) > root.bestSpan(cell.modelData)
            onPicked: n => root.update(cell.modelData, { span: Number(n) })
          }
          Row {
            id: heightCtrl
            readonly property var range: root.rowRange(cell.modelData)
            readonly property int rows: cell.r?.rows ?? 1
            width: 24 + 2 + 48 + 2 + 24
            height: 28
            spacing: 2
            IconButton {
              anchors.verticalCenter: parent.verticalCenter
              size: 24; flat: true; iconSize: Theme.iconSm
              code: 0xF0374   // minus
              tip: "Fewer rows"
              enabled: heightCtrl.rows > heightCtrl.range.min
              onClicked: root.update(cell.modelData, { rows: heightCtrl.rows - 1 })
            }
            Label {
              anchors.verticalCenter: parent.verticalCenter
              width: 48
              horizontalAlignment: Text.AlignHCenter
              text: "Rows " + heightCtrl.rows
              font.pixelSize: Theme.textSm
              color: Theme.fgDim
            }
            IconButton {
              anchors.verticalCenter: parent.verticalCenter
              size: 24; flat: true; iconSize: Theme.iconSm
              code: 0xF0415   // plus
              tip: "More rows"
              enabled: heightCtrl.rows < heightCtrl.range.max
              onClicked: root.update(cell.modelData, { rows: heightCtrl.rows + 1 })
            }
          }
        }
        // Minus badge: removes the card.
        Rectangle {
          visible: root.editing
          x: parent.width - width + 6
          y: -6
          width: 20; height: 20; radius: 10
          color: Theme.card
          border.color: Theme.ink(0.14)
          Icon { anchors.centerIn: parent; code: 0xF0374; font.pixelSize: Theme.iconSm }   // minus
          // allow-raw: card minus badge (edit mode)
          MouseArea { id: minusHit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.remove(cell.modelData) }
          StateLayer { area: minusHit }
        }
      }
    }
  }

  Column {
    id: addCol
    readonly property var rest: root.placeable.filter(n => !root.cards.some(c => c.name === n))
    visible: root.editing && rest.length > 0
    width: parent.width
    spacing: 6
    SectionLabel { text: "ADD" }
    Flow {
      width: parent.width
      spacing: 6
      Repeater {
        model: addCol.rest
        Rectangle {
          id: chip
          required property string modelData
          width: chipRow.implicitWidth + 18; height: 30; radius: Theme.radiusMd
          color: "transparent"
          border.color: Theme.ink(0.25)
          StateLayer { area: chipHit }
          Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 6
            Icon { code: 0xF0415; font.pixelSize: Theme.iconSm; anchors.verticalCenter: parent.verticalCenter }   // plus
            Label { text: root.label(chip.modelData); font.pixelSize: Theme.textMd; color: Theme.fgDim; anchors.verticalCenter: parent.verticalCenter }
          }
          // allow-raw: dashed add-card chip (edit mode)
          MouseArea { id: chipHit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.add(chip.modelData) }
        }
      }
    }
  }

  Label {
    visible: !root.editing && root.shown.length === 0
    width: parent.width
    topPadding: 20
    bottomPadding: 20
    horizontalAlignment: Text.AlignHCenter
    text: "Nothing here yet. Press the pencil to add panels."
    font.pixelSize: Theme.textMd
    color: Theme.fgDim
  }

  UndoBar { job: Undo.dashboard; text: "Dashboard reset" }
}
