# irori

A [Quickshell](https://quickshell.outfoxxed.me/) shell for Hyprland.

> *Irori* (囲炉裏) is the sunken hearth of a traditional Japanese home, where people gather around the fire. In irori, islands gather around the edges of your screen, and at the center, the energy to bring new ideas to life rises like a flame.

![irori: islands drop from the top edge, peek on events, Control Center, launcher and wallpaper-driven accent](docs/media/hero.webp)

**Introduction video** (2.5 min, with sound)

https://github.com/user-attachments/assets/0ddb405d-265b-42e6-8ed9-2d59687fb909

<details>
<summary>日本語版</summary>

https://github.com/user-attachments/assets/df039f4d-5a8f-48b6-9d28-b57fd9d3e2a7

</details>

Full quality (1080p60, about 100 MB each): [English](https://github.com/SeitaHigashi/irori/releases/download/introduction-video/irori-introduction-en.mp4) · [日本語](https://github.com/SeitaHigashi/irori/releases/download/introduction-video/irori-introduction.mp4)

Three "islands" hang from the top edge of the screen and stay out of the way. They drop down only when
you hover the top edge or when something happens: a workspace switch, a track change, a notification.
They are drawn in translucent white, with an accent color taken from the wallpaper.

## Features

- **Three islands**: left, center and right hang from the top edge. How they reveal (all together or
  one per island) and how long they stay are configurable; Settings > Islands puts builtin and plugin
  elements on any island, or on none ("Not on an island")
- **Peek on events**: workspace switches, the playing track, the volume OSD, notification toasts and more
- **Panels**: click an island to open a panel below it; Settings > Islands picks which panel each island's empty row opens
  (Overview, Dashboard, Control Center by default, any standalone panel of that island, or none)
  - Control Center (Wi-Fi, Bluetooth, night light, volume and mic, brightness, Do Not Disturb); an edit mode
    reorders and hides its tiles and rows
  - Media player (MPRIS, artwork) and an audio visualizer (cava)
  - Notification center (Quickshell itself is the notification daemon)
  - Calendar (events from calendar plugins, e.g. [irori-notion-calendar](https://github.com/SeitaHigashi/irori-notion-calendar))
  - Power menu (lock with hyprlock) and system tray
  - Dashboard: a center island panel that shows other panels as cards, 1–3 columns, arranged in an edit mode
    where each card can be resized in columns and rows within its panel's limits
- **Desktop widgets**: keep Calendar, Now playing, Notifications, Clipboard, Capture or plugin panels / widgets on the
  wallpaper behind the windows, per monitor; right click the wallpaper → **Desktop widgets…** to drag, resize
  from the corner, remove and add them. They snap to the centered standard grid — 380px columns (190px halfway)
  and 110px rows (100px + 10px gap, 55px halfway) — with grid guidelines in edit mode. They are paused (unloaded and hidden) by low battery mode and under fullscreen windows / captures
- **Launcher**: launch apps, `>` runs a shell command, `=` evaluates arithmetic (Enter copies the result);
  vim insert-mode keys pick results (Ctrl+N / Ctrl+P, Ctrl+Y runs, Ctrl+E closes, Ctrl+W / Ctrl+U / Ctrl+H edit)
- **Mouse only**: the left island lists open windows (go to, maximize, close, send to a workspace), the Overview
  closes and drags windows, the launcher shows every app with pinned ones first, right click on the wallpaper (or an
  island's empty space) opens a menu, the wheel over an island row switches workspaces (Settings > Mouse & windows),
  and the wheel over the volume raises or lowers the volume
- **Clipboard history** (cliphist) and **screenshots / screen recording** (grim, slurp, wf-recorder)
- **Polkit agent**
- **Theme sync**: matugen generates a palette from the wallpaper and applies it to Hyprland borders,
  GTK, Qt, terminals, Neovim and more
- **Settings panel**: every setting lives in a single JSON file
- **Automations**: in Settings > Automations, pick a trigger (a time, a notification, network, media, a window,
  the Pomodoro timer…) and the actions to run (Do Not Disturb, night light, volume, a command, a plugin action…);
  plugins can add triggers and actions (see [Automations](#automations))
- **Plugins**: island elements, Control Center tiles and sliders, panels, sheets and desktop widgets from `~/.config/irori/plugins`
  (see [Plugins](#plugins))

## Screenshots

<table>
<tr><td width="50%"><img src="docs/media/reveal.webp" alt="Hover the top edge and the islands drop down"><br><sub>Hover the top edge and the islands drop down</sub></td><td width="50%"><img src="docs/media/peek.webp" alt="Events peek in: workspace switches, tracks, volume, toasts"><br><sub>Events peek in: workspace switches, tracks, volume, toasts</sub></td></tr>
<tr><td width="50%"><img src="docs/media/cc.webp" alt="Control Center: tiles and sliders"><br><sub>Control Center: tiles and sliders</sub></td><td width="50%"><img src="docs/media/launcher.webp" alt="Launcher: apps, shell commands, arithmetic"><br><sub>Launcher: apps, <code>&gt;</code> shell commands, <code>=</code> arithmetic</sub></td></tr>
<tr><td width="50%"><img src="docs/media/theme.webp" alt="Change the wallpaper and the accent follows"><br><sub>Change the wallpaper and the accent follows</sub></td><td width="50%"><img src="docs/media/viz.webp" alt="Audio visualizer on the center island (zoomed)"><br><sub>Audio visualizer on the center island (zoomed)</sub></td></tr>
<tr><td width="50%"><img src="docs/media/cc-edit-drag.webp" alt="Control Center edit mode: drag tiles, hide tiles and rows"><br><sub>Control Center edit mode: drag tiles, hide tiles and rows</sub></td><td width="50%"><img src="docs/media/plugins.webp" alt="Plugins: switch one on, then its element, tile and panel appear"><br><sub>Plugins: switch one on, then its element, tile and panel appear</sub></td></tr>
</table>

<details>
<summary>More screenshots</summary>

<table>
<tr><td width="50%"><img src="docs/media/control-center.webp" alt="Control Center"><br><sub>Control Center</sub></td><td width="50%"><img src="docs/media/media-player.webp" alt="Media player with artwork"><br><sub>Media player with artwork</sub></td></tr>
<tr><td width="50%"><img src="docs/media/notification-center.webp" alt="Notification center with reply actions"><br><sub>Notification center with reply actions</sub></td><td width="50%"><img src="docs/media/calendar.webp" alt="Calendar with events from Notion"><br><sub>Calendar with events from Notion</sub></td></tr>
<tr><td width="50%"><img src="docs/media/launcher-calc.webp" alt="Launcher calculator"><br><sub>Launcher calculator</sub></td><td width="50%"><img src="docs/media/clipboard.webp" alt="Clipboard history"><br><sub>Clipboard history</sub></td></tr>
<tr><td width="50%"><img src="docs/media/capture.webp" alt="Screenshot and screen recording"><br><sub>Screenshot and screen recording</sub></td><td width="50%"><img src="docs/media/polkit.webp" alt="Polkit agent"><br><sub>Polkit agent</sub></td></tr>
<tr><td width="50%"><img src="docs/media/power-menu.webp" alt="Power menu"><br><sub>Power menu</sub></td><td width="50%"><img src="docs/media/theme-fern.webp" alt="Wallpaper picker and theme sync"><br><sub>Wallpaper picker and theme sync</sub></td></tr>
<tr><td width="50%"><img src="docs/media/settings-appearance.webp" alt="Settings: Appearance"><br><sub>Settings: Appearance</sub></td><td width="50%"><img src="docs/media/edge-vertical.webp" alt="Edge islands laid out vertically"><br><sub>Edge islands laid out vertically</sub></td></tr>
<tr><td width="50%"><img src="docs/media/per-island.webp" alt="Reveal per island: only the hovered island drops"><br><sub>Reveal per island: only the hovered island drops</sub></td><td width="50%"><img src="docs/media/cc-edit.webp" alt="Control Center edit mode"><br><sub>Control Center edit mode</sub></td></tr>
<tr><td width="50%"><img src="docs/media/plugins-settings.webp" alt="Settings: Plugins"><br><sub>Settings: Plugins</sub></td><td width="50%"><img src="docs/media/plugin-panel.webp" alt="The sample Pomodoro plugin: element and panel"><br><sub>The sample Pomodoro plugin: element and panel</sub></td></tr>
</table>

</details>

## Requirements

- Hyprland 0.57+ (Lua config) and Quickshell 0.3+
- Tools used by individual features: `awww` (formerly swww), `matugen`, `cava`, `cliphist`, `wl-clipboard`,
  `grim`, `slurp`, `wf-recorder`, `hyprsunset`, `brightnessctl`, `hyprlock`, `libnotify`, `jq`, `curl`, `libsecret`
- Fonts: Inter, JetBrains Mono Nerd Font
- Volume, network and battery come from PipeWire, NetworkManager and UPower (the battery opens a panel with power use, a
  6 h chart and health; on AC the power use is a rough estimate from RAPL `psys`, shown only if your user can read it)

See [`qs-dev.nix`](qs-dev.nix) for the full set installed in the dev VM.

## Usage

Put (or symlink) `quickshell/` at `~/.config/quickshell` and start it from Hyprland. irori needs
Hyprland 0.57 or newer with the Lua config (`hyprland.lua`); the older hyprlang config is not supported.

```lua
hl.on("hyprland.start", function()
    hl.exec_cmd("qs")
    hl.exec_cmd("awww-daemon")
    hl.exec_cmd("wl-paste --watch cliphist store")
end)

local function qs(call) return hl.dsp.exec_cmd("qs ipc call " .. call) end
hl.bind("SUPER + SUPER_L", qs("launcher toggle"), { release = true })
hl.bind("SUPER + V", qs("clipboard toggle"))
hl.bind("Print", qs("capture toggle"))
hl.bind("SUPER + SHIFT + S", qs("capture screenshot region"))
hl.bind("XF86Display", qs("display cycle"))
```

With Nix and home-manager, `programs.irori.enable` does the first part for you: it links the QML at
`~/.config/quickshell` and runs the shell as the user service `irori.service` (drop `hl.exec_cmd("qs")` then).
The service starts with Hyprland (`hyprland-session.target`, from home-manager's Hyprland module) and a
`home-manager switch` / `nixos-rebuild switch` restarts it only when irori, its plugins or Quickshell changed.

```nix
{
  inputs.irori.url = "github:SeitaHigashi/irori";
  # in your home-manager configuration:
  imports = [ inputs.irori.homeManagerModules.default ];
  programs.irori.enable = true;
  # The service sees only the systemd user environment: pass it the whole session (input method, Qt theme, ...).
  wayland.windowManager.hyprland.systemd.variables = [ "--all" ];
}
```

Blur behind the islands is set on the layer namespace `qs-bar`:

```lua
hl.layer_rule({ match = { namespace = "qs-bar" }, blur = true, ignore_alpha = 0.1 })
```

IPC (`qs ipc call <target> <function>`):

| Target | Functions |
|---|---|
| `panel` | `toggle <name>`, `open <name>`, `close <name>` (`close ""` closes any open panel). Names: `launcher`, `clipboard`, `capture`, `settings`, `overview`, `control`, `dashboard`, `calendar`, `media`, `notif`, `power`, `picker`, `rec`, or a plugin's `<id>/<panel>` |
| `launcher`, `clipboard`, `capture`, `settings`, `overview` | `toggle` (short form of `panel toggle <name>` for keybinds) |
| `alttab` | `next`, `prev`, `commit`, `cancel`, `close` (the selected window), `status`. Hyprland binds Alt+Tab and sends `hl.dsp.event("alttab next")` (see `hyprland.lua`) |
| `capture` | also `screenshot <region\|window\|screen>` (shoots at once, without the panel) |
| `settings` | also `open`, and `page <name>` (a page such as `General`, `Appearance`, `Battery`; case-insensitive) |
| `hints`, `lowbattery` | `toggle`, `on`, `off` (`lowbattery status` prints `on` / `auto` / `off`) |
| `leader` | `tap` (Super leader: opens the Dashboard, where typing starts the launcher; a second tap is hint mode, a third closes both) |
| `keyhelp` | `open`, `close`, `toggle`, `release <leader\|launcher\|"">` (keybind list while Super is held; see below) |
| `display` | `cycle`, `set <extend\|mirror\|external\|internal>`, `side <left\|right\|up\|down>`, `source <output>` (mirror that display), `status` (`extend right`, `mirror eDP-1`, …) |
| `audio` | `outputs`, `inputs` (`*` marks the default), `output <id or part of the name>`, `input <id or part of the name>`, `mute <toggle\|on\|off\|status>`, `mic <toggle\|on\|off\|status>` (bind `XF86AudioMute` / `XF86AudioMicMute` to `audio mute toggle` / `audio mic toggle`) |
| `plugins` | `toggle <id>/<panel>`, `rescan`, `enable <id>`, `disable <id>` (switch a plugin on / off, as Settings › Plugins) |
| `automation` | `list`, `run <id>`, `last` (run an automation now; `last` prints its result) |
| `sheet` | `toggle <id>/<name>`, `open <id>/<name>`, `close`, `size <half\|full>` (a plugin's bottom island, on the focused monitor) |
| `widgets` | `edit [monitor]` (desktop widgets edit mode), `done`, `status` (`placed=… editing=… suspended=…`) |

Keybind list: holding Super shows the Super binds of the current submap from `hyprctl binds -j`, grouped by the
`description` bind flag written as `"Category: text"` (`Apps`, `Windows`, `Focus & move`, `Workspaces`, `irori`,
`Hardware keys`; `"-"` hides a bind). Hyprland times the long press (it waits `input.repeat_delay`):

```lua
hl.bind("SUPER + SUPER_L", hl.dsp.exec_cmd("qs ipc call keyhelp open"), { long_press = true })
hl.bind("SUPER + SUPER_L", hl.dsp.exec_cmd("qs ipc call keyhelp release launcher"), { release = true })
hl.bind("SUPER + E", hl.dsp.exec_cmd("nemo"), { description = "Apps: Files" })
```

## Settings

All settings are in `~/.config/irori/settings.json`. Change them from the Settings panel (the gear in the
Control Center), or edit the file by hand: changes apply live. Caches go to `~/.cache/irori/`.

Plugin secrets (tokens, API keys) are kept in the keyring, never in settings.json.

## Automations

Settings > Automations builds rules of the form "when something happens, do these actions": one trigger and
one or more actions that run in order. A **While** trigger stays active while its condition holds and runs the
actions' end step when it stops (for example, stay awake while media plays). Rules live in `settings.json`
(`automations`) and run while irori is running; every change applies at once. While editing, **Run** runs the
actions without waiting for the trigger and the result stays under the header. If the plugin behind a trigger
or action is turned off, the rule stays (with a hint) and does not run until the plugin is on again.
"Stay awake while playing" and the low battery auto/charge/warning rules are seeded as ordinary automations on
first start (or after upgrading from the old settings) and can be edited or deleted like any other rule.

<table>
<tr><td width="50%"><img src="docs/media/automation-list.webp" alt="Settings > Automations: the list of automations"><br><sub>Settings > Automations</sub></td><td width="50%"><img src="docs/media/automation-editor.webp" alt="Automation editor: when something happens, do these actions"><br><sub>The editor: one trigger, then the actions in order</sub></td></tr>
<tr><td width="50%"><img src="docs/media/automation-picker.webp" alt="Choose a trigger, with a plugin's trigger under its name"><br><sub>Triggers from irori and its plugins</sub></td><td width="50%"><img src="docs/media/automation-dark.webp" alt="Automations in dark mode"><br><sub>Dark mode</sub></td></tr>
</table>

The built-in triggers and actions (all trigger fields are configuration, not conditions; leave an optional
text filter empty for any):

| Trigger | Fields | Fires when |
| --- | --- | --- |
| `irori.time` | `at` (HH:MM), `days` (`everyday` / `weekdays` / `weekends`) | at the next local occurrence |
| `irori.startup` | — | once after irori (and its plugins) has started |
| `irori.monitor_connected` / `monitor_disconnected` | `monitor` (choice from `source: monitors`; empty = any) | a monitor is connected / disconnected (already connected at start, layout switches and config reloads do not fire; disabled monitors count as connected) |
| `irori.notification` | `app` (optional, part of the app name) | a notification arrives (also in Do Not Disturb) |
| `irori.network_connected` / `network_disconnected` | `network` (optional, part of the SSID or `Wired`) | the network connects / disconnects (a disconnect matches the network connected until then) |
| `irori.bluetooth_connected` / `bluetooth_disconnected` | `device` (optional, part of the device name or address) | a Bluetooth device connects / disconnects (turning Bluetooth off disconnects its devices; nothing fires without an adapter) |
| `irori.idle` | `minutes` (1–240) | no input for that many minutes (IdleInhibitors such as Stay Awake are respected) |
| `irori.media_playing` / `media_paused` | — | media starts playing / pauses |
| `irori.media_playing_state` | — | while media is playing (stateful: runs while true, ends when paused) |
| `irori.workspace_changed` | — | the focused workspace changes |
| `irori.window_opened` | `app` (optional, class or title) | a new window opens |
| `irori.audio_output_changed` | — | the default sound output changes |
| `irori.battery_plugged` / `battery_unplugged` | — | the charger is plugged in / unplugged |
| `irori.battery_level` | `percent` (1–100), `onBattery` (switch), `atStart` (switch) | the battery falls to this level or below (optionally on battery power only, and also when already low at start) |

| Action | Fields |
| --- | --- |
| `irori.notify` | `title`, `body`, `urgency` (`normal` / `critical`), `icon` (optional icon name) |
| `irori.command` | `command` (run with `sh -c` in the background) |
| `irori.dnd` | `on` |
| `irori.night_light` | `on` |
| `irori.wifi` | `on` |
| `irori.bluetooth` | `on` (error without an adapter) |
| `irori.volume` | `percent` (0–100) |
| `irori.mute` | `muted` |
| `irori.mic_mute` | `muted` |
| `irori.audio_output` | `device` (part of the output name or its id) |
| `irori.brightness` | `percent` (1–100) |
| `irori.low_battery` | `on` (also reversible in a While rule) |
| `irori.stay_awake` | `on` (also reversible in a While rule) |
| `irori.media` | `action` (`play` / `pause` / `toggle` / `next` / `previous`) |
| `irori.workspace` | `workspace` |
| `irori.wait` | `seconds` (1–300, before the next action) |
| `irori.lock` | — |

A field's `type` is `text`, `number`, `switch`, `choice` or `time`; every field has `key`, `label` and
`default`, plus optional `hint`, `placeholder`, `required`, `mono` (text), `min` / `max` / `step` / `unit`
(number), or `options` (`"a"` or `["Label", value]` pairs, choice) / `source` (choice, live options instead of
`options`; irori supplies `monitors`, listing Any monitor and the connected monitors, and keeps a saved value that
is not connected as `<value> (not connected)`; live choices always open the picker). The same fields describe
plugin triggers and actions. Deleting an automation shows **Undo** for 5 seconds.

## Plugins

A plugin is a folder in `~/.config/irori/plugins/<id>/` with a `plugin.json` and QML files. It can add island
elements, Control Center tiles and sliders, panels that open under an island, a bottom island for big views,
and standalone desktop widgets. New plugins are off: switch them on in
Settings > Plugins. Plugins run with your rights, so install only ones you trust. `IRORI_NO_PLUGINS=1` starts
the shell without any. See [`examples/plugins/pomodoro`](examples/plugins/pomodoro) for a complete one.

```json
{
  "id": "pomodoro", "name": "Pomodoro", "api": 1,
  "state": "State.qml",
  "items": [
    { "kind": "island", "name": "Pomodoro", "source": "Widget.qml", "panel": "Timer" },
    { "kind": "tile", "name": "Pomodoro", "source": "Tile.qml" },
    { "kind": "panel", "name": "Timer", "source": "Panel.qml", "size": "1x2", "minSize": "1x2", "maxSize": "2x2", "keys": false, "held": false }
  ]
}
```

- `id` must match the folder name.
- `island` items are island elements with no island of their own: they start under **Not on an island** in
  Settings > Islands and appear on an island only after you drag them there. With `panel`, a click toggles
  that panel. An element can set `shown: false` to hide itself. (`island` on an element is accepted for
  older plugins but not used for placement.)
- `tile` items give `code` (a Material Design Icons code point in the Nerd Font), `on`, `sub` and `toggle()`;
  irori draws the tile. Optional: `label` replaces the plugin.json name on the tile, and `shown: false` leaves
  the tile out of the Control Center (also out of its Hidden list), e.g. a slot the plugin has nothing to put in.
- `slider` items (`{ "kind": "slider", "name": "Aircon", "source": "Slider.qml" }`) give `code`, `value` (0–100),
  `moved(v)` and optionally `sub`, `label`, `iconClicked()` (makes the icon a button) and `shown: false`; irori draws a
  full-width slider row that reorders and hides among the tiles in Control Center edit mode.
- `panel` items open on the shared widget grid (columns 380px, rows 100px, gap 10px) under the island of
  the element that opens them; if that element is not on an island (or no element opens it), optional
  `island` (`left`, `center` or `right`, default `center`) is where it opens when called by keybind or IPC:
  `size` is `"colsxrows"` (cols 1–3, rows 1–8; default `"1x4"`), e.g. `"1x2"` = 380×210. Optional `minSize`
  and `maxSize` (`"colsxrows"`, default the whole grid 1×1–3×8) bound how far the user can resize the panel
  as a Dashboard card or desktop widget; `size` must lie within them (`minSize` / `maxSize` are also accepted
  as `min` / `max`). The host gives the item its width and height and the item fills it (lists scroll inside;
  content that is shorter sits at the top). An item with `flush: true` gets no padding. A panel with
  `"autoSize": true` is a special display and opts out of the grid: it sizes to its own content
  (`implicitWidth`, 260–560px or up to 60% of the screen while held by `api.hold`, and `implicitHeight`);
  without it the panel keeps its grid size even while held.
  `keys: true` gives them the keyboard (irori closes on Esc: a plugin accepts Esc only to dismiss something of its own, e.g. a menu or a confirm card),
  `held: true` keeps them open without hover. Open one with `qs ipc call plugins toggle pomodoro/Timer`.
  A panel an island element opens can also be placed as a desktop widget (right click the wallpaper →
  Desktop widgets…). Its `api.active` is true while it is visible on the desktop (false under fullscreen or
  when low battery pauses widgets), `api.island` is `"desktop"`, and `closePanel()` / `closeRequested` do not
  remove the widget. `"frameless": true` removes the host card, border and padding when it is placed as a
  desktop widget.
- `widget` items (`{ "kind": "widget", "name": "Desktop", "source": "Desktop.qml" }`) are standalone desktop
  widgets: they need no island element or opener and appear directly in **Desktop widgets…**. `size` is the
  fallback grid box (`"colsxrows"`, cols 1–3, rows 1–8; default `"2x1"`), and the same optional `minSize` /
  `maxSize` bound user resizing (default the whole grid); with `"autoSize": true` the widget
  instead takes its content size from `implicitWidth` / `implicitHeight` (up to 560px wide, `size` stays the
  edit-mode fallback). The default is the same semi-transparent card as a panel widget; `"frameless": true`
  makes the host transparent and padding-free, so only the item's own content is shown. Its `api.active`,
  `api.monitor`, `api.island` (`"desktop"`) and `api.openPanel()` work like a panel placed on the desktop.
- `kind` may also be an array (`"kind": ["panel", "widget"]`) to reuse one source and definition for several
  kinds. Each kind gets its own part and key: a panel keeps `<id>/<name>`, while the widget is
  `<id>/widget:<name>`. `island` and `panel` still share `<id>/<name>`, so a definition needs different names
  for those two. Control Center plugin keys are `<id>/cc:tile:<name>` and `<id>/cc:slider:<name>`.
- `sheet` items (`{ "kind": "sheet", "name": "Stage", "source": "Stage.qml", "size": "half" }`) open in the bottom
  island, which rises from the bottom edge at half size (70% of the screen wide, at most 1120px, half as tall as the
  screen) or over the whole screen. irori draws the title and the size / close buttons and gives the item its width and
  height. `size` is the first size; later the last one used. A `panel` item with `"sheet": "Stage"` gets a button that
  opens it; with "Always open here" on (the button in the bottom island), the panel opens there every time, not on hover. It stays until × or Esc; at full size, also until the workspace changes. Needs irori 0.18 or later
  (older versions reject the plugin).
- `launcher` (optional) puts the plugin's results in the launcher: `true`, or `{ "keyword": "sp" }` for a search of
  its own. It needs `state`. The state object holds `launcherItems`, `[{ id, name, desc?, icon?, image?, words? }]`
  (`icon`: a Nerd Font code point; `words`: other names), matched by irori as the user types, so nothing is sent;
  `launcherRun(item, done)`, called on Enter with `done("")` or `done("why it failed")`; and, with a keyword,
  `launcherSearch(text, done)` answering `done({ items })` (`head` on an item groups them) or
  `done({ error, settings? })` (`settings: true`: Enter opens the plugin's settings page). irori adds
  "Show in launcher" to the plugin's settings page.
  With `"ask": "Main"` beside `keyword`, `keyword text` is a request instead of a search: Enter (or Ctrl+Enter with
  anything typed, no keyword needed; or plain Enter when no app or window matches) calls `launcherRun({ text }, done)` and nothing is sent before that. `icon` is the
  row's Nerd Font code point, and the State's `launcherNote` is added to the row's description.
- `state` (optional) is one object shared by all of the plugin's parts on every monitor.
- `"calendar": true` makes the plugin a calendar source (needs `state`; `items` may be empty). irori's calendar shows
  the State's `calendarEvents`: `[{ id, title, start }]`, `start` being `"2026-12-24"` (all day) or an ISO date and
  time. The State's `api.active` is true while the calendar is open.
- `settings` (optional) lists rows irori draws on the plugin's page in Settings > Plugins (opened by clicking the
  plugin's row there, `api.openSettings()`, or a launcher result). Each row has `type`, `label` and an optional `hint`;
  `switch`, `choice`, `number` and `text` also need `key` and `default`, and are saved in `pluginSettings.<id>`.
  `choice`: `options` (`"a"` or `["label", value]`) or `optionsFrom` (a property of the State; hidden with fewer than
  two entries). `number`: `min`, `max`, `step`, `unit` (`"$"` goes before the value). `secret` (one per plugin) is
  stored with `secret-tool` as `service irori-<id>`, never shown again; the State's `secretChanged()` is called after
  a save or Forget. `head` is a small heading.
- `settingsPage` (optional) is a QML file shown under those rows, for what rows can't do. It gets `required property
  var api` and exists only while the page is open. Both need irori 0.20 or later.

Every part declares `required property var api`:

| Member | Meaning |
| --- | --- |
| `active` | The part is on screen. Run timers and processes only while it is true. |
| `compact`, `vertical` | The island shows its Peek form; the element sits in the 40px Vertical column. |
| `theme` | `accent`, `fg`, `fgDim`, `subtle`, `outline`, `font`, `mono`, `radius`, `animMs`, corner steps `radiusXs` `radiusSm` `radiusMd` `radiusLg` (4–12), durations `motionFast` `motionBase` `motionSlow`, `moveCurve` (`easing.bezierCurve` for things that move), `islandHeight`, `dark`, `card`, `control` (switch and field edges), `onAccent`, `danger`, `ink(a)`, `onInk(a)`; widget grid `widgetCol` (380), `widgetRow` (100), `widgetGap` (10), `panelPad` (14), `panelPadList` (10), `widgetW(cols)`, `widgetH(rows)`; sizes in px: `textXs` `textSm` `textMd` `textLg` `textXl` `textDisplay` `textHuge` `textStage` (10–56), `iconSm` `iconMd` `iconLg` `iconXl` `iconHero` (12–48) |
| `feedback(mouseArea, { tip, accent })` | irori's hover / press layer over the MouseArea's parent (keep it out of a `Row` / `Column` as a direct parent), plus a tooltip when `tip` is given. `tip` and `accent` (an accent-filled control) may be functions. Needs irori 0.30 or later: call it only `if (api.feedback)`. |
| `undo(text, commit, restore)` | Deleting with a way back: hide the item, then call this. irori shows the Undo bar at the foot of the panel or bottom island, calls `commit()` 5 s later (also with the panel closed) or `restore()` on Undo. Define both in `state`. Neither runs if irori exits or the plugin is turned off. Guard with `if (api.undo)` and delete right away otherwise. |
| `settings`, `set(key, value)` | The plugin's own settings (`pluginSettings.<id>` in settings.json). |
| `state` | The plugin's `state` object, if any. |
| `secret(done)` | Reads the plugin's `secret` setting from the keyring and calls `done(value)`, `""` when there is none. Use it only `if (api.secret)`, and `secret-tool` otherwise; it also works on Windows. |
| `openSettings()` | Opens irori Settings on the plugin's page. |
| `togglePanel(name)`, `openPanel(name, where)`, `closePanel()` | The plugin's panels (name defaults to the element's `panel`). A panel set to "Always open here" opens its bottom island; `where: "panel"` opens the panel even then, for one that opens by itself. |
| `openSheet(name, size)`, `closeSheet()`, `sheetSize` | The plugin's bottom island: `size` is `"half"` or `"full"` (default: the last one used); `sheetSize` is the current one, on the sheet part. |
| `hideSheet(on)` | Takes the bottom island off the screen with its contents kept, e.g. for a screenshot, until `hideSheet(false)`. |
| `busy` | Set on a panel part while it is mid-task (a form being filled): the panel stays at least at pin 1 (no close on pointer leave). |
| `panelOpen` | The element's panel is open, or the bottom island the user set it to open in. |
| `peek()` | Shows the part's island for the Peek duration. Call it when something changes, not on a timer. |
| `hold(name, on, opts)` | Keeps panel `name` open under its island (in its short form, without hover) while no other panel is open, until `hold(name, false)`. A panel with `"autoSize": true` sizes to its content meanwhile. `opts.row: true` puts the panel in place of the island's row while the island is in its short form. Not over fullscreen windows; for things that follow playback, like lyrics. |
| `lowBattery`, `reduceMotion`, `pauseSync` | Low battery mode is on; skip animations; skip optional network fetches. |
| `dir`, `monitor` | The plugin folder and the monitor name. |

Power: parts of a plugin that is off are never created, a panel exists only while it is open, and a tile only
while the Control Center is open. Desktop widgets are loaded only while they are on the screen (not hidden by
fullscreen, a capture or low battery mode), and their plugin parts get `api.active = false` meanwhile. Island elements stay loaded, so tick only while `api.active`; prefer
events (`--watch` style commands, D-Bus, `FileView.watchChanges`) to polling. Plugin list changes apply on
Rescan; edits to a plugin's QML apply after the shell restarts.

### Automation triggers and actions

A plugin can add triggers and actions to Settings > Automations with `triggers` and `actions` in `plugin.json`.
They are listed only while the plugin is on. `name` is snake_case (the key becomes `<id>.<name>`), `title` and
`description` are shown in the picker, `source` is a QML file in the plugin, and `fields` are the same form rows as
the built-in ones (or omitted for none):

```json
"triggers": [{
  "name": "finished", "title": "Pomodoro timer finished",
  "description": "A focus or break period ended.", "source": "automation/Finished.qml",
  "fields": [{ "key": "mode", "label": "Mode", "type": "choice", "default": "",
    "options": [["Any", ""], ["Focus", "focus"], ["Break", "break"]] }]
}],
"actions": [{
  "name": "start", "title": "Start the Pomodoro timer",
  "description": "Starts or resumes the timer in its current mode.", "source": "automation/Start.qml"
}]
```

A **trigger** is created once per enabled automation that uses it, gets `api` (the same PluginApi as parts) and
`config` (the user's field values) and emits `triggered(payload)` — the payload reaches the actions as `ctx.payload`:

```qml
QtObject {
  id: root
  required property var api
  required property var config
  signal triggered(var payload)
  property Connections conn: Connections {
    target: root.api.state
    function onFinished(mode) {
      if (root.config.mode && root.config.mode !== mode) return;
      root.triggered({ mode: mode });
    }
  }
}
```

An **action** gets `api` and defines `run(config, ctx, reply)`; call `reply({ text })` or `reply({ error })` once
(`ctx` holds `automationId`, `automationName` and the trigger's `payload`). `timeoutMs` (default 10000) limits how
long it may take. Do event-driven work in the plugin's `state` and only listen to it in the trigger QML; a trigger
is recreated when the automation changes.

```qml
QtObject {
  required property var api
  function run(config, ctx, reply) {
    api.state.start();
    reply({ text: "Pomodoro started" });
  }
}
```

### AI tools

irori and its plugins can define tools an AI may call (irori-agent today; any plugin or, later, an MCP client).
irori only keeps the registry (`services/AiTools.qml`): it lists definitions and runs calls, it does not talk to
a model and does not search. A consumer lists the tools, picks the ones to show its model (searching is its own
job), and calls them. Tools are named `<plugin id>.<tool>` (irori's own: `irori.*`); an OpenAI-compatible client
can swap `.` for `__`.

A plugin adds `tools` to `plugin.json`, in the MCP tool shape. `source` is a QML file with `run(args, reply)` that
calls `reply({ text, data })` or `reply({ error })` once; it is created for the call and dropped after:

```json
"tools": [{
  "name": "start", "title": "Start the pomodoro timer", "source": "tools/Start.qml",
  "description": "Start or resume the pomodoro timer in its current mode.",
  "inputSchema": { "type": "object", "properties": { "minutes": { "type": "integer", "minimum": 1 } } },
  "annotations": { "readOnlyHint": false, "destructiveHint": false },
  "keywords": ["タイマー", "timer"], "always": false, "timeoutMs": 10000
}]
```

`name` is snake_case; `description` is for the model (English); `inputSchema` is JSON Schema (`type: object`; irori
checks `type`, `enum`, `minimum` / `maximum`, `required` before running); `keywords` and `always` are hints for
the consumer's search (`always`: give it to the model without searching).

Who may run a tool is a policy per tool in Settings > AI tools (`aiTools` in settings.json): `auto` runs at once,
`ask` shows a confirm card first, `off` hides the tool. Without a setting, `readOnlyHint: true` tools are `auto`
and every other one is `ask`. The page folds the tools into one group per source; a group's Auto / Ask / Off sets all its
tools, except that Auto leaves writes without `destructiveHint: false` on `ask`. The card offers "Don't ask again" (sets `auto`) only for tools that say
`destructiveHint: false`; a caller that has already asked the user passes `confirmed: true`.

From a plugin part: `api.tools.list(opts)` (`opts.plugin` filters), `api.tools.get(name)`,
`api.tools.call(name, args, opts, done)` (`done({ ok, text, data, error })`) and the `api.tools.changed` signal.
`qs ipc call aitools list`, `qs ipc call aitools call <name> '<json args>'` and `qs ipc call aitools last` try
tools from a shell.

**MCP server.** With Settings > AI tools > "MCP server" on (`aiMcp`, off by default), `services/AiMcp.qml` listens on
`$XDG_RUNTIME_DIR/irori/tools.sock` (the folder is `0700`) and speaks MCP: `initialize`, `ping`, `tools/list`
and `tools/call`, one JSON-RPC message per line, with the tools' own names (`irori.volume_set`). MCP clients start a
stdio program, so point them at a bridge, e.g. `socat STDIO UNIX-CONNECT:$XDG_RUNTIME_DIR/irori/tools.sock`. The same
policy applies as for any caller: `ask` tools show the confirm card with the client's name (a client's `confirmed` is
ignored), `off` tools are not listed. Nothing listens while the switch is off.

### System dependencies with Nix (NixOS)

`nixosModules.default` installs what the shell needs from the system: the tools above, fonts, UPower, dconf and
the GTK portal (Color mode), hyprlock, a cliphist user service and a Secret Service for the tokens irori and its
plugins keep with `secret-tool` (Notion calendar, Nature Remo, AI agent plugins).

```nix
{
  imports = [ inputs.irori.nixosModules.default ];
  services.irori.enable = true;
  # "auto" (default): keep a Secret Service the system already has (gnome-keyring, KWallet with Plasma 6,
  # pass-secret-service); otherwise turn on gnome-keyring, unlocked at login through PAM (login + greetd /
  # sddm / ly when enabled; services.irori.keyring.pamServices). Also "gnome-keyring", "kwallet",
  # "keepassxc" (turn on its Secret Service integration) or "none" (bring your own).
  services.irori.keyring.provider = "auto";
  # services.irori.clipboardHistory = false;  # if your compositor config already runs wl-paste --watch cliphist store
}
```

"auto" can't see a KeePassXC set up in home-manager: pick "keepassxc" or "none" then, or two daemons race for
`org.freedesktop.secrets` (the module warns when it sees more than one).

### Installing plugins with Nix

The flake has a home-manager module that links plugins into `~/.config/irori/plugins/<id>`. Nix only decides
which plugins are installed: they still start off, and you switch them on in Settings > Plugins (saved in
settings.json). After `home-manager switch`, press Rescan there or restart the shell (with `programs.irori.enable`
the switch restarts it).

```nix
{
  inputs.irori.url = "github:SeitaHigashi/irori";
  # in your home-manager configuration:
  imports = [ inputs.irori.homeManagerModules.default ];
  programs.irori.plugins = [
    inputs.irori.packages.${pkgs.system}.plugin-pomodoro
    # a plugin of your own (plugin.json at the root of src; the build checks its id):
    (inputs.irori.lib.mkPlugin { inherit pkgs; id = "weather"; src = ./irori-weather; })
  ];
}
```

A plugin repository can export `packages.<system>.default = irori.lib.mkPlugin { ... }`. Commands the plugin
runs must be on the user's PATH (add them with `home.packages`) or be substituted with store paths in `src`.

## Layout

```
quickshell/          the shell
  shell.qml          entry point
  Theme.qml          design tokens
  Config.qml         settings (reads and writes settings.json)
  Plugins.qml        plugin loader; PluginApi.qml is what a plugin sees
  state/             event bus (Peek)
  automation/        Automations: built-in triggers, trigger/action hosts, field schema
  services/          singletons (audio, notifications, media, theme generation, automation, ...)
  bar/               windows and islands (Widgets.qml / WidgetHost.qml / WidgetPanel.qml / PluginWidget.qml: desktop widgets)
  popups/            panels that open below an island
  matugen/templates/ theme sync templates
qs-dev.nix           dev VM (guest NixOS config)
nix/qsdev.nix        host-side qsdev command (boot / reload / screenshot / drive the VM)
hyprland.lua         Hyprland config for the dev VM (Lua, 0.57; mod = ALT)
flake.nix            nixosConfigurations.qs-dev, packages.qsdev / qmllint, devShell, homeManagerModules.default, lib.mkPlugin
nix/hm-module.nix    programs.irori (enable: user service; plugins)
examples/plugins/    sample plugins
```

## Development

For pure development (lint / edit, no VM):

```sh
nix develop         # Qt QML tools (qmllint, qmlls, qmlformat), python3, jq, irori-qmllint
nix run .#qmllint   # shared-component / type-scale check + qmllint over quickshell/
```

For verifying changes, irori runs inside a NixOS VM (`qs-dev`). `quickshell/` is 9p-mounted at the
guest's `~/.config/quickshell`, and the screen is served over VNC on port 5900 (host-side ports can be
changed with `QSDEV_VNC_PORT` / `QSDEV_SSH_PORT`, kept in the state dir for later commands). The host-side `qsdev`
command lives in this flake (`nix/qsdev.nix`):

```sh
nix run .#qsdev -- up      # boot the VM from this checkout (rebuilds if the guest config changed)
nix run .#qsdev -- reload  # needed after every QML edit (9p does not forward file change events)
nix run .#qsdev -- log [n] # logs and errors
nix run .#qsdev -- shot [path]  # screenshot
nix run .#qsdev -- click x y    # also type / key / ipc / hypr to drive it
nix run .#qsdev -- ssh <cmd>    # run a command in the guest
nix run .#qsdev -- down         # power off
nix run .#qsdev -- enable <id>  # switch a plugin on in the guest (also disable <id>...)
```

Install it once with `nix profile install .#qsdev` (then use `qsdev` directly; run it from the repo
or set `QSDEV_FLAKE` to the checkout), or add the package to a NixOS module's `environment.systemPackages`.

For plugin development, the VM can also mount plugin checkouts from the host: set `QSDEV_PLUGINS` to
`id=path` entries separated by `:` (for example `lyrics=/home/me/irori-lyrics`) and each is 9p-mounted at
the guest's `~/.config/irori/plugins/<id>` (the host folder stays editable; run `qsdev reload` after QML
changes). `QSDEV_EXTRA_MODULES` takes colon-separated NixOS modules for extra guest packages or services.
The plugin flake's `nix develop` sets both up for you (`qsdev up`, `qsdev enable <id>`, `plugin-lint`).

Changes to the look or behaviour go through the design doc and canvas first, then the QML.
The detailed workflow and gotchas are in [`CLAUDE.md`](CLAUDE.md).

## License

[MIT](LICENSE)
