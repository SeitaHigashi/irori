# irori

A Quickshell shell for Hyprland: three islands hang from the top edge and drop down only on hover or
an event (workspace switch, track change, notification), in translucent white with an accent taken
from the wallpaper. The shell itself is `quickshell/`; the rest is the dev VM it is built in.

- `quickshell/` — the shell (Quickshell QML), 9p-mounted at the guest's `~/.config/quickshell`.
- `qs-dev.nix` — guest NixOS config of the dev VM (`nixosConfigurations.qs-dev`); nixpkgs pinned to the host's rev.
- `windows/` — what irori needs on Windows (`windows/README.md`). `windows/quickshell/` files replace the shared ones of the same
  path there, so Linux code gets no Windows branches; a name added to a replaced file needs its Windows side too (`ci/windows.py`).
- `hyprland.lua` — guest Hyprland config (Lua, Hyprland 0.57 from the `hyprland` flake input; mod = ALT), starts `qs` and `wayvnc 0.0.0.0 5900`.

The VM keeps its tooling name `qs-dev`: the host side `qsdev` command lives in this flake
(`nix/qsdev.nix`; `nix run .#qsdev -- up`, or install `packages.qsdev`). The old baremetal dotfiles
module `~/.dotfiles/seita-nixos-baremetal/modules/qs-dev.nix` is the same wrapper installed system-wide
with a tailscale0 firewall rule for port 5900. `~/src/qs-dev` is a compatibility symlink to
`~/src/irori` for anything still using the old path.

Pure development tools (no VM) are `nix develop` (qmllint, qmlls, qmlformat, python3, jq) and
`nix run .#qmllint`.

