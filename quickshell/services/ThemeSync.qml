pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Pushes the wallpaper scheme outside the shell ("Apply to" in the wallpaper panel): one
// `matugen image` run with a config holding only the enabled targets' templates
// (matugen/templates/), then each target's reload hook. Hyprland borders need no template.
Singleton {
  id: root
  readonly property var names: ["Shell", "Hyprland borders", "GTK", "Qt", "Terminal", "Neovim", "VS Code"]
  readonly property var ids: ({ "Hyprland borders": "hypr", "GTK": "gtk", "Qt": "qt", "Terminal": "term", "Neovim": "nvim", "VS Code": "vscode" })
  function on(name) { return name === "Shell" || !!ThemeGen.targets[name]; }

  function run() {
    if (!ThemeGen.auto || !ThemeGen.wallpaper) return;
    proc.environment = {
      WP: ThemeGen.wallpaper,
      ACCENT: ThemeGen.accent,
      TPL: Quickshell.shellDir + "/matugen/templates",
      ON: names.filter(n => n !== "Shell" && on(n)).map(n => ids[n]).join(" ")
    };
    proc.running = true;
  }

  Process {
    id: proc
    command: ["sh", "-c", `
      cfg=$(mktemp --suffix .toml); trap 'rm -f "$cfg"' EXIT
      echo "[config]" > "$cfg"
      add() { printf '[templates.%s]\\ninput_path = "%s"\\noutput_path = "%s"\\n' "$1" "$TPL/$2" "$3" >> "$cfg"; }
      C=$HOME/.config
      for t in $ON; do case $t in
        hypr) hyprctl keyword general:col.active_border "rgb(\${ACCENT#\\#})" >/dev/null ;;
        gtk) add gtk3 gtk.css "$C/gtk-3.0/gtk.css"; add gtk4 gtk.css "$C/gtk-4.0/gtk.css" ;;
        qt) add qt5 qtct.conf "$C/qt5ct/colors/matugen.conf"; add qt6 qtct.conf "$C/qt6ct/colors/matugen.conf" ;;
        term) add kitty kitty.conf "$C/kitty/matugen.conf"; add wezterm wezterm.toml "$C/wezterm/colors/matugen.toml" ;;
        nvim) add nvim nvim.lua "$C/nvim/colors/matugen.lua" ;;
        vscode) d=$HOME/.vscode/extensions/matugen-theme; mkdir -p "$d"; cp -f "$TPL/vscode-package.json" "$d/package.json"
                add vscode vscode.json "$d/themes/matugen-color-theme.json" ;;
      esac; done
      grep -q templates "$cfg" || exit 0
      matugen image "$WP" -c "$cfg" -m light --source-color-index 0 -q --continue-on-error || exit 1
      case " $ON " in *" term "*) pkill -USR1 -x kitty ;; esac
      case " $ON " in *" nvim "*)
        for s in "\${XDG_RUNTIME_DIR:-/tmp}"/nvim.*.0 /tmp/nvim.*/0; do
          [ -S "$s" ] && nvim --server "$s" --remote-send '<C-\\><C-N>:colorscheme matugen<CR>' 2>/dev/null
        done ;;
      esac
      exit 0
    `]
    stderr: StdioCollector { id: err }
    onExited: code => { if (code !== 0) console.warn("ThemeSync: matugen failed", code, err.text); }
  }
}
