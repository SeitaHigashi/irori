#!/usr/bin/env python3
"""Keep the shell on its shared components and type scale.

Rules (CLAUDE.md "Shared components and sizes"):
  raw-mousearea  `MouseArea {` outside the shared widgets in popups/: use PillButton, TextButton, IconButton,
                 Switch, Toggle, Segmented, ... instead.
  raw-input      `TextInput {` / `TextField {` / `TextEdit {` / `TextArea {` outside popups/Field.qml: use Field.
  size-literal   a number in a font size (`pixelSize`, `pointSize`, `fontSize`, `iconSize`) outside Theme.qml:
                 use Theme.text* / Theme.icon* (plugins: api.theme.*).
  icon-tip       `IconButton {` without a `tip:` (the tooltip is the only label an icon button has).
  panel-grid     built-in registry panels declare a 1-3 col x 1-8 row size in PanelSizes (Dashboard is a host
                 exception); Popup panels carry `sizeKey:` naming a PanelSizes entry.
Plugins (examples/plugins/) can't import irori's widgets, so only size-literal applies to them.

A site that really needs the raw element (a slider, a drag handle, a list row, the island surface, a look the
shared widgets don't have yet) says why in a marker on the same line or on the line just above:

    MouseArea {   // allow-raw: slider track, drag to set the value

The marker must carry a reason. Output uses qmllint's "Error: file:line:col: message" form, so CI turns it into
annotations. Exit status 1 when there is any violation.

`components.py --plugin DIR...` checks plugin folders outside this repo (their CI fetches this file), size rule only,
with paths relative to the current directory.
"""
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SCAN = ["quickshell", "examples/plugins"]
SKIP_DIRS = {"matugen"}

# The shared widgets themselves (they are where the raw elements belong).
SHARED = {f"quickshell/popups/{n}.qml" for n in (
    "PillButton", "TextButton", "IconButton", "PinButton", "HoverButton", "Field", "Switch", "Toggle", "Segmented", "SectionLabel",
    "Divider", "ScrollColumn", "Notes", "PageHeader", "Spinner", "MenuRow")}
FIELD = "quickshell/popups/Field.qml"
THEME = "quickshell/Theme.qml"

MARKER = re.compile(r"//\s*allow-raw\s*:\s*(\S.*)?$")
MOUSE = re.compile(r"(?<![\w.])MouseArea\s*\{")
ICON = re.compile(r"(?<!: )(?<![\w.])IconButton\s*\{")   # not `component X: IconButton {`
INPUT = re.compile(r"(?<![\w.])(TextInput|TextField|TextEdit|TextArea)\s*\{")
# `font.pixelSize: …`, `pixelSize: …` (inside `font { }`), `fontSize: …`, `iconSize: …`, incl. property declarations.
SIZE = re.compile(r"(?<![\w])(?:font\.)?(pixelSize|pointSize|fontSize|iconSize)\s*:\s*([^;]*)")
NUMBER = re.compile(r"(?<![\w.])\d+(?:\.\d+)?(?![\w])")
COMPARE = re.compile(r"(?:[<>]=?|[=!]==?)\s*-?\d+(?:\.\d+)?")


def strip_comment(line):
    """The code part of a line: drops a trailing // comment that is outside a string."""
    quote = None
    i = 0
    while i < len(line):
        c = line[i]
        if quote:
            if c == "\\":
                i += 1
            elif c == quote:
                quote = None
        elif c in "\"'`":
            quote = c
        elif line.startswith("//", i):
            return line[:i]
        i += 1
    return line


def strip_strings(code):
    return re.sub(r"\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*'", '""', code)


def allowed(lines, i):
    """(allowed, error) for line i: a marker on it or alone on the line above."""
    for j in (i, i - 1):
        if j < 0:
            continue
        line = lines[j]
        if j == i - 1 and strip_comment(line).strip():
            continue  # the line above is code: its marker belongs to it
        m = MARKER.search(line)
        if m:
            return (True, None) if m.group(1) else (False, "allow-raw needs a reason after the colon")
    return False, None


