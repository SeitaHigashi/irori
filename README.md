# irori

A [Quickshell](https://quickshell.outfoxxed.me/) shell for Hyprland.

Three "islands" hang from the top edge of the screen and stay out of the way. They drop down only when
you hover the top edge or when something happens: a workspace switch, a track change, a notification.
They are drawn in translucent white, with an accent color taken from the wallpaper.

## Features

- **Three islands**: left, center and right hang from the top edge. How they reveal (all together or
  one per island) and how long they stay are configurable
- **Peek on events**: workspace switches, the playing track, the volume OSD, notification toasts and more
- **Panels**: click an island to open a panel below it
  - Control Center (Wi-Fi, Bluetooth, night light, volume and mic, brightness, Do Not Disturb)
  - Media player (MPRIS, artwork) and an audio visualizer (cava)
  - Notification center (Quickshell itself is the notification daemon)
  - Calendar (events from a Notion database)
  - Power menu (lock with hyprlock) and system tray
- **Launcher**: launch apps, `>` runs a shell command, `=` evaluates arithmetic (Enter copies the result)
- **Clipboard history** (cliphist) and **screenshots / screen recording** (grim, slurp, wf-recorder)
- **Polkit agent**
- **Theme sync**: matugen generates a palette from the wallpaper and applies it to Hyprland borders,
  GTK, Qt, terminals, Neovim and more
- **Settings panel**: every setting lives in a single JSON file

## Requirements

- Hyprland and Quickshell
- Tools used by individual features: `awww` (formerly swww), `matugen`, `cava`, `cliphist`, `wl-clipboard`,
  `grim`, `slurp`, `wf-recorder`, `hyprsunset`, `brightnessctl`, `hyprlock`, `libnotify`, `jq`, `curl`, `libsecret`
- Fonts: Inter, JetBrains Mono Nerd Font
- Volume, network and battery come from PipeWire, NetworkManager and UPower

See [`qs-dev.nix`](qs-dev.nix) for the full set installed in the dev VM.

## Usage

Put (or symlink) `quickshell/` at `~/.config/quickshell` and start it from Hyprland:

```conf
exec-once = qs
exec-once = awww-daemon
exec-once = wl-paste --watch cliphist store

bindr = SUPER, SUPER_L, exec, qs ipc call launcher toggle
bind  = SUPER, V,       exec, qs ipc call clipboard toggle
bind  = , Print,        exec, qs ipc call capture toggle
```

Blur behind the islands is set on the layer namespace `qs-bar`:

```conf
layerrule = match:namespace qs-bar, blur on
layerrule = match:namespace qs-bar, ignore_alpha 0.1
```

IPC targets: `launcher`, `clipboard`, `capture`, `settings` (for example `qs ipc call settings toggle`).

## Settings

All settings are in `~/.config/irori/settings.json`. Change them from the Settings panel (the gear in the
Control Center), or edit the file by hand: changes apply live. Caches go to `~/.cache/irori/`.

The Notion calendar token is kept in `~/.config/qs/notion-token` or libsecret, never in settings.json.

## Layout

```
quickshell/          the shell
  shell.qml          entry point
  Theme.qml          design tokens
  Config.qml         settings (reads and writes settings.json)
  state/             event bus (Peek)
  services/          singletons (audio, notifications, media, theme generation, ...)
  bar/               windows and islands
  popups/            panels that open below an island
  matugen/templates/ theme sync templates
qs-dev.nix           dev VM (guest NixOS config)
hyprland.conf        Hyprland config for the dev VM (mod = ALT)
flake.nix            nixosConfigurations.qs-dev
```

## Development

irori is developed inside a NixOS VM (`qs-dev`). `quickshell/` is 9p-mounted at the guest's
`~/.config/quickshell`, and the screen is served over VNC on port 5900. The host-side `qsdev` command
lives in a dotfiles module that references this repository by path.

```sh
qsdev up            # boot the VM (rebuilds if the guest config changed)
qsdev reload        # needed after every QML edit (9p does not forward file change events)
qsdev log [n]       # logs and errors
qsdev shot [path]   # screenshot
qsdev click x y     # also type / key / ipc / hypr to drive it
qsdev ssh <cmd>     # run a command in the guest
qsdev down          # power off
```

Changes to the look or behaviour go through the design doc and canvas first, then the QML.
The detailed workflow and gotchas are in [`CLAUDE.md`](CLAUDE.md).

## License

[MIT](LICENSE)
