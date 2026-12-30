pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import qs
import qs.bar
import qs.services

// Center island panel that shows other panels as cards (design doc: Dashboard). The pencil turns on edit
// mode: cards collapse to name tiles that are dragged, resized (1–3 columns), removed and added.
// Card contents exist only while the Dashboard is open and not being edited.
Popup {
  id: root
  required property string monitorName
  signal closeRequested()
  signal calendarSettingsRequested()
  signal typed(string ch)   // a character no card took: the launcher starts with it

  readonly property int colW: 380
  readonly property int gap: 10
  readonly property int tileH: 48
  readonly property var builtins: ({ calendar: "Calendar", media: "Now playing", notif: "Notifications", clipboard: "Clipboard", capture: "Capture" })
  // Panels that can be placed: the built-in ones above and plugin panels an island element opens.
  readonly property var pluginKeys: {
    const openers = Plugins.keys("island").map(e => Plugins.part(e).panel);
    return Plugins.keys("panel").filter(k => openers.includes(k));
  }
  readonly property var placeable: Object.keys(builtins).concat(pluginKeys)
  function label(name) {
    if (builtins[name]) return builtins[name];
    const p = Plugins.part(name);
    const title = Plugins.plugin(p?.plugin ?? "")?.name ?? name;
    return pluginKeys.filter(k => Plugins.part(k).plugin === p?.plugin).length > 1 ? title + " · " + p.name : title;
  }
  function source(name) { return builtins[name] ? "irori" : Plugins.part(name)?.plugin ?? ""; }

  // Saved as { columns, cards: [{ name, col, span }] }. Cards of switched-off plugins stay in the list.
  readonly property var saved: Config.s.dashboard ?? ({})
  readonly property var cards: saved.cards ?? [{ name: "calendar", col: 0, span: 1 }, { name: "media", col: 1, span: 1 }, { name: "notif", col: 1, span: 1 }]
  readonly property int maxCols: Math.max(1, Math.min(3, Math.floor((Screen.width - 2 * pad - 40 + gap) / (colW + gap))))
  readonly property int columns: Math.max(1, Math.min(maxCols, saved.columns ?? 2))
  function save(list, cols) { Config.set("dashboard", { columns: cols ?? saved.columns ?? 2, cards: list }); }
  function reset() {
    const old = Config.s.dashboard;
    Undo.dashboard.reset(() => Config.set("dashboard", {}), () => Config.set("dashboard", old));
  }
  function fit(c, n) {
    const span = Math.max(1, Math.min(c.span ?? 1, n));
    return { name: c.name, col: Math.max(0, Math.min(c.col ?? 0, n - span)), span: span };
  }

  // Recommended widths come from the panel's own width: one column always, more when it is wider than a column.
  property var natural: ({})
  function setNatural(name, w) { natural = Object.assign({}, natural, { [name]: w }); }
  function bestSpan(name) { return Math.min(3, Math.max(1, Math.ceil(((natural[name] ?? colW) + gap) / (colW + gap)))); }

  property bool editing: false
  property var temp: null   // shown cards while one is dragged
  readonly property var shown: (temp ?? cards.filter(c => placeable.includes(c.name))).map(c => fit(c, columns))
  property var heights: ({})
  function setHeight(name, h) { if (heights[name] !== h) heights = Object.assign({}, heights, { [name]: h }); }

  // Each card goes under everything above it in the columns it covers.
  function layout(list) {
    const bottom = Array(columns).fill(0);
    const rects = {};
    for (const c of list) {
      const y = Math.max(...bottom.slice(c.col, c.col + c.span));
      const h = editing ? tileH : heights[c.name] ?? 0;
      rects[c.name] = { x: c.col * (colW + gap), y: y, w: c.span * (colW + gap) - gap, h: h, span: c.span };
      if (h > 0) for (let i = c.col; i < c.col + c.span; i++) bottom[i] = y + h + gap;
    }
    return { rects: rects, bottom: bottom, height: Math.max(0, ...bottom.map(b => b - gap)) };
  }
  readonly property var placed: layout(shown)

  function update(name, change) { save(cards.map(c => c.name === name ? fit(Object.assign({}, c, change), columns) : c)); }
  function remove(name) { save(cards.filter(c => c.name !== name)); }
  function add(name) {
    const col = placed.bottom.indexOf(Math.min(...placed.bottom));
    save(cards.concat([{ name: name, col: col, span: 1 }]));
  }
  function dragTo(name, x, y) {
    const me = shown.find(c => c.name === name);
    const moved = { name: name, col: Math.max(0, Math.min(columns - me.span, Math.round(x / (colW + gap)))), span: me.span };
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

  width: columns * (colW + gap) - gap + 2 * pad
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
          active: cell.here && !root.editing && (root.open || root.opacity > 0)
          sourceComponent: cell.builtin ?? pluginCard
          // Deferred: a card can change height while `placed` is still being evaluated (a binding loop).
          function report() { if (item) root.setHeight(cell.modelData, height); }
          onHeightChanged: Qt.callLater(report)
          // Cards are rebuilt when the plugin list changes, and some take the keyboard as they are built.
          onLoaded: Qt.callLater(root.takeKeys)
          Binding { target: view.item; property: "width"; value: cell.width; when: view.item !== null }
          Connections {
            target: view.item
            ignoreUnknownSignals: true
            function onCloseRequested() { root.closeRequested(); }
            function onSettingsRequested() { root.calendarSettingsRequested(); }
          }
        }

        // Edit mode: the panel is built closed (never active) only to read its own width, then shown as a tile.
        Loader {
          visible: false
          active: cell.here && root.editing && !!cell.builtin
          sourceComponent: cell.builtin ?? null
          onLoaded: root.setNatural(cell.modelData, item.width)
        }
        Loader {
          visible: false
          active: cell.here && root.editing && !cell.builtin
          sourceComponent: Item {
            id: probe
            readonly property var part: Plugins.part(cell.modelData)
            PluginApi { id: probeApi; pluginId: probe.part?.plugin ?? ""; partName: probe.part?.name ?? ""; monitor: root.monitorName }
            Loader {
              Component.onCompleted: if (probe.part) setSource(probe.part.url, { api: probeApi })
              onLoaded: root.setNatural(cell.modelData, Math.max(260, Math.min(560, (item.implicitWidth || item.width) + (item.flush === true ? 0 : 28))))
            }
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
            width: parent.width - x - 10 - (widths.visible ? widths.width + 10 : 0)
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
        Segmented {
          id: widths
          visible: root.editing && root.columns > 1
          anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
          width: root.columns * 28 + 6
          height: 28
          fontSize: Theme.textSm
          options: ["1", "2", "3"].slice(0, root.columns)
          value: String(cell.r?.span ?? 1)
          weak: n => Number(n) > root.bestSpan(cell.modelData)
          onPicked: n => root.update(cell.modelData, { span: Number(n) })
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
