pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import qs
import qs.state
import qs.popups
import qs.services

// One per screen. States: Hidden (nothing), Peek (changed blocks for peekMs), Shown (hover).
// Popups live inside the islands (Island.panels) and extend them downward.
PanelWindow {
  id: bar
  property bool triggerHovered: false
  property real triggerX: 0
  property bool sideL: false   // left / right edge strips (Edge islands: Vertical)
  property bool sideR: false
  // Not Hyprland.monitorFor(): it isn't re-evaluated, and a monitor that ends a mirror can be dropped
  // and tracked again after its screen (and this bar) appeared, which left the bar without islands.
  readonly property HyprlandMonitor monitor: Hyprland.monitors.values.find(m => m.name === screen?.name) ?? null

  anchors { top: true; left: true; right: true }
  // Everything outside `mask` is click-through. While the islands are revealed the window is the whole
  // screen tall, so an open panel of any height fits and a panel that stays open (held, or Control
  // Center edit mode) can catch a click outside it (Settings also dims it).
  // It must not resize as a panel opens: Hyprland draws the first frames of the resized buffer
  // squeezed into the old size, and the islands seemed to vanish for 2–3 frames. It grows when the
  // islands start to slide in (still faded out) and shrinks once they have slid away.
  // Hidden (Peek, toast, OSD): as tall as the tallest island + 40, at least 560px, at most the screen.
  implicitHeight: tall ? screen.height
    : Math.min(screen.height, Math.max(560, Math.max(left.height, center.height, right.height) + 40))
  readonly property bool wantTall: up || revL.shown || revC.shown || revR.shown || catchOutside || hinting
  property bool tall: false
  onWantTallChanged: if (wantTall) { shrinkTimer.stop(); tall = true; } else shrinkTimer.restart()
  Component.onCompleted: tall = wantTall
  Timer { id: shrinkTimer; interval: Theme.motionSlow + 100; onTriggered: bar.tall = false }
  // A panel opened from IPC / a keybind while the bar is hidden (Print, Super+V, the launcher key) would
  // show its island in the same frame as the window grows: it waits until the window has grown and the
  // compositor has drawn a few frames at the new size (the squeeze lasts 2–4 frames after the resize).
  property string deferred: ""
  function openFromRemote(name) {
    if (height >= screen.height) { popup = name; remoteOpen = !!name && !hover.hovered; keyPin(); return; }
    deferred = name;
    tall = true;
    shrinkTimer.stop();
    deferTimer.restart();   // in case the compositor never answers with the new size
  }
  // Super leader on a hidden bar: keys typed while the window grows must not reach the app behind. Take them
  // already (aheadKeys); the first character turns the pending Dashboard into the launcher.
  property string ahead: ""
  readonly property bool typingAhead: deferred === "dashboard" || (deferred === "launcher" && ahead !== "")
  function cancelDeferred() {
    deferred = "";
    deferTimer.stop();
    settleTimer.stop();
    if (!wantTall) shrinkTimer.restart();
  }
  function flushDeferred(force) {
    const n = deferred;
    cancelDeferred();
    if (!n) return;
    if (force) { popup = n; remoteOpen = !hover.hovered; keyPin(); } else openFromRemote(n);
  }
  onHeightChanged: if (deferred && height >= screen.height) settleTimer.restart()
  Timer { id: settleTimer; interval: 80; onTriggered: bar.flushDeferred(false) }
  Timer { id: deferTimer; interval: 300; onTriggered: bar.flushDeferred(true) }
  exclusionMode: ExclusionMode.Ignore
  color: "transparent"
  WlrLayershell.namespace: "qs-bar"
  WlrLayershell.layer: WlrLayer.Overlay
  // Grab keys only while a keyboard-driven panel is open; OnDemand misses the click that opened it.
  // Pin 1 takes the keyboard too (Esc closes any panel); pin 2 lets other windows keep it: the panel gets
  // keys only after it is clicked (OnDemand).
  readonly property bool wantsKeys: keyPopups.includes(popup) || pin === 1 || hinting || tabbing || typingAhead
  WlrLayershell.keyboardFocus: !wantsKeys ? WlrKeyboardFocus.None
    : pin === 2 && !hinting && !tabbing && !typingAhead ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
  readonly property bool grabsKeys: WlrLayershell.keyboardFocus === WlrKeyboardFocus.Exclusive
  onGrabsKeysChanged: BarState.takeKeys(bar, grabsKeys)
  Component.onDestruction: BarState.takeKeys(bar, false)

  property bool shown: false
  // Keyboard hint mode (bar/Hints.qml): labels on every clickable item; keeps all three islands up.
  property bool hinting: false
  property bool tabbing: false   // the Tab focus ring is up (FocusRing.qml)
  property bool synthing: false  // the ring's synthetic click moves the pointer: not the user's
  function sendKey(key, text, modifiers) { synth.key(key, text, modifiers); }
  function sendClick(item) { synth.click(item, bar, () => ring.item?.settleSoon()); }
  readonly property bool pointerInside: hover.hovered
  function pointerAt() { return hover.point.position; }
  property var peekBlocks: ({})
  // The open panel ("" = none): a name in `panels`.
  property string popup: ""
  // Panel registry: name -> the island that shows it, whether it takes the keyboard (keys: wantsKeys),
  // whether its island's row (empty space) opens it on hover (row) and whether Hover open is on by default (hover)
  // and whether it keeps the bar up without hover (held). Enabled plugins' panels ("<id>/<name>",
  // PluginPanel in each island) follow the built-in ones. A panel opened by a button that can move
  // between islands (Settings > Islands) is shown by the island that button is placed in (`openers`).
  readonly property var builtinPanels: ({
    "overview": { island: "left", keys: true, held: true, row: true },
    "dashboard": { island: "center", keys: true, row: true },
    "alttab": { island: "center" },
    "picker": { island: "center", hover: true },
    "launcher": { island: "center", keys: true, held: true },
    "calendar": { island: "center" },
    "clipboard": { island: "center", keys: true, held: true },
    "media": { island: "center" },
    "battery": { island: "right" },
    "capture": { island: "center", held: true },
    "settings": { island: "center", keys: true, held: true },
    "control": { island: "right", row: true, hover: true },
    "power": { island: "right", keys: true },
    "traymenu": { island: "right", keys: true },
    "winmenu": { island: "left", held: true },
    "notif": { island: "right" },
    "rec": { island: "right" }
  })
  readonly property var openers: ({
    "picker": "Wallpaper button", "launcher": "Launcher button", "calendar": "Date and calendar",
    "clipboard": "Clipboard button", "capture": "Capture button", "notif": "Notifications", "traymenu": "System tray",
    "battery": "Battery", "winmenu": "Windows"
  })
  readonly property var panels: {
    const o = {};
    for (const n in builtinPanels)
      o[n] = Object.assign({}, builtinPanels[n], openers[n] ? { island: Config.placeOf(openers[n]) } : {});
    const elements = Plugins.keys("island");
    for (const k of Plugins.keys("panel")) {
      const p = Plugins.part(k);
      // A plugin panel opened by one of its plugin's elements follows that element.
      const opener = elements.find(e => Plugins.part(e).panel === k);
      o[k] = { island: opener ? Config.placeOf(opener) : p.island, keys: p.keys, held: p.held };
    }
    return o;
  }
  // A calendar's gear opens the one calendar plugin's settings page, otherwise Settings > Plugins.
  function calendarSettings() {
    const c = Plugins.calendarPlugins;
    settingsPanel.jump("Plugins", "", c.length === 1 && Plugins.hasSettings(c[0].id) ? c[0].id : "");
    popup = "settings";
  }
  function islandItem(name) { return name === "left" ? left : name === "right" ? right : center; }
  // Where a following panel lives (Island.panelHolder of its button's island) and its x there:
  // centered under the center island, flush with the screen edge under an edge island.
  function holderOf(name) { return islandItem(panels[name]?.island ?? "center").panelHolder; }
  function alignX(holder, w) {
    const e = holder?.edge ?? 0;
    return e === -1 ? 0 : e === 1 ? holder.width - w : Math.round((holder.width - w) / 2);
  }
  function panelNames(test) { return Object.keys(panels).filter(n => test(panels[n])); }
  readonly property var leftPopups: panelNames(p => p.island === "left")
  readonly property var centerPopups: panelNames(p => p.island === "center")
  readonly property var rightPopups: panelNames(p => p.island === "right")
  readonly property var keyPopups: panelNames(p => !!p.keys)
  readonly property var heldPopups: panelNames(p => !!p.held)
  // Pin (design doc: panel pin): 0 closes when the pointer leaves, 1 on an outside click / Esc / its button,
  // 2 only by its button (keybind / IPC toggle included). Remembered per panel in Config.s.panelPins; a panel
  // never pinned starts at 1 if it is `held`, else 0. `pinNow` overrides it until the panel closes: a panel
  // opened from a keybind / IPC starts at least at 1. Hover opens it at its remembered level.
  property int pinNow: -1
  function pinOf(name) { return Config.s.panelPins?.[name] ?? (panels[name]?.held ? 1 : 0); }
  // A panel that is mid-task (its `busy`: CC edit mode / a sub-page, a plugin's api.busy) is at least pin 1 meanwhile.
  readonly property bool busy: {
    if (!popup) return false;
    for (const p of holderOf(popup)?.children ?? []) if (p.open && p.busy) return true;
    return false;
  }
  readonly property int pin: !popup ? 0 : Math.max(busy || busyHold ? 1 : 0, pinNow >= 0 ? pinNow : pinOf(popup))
  // The Alt+Tab panel is up while Alt is held (services/Switcher.qml closes it): no pin, no keyboard.
  readonly property bool stay: pin >= 1 || popup === "alttab"
  function keyPin() { if (popup && popup !== "alttab") pinNow = Math.max(1, pinOf(popup)); }
  function cyclePin() {
    if (!popup) return;
    const p = (pin + 1) % 3;
    pinNow = -1;
    Config.set("panelPins", Object.assign({}, Config.s.panelPins, { [popup]: p }));
  }
  // A panel's own close request (Esc, a finished action) is ignored at pin 2: only its button closes it.
  function closeReq() { if (pin < 2) popup = ""; }
  function toggleHover() { if (popup) Config.set("hoverPanels", Object.assign({}, Config.s.hoverPanels, { [popup]: !hoverOn(popup) })); }
  // Hover open per panel: the panel's own toggle, else its registry default.
  function hoverOn(name) { return Config.s.hoverPanels?.[name] ?? !!panels[name]?.hover; }
  onPinChanged: if (pin === 1 && !keyPopups.includes(popup) && !busy) escKeys.forceActiveFocus()
  // A plugin switched off (or rescanned away) takes its open panel with it; a panel whose button
  // moved to another island (opened from IPC while Settings > Islands changed) closes.
  property string popupAt: ""
  onPanelsChanged: if (popup && (!panels[popup] || panels[popup].island !== popupAt)) popup = ""
  function toggle(name) {
    if (!panels[name] || (popup !== name && toSheet(name, "toggle"))) return;
    popup = popup === name ? "" : name;
  }
  // A panel set to "Always open here" on its bottom island opens (toggle: or closes) that instead.
  function toSheet(name, mode) {
    const key = BarState.sheetFor(name), m = monitor?.name ?? "";
    if (!key) return false;
    disarmHover();   // the pointer still resting on the button must not open its island's row panel (Control Center)
    const isOpen = BarState.sheets[m]?.key === key;
    if (mode !== "open" && isOpen) BarState.closeSheet(m);
    else if (mode !== "close" && !isOpen) BarState.openSheet(key, "", m);
    return true;
  }
  // Tray menu: right click on a tray icon; the same icon again closes it, another icon switches to its menu.
  property SystemTrayItem trayItem: null
  function trayMenu(item) {
    if (popup === "traymenu" && trayItem === item) { popup = ""; return; }
    trayItem = item;
    popup = "traymenu";
  }
  // Window menu: the Windows element; the same window again closes it.
  property string menuWindow: ""
  function windowMenu(address) {
    if (popup === "winmenu" && menuWindow === address) { popup = ""; return; }
    menuWindow = address;
    popup = "winmenu";
  }
  onTrayItemChanged: if (!trayItem && popup === "traymenu") popup = ""
  // A panel opened from IPC or a plugin while the pointer is elsewhere keeps its island up until
  // the pointer has been over the bar once; from then on it hides like a clicked-open panel.
  property bool remoteOpen: false
  onPopupChanged: { tabbing = false; popupAt = panels[popup]?.island ?? ""; pinNow = -1; busyHold = false; disarmHover(); if (!popup) remoteOpen = false; }
  Connections { target: hover; function onHoveredChanged() { if (hover.hovered) bar.remoteOpen = false; } }
  // The workspace on screen: an open special workspace (scratchpad) counts, not the one behind it.
  readonly property HyprlandWorkspace workspace: Hypr.shown(monitor)
  // A full-size bottom island (bar/Sheet.qml) counts as a fullscreen window.
  readonly property bool sheetFull: BarState.sheetFull(monitor?.name)
  readonly property bool fullscreen: sheetFull || (workspace?.hasFullscreen ?? false)
  // The bottom island the open panel can move to ("" = none).
  readonly property string sheetOf: Plugins.part(popup)?.sheet ?? ""
  // "Quiet in fullscreen": no Peek, toast, OSD or visualizer over a fullscreen window.
  readonly property bool quiet: fullscreen && Config.s.fsSuppress
  // Keyboard-opened panels keep the bar up without hover.
  // Hovering a toast keeps the toast (paused), not the bar.
  // An island revealed from a side edge keeps only itself up, not the whole bar.
  // A function, not a property: as a property `held` could read it stale when hover flips and latch `shown`.
  function sideOnly() { return !shown && ((revL.shown && over(left)) || (revR.shown && over(right))); }
  // Control Center edit mode, or its Wi‑Fi / Bluetooth page, keeps its island up, so a drag or typing a
  // password can't fold the panel away: the hide timer waits for it to end (not `held`, which would loop
  // through `shown`); revR covers Per island and the side-edge reveal.
  // Outside clicks close these panels and don't reach the app; other panels let them through and
  // close on their own once the pointer has left.
  readonly property bool catchOutside: pin === 1
  // Direct holds show the bar at once: pointer over the revealed bar, a panel kept up without hover, a hint.
  readonly property bool directHeld: (hover.hovered && !toast.hovered && !sideOnly()) || stay || remoteOpen || hinting
  // Top-edge hover shows the islands after Show delay while hidden; once shown it keeps them up (stops Hide delay).
  property bool topReady: false
  onTriggerHoveredChanged: if (!triggerHovered) topReady = false
  // Per island has its own edge dwell in each Reveal; this covers All islands.
  readonly property bool topEdge: !perIsland && triggerHovered
  readonly property bool topActive: topEdge && (shown || pinned || topReady || Theme.showMs <= 0)
  Timer {
    id: topShow
    interval: Theme.showMs
    running: bar.topEdge && !bar.directHeld && !bar.shown && !bar.pinned && !bar.topReady && Theme.showMs > 0
    onTriggered: if (bar.topEdge) bar.topReady = true
  }
  readonly property bool held: directHeld || topActive
  readonly property bool focused: Hyprland.focusedMonitor === monitor
  // No regular window on this monitor's workspace: the islands stay up (no exclusive zone).
  readonly property bool empty: (workspace?.toplevels?.values.length ?? 1) === 0
  // Islands stay up without hover: auto-hide off (except over fullscreen), or an empty desktop.
  readonly property bool pinned: (!Config.s.autoHide && !fullscreen) || (empty && Config.s.emptyShow && !sheetFull)
  readonly property bool up: shown || pinned
  // A plugin's held panel (api.hold): open under its island while no other panel is, the island in its
  // short form without hover. Never over a fullscreen window; a plugin switched off drops it.
  readonly property string rest: {
    const k = BarState.rests[monitor?.name ?? ""] ?? "";
    return k && panels[k] && !fullscreen ? k : "";
  }
  readonly property string restAt: rest && !popup ? panels[rest].island : ""
  readonly property bool restRow: !!restAt && (BarState.rows[monitor?.name ?? ""] ?? false)

  // Reveal: Per island. The trigger is split into thirds and each island has its own hold and
  // hide delay; Peek, toast, OSD and REC are unchanged. Pinned bars keep all three up.
  readonly property bool perIsland: Config.s.reveal === "Per island" && !pinned
  // Edge islands "Vertical": the left / right screen edges reveal their own island under either Reveal mode.
  readonly property bool sideReveal: Config.s.edgeLayout === "Vertical" && !pinned
  // Center island width "1/3 screen": the island and its hidden visualizer sliver are at least a third of the screen.
  readonly property real centerMin: Config.s.centerWidth === "1/3 screen" ? Math.ceil(width / 3) : 0
  readonly property string zone: !triggerHovered ? ""
    : triggerX < width / 3 ? "left" : triggerX < width * 2 / 3 ? "center" : "right"
  function over(i) {
    const p = hover.point.position;
    return hover.hovered && p.x >= i.x && p.x < i.x + i.width && p.y < i.y + i.height;
  }
  // Hover open, per panel (hoverOn, toggled by the button left of the pin): resting 0.4 s on a panel's
  // button opens it, unpinned; from an unpinned open panel it switches. A `row` panel (Overview, Control Center)
  // opens from its island's row. After a panel opens the target has to change (the pointer leaves it)
  // before hover opens anything again, so Esc / a click doesn't reopen it.
  // The row panel (registry `row`) of the island under the pointer.
  readonly property string rowHover: {
    for (const i of [left, center, right]) if (i.show && over(i))
      return panelNames(p => p.row && p.island === (i === left ? "left" : i === right ? "right" : "center"))[0] ?? "";
    return "";
  }
  readonly property string hoverButton: left.hoverPanel || center.hoverPanel || right.hoverPanel
  readonly property string hoverTarget: hoverButton && panels[hoverButton] && hoverOn(hoverButton) && !BarState.sheetFor(hoverButton)
      && (!popup || (pin === 0 && popup !== hoverButton)) ? hoverButton
    : popup ? ""
    : rowHover && hoverOn(rowHover) ? rowHover : ""
  property bool hoverArmed: true
  // Re-arm when the pointer moves to another button / row, not when the panel closing flips `hoverTarget`
  // (closing a panel by clicking its button must not reopen it while the pointer rests there).
  readonly property string hoverKey: hoverButton || rowHover
  // Settled for a moment: a window opening under the pointer makes it leave the bar and come back at once.
  property string spentKey: ""
  function disarmHover() { hoverArmed = false; spentKey = hoverKey; }
  onHoverKeyChanged: rearm.restart()
  Timer { id: rearm; interval: 100; onTriggered: if (bar.hoverKey !== bar.spentKey) bar.hoverArmed = true }
  onHoverTargetChanged: { if (hoverTarget) openHover.restart(); else openHover.stop(); }
  Timer {
    id: openHover
    interval: 400
    onTriggered: {
      const n = bar.hoverTarget;
      if (!n || !bar.hoverArmed) return;
      bar.popup = n;
      bar.disarmHover();
    }
  }
  component Reveal: Item {
    property bool held          // non-edge hold: pointer on the island, hint, held panel
    property bool edge          // pointer on the edge strip that reveals this island
    property bool edgeReady: false
    property bool shown
    property var popups: []
    // Edge hover reveals only after Show delay; while shown (during Hide delay) it holds at once.
    readonly property bool active: held || (edge && (shown || edgeReady || Theme.showMs <= 0))
    onEdgeChanged: if (!edge) edgeReady = false
    Timer {
      id: showDelay
      interval: Theme.showMs
      running: parent.edge && !parent.shown && !parent.held && !parent.edgeReady && Theme.showMs > 0
      onTriggered: if (parent.edge) parent.edgeReady = true
    }
    // Per island / the side-edge reveal switching off (the desktop became empty, so the bar is pinned)
    // also drops `active`: reset without the delay, which would close an open panel still under the cursor.
    // While either is on, keep the delay: moving from a side-edge strip onto its island drops `sideL/R`
    // before the bar sees the pointer, and an instant reset hid the island before it could be entered.
    onActiveChanged: {
      if (active) { shown = true; delay.stop(); }
      else if (!shown) delay.stop();
      else if (bar.perIsland || bar.sideReveal) delay.restart();
      else { delay.stop(); shown = false; }
    }
    Timer {
      id: delay
      interval: Theme.hideMs
      // A held panel (e.g. Overview) opened from a side-revealed island stays: it closes on an outside click.
      onTriggered: {
        parent.shown = false;
        if (parent.popups.includes(bar.popup) && !bar.stay) bar.popup = "";
      }
    }
  }
  Reveal {
    id: revL
    popups: bar.leftPopups
    edge: (bar.perIsland && bar.zone === "left") || (bar.sideReveal && bar.sideL)
    held: bar.hinting || (bar.perIsland && (bar.over(left)
      || (bar.leftPopups.includes(bar.popup) && (bar.stay || bar.remoteOpen))))
      || (bar.sideReveal && revL.shown && bar.over(left))
      || ((bar.perIsland || bar.sideReveal) && bar.stay && bar.leftPopups.includes(bar.popup))
  }
  Reveal {
    id: revC
    popups: bar.centerPopups
    edge: bar.perIsland && bar.zone === "center"
    held: bar.hinting || bar.perIsland && (bar.over(center)
      || (bar.centerPopups.includes(bar.popup) && (bar.stay || bar.remoteOpen)))
  }
  Reveal {
    id: revR
    popups: bar.rightPopups
    edge: (bar.perIsland && bar.zone === "right") || (bar.sideReveal && bar.sideR)
    held: bar.hinting || (bar.perIsland && (bar.over(right) && !toast.hovered))
      || (bar.sideReveal && revR.shown && bar.over(right) && !toast.hovered)
      || (bar.perIsland && bar.rightPopups.includes(bar.popup) && bar.remoteOpen)
      || ((bar.perIsland || bar.sideReveal) && bar.stay && bar.rightPopups.includes(bar.popup))
  }
  readonly property bool shownL: perIsland ? revL.shown : shown || revL.shown
  readonly property bool shownC: perIsland ? revC.shown : shown
  readonly property bool shownR: perIsland ? revR.shown : shown || revR.shown

  onHeldChanged: {
    if (perIsland) return;
    if (held) { shown = true; hideTimer.stop(); }
    else hideTimer.restart();
  }
  Timer {
    id: hideTimer
    interval: Theme.hideMs
    onTriggered: { bar.shown = false; bar.popup = ""; }
  }
  // A panel that stops being busy (back from a page, edit mode done) keeps pin 1 until the pointer has been over
  // its island: the shorter main view can leave the pointer outside.
  property bool busyHold: false
  readonly property bool overOpen: !!popupAt && over(islandItem(popupAt))
  onBusyChanged: busyHold = !busy && !!popup && !overOpen
  onOverOpenChanged: if (overOpen) busyHold = false
  Timer { id: peekTimer; interval: Theme.peekMs; onTriggered: bar.peekBlocks = ({}) }

  // Peek is suppressed over fullscreen windows; hover still works (Overlay layer).
  function peek(block) {
    if (quiet) return;
    peekBlocks = Object.assign({}, peekBlocks, { [block]: true });
    peekTimer.restart();
  }
  Connections {
    target: BarState
    function onPeekRequested(monitor, block) { if (monitor === bar.monitor?.name) bar.peek(block); }
    // toggle / open / close / panel (BarState.panel): a closed or unknown name is left alone by close.
    function onPanelRequested(monitor, name, mode) {
      if (monitor !== bar.monitor?.name || (name ? !bar.panels[name] : mode !== "close")) return;
      const isOpen = name ? bar.popup === name || bar.deferred === name : !!(bar.popup || bar.deferred);
      if (mode === "close" || (mode === "toggle" && isOpen)) {
        if (isOpen) { bar.cancelDeferred(); bar.popup = ""; }
        else if (name) bar.toSheet(name, "close");
      } else if (mode === "panel" || isOpen || !bar.toSheet(name, mode)) bar.openFromRemote(name);
    }
    // `panel pin <name> 0|1|2|cycle`: a closed panel keeps the level for its next opening.
    function onPinRequested(monitor, name, level) {
      if (monitor !== bar.monitor?.name || !bar.panels[name]) return;
      const cur = bar.popup === name ? bar.pin : bar.pinOf(name);
      const p = level === "cycle" ? (cur + 1) % 3 : Number(level);
      if (![0, 1, 2].includes(p)) return;
      if (bar.popup === name) bar.pinNow = -1;
      Config.set("panelPins", Object.assign({}, Config.s.panelPins, { [name]: p }));
    }
    // `qs ipc call settings page <name>`: open Settings on that page.
    function onSettingsPageRequested(monitor, page) {
      if (monitor !== bar.monitor?.name) return;
      const name = Object.keys(settingsPanel.sections).find(k => k.toLowerCase() === page.toLowerCase());
      if (name) settingsPanel.jump(name, "");
      bar.openFromRemote("settings");
    }
    function onPluginSettingsRequested(monitor, id) {
      if (monitor !== bar.monitor?.name || !Plugins.hasSettings(id)) return;
      settingsPanel.jump("Plugins", "", id);
      bar.openFromRemote("settings");
    }
    function onLeaderRequested(monitor) {
      if (monitor !== bar.monitor?.name) return;
      if (bar.hinting) {
        bar.hinting = false;
        if (bar.popup === "dashboard") bar.popup = "";
      }
      else if (bar.popup === "launcher") bar.popup = "";
      else if (bar.popup === "dashboard") bar.hinting = true;
      else {
        bar.ahead = "";
        bar.openFromRemote("dashboard");
        if (bar.deferred) aheadKeys.forceActiveFocus();
      }
    }
    function onHintsRequested(monitor, mode) {
      if (monitor !== bar.monitor?.name) return;
      bar.hinting = mode === "toggle" ? !bar.hinting : mode === "on";
    }
  }

  // Overlap (design doc: island overlap): a panel that grows over another island sends that island up until the
  // panel closes or narrows. Islands all hang from the top edge, so only the horizontal spans are compared,
  // fillets included, at the widths the islands are heading for. Only an island with an open panel covers.
  // Plain bindings: nothing polls.
  readonly property bool wantL: shownL || pinned || !!peekBlocks.left || restAt === "left"
  readonly property bool wantC: shownC || !!peekBlocks.center || (pinned && !osd.show) || (restAt === "center" && !osd.show)
  readonly property bool wantR: shownR || !!peekBlocks.right || Capture.recording || (pinned && !toast.show) || (restAt === "right" && !toast.show)
  // A covering island is read without the toast / OSD swap (they never hold a panel), so the bindings don't loop.
  function covers(by, edge, w) {
    const up = by === left ? wantL
      : by === center ? shownC || !!peekBlocks.center || pinned || restAt === "center"
      : shownR || !!peekBlocks.right || Capture.recording || pinned || restAt === "right";
    if (!up || !by.openPanel) return false;
    const a = span(by.edge, by.targetWidth), b = span(edge, w);
    return a[0] < b[1] && b[0] < a[1];
  }
  // [from, to) of an island placed at the left edge (-1), centered (0) or at the right edge (1).
  function span(edge, w) {
    const f = left.fillet;
    if (edge === -1) return [0, w + f];
    if (edge === 1) return [width - w - f, width];
    const x = Math.round((width - w) / 2);
    return [x - f, x + w + f];
  }
  readonly property bool coveredL: covers(center, -1, left.targetWidth) || covers(right, -1, left.targetWidth)
  readonly property bool coveredC: covers(left, 0, center.targetWidth) || covers(right, 0, center.targetWidth)
  readonly property bool coveredR: covers(left, 1, right.targetWidth) || covers(center, 1, right.targetWidth)
  // The toast and the OSD stand where the right / center island would: covered, the toast waits (countdown
  // paused) and the OSD is skipped.
  readonly property bool toastCovered: covers(left, 1, toast.targetWidth) || covers(center, 1, toast.targetWidth)
  readonly property bool osdCovered: covers(left, 0, osd.targetWidth) || covers(right, 0, osd.targetWidth)

  // Hidden + playing: a 288×3 sliver of the center island keeps waving (WaveSliver, its own small window).
  readonly property bool sliver: Visualizer.active && Config.s.vizSliver && !center.show && !osd.show && !quiet && !coveredC

  readonly property int activeWs: monitor?.activeWorkspace?.id ?? 0
  property int lastWs: 0
  property int prevWs: 0
  onActiveWsChanged: {
    prevWs = lastWs;
    lastWs = activeWs;
    if (prevWs > 0 && monitor) BarState.peek("left", monitor.name);
  }

  // Stay Awake (Controls.inhibit): idle-inhibit on this surface; hypridle etc. honour it.
  IdleInhibitor { window: bar; enabled: Controls.inhibit }

  mask: Region {
    Region { item: outside.visible ? outside : null }
    Region { item: left.show ? left : null }
    Region { item: center.show ? center : null }
    Region { item: right.show ? right : null }
    Region { item: toast.show ? toast : null }
    Region { item: osd.show ? osd : null }
  }

  Item {
    id: ringLayer
    anchors.fill: parent
    HoverHandler {
      id: hover
      // A real pointer move takes the Tab ring away.
      property point last
      onPointChanged: {
        const p = point.position;
        if (bar.tabbing && ring.item && !bar.synthing && (p.x !== last.x || p.y !== last.y)) ring.item.back();
        last = p;
      }
    }
    // Tab walks the open panel's controls (keys the focused item left alone end up here).
    Keys.onPressed: event => {
      if ((event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab) || !bar.popup || bar.hinting) return;
      event.accepted = true;
      const d = event.key === Qt.Key_Backtab ? -1 : 1;
      if (bar.tabbing) { ring.item?.move(d); return; }
      bar.tabbing = true;
      const it = ring.item;
      if (!it) return;
      it.bar = bar;
      it.island = bar.popupAt === "left" ? left : bar.popupAt === "right" ? right : center;
      it.start(d);
    }
    Loader {
      id: ring
      anchors.fill: parent
      z: 1000
      active: bar.tabbing
      source: "FocusRing.qml"
    }
    // Esc for a pin-1 panel that has no keys of its own (Calendar, Control Center, …).
    Item {
      id: aheadKeys
      Keys.onPressed: event => {
        if (!bar.typingAhead) return;
        event.accepted = true;
        if (event.key === Qt.Key_Escape) { bar.cancelDeferred(); return; }
        const ch = event.text;
        if (ch.length !== 1 || ch <= " " || ch === "\x7f"
            || (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) return;
        bar.ahead += ch;
        launcher.prefill = bar.ahead;
        bar.deferred = "launcher";
      }
    }
    Item {
      id: escKeys
      Keys.onEscapePressed: bar.closeReq()
    }

    // Behind the islands while a panel that stays open is up: a click outside closes it (and ends
    // Control Center edit mode). Dimmed only for Settings. Islands keep their own clicks (Island.qml).
    Rectangle {
      id: outside
      anchors.fill: parent
      visible: bar.catchOutside
      color: bar.popup === "settings" ? Qt.rgba(0, 0, 0, 0.12) : "transparent"
      // allow-raw: outside-click layer behind the islands, not a control
      MouseArea { anchors.fill: parent; onClicked: bar.popup = "" }
    }

    WorkspaceBlock {
      id: left
      x: 0
      monitorName: bar.monitor?.name ?? ""
      monitor: bar.monitor
      prevWs: bar.prevWs
      show: bar.wantL && !bar.coveredL
      compact: !(bar.shownL || bar.pinned)
      popup: bar.popup
      pin: bar.popup && bar.popupAt === "left" ? bar.pin : -1
      onPinClicked: bar.cyclePin()
      hoverOpen: !!bar.popup && bar.hoverOn(bar.popup)
      onHoverClicked: bar.toggleHover()
      canExpand: !!bar.sheetOf
      onExpandClicked: BarState.openSheet(bar.sheetOf, "", bar.monitor?.name)
      onOverviewClicked: bar.toggle("overview")
      onPanelRequested: name => bar.toggle(name)
      onTrayMenuRequested: item => bar.trayMenu(item)
      onWindowMenuRequested: address => bar.windowMenu(address)
      onMenuRequested: at => { if (Config.s.islandMenu) BarState.openDesk(bar.monitor?.name ?? "", at.x, at.y); }
      onWheeled: n => { if (Config.s.wheelWs) Workspaces.step(bar.monitor, n); }

      panels: [
        Overview {
          monitor: bar.monitor
          screenW: bar.width
          screenH: bar.screen.height
          open: bar.popup === "overview"
          onCloseRequested: bar.closeReq()
        },
        Repeater {
          model: Plugins.keys("panel").filter(k => bar.panels[k]?.island === "left")
          PluginPanel {
            required property string modelData
            key: modelData
            monitorName: bar.monitor?.name ?? ""
            x: 0
            open: bar.popup === modelData || (!bar.popup && bar.rest === modelData)
            resting: !bar.popup && bar.rest === modelData
            onCloseRequested: bar.closeReq()
          }
        }
      ]
    }

    InfoBlock {
      id: center
      x: Math.round((parent.width - width) / 2)
      monitorName: bar.monitor?.name ?? ""
      minWidth: bar.centerMin
      // On an empty desktop the OSD takes its place while it shows.
      // The tool confirm card (popups/ToolConfirm.qml) hangs from the same spot on the focused monitor.
      show: bar.wantC && !bar.coveredC && !(bar.focused && AiTools.asks.length > 0)
      compact: !(bar.shownC || bar.pinned)
      rowHidden: compact && bar.restRow && bar.restAt === "center"
      popup: bar.popup
      pin: bar.popup && bar.popupAt === "center" && bar.popup !== "alttab" ? bar.pin : -1
      onPinClicked: bar.cyclePin()
      hoverOpen: !!bar.popup && bar.hoverOn(bar.popup)
      onHoverClicked: bar.toggleHover()
      canExpand: !!bar.sheetOf
      onExpandClicked: BarState.openSheet(bar.sheetOf, "", bar.monitor?.name)
      // Only while on screen (until faded out): a hidden island would rebuild its path every frame.
      wave: Visualizer.active && !bar.quiet && center.opacity > 0 ? Visualizer.vals : []
      waveAmp: Visualizer.amp
      onClicked: bar.toggle("dashboard")
      onPanelRequested: name => bar.toggle(name)
      onTrayMenuRequested: item => bar.trayMenu(item)
      onWindowMenuRequested: address => bar.windowMenu(address)
      onMenuRequested: at => { if (Config.s.islandMenu) BarState.openDesk(bar.monitor?.name ?? "", at.x, at.y); }
      onWheeled: n => { if (Config.s.wheelWs) Workspaces.step(bar.monitor, n); }

      panels: [
        Dashboard {
          x: Math.round((parent.width - width) / 2)
          monitorName: bar.monitor?.name ?? ""
          open: bar.popup === "dashboard"
          onCloseRequested: bar.closeReq()
          onCalendarSettingsRequested: bar.calendarSettings()
          onTyped: ch => { launcher.prefill = ch; bar.popup = "launcher"; }
        },
        MediaPlayer {
          x: Math.round((parent.width - width) / 2)
          open: bar.popup === "media"
        },
        AltTab {
          x: Math.round((parent.width - width) / 2)
          screenW: bar.screen.width
          open: bar.popup === "alttab" && Switcher.open
        },
        Settings {
          id: settingsPanel
          x: Math.round((parent.width - width) / 2)
          open: bar.popup === "settings"
          onCloseRequested: bar.closeReq()
          // "control-edit": the Control Center, straight into edit mode.
          onPanelRequested: name => {
            bar.popup = name === "control-edit" ? "control" : name;
            if (name === "control-edit") controlCenter.editing = true;
          }
        },
        Repeater {
          model: Plugins.keys("panel").filter(k => bar.panels[k]?.island === "center")
          PluginPanel {
            required property string modelData
            key: modelData
            monitorName: bar.monitor?.name ?? ""
            x: Math.round((parent.width - width) / 2)
            open: bar.popup === modelData || (!bar.popup && bar.rest === modelData)
            resting: !bar.popup && bar.rest === modelData
            onCloseRequested: bar.closeReq()
          }
        }
      ]
    }

    UtilityBlock {
      id: right
      x: parent.width - width
      monitorName: bar.monitor?.name ?? ""
      // A recording keeps it up; with the bar hidden it shrinks to REC, the clock and power.
      // On an empty desktop a toast takes its place while it shows.
      show: bar.wantR && !bar.coveredR
      recOnly: !(bar.shownR || bar.pinned) && !bar.peekBlocks.right && bar.restAt !== "right"
      popup: bar.popup
      pin: bar.popup && bar.popupAt === "right" ? bar.pin : -1
      onPinClicked: bar.cyclePin()
      hoverOpen: !!bar.popup && bar.hoverOn(bar.popup)
      onHoverClicked: bar.toggleHover()
      canExpand: !!bar.sheetOf
      onExpandClicked: BarState.openSheet(bar.sheetOf, "", bar.monitor?.name)
      onClicked: bar.toggle("control")
      onPanelRequested: name => bar.toggle(name)
      onTrayMenuRequested: item => bar.trayMenu(item)
      onWindowMenuRequested: address => bar.windowMenu(address)
      onMenuRequested: at => { if (Config.s.islandMenu) BarState.openDesk(bar.monitor?.name ?? "", at.x, at.y); }
      onWheeled: n => { if (Config.s.wheelWs) Workspaces.step(bar.monitor, n); }

      panels: [
        ControlCenter {
          id: controlCenter
          x: parent.width - width
          open: bar.popup === "control"
          onSettingsRequested: bar.popup = "settings"
          onCloseRequested: bar.closeReq()
        },
        PowerMenu {
          x: parent.width - width
          open: bar.popup === "power"
          onCloseRequested: bar.closeReq()
        },
        RecordingPanel {
          x: parent.width - width
          open: bar.popup === "rec" && Capture.recording
          onCloseRequested: bar.closeReq()
        },
        Repeater {
          model: Plugins.keys("panel").filter(k => bar.panels[k]?.island === "right")
          PluginPanel {
            required property string modelData
            key: modelData
            monitorName: bar.monitor?.name ?? ""
            x: parent.width - width
            open: bar.popup === modelData || (!bar.popup && bar.rest === modelData)
            resting: !bar.popup && bar.rest === modelData
            onCloseRequested: bar.closeReq()
          }
        }
      ]
    }

    // Panels opened by a button that can move between islands (Settings > Islands): each lives in the
    // panel holder of its button's island and is reparented when the button moves (only then).
    WallpaperPicker {
      id: picker
      parent: bar.holderOf("picker")
      x: bar.alignX(parent, width)
      open: bar.popup === "picker"
    }
    Launcher {
      id: launcher
      parent: bar.holderOf("launcher")
      x: bar.alignX(parent, width)
      open: bar.popup === "launcher"
      onCloseRequested: bar.closeReq()
      settingsIndex: settingsPanel.searchIndex
      // A Settings page or row picked in the search: Settings takes this panel's place.
      onSettingsRequested: (sec, label, plugin) => { settingsPanel.jump(sec, label, plugin); bar.popup = "settings"; }
    }
    Calendar {
      parent: bar.holderOf("calendar")
      x: bar.alignX(parent, width)
      open: bar.popup === "calendar"
      // The gear opens the one calendar plugin's settings page, otherwise Settings > Plugins.
      onSettingsRequested: bar.calendarSettings()
    }
    Clipboard {
      parent: bar.holderOf("clipboard")
      x: bar.alignX(parent, width)
      open: bar.popup === "clipboard"
      onCloseRequested: bar.closeReq()
    }
    CapturePanel {
      parent: bar.holderOf("capture")
      x: bar.alignX(parent, width)
      open: bar.popup === "capture"
      onCloseRequested: bar.closeReq()
    }
    NotificationCenter {
      parent: bar.holderOf("notif")
      x: bar.alignX(parent, width)
      open: bar.popup === "notif"
    }
    BatteryPanel {
      parent: bar.holderOf("battery")
      x: bar.alignX(parent, width)
      open: bar.popup === "battery" && Battery.present
    }
    WindowMenu {
      parent: bar.holderOf("winmenu")
      x: bar.alignX(parent, width)
      address: bar.menuWindow
      open: bar.popup === "winmenu"
      onCloseRequested: bar.closeReq()
    }
    TrayMenu {
      parent: bar.holderOf("traymenu")
      x: bar.alignX(parent, width)
      item: bar.trayItem
      open: bar.popup === "traymenu"
      onCloseRequested: bar.closeReq()
    }

    // Toasts and the OSD take the place of the right / center island unless the bar is shown,
    // on the focused monitor only; neither shows over a fullscreen window (like Peek).
    Toast {
      id: toast
      x: parent.width - width
      active: bar.focused && !bar.shownR && !bar.peekBlocks.right && !Capture.recording && !bar.quiet && !bar.toastCovered
      waiting: bar.toastCovered
    }
    Osd {
      id: osd
      x: Math.round((parent.width - width) / 2)
      allowed: bar.focused && !bar.shownC && !bar.quiet && !bar.osdCovered
    }

    TipLayer {}

    Synth { id: synth }

    // Hint mode: loaded on first use only (it pulls in QtTest for the synthetic clicks).
    Loader {
      anchors.fill: parent
      z: 1000
      active: bar.hinting
      source: "Hints.qml"
      onLoaded: { item.bar = bar; item.scope = parent; item.start(); }
    }
  }
}