Disk image and VM log: `~/.local/state/qs-dev/` (delete `qs-dev.qcow2` to reset the guest).
Rendering: virgl on the GTX 1660 SUPER (`renderD128`, 04:00.0) on baremetal; `qsdev up` otherwise
picks the first `/dev/dri/by-path/*-render` node (the laptop's Intel GPU). The 3060 Ti stays for the LLMs.

@DESIGN.md

## Design first, then code (standing rule, 2026-12-09)

Every change to the shell's look or behaviour goes through the design before any QML:

1. Update the design doc (https://claude.ai/artifact/Rq3sPihacsUWLrFUq2jdNE, via the Claude Docs connector)
   and the canvas artboards (https://claude.ai/artifact/TahMKpgZ8ofd57Xei9ss5o) for the request.
2. Show the user what changed there and wait for their OK.
3. Only then implement in `quickshell/` to match, and verify in the VM.

This holds for small tweaks too (sizes, amplitudes, a new setting row). Pure bug fixes that keep the
designed behaviour and dev-VM tooling (`qs-dev.nix`, `hyprland.lua`) are exempt.

## Work loop

1. Edit QML in `quickshell/` on the host.
2. `qsdev reload` — required: 9p does not forward host inotify, so Quickshell's own live reload never fires.
3. `qsdev log [n]` for errors, `qsdev shot [path]` then Read the PNG (default `~/share/out/qs-dev/`).
4. `qsdev click x y` / `type text` / `key name` / `ipc ...` / `hypr ...` to exercise it.

Lint: `nix run .#qmllint` from the repo root (`ci/components.py`, then `ci/qmllint.sh`, which builds the `qs` module's
qmldirs in a temp dir); CI runs it on pushes / PRs touching `quickshell/` and fails on qmllint syntax errors and on any
components violation (qmllint warnings become annotations). `python3 ci/components.py` alone runs in a second.

## Versioning (release-please)

Commit rule (CONTRIBUTING.md, checked by `.github/workflows/commits.yml` / `ci/commits.py`): every commit subject AND
every PR title is `<type>[(<scope>)][!]: <summary>` with type `feat` `fix` `perf` `refactor` `docs` `chore` `ci` `build`
`test` `style` `revert` (the summary in English: it becomes the changelog / release notes; the PR body may be Japanese); a breaking change = `!` or a `BREAKING CHANGE:` footer.
`git config core.hooksPath .githooks` checks it on commit. PRs are squash-merged with the PR title as the subject.
`.github/workflows/release.yml` opens a release PR from them and merges it in the same run (GITHUB_TOKEN merge, so no
other workflow fires; a second release-please step tags): every releasable merge bumps `quickshell/Version.qml`
(Settings > About), `.release-please-manifest.json` (flake `lib.version`) and `CHANGELOG.md`, tags `vX.Y.Z` and publishes
the GitHub Release. `docs`/`chore`/`ci`/`refactor`-only merges release nothing. Before 1.0, `feat` and `!` bump the minor, `fix`/`perf` the patch. Never edit the version by hand.
A subject without a prefix is invisible to release-please: fix it with a `BEGIN_COMMIT_OVERRIDE` block in the merged
PR's body (CONTRIBUTING.md).

## Shared components and sizes (enforced by `ci/components.py`)

- No raw `MouseArea` outside the shared widgets in `popups/` (list below): use `PillButton`, `TextButton`, `IconButton`, `PinButton`, `HoverButton`,
  `Switch`, `Toggle`, `Segmented`, … No raw `TextInput` / `TextField` / `TextEdit` outside `popups/Field.qml`: use `Field`.
- No numbers in `font.pixelSize` / `pointSize` / `fontSize` / `iconSize` outside `Theme.qml`: use `Theme.text*` /
  `Theme.icon*` (plugins: `api.theme.*`; only this rule applies to `examples/plugins/`, which can't import irori's widgets).
- A site that really needs the raw element (island row items, list rows, sliders, drag handles, a look no shared widget
  has yet) says why on the line above or at the end of the line: `// allow-raw: slider track, press and drag`.
  A marker without a reason fails. Prefer adding or extending a shared widget (design first) over another marker.

`qsdev up` boots (rebuilds if the guest changed — reboot the VM to apply), `qsdev down` powers off,
`qsdev ssh <cmd>` runs a guest command. People connect with a VNC viewer to `<host tailnet name>:5900`.

## Shell layout and gotchas

The bar follows the design doc https://claude.ai/artifact/Rq3sPihacsUWLrFUq2jdNE and the canvas
https://claude.ai/artifact/TahMKpgZ8ofd57Xei9ss5o: `Theme.qml` (tokens), `Config.qml` (settings), `state/BarState.qml` (Peek bus),
`services/` (singletons), `bar/` (windows + islands), `popups/` (panels an island shows below its row).

- Shared panel widgets live in `popups/`: `PillButton` (labelled), `TextButton` (small row action), `IconButton`, `PinButton` (panel pin), `HoverButton` (panel hover open),
  `Field` (text field), `Switch`, `Toggle`, `Segmented`, `SectionLabel` (small caps heading), `Divider`,
  `ScrollColumn`, `Notes`, `PageHeader`, `Spinner`, `MenuRow` (menus), `StateLayer` (hover / press / tooltip over a filled control), `Halo`
  (the same behind a row item with no fill). Use them instead of a new Rectangle + MouseArea.
- IPC: `state/BarState.qml` holds the panel / hint / leader targets (`panel toggle|open|close <name>`; the per-panel
  `toggle` targets stay for keybinds); modes use `toggle|on|off|status`. Table in README.
- QML property names starting with `on` + capital (`onSurface`) are parsed as signal handlers: use `fg`/`fgDim`.
- `Quickshell.Networking` exports a `Network` type that shadows `services/Network`; import it `as QsNet`.
- swww is packaged as `awww` / `awww-daemon` (renamed upstream).
- matugen 4 prompts for a source color without a tty: pass `--source-color-index 0`; colors are at
  `.colors.<name>.light.color`.
- Sample wallpapers live in `wallpapers/` (gitignored, 9p-mounted at the guest's `~/Pictures/wallpapers`).
- Test events: `wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.4` (null sink), mpv with the MPRIS script for media,
  `qsdev hypr dispatch 'hl.dsp.focus({ workspace = "N" })'`. A warp alone (`hyprctl dispatch movecursor X Y`) doesn't update Quickshell
  hover inside a surface; follow it with a real 1px move (`ydotool mousemove -x 1 -y 0`).
- Islands hang from the top edge (`bar/Island.qml`): the top/flush sides are pushed off-screen and the
  concave fillets are a thick ring clipped to 14px (QtQuick.Shapes `PathArc` came out convex and was dropped).
  The surface pieces overlap by 1px, so they are drawn opaque in one `layer` with the surface alpha on the layer
  (translucent overlaps showed as a bright seam at the corners); island width is rounded to whole px.
  Popups go in `Island.panels`; the open one grows the island, so there is no gap to bridge.
  Never resize the bar window while an island is visible: Hyprland draws the first 2–3 frames of the new buffer
  squeezed into the old size (islands seem to blink). `Bar.tall` grows it as the islands slide in, shrinks after they leave.
- Launcher: `qs ipc call launcher toggle`, bound to Super (release) and ALT+Space (Windows eats Super over VNC).
  `>` runs a shell command, `=` evaluates arithmetic and Enter copies it. Clipboard: Super+V / ALT+V; capture: Print.
  Launcher and clipboard lists take vim insert-mode keys (`popups/ListKeys.qml`: Ctrl+N/P/Y/E/[, Ctrl+W/U/H, PgUp/PgDn).
  With a Japanese IME on, the launcher searches `displayText` (includes the preedit) and its kana read back as romaji
  (`services/Romaji.qml`: every Mozc spelling per kana, ko/co, xa/la; the one that fits each name is picked); Enter while composing is the IME's confirm.
- Control Center (click the right island): tiles and sliders (Speakers / Brightness are `CcTile`s with `slider: true` in
  `popups/tiles/`, in the same `order.tiles` list: a slider takes a whole row; plugins add `<id>/slider:<name>`) backed by `services/Controls.qml` (Wi-Fi via
  Networking, Bluetooth, hyprsunset night light, brightnessctl) and `Audio` (null sink + null mic in the guest).
  Speakers' › opens `popups/SoundPage.qml` (output / input devices, `Pipewire.preferredDefaultAudioSink`; IPC `audio`, AI tools
  `irori.audio_outputs` / `set_audio_output`). A second test sink (guest has no pactl): `pw-cli create-node adapter "{ factory.name=support.null-audio-sink node.name=t2 node.description=HDMI-Test media.class=Audio/Sink object.linger=true }"`.
  Mute: click the right-island volume or the speaker icon (CC / Sound page); IPC `audio mute|mic toggle|on|off|status`.
  Hover open is per panel (`Bar.hoverOn(name)`, `Config.s.hoverPanels`, else the registry's `hover` default: control and picker),
  toggled by `popups/HoverButton.qml` left of the pin: resting 0.4 s on the panel's button (or on the island's row while it is
  that island's row panel) opens it (`Bar.hoverTarget` / `openHover`, re-armed when the target changes).
- Panel pin (design doc: panel pin): `Bar.pin` 0 closes on leave, 1 on outside click / Esc, 2 only by its button; remembered in
  `Config.s.panelPins` (default 1 for `held` panels). `popups/PinButton.qml` sits in a 24px strip above the open panel (`Island.pinH`).
  Panels close themselves with `closeRequested` -> `bar.closeReq()` (ignored at pin 2); IPC `panel pin <name> 0|1|2|cycle`.
  DND lives in `Notifications`; the VM has no Bluetooth adapter or backlight, so those show
  "No adapter" / no brightness slider.
- Bottom island (`bar/Sheet.qml`, design doc: bottom island; plugin.json `sheet` items, keyed `<id>/sheet:<name>`): one layer window per monitor, created on
  open and destroyed after it slid out. State = `BarState.sheets[monitor]`; at full size `Bar` treats it like a fullscreen window. `api.hideSheet` steps aside for grim.
  IPC `sheet toggle|open|close|size`. Panels offer the expand button when their plugin.json item names a `sheet`.
- Notifications: Quickshell is the daemon (`services/Notifications.qml`; never run mako/dunst). Toast hangs
  from the top-right while the right island is hidden; hovering it must not count as bar hover (Bar.held).
  `keepOnReload` survives `qs` config reloads, not `qsdev reload` (process restart). Test: `notify-send -A reply=Reply`.
- Capture: grim/slurp + wf-recorder (`services/Capture.qml`). wf-recorder only writes on screen damage and x264
  buffers, so a static VM screen shows ~0 KB for a while. ~/Pictures is root-owned (wallpapers mount): the
  output dirs come from tmpfiles. Clipboard = cliphist (`wl-paste --watch` in hyprland.lua).
- Polkit agent = `popups/Polkit.qml`; test with `qsdev hypr dispatch "'hl.dsp.exec_cmd(\"pkexec touch /root/x\")'"` (password `dev`).
- Privacy dots use `PwNode.type` (`properties` is empty for untracked nodes). Tray menus are drawn by irori
  (`popups/TrayMenu.qml`, panel `traymenu`, QsMenuOpener only while open; submenus add columns to the left, from the top), not
  `SystemTrayItem.display()`, so shell.qml needs no `UseQApplication`. Test with any SNI app in the guest.
- Calendar events come from plugins (`"calendar": true`, State `calendarEvents`, merged in `Plugins.calendarEvents`);
  Notion is the separate repo irori-notion-calendar. `Config.migrateNotion()` hands old `cal*` settings to it once.
- Settings: every user setting is in `~/.config/irori/settings.json` via `Config.qml` (FileView + JsonAdapter,
  `watchChanges`, so hand edits apply live); write with `Config.set(key, value)`. A missing file is seeded once from
  the old ~/.cache/qs-theme.json and ~/.local/state/qs/calendar.json (left in place). Caches go to ~/.cache/irori/.
  Panel = `popups/Settings.qml`, a center-island panel opened by the Control Center gear or `qsdev ipc settings toggle`;
  the bar window is full screen height while the islands are revealed (dim layer, click outside / Esc closes).
  Folder rows (Wallpaper folder, Screenshot folder) are text fields: Enter or leaving the field saves, Esc reverts.
  On the VM, moving the wallpaper folder off ~/Pictures/wallpapers hides the 9p-mounted samples.
- Clicks (design doc: click behaviour): `Island.qml` swallows clicks on its own surface (empty space in an open panel does
  nothing) and, with `rowClick`, sends row empty space to `clicked`: the island's row panel (`state/Panels.qml` registry,
  `Config.s.rowPanels`; Settings > Islands picks any standalone panel of that island or None; defaults Overview / Dashboard /
  Control Center; the left active workspace dot does the same as the row, other dots switch; an unavailable choice falls back
  to the island's default). Held panels and CC edit mode raise `Bar.catchOutside`: a transparent layer in the (already
  full-height) window (dimmed for Settings) closes the panel on an outside click without passing it on; other panels let it
  through and close on pointer leave.
- Power menu: lock = hyprlock (guest user `dev`, password `dev`; ssh stays key-only). The bar grabs the keyboard
  (Exclusive) only while the power menu or launcher is open; OnDemand misses the click that opens it.
- Don't loop a very short mpv track (e.g. lavfi `sine` without a real duration): it spins mpv, floods MPRIS
  and slows Quickshell animations to a crawl until `qsdev reload`.
- Reveal (`Config.s.reveal`): "Per island" splits the trigger into thirds (`Trigger.hoverX`) and gives each island its own
  hold + hide delay (`Bar.qml` `Reveal` revL/revC/revR, `shownL/C/R`); pinned bars and Peek/toast/OSD/REC are unchanged.
- Edge islands (`Config.s.edgeLayout`): "Vertical" stacks the left / right island contents in one column (island shape
  unchanged). Blocks lay out with `Grid` (`columns` 1 or 99), so their children carry no vertical anchors; the right
  island reverses its children (`arrange()`) so power stays at the corner and opens its panels to the left (`Island.panelBeside`).
- Empty desktop (no window on the monitor's active workspace, `toplevels` empty): all three islands stay up
  (`Bar.empty`); a toast / the OSD swaps in for the right / center island while it shows.
- Visualizer: cava (raw ascii on stdout, config on stdin) runs only while enabled + playing + not fullscreen;
  `Island.wave` redraws the island as one `Shape` path with a wavy bottom. Hidden: a 288×3 sliver keeps waving.
  Test audio: an mpv-rendered file (`~/tone.sh` in the guest); lavfi sources report a growing length and can't seek.
- Media player: click the track title. Artwork = `trackArtUrl` (mpv-mpris picks up `cover.jpg` beside the file).
- ThemeSync (`services/ThemeSync.qml`, templates in `quickshell/matugen/templates/`): one `matugen image` with a
  generated config of the enabled "Apply to" targets; Hyprland borders via `hyprctl eval 'hl.config{...}'`. ~/.config is root-owned
  by the 9p mount on a fresh guest (tmpfiles fixes it after a reboot).
- Plugins (`Plugins.qml`, `PluginApi.qml`, `bar/PluginPart.qml` / `PluginElement.qml`, `popups/PluginPanel.qml`): folders in
  ~/.config/irori/plugins/, off until switched on in Settings > Plugins (`Config.s.plugins`). Parts are keyed `<id>/<name>`
  (tiles `<id>/tile:<name>`) and join `Config.defaults` (elements, tiles) and Bar's `panels` registry (panels). Test with the sample:
  `qsdev ssh 'mkdir -p ~/.config/irori/plugins && cp -r ~/src/irori/examples/plugins/pomodoro ~/.config/irori/plugins/'`
  (or copy it in another way), then Rescan; `qs ipc call plugins toggle pomodoro/Timer`. QML edits need `qsdev reload`.
  Plugin checkouts mount from the host via `QSDEV_PLUGINS` (`id=path`, colon separated) at `~/.config/irori/plugins/<id>`;
  `QSDEV_EXTRA_MODULES` adds colon-separated NixOS modules to the guest. `qsdev enable|disable <id>` / `qs ipc call plugins enable|disable <id>` switch a plugin on/off.
  Nix: `homeManagerModules.default` (`nix/hm-module.nix`, `programs.irori.plugins`) links `lib.mkPlugin` packages into that folder;
  it only installs them, on/off stays in settings.json (Seita, 2026-12-10). Check: `nix build .#plugin-pomodoro`.
  `programs.irori.enable` (same module) links the QML and runs `irori.service` (on `hyprland-session.target`), with the QML,
  plugins and Quickshell as `X-Restart-Triggers` so a switch restarts it only when they change.
- AI tools (`services/AiTools.qml` registry, `services/AiCoreTools.qml` irori's own `irori.*`, `PluginToolCall.qml`, `popups/ToolConfirm.qml`,
  Settings > AI tools, `api.tools`, plugin.json `tools`; README "AI tools"): irori only lists definitions (MCP shape) and runs calls; the
  consumer (irori-agent) searches and talks to the model. Policy per tool in `Config.s.aiTools` (auto/ask/off; default by readOnlyHint).
  A tool's QML exists only during its call (AiTools connects `finished`, then `start()`: a sync `reply` would be lost otherwise).
  Test: `qs ipc call aitools list|call <name> '<json>'|last` (through `qsdev ipc` the JSON quotes need `\\\"`); the card grabs the keyboard.
  MCP: `services/AiMcp.qml` (`Config.s.aiMcp`, Settings > AI tools) serves the same registry on `$XDG_RUNTIME_DIR/irori/tools.sock`; test through a `socat STDIO UNIX-CONNECT:` pipe (guest has no socat: use a /nix/store path from the host). A stale `tools.sock` stays after switching off (refused connections).
- Wi‑Fi / Bluetooth pages (`popups/WifiPage.qml`, `BluetoothPage.qml`; the tile's › sets `ControlCenter.page`, which Bar
  treats like CC edit mode: held + keyboard). NM scans / BlueZ discovers only while a page is open. Wi‑Fi in the VM:
  mac80211_hwsim + hostapd serve "irori-open" and "irori-wpa2" (password `irori1234`), dnsmasq gives addresses.
  A running secret agent (nm-applet without `--no-agent`) takes the password prompt away from irori. Bluetooth pairing
  questions come from `bluetoothctl` run as the default agent only during a pairing started here (`services/BtAgent.qml`);
  the VM has no adapter, so Bluetooth needs a real device.
- irori needs Hyprland 0.57+ with the Lua config (no hyprlang support): there is no `hyprctl keyword` and `dispatch X` runs
  `hl.dispatch(X)`. Dispatch through `services/Hypr.qml` (`hl.dsp.*`); scripts set options with `hyprctl eval 'hl.config{...}'`,
  monitors with `hl.monitor` (it merges into the output's earlier rule: spell out every field).
- Low battery mode (`services/LowBattery.qml`, Settings > Battery, CC tile "Low Battery", `qs ipc call lowbattery toggle|on|off|status`):
  measures with something to restore (profile, dim, kbd, hypr, hz) save the replaced value in `saved` and
  ~/.cache/irori/lowbattery.json and put it back when the mode or the measure turns off; viz / motion / cal are read as
  `LowBattery.stopViz` / `reduceMotion` / `pauseSync`. Automatic on/off and the 5% warning are seeded automations
  (`migrateAutomations` in Config.qml), not service code; `LowBattery.setOn(on, "auto")` shows the toast.
  The VM has no battery: only the manual path and hypr/viz/motion/profile can be tested.
- Stay awake (`services/Controls.qml`): the tile sets `awake`; automations hold `awakeHolds` by token
  (`setAwakeHold`) while their While rule is active; `inhibit = awake || awakeAuto` drives the IdleInhibitor.
- Color mode (`Config.s.colorMode`, Settings > Appearance): Auto measures the wallpaper once with `ColorQuantizer` (`ThemeGen`,
  cached as `wallLuma`; L* < 50 = dark). Use Theme tokens, never fixed white/black: `Theme.ink(a)` for overlays, `card` for
  fields/cards, `onAccent` / `onInk(a)` on accent fills (plugins: `api.theme.*`). "App color scheme" = gsettings color-scheme +
  adw-gtk3(-dark); gsettings needs gsettings-desktop-schemas on XDG_DATA_DIRS. The VM's sample wallpapers are all light (L* 67–72).
- Automations (`services/Automation.qml`, `automation/AutomationCore.qml`, trigger QML in `automation/`, form in
  `popups/AutomationPage.qml`/`AutomationField(s).qml`, stored in `Config.s.automations`; README "Automations"):
  one trigger + ordered actions per rule; triggers are QML objects created per enabled rule (`AutomationTrigger.qml`,
  built-in defs hold a Component, plugins a `plugin.json` `source` URL) emitting `triggered(payload)`; actions are
  core `run` functions or plugin QML `run(config, ctx, reply)` (`PluginActionCall.qml`, timeout). A trigger def with
  `state: true` is a While rule: it exposes `active`, the host evaluates it on attach, and actions need `runOff`
  (their `whileFields` replace `fields` in the editor); active runs get a token in `ctx.token`. Fields use
  `automation/fields.js` (defaults/validation; `def` holds the default, choices are `{label, value}`). Lists loaded
  from settings.json at startup are Qt list-like, not JS Arrays: `Automation.asList` / `actionsOf` convert them.
  `Plugins.ready` holds triggers until the first plugin scan; `Automation.boot` fires `startup` triggers once.
  Deleting uses `Undo.automations` + `UndoBar` in Settings. Test: `qs ipc call automation list|run <id>|last`;
  plugin sample: copy `examples/plugins/pomodoro` (now has `triggers`/`actions`), Rescan and switch it on.

- Keybind list (`popups/KeyHelp.qml`, IPC `keyhelp open|close|toggle|release <tap>`): Hyprland's `long_press` bind on SUPER_L shows it,
  the release bind closes it or runs the tap action (leader / launcher). Reads `hyprctl binds -j` once per show (Super binds, current
  submap, `description` = "Category: text"). VM: ALT+/ toggles; only Super binds appear, so the guest has few rows.
- Desktop widgets (`bar/Widgets.qml`, `bar/WidgetPanel.qml`, `services/PanelCatalog.qml`, `Config.s.widgets` monitor -> `[{ name, x, y }]`):
  existing placeable panels (Calendar, Now playing, Notifications, Clipboard, Capture + plugin panels an island element opens)
  on the wallpaper below normal windows, one small Bottom layer surface per widget. `Desktop.qml` right-click "Desktop widgets…"
  sets `BarState.widgetEdit`; the edit overlay snaps to the centered standard grid — 380px columns / 190px halfway and
  110px rows (100 + 10 gap) / 55px halfway (guidelines drawn while editing), removes (Undo.widgets), adds. Fullscreen
  (`Hypr.shown` / `BarState.sheetFull`), `LowBattery.stopWidgets` (measure `widgets`, default on) and `Capture.busy` hide/unload;
  a widget's `WidgetPanel.live` drives `open` and plugin `api.active` (`api.island = "desktop"`). Widget surface is `Theme.panel`;
  `WidgetPanel` reuses the panels as-is (closeRequested ignored, small min-height buffer to avoid layer resize squeeze).
