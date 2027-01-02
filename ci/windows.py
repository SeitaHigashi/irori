#!/usr/bin/env python3
"""Keep windows/quickshell/ in step with quickshell/.

A file there replaces the shared one of the same path on Windows, so it has to offer what the rest of the shell uses:
everything read as `Name.member`, and the required properties and signals of a file that isn't a singleton.
Exit status 1 when something is missing.
"""
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
MEMBER = re.compile(r"^  ((?:(?:readonly|required|default) )*)(property [\w.<>]+|function|signal) (\w+)", re.M)


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def qml(top):
    return sorted(os.path.relpath(os.path.join(d, f), top) for d, _, fs in os.walk(top) for f in fs if f.endswith(".qml"))


shared, over = os.path.join(ROOT, "quickshell"), os.path.join(ROOT, "windows", "quickshell")
text = {f: read(os.path.join(shared, f)) for f in qml(shared)}
bad = 0
for rel in qml(over):
    if rel not in text:
        print(f"Error: windows/quickshell/{rel}:1:1: replaces nothing: there is no quickshell/{rel}")
        bad += 1
        continue
    name = os.path.basename(rel)[:-4]
    have = {m[2] for m in MEMBER.findall(read(os.path.join(over, rel)))}
    used = {n for f, t in text.items() if f != rel for n in re.findall(rf"(?<![\w.]){name}\.(\w+)", t)}
    for mods, kind, member in MEMBER.findall(text[rel]):
        if member not in have and (member in used or "required" in mods or kind == "signal"):
            print(f"Error: windows/quickshell/{rel}:1:1: `{member}` is missing, the shared file has it")
            bad += 1
sys.exit(1 if bad else 0)
