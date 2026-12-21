pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Pushes the wallpaper scheme outside the shell ("Apply to" in the wallpaper panel): one
// `matugen image` run with a config holding only the enabled targets' templates
// (matugen/templates/), then each target's reload hook. Hyprland borders need no template.
// Everything is written for the current colour mode (ThemeGen.dark). "App color scheme" sets the
// desktop-wide preference (gsettings color-scheme, read by apps through xdg-desktop-portal) and the
// GTK3 theme adw-gtk3 / adw-gtk3-dark; it runs with or without "Theme from wallpaper".
Singleton {
  id: root
  readonly property var names: ["Shell", "App color scheme", "Hyprland borders", "GTK", "Qt", "Terminal", "Neovim", "VS Code"]
  readonly property var ids: ({ "App color scheme": "scheme", "Hyprland borders": "hypr", "GTK": "gtk", "Qt": "qt", "Terminal": "term", "Neovim": "nvim", "VS Code": "vscode" })
  // App color scheme is on unless switched off (settings from before it existed lack the key).
  function on(name) { return name === "Shell" || (name === "App color scheme" ? ThemeGen.targets[name] !== false : !!ThemeGen.targets[name]); }

  function run() {
    const wall = ThemeGen.auto && !!ThemeGen.wallpaper;
    const list = names.filter(n => n !== "Shell" && on(n) && (wall || n === "App color scheme")).map(n => ids[n]);
    if (!list.length) return;
    proc.running = false;
    proc.environment = {
      MODE: ThemeGen.dark ? "dark" : "light",
      WP: ThemeGen.wallpaper,
      ACCENT: ThemeGen.accent,
      TPL: Quickshell.shellDir + "/matugen/templates",
      ON: list.join(" ")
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
        scheme)
          [ "$MODE" = dark ] && cs=prefer-dark || cs=default
          gsettings set org.gnome.desktop.interface color-scheme "$cs" || fail="$fail gsettings"
          # GTK3 has no colour-scheme switch: swap adw-gtk3 <-> adw-gtk3-dark when it is installed.
          for d in \${XDG_DATA_HOME:-$HOME/.local/share} $(echo "\${XDG_DATA_DIRS:-/usr/share}" | tr : ' '); do
            [ -d "$d/themes/adw-gtk3" ] || continue
            [ "$MODE" = dark ] && g=adw-gtk3-dark || g=adw-gtk3
            gsettings set org.gnome.desktop.interface gtk-theme "$g" || fail="$fail gtk-theme"; break
          done ;;
        # Hyprland 0.57 (Lua config) has no keyword: set it with hl.config through eval.
        hypr) c="rgb(\${ACCENT#\\#})"
              hyprctl eval "hl.config({ general = { col = { active_border = \\"$c\\" } } })" >/dev/null ;;
        gtk) add gtk3 gtk.css "$C/gtk-3.0/matugen.css"; add gtk4 gtk.css "$C/gtk-4.0/matugen.css" ;;
        qt) add qt5 qtct.conf "$C/qt5ct/colors/matugen.conf"; add qt6 qtct.conf "$C/qt6ct/colors/matugen.conf" ;;
        term) add kitty kitty.conf "$C/kitty/matugen.conf"; add wezterm wezterm.toml "$C/wezterm/colors/matugen.toml" ;;
        nvim) add nvim nvim.lua "$C/nvim/colors/matugen.lua" ;;
        vscode) d=$HOME/.vscode/extensions/matugen-theme; mkdir -p "$d"
                [ "$MODE" = dark ] && ui=vs-dark || ui=vs
                sed "s/\"uiTheme\": \"vs\"/\"uiTheme\": \"$ui\"/" "$TPL/vscode-package.json" > "$d/package.json"
                add vscode vscode.json "$d/themes/matugen-color-theme.json" ;;
      esac; done
      [ -n "$fail" ] && echo "failed:$fail" >&2
      grep -q templates "$cfg" || { [ -z "$fail" ]; exit; }
      matugen image "$WP" -c "$cfg" -m "$MODE" --source-color-index 0 -q --continue-on-error || exit 1
      # gtk.css is the user's: only add an import on top (their rules then win). cat > keeps a symlink.
      # A gtk.css irori generated before this is replaced.
      case " $ON " in *" gtk "*)
        line='@import url("matugen.css");'
        for f in "$C/gtk-3.0/gtk.css" "$C/gtk-4.0/gtk.css"; do
          if [ ! -e "$f" ] || head -n1 "$f" | grep -qF '(Quickshell ThemeSync)'; then echo "$line" > "$f" || fail="$fail gtk.css"
          elif ! grep -qF "$line" "$f"; then
            { echo "$line"; cat "$f"; } > "$f.irori" && cat "$f.irori" > "$f" && rm "$f.irori" || fail="$fail gtk.css"
          fi
        done ;;
      esac
      case " $ON " in *" nvim "*) sed -i "s/^vim.o.background = \"[a-z]*\"/vim.o.background = \"$MODE\"/" "$C/nvim/colors/matugen.lua" ;; esac
      case " $ON " in *" vscode "*) sed -i "s/\"type\": \"[a-z]*\"/\"type\": \"$MODE\"/" "$HOME/.vscode/extensions/matugen-theme/themes/matugen-color-theme.json" ;; esac
      case " $ON " in *" term "*) pkill -USR1 -x kitty ;; esac
      case " $ON " in *" nvim "*)
        for s in "\${XDG_RUNTIME_DIR:-/tmp}"/nvim.*.0 /tmp/nvim.*/0; do
          [ -S "$s" ] && nvim --server "$s" --remote-send '<C-\\><C-N>:colorscheme matugen<CR>' 2>/dev/null
        done ;;
      esac
      [ -z "$fail" ]
    `]
    stderr: StdioCollector { id: err }
    onExited: code => { if (code !== 0) console.warn("ThemeSync: failed", code, err.text); }
  }
}
