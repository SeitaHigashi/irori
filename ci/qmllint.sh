#!/usr/bin/env bash
# Lint the shell's QML with qmllint.
# Quickshell serves the config as the virtual module `qs` (qs, qs.bar, qs.services, ...) and writes its
# qmldir files only at runtime, so this builds an equivalent tree in a temp dir: one qmldir per directory,
# `singleton` for files with `pragma Singleton`. Files are copied (a symlink makes qmllint resolve the
# implicit same-directory import in the real, qmldir-less folder); paths in the output are mapped back.
set -euo pipefail
root=$(cd "$(dirname "$0")/../quickshell" && pwd)
: "${QUICKSHELL_QML:?set QUICKSHELL_QML to the Quickshell qml import dir, e.g. /nix/store/...-quickshell/lib/qt-6/qml}"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

while IFS= read -r dir; do
  rel=${dir#"$root"}; rel=${rel#/}
  dots=${rel//\//.}
  mod=qs${dots:+.$dots}
  out="$tmp/qs${rel:+/$rel}"; mkdir -p "$out"
  { echo "module $mod"
    for f in "$dir"/*.qml; do
      [ -e "$f" ] || continue
      name=$(basename "$f" .qml)
      if grep -q '^pragma Singleton' "$f"; then echo "singleton $name 1.0 $name.qml"; else echo "$name 1.0 $name.qml"; fi
      cp "$f" "$out/$name.qml"
    done
  } > "$out/qmldir"
  for f in "$dir"/*.js; do [ -e "$f" ] && cp "$f" "$out/"; done
done < <(find "$root" -type d -not -path '*/matugen*')

mapfile -t files < <(find "$tmp/qs" -name '*.qml' | sort)
qmllint -I "$tmp" -I "$QUICKSHELL_QML" "$@" "${files[@]}" 2>&1 | sed "s|$tmp/qs/|quickshell/|g"
