#!/usr/bin/env python3
"""Keep the shell on its shared components and type scale.

Rules (CLAUDE.md "Shared components and sizes"):
  raw-mousearea  `MouseArea {` outside the shared widgets in popups/: use PillButton, TextButton, IconButton,
                 Switch, Toggle, Segmented, ... instead.
  raw-input      `TextInput {` / `TextField {` / `TextEdit {` / `TextArea {` outside popups/Field.qml: use Field.
  size-literal   a number in a font size (`pixelSize`, `pointSize`, `fontSize`, `iconSize`) outside Theme.qml:
                 use Theme.text* / Theme.icon* (plugins: api.theme.*).
  icon-tip       `IconButton {` without a `tip:` (the tooltip is the only label an icon button has).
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
    for e in errors:
        print(e)
    if errors:
        print(f"components: {len(errors)} violation(s); see CLAUDE.md \"Shared components and sizes\"", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
