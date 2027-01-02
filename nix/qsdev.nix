# Host-side `qsdev` command for the dev VM (`nixosConfigurations.qs-dev`).
# Run it from an irori checkout with `nix run .#qsdev -- up` (or install it with
# `nix profile install .#qsdev`), or set QSDEV_FLAKE to the checkout. On `up` it
# builds the guest from that checkout and shares its quickshell/ and wallpapers/
# (the wallpaper samples may come from the main checkout when running in a worktree).
{ pkgs }:
pkgs.writeShellScriptBin "qsdev" ''
  set -euo pipefail
  STATE="''${QSDEV_STATE:-$HOME/.local/state/qs-dev}"
  # Host-side port forwards; override per run or keep the last `up`'s values in $STATE.
  ssh_port="''${QSDEV_SSH_PORT:-$(cat "$STATE/ssh_port" 2>/dev/null || echo 2222)}"
  vnc_port="''${QSDEV_VNC_PORT:-$(cat "$STATE/vnc_port" 2>/dev/null || echo 5900)}"
  # Localhost-only VM whose host key changes on every disk reset: skip known_hosts.
  SSH_OPTS=(-p "$ssh_port" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5)
  ssh_() { ${pkgs.openssh}/bin/ssh "''${SSH_OPTS[@]}" dev@127.0.0.1 "$@"; }
  ENV='export XDG_RUNTIME_DIR=/run/user/$(id -u); export HYPRLAND_INSTANCE_SIGNATURE=$(ls -t $XDG_RUNTIME_DIR/hypr | head -1); export WAYLAND_DISPLAY=wayland-1;'
  LUA='lua() { [ "$(hyprctl eval "return 1" 2>/dev/null)" = ok ]; };'

  # The checkout to build the guest from: QSDEV_FLAKE, the repo containing PWD,
  # the checkout used by the last `up`, or PWD.
  flake() {
    if [ -n "''${QSDEV_FLAKE:-}" ]; then echo "$QSDEV_FLAKE"; return; fi
    local root=""
    if command -v git >/dev/null 2>&1; then
      root=$(git rev-parse --show-toplevel 2>/dev/null || true)
    fi
    if [ -n "$root" ] && [ -f "$root/qs-dev.nix" ] && [ -f "$root/flake.nix" ]; then echo "$root"; return; fi
    if [ -f "$STATE/flake" ]; then cat "$STATE/flake"; return; fi
    echo "$PWD"
  }

  case "''${1:-}" in
    up)
      src=$(flake)
      [ -f "$src/flake.nix" ] && [ -f "$src/qs-dev.nix" ] || {
        echo "qsdev: not in an irori checkout; run from the repo or set QSDEV_FLAKE" >&2
        exit 1
      }
      mkdir -p "$STATE"
      printf '%s' "$src" > "$STATE/flake"
      printf '%s' "$ssh_port" > "$STATE/ssh_port"
      printf '%s' "$vnc_port" > "$STATE/vnc_port"
      [ -e /dev/kvm ] || { echo "qsdev: /dev/kvm is missing (enable KVM)" >&2; exit 1; }
      render="''${QSDEV_RENDER:-}"
      if [ -z "$render" ]; then
        if [ -e /dev/dri/by-path/pci-0000:04:00.0-render ]; then
          render=/dev/dri/by-path/pci-0000:04:00.0-render
        else
          render=$(ls /dev/dri/by-path/*-render 2>/dev/null | head -n 1 || true)
        fi
      fi
      [ -n "$render" ] && [ -e "$render" ] || { echo "qsdev: no DRM render node found" >&2; exit 1; }
      keys="''${QSDEV_SSH_KEYS:-}"
      if [ -z "$keys" ]; then
        keys=$(cat "$HOME"/.ssh/id_*.pub 2>/dev/null || true)
      fi
      wallpapers="''${QSDEV_WALLPAPERS:-$src/wallpapers}"
      if [ ! -d "$wallpapers" ] && command -v git >/dev/null 2>&1; then
        common=$(git -C "$src" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)
        if [ -n "$common" ] && [ -d "$(dirname "$common")/wallpapers" ]; then
          wallpapers="$(dirname "$common")/wallpapers"
        fi
      fi
      if [ ! -d "$wallpapers" ] && [ -d "$HOME/Pictures/wallpapers" ]; then
        wallpapers="$HOME/Pictures/wallpapers"
      fi
      if [ ! -d "$wallpapers" ]; then
        wallpapers="$STATE/wallpapers"
        mkdir -p "$wallpapers"
      fi
      vm=$(QSDEV_REPO="$src" QSDEV_RENDER="$render" QSDEV_SSH_KEYS="$keys" QSDEV_WALLPAPERS="$wallpapers" \
        QSDEV_SSH_PORT="$ssh_port" QSDEV_VNC_PORT="$vnc_port" \
        QSDEV_PLUGINS="''${QSDEV_PLUGINS:-}" QSDEV_EXTRA_MODULES="''${QSDEV_EXTRA_MODULES:-}" \
        nix build --impure "$src#nixosConfigurations.qs-dev.config.system.build.vm" --no-link --print-out-paths)
      # Clear the calling session's GL / LD_* variables: QEMU comes from the flake's
      # nixpkgs (older glibc), so host mesa / libs from /run/opengl-driver break it
      # (GLIBC_2.43 not found). Point it at the matching mesa instead.
      env -u LD_LIBRARY_PATH -u LD_PRELOAD -u LD_AUDIT -u EGL_PLATFORM -u WAYLAND_DISPLAY -u DISPLAY \
        GBM_BACKENDS_PATH="${pkgs.mesa}/lib/gbm" \
        LIBGL_DRIVERS_PATH="${pkgs.mesa}/lib/dri" \
        __EGL_VENDOR_LIBRARY_DIRS="${pkgs.mesa}/share/glvnd/egl_vendor.d" \
        NIX_DISK_IMAGE="$STATE/qs-dev.qcow2" \
        setsid nohup "$vm/bin/run-qs-dev-vm" >"$STATE/vm.log" 2>&1 </dev/null &
      echo "booting; log: $STATE/vm.log" ;;
    down)   ssh_ "sudo poweroff" || true ;;
    ssh)    shift; ssh_ "$@" ;;
    shot)
      out=''${2:-$HOME/share/out/qs-dev/shot-$(date +%Y%m%d-%H%M%S).png}
      mkdir -p "$(dirname "$out")"
      ssh_ "$ENV grim -" > "$out" && echo "$out" ;;
    log)    ssh_ "$ENV qs log -t ''${2:-100}" ;;
    # 9p does not forward host inotify, so Quickshell's live reload misses host edits: restart it.
    # Hyprland 0.57 (Lua config) runs `dispatch X` as hl.dispatch(X); 0.55 (hyprlang) takes the old names.
    reload) ssh_ "$ENV $LUA pkill -x .quickshell-wra; if lua; then hyprctl dispatch 'hl.dsp.exec_cmd(\"qs\")'; else hyprctl dispatch exec qs; fi" ;;
    ipc)    shift; ssh_ "$ENV qs ipc call $*" ;;
    # Switch plugins on/off in the guest (same as Settings > Plugins): `qsdev enable ai lyrics`.
    enable|disable)
      cmd=$1; shift
      [ $# -gt 0 ] || { echo "usage: qsdev enable|disable <plugin-id>..." >&2; exit 1; }
      for id in "$@"; do
        case "$id" in *[!A-Za-z0-9._-]*) echo "qsdev: bad plugin id '$id'" >&2; exit 1 ;; esac
        ssh_ "$ENV qs ipc call plugins $cmd '$id'"
      done ;;
    hypr)   shift; ssh_ "$ENV hyprctl -j $*" ;;
    click)  ssh_ "$ENV $LUA if lua; then hyprctl dispatch 'hl.dsp.cursor.move({ x = $2, y = $3 })'; else hyprctl dispatch movecursor $2 $3; fi && ydotool click 0xC0" ;;
    type)   shift; printf '%s' "$*" | ssh_ "$ENV wtype -" ;;
    key)    ssh_ "$ENV wtype -k $2" ;;
    *) echo "usage: qsdev up|down|ssh|shot [path]|log [n]|reload|ipc ...|enable|disable <id>...|hypr ...|click x y|type text|key name" >&2; exit 1 ;;
  esac
''
