#!/usr/bin/env python3
"""Check commit subjects / PR titles against irori's commit rule (Conventional Commits).

    <type>[(<scope>)][!]: <summary>

type is one of TYPES; scope is lowercase letters, digits, '-', '_', '/', '.'; the summary is in English
(it becomes the changelog and release notes), so Japanese kana / kanji are refused. Merge commits and git's own "Revert \"...\"" subjects are let through.

Usage:
    ci/commits.py --title "feat(display): ..."      check one PR title
    ci/commits.py --range origin/main..HEAD          check every non-merge commit in a git range
    ci/commits.py --file .git/COMMIT_EDITMSG         check a commit message file (commit-msg hook)
Exit status 1 when anything fails.
"""
import argparse
import re
import subprocess
import sys

TYPES = ("feat", "fix", "perf", "refactor", "docs", "chore", "ci", "build", "test", "style", "revert")
PATTERN = re.compile(r"^(?P<type>[a-z]+)(\((?P<scope>[a-z0-9_./-]+)\))?(?P<bang>!)?: (?P<summary>\S.*)$")
JAPANESE = re.compile(r"[\u3000-\u30ff\u4e00-\u9fff\uff00-\uffef]")
LET_THROUGH = re.compile(r"^(Merge |Revert \"|fixup! |squash! |amend! )")

HELP = (
    "expected '<type>[(<scope>)][!]: <summary>', type one of " + ", ".join(TYPES) + "\n"
    "  e.g. 'feat(islands): add separators', 'fix: ...', 'feat!: ...' for a breaking change"
)


def check(subject):
    """Return None when the subject is fine, else the reason it is not."""
    if LET_THROUGH.match(subject):
        return None
    m = PATTERN.match(subject)
    if not m:
        return "no Conventional Commits prefix"
    if m.group("type") not in TYPES:
        return f"unknown type '{m.group('type')}'"
    if JAPANESE.search(subject):
        return "summary must be in English (it becomes the release notes)"
    return None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--title", action="append", default=[])
    ap.add_argument("--range")
    ap.add_argument("--file")
    args = ap.parse_args()

    items = [("PR title", t) for t in args.title]
    if args.range:
        out = subprocess.run(["git", "log", "--no-merges", "--format=%h %s", args.range],
                             check=True, capture_output=True, text=True).stdout
        for line in out.splitlines():
            sha, _, subject = line.partition(" ")
            items.append((f"commit {sha}", subject))
    if args.file:
        with open(args.file, encoding="utf-8") as f:
            lines = [l for l in f.read().splitlines() if l.strip() and not l.startswith("#")]
        items.append(("commit message", lines[0] if lines else ""))

    bad = 0
    for what, subject in items:
        reason = check(subject)
        if reason:
            bad += 1
            print(f"::error::{what}: {reason}: {subject!r}" if not args.file else f"{what}: {reason}: {subject!r}")
    if bad:
        print(HELP, file=sys.stderr)
    else:
        print(f"ok: {len(items)} subject(s)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