def check(rel, text, plugin=None):
    out = []
    lines = text.split("\n")
    if rel.startswith("quickshell/") and rel not in SHARED:
        for m in ICON.finditer(text):
            depth, j = 1, m.end()
            while depth and j < len(text):
                depth += {"{": 1, "}": -1}.get(text[j], 0)
                j += 1
            if not re.search(r"(?<![\w.])tip\s*:", text[m.end():j]):
                n = text.count("\n", 0, m.start())
                if not allowed(lines, n)[0]:
                    col = m.start() - text.rfind("\n", 0, m.start())
                    out.append(f"Error: {rel}:{n + 1}:{col}: [icon-tip] IconButton without `tip`: (or `// allow-raw: <reason>`)")
    in_block = False
    for i, line in enumerate(lines):
        code = line
        if in_block:
            end = code.find("*/")
            if end < 0:
                continue
            code, in_block = " " * (end + 2) + code[end + 2:], False
        while "/*" in strip_comment(code):
            start = code.find("/*")
            end = code.find("*/", start + 2)
            if end < 0:
                code, in_block = code[:start], True
                break
            code = code[:start] + " " * (end + 2 - start) + code[end + 2:]
        code = strip_strings(strip_comment(code))

        def report(col, rule, msg):
            ok, err = allowed(lines, i)
            if err:
                out.append(f"Error: {rel}:{i + 1}:{col + 1}: [{rule}] {err}")
            elif not ok:
                out.append(f"Error: {rel}:{i + 1}:{col + 1}: [{rule}] {msg} (or say why with `// allow-raw: <reason>`)")

        # Plugins can't import irori's modules (PluginApi.qml), so only the size rule applies to them.
        if plugin is None:
            plugin = not rel.startswith("quickshell/")
        if not plugin and rel not in SHARED:
            for m in MOUSE.finditer(code):
                report(m.start(), "raw-mousearea",
                       "raw MouseArea: use a shared widget from popups/ (PillButton, TextButton, IconButton, Switch, Toggle, Segmented, ...)")
        if not plugin and rel != FIELD:
            for m in INPUT.finditer(code):
                report(m.start(), "raw-input", f"raw {m.group(1)}: use popups/Field")
        if rel != THEME:
            for m in SIZE.finditer(code):
                value = COMPARE.sub("", m.group(2))
                if NUMBER.search(value):
                    report(m.start(), "size-literal",
                           f"number in {m.group(1)}: use Theme.text*/Theme.icon* (plugins: api.theme.*)")
    return out


def at_line(path, needle):
    """(line, col) of the first occurrence of needle in a repo-relative file, for error output."""
    try:
        with open(os.path.join(ROOT, path), encoding="utf-8") as f:
            for i, line in enumerate(f):
                c = line.find(needle)
                if c >= 0:
                    return i + 1, c + 1
    except OSError:
        pass
    return 1, 1


def panel_grid():
    """Panel size declarations on the 380x100 widget grid (DESIGN.md: panel sizes)."""
    out = []
    sizes_rel = "quickshell/state/PanelSizes.qml"
    panels_rel = "quickshell/state/Panels.qml"
    try:
        sizes_text = open(os.path.join(ROOT, sizes_rel), encoding="utf-8").read()
        panels_text = open(os.path.join(ROOT, panels_rel), encoding="utf-8").read()
    except OSError:
        return out
    builtins = sizes_text[sizes_text.find("builtins:"):sizes_text.find("function of")]
    sizes = {}
    for m in re.finditer(r'"(\w+)":\s*\{([^{}]*)\}', builtins):
        name, body = m.group(1), m.group(2)

        def field(key):
            mm = re.search(r'\b' + key + r':\s*(\d+)', body)
            return int(mm.group(1)) if mm else None

        cols, rows = field("cols"), field("rows")
        if cols is None or rows is None:
            line, col = at_line(sizes_rel, '"' + name + '"')
            out.append(f"Error: {sizes_rel}:{line}:{col}: [panel-grid] {name}: needs cols and rows")
            continue
        sizes[name] = (cols, rows)
        if not (1 <= cols <= 3 and 1 <= rows <= 8):
            line, col = at_line(sizes_rel, '"' + name + '"')
            out.append(f"Error: {sizes_rel}:{line}:{col}: [panel-grid] {name}: size must be 1-3 cols x 1-8 rows")
        min_cols = field("minCols"); min_cols = 1 if min_cols is None else min_cols
        max_cols = field("maxCols"); max_cols = 3 if max_cols is None else max_cols
        min_rows = field("minRows"); min_rows = 1 if min_rows is None else min_rows
        max_rows = field("maxRows"); max_rows = 8 if max_rows is None else max_rows
        for key, value, lo, hi in (("minCols", min_cols, 1, 3), ("maxCols", max_cols, 1, 3),
                                   ("minRows", min_rows, 1, 8), ("maxRows", max_rows, 1, 8)):
            if not (lo <= value <= hi):
                line, col = at_line(sizes_rel, '"' + name + '"')
                out.append(f"Error: {sizes_rel}:{line}:{col}: [panel-grid] {name}: {key} must be {lo}-{hi}")
        if min_cols > max_cols or min_rows > max_rows or not (min_cols <= cols <= max_cols) or not (min_rows <= rows <= max_rows):
            line, col = at_line(sizes_rel, '"' + name + '"')
            out.append(f"Error: {sizes_rel}:{line}:{col}: [panel-grid] {name}: min/max must contain the declared size")
    registry = panels_text[panels_text.find("builtinPanels:"):panels_text.find("readonly property var openers")]
    # Dashboard is a host for other widgets, not a widget itself (DESIGN.md exceptions).
    for m in re.finditer(r'"(\w+)":\s*\{', registry):
        name = m.group(1)
        if name not in sizes and name != "dashboard":
            line, col = at_line(panels_rel, '"' + name + '"')
            out.append(f"Error: {panels_rel}:{line}:{col}: [panel-grid] {name}: no PanelSizes declaration (or add it to the exceptions)")
    popups = os.path.join(ROOT, "quickshell/popups")
    for name in sorted(os.listdir(popups)):
        if not name.endswith(".qml"):
            continue
        rel = f"quickshell/popups/{name}"
        text = open(os.path.join(popups, name), encoding="utf-8").read()
        if not re.search(r'^Popup\s*\{', text, re.M):
            continue
        keys = re.findall(r'\bsizeKey:\s*"([^"]+)"', text)
        if not keys and name not in ("Dashboard.qml", "PluginPanel.qml"):
            line, col = at_line(rel, "Popup {")
            out.append(f"Error: {rel}:{line}:{col}: [panel-grid] Popup panel needs sizeKey (or a documented host-sized exception)")
        for key in keys:
            if key not in sizes:
                line, col = at_line(rel, '"' + key + '"')
                out.append(f"Error: {rel}:{line}:{col}: [panel-grid] sizeKey {key}: not defined in PanelSizes")
    # Explicit PanelSizes lookups must name a known entry (plugin names come from Plugins.part instead).
    for dirpath, dirnames, filenames in os.walk(os.path.join(ROOT, "quickshell")):
        dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS)
        for fname in sorted(filenames):
            if not fname.endswith(".qml"):
                continue
            rel = os.path.relpath(os.path.join(dirpath, fname), ROOT)
            text = open(os.path.join(dirpath, fname), encoding="utf-8").read()
            for m in re.finditer(r'PanelSizes\.of\("([^"]+)"\)', text):
                if m.group(1) not in sizes:
                    line, col = at_line(rel, '"' + m.group(1) + '"')
                    out.append(f"Error: {rel}:{line}:{col}: [panel-grid] PanelSizes.of({m.group(1)}): not defined in PanelSizes")
    return out


def main():
    errors = []
    args = sys.argv[1:]
    plugin_mode = bool(args) and args[0] == "--plugin"
    tops = (args[1:] or ["."]) if plugin_mode else SCAN
    for top in tops:
        base = top if plugin_mode else os.path.join(ROOT, top)
        for dirpath, dirnames, filenames in os.walk(base):
            dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS)
            for name in sorted(filenames):
                if not name.endswith(".qml"):
                    continue
                path = os.path.join(dirpath, name)
                rel = os.path.relpath(path, "." if plugin_mode else ROOT)
                with open(path, encoding="utf-8") as f:
                    errors += check(rel, f.read(), True if plugin_mode else None)
    if not plugin_mode:
        errors += panel_grid()
    for e in errors:
        print(e)
    if errors:
        print(f"components: {len(errors)} violation(s); see CLAUDE.md \"Shared components and sizes\"", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
