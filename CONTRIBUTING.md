# Contributing

## Commit rule

Every commit subject and every PR title starts with a [Conventional Commits](https://www.conventionalcommits.org/) prefix:

```
<type>[(<scope>)][!]: <summary>
```

| type | use for | release |
|---|---|---|
| `feat` | a new feature or a visible change in behaviour | minor (patch after 1.0: major for `!`) |
| `fix` | a bug fix | patch |
| `perf` | faster / less power, same behaviour | patch |
| `refactor`, `docs`, `chore`, `ci`, `build`, `test`, `style` | no user-visible change | none |
| `revert` | undoing an earlier commit | — |

- `scope` is optional, lowercase, and names the part touched: `islands`, `display`, `settings`, `plugins`, `ci`, …
- A breaking change (settings key renamed, a new hard requirement such as a Hyprland version, a plugin API change)
  gets `!` after the type/scope, or a `BREAKING CHANGE: <what>` footer.
- The summary is in English: it becomes `CHANGELOG.md` and the GitHub Release notes. Keep the subject on one line.
  (PR descriptions and review discussion can stay in Japanese.)
- Merge commits and git's `Revert "..."` subjects are accepted as they are.

Examples: `feat(islands): separators are user-added elements`, `fix(capture): give slurp /dev/null as stdin`,
`feat!: require Hyprland 0.57 (Lua config)`.

PRs are squash-merged with the PR title as the commit subject, so the title matters most; on a rebase merge every
commit lands as is, so their subjects follow the rule too. CI (`.github/workflows/commits.yml`) checks both on every PR.
Check locally with `python3 ci/commits.py --range origin/main..HEAD`, or turn on the hook once per clone:

```sh
git config core.hooksPath .githooks
```

## Releases

release-please (`.github/workflows/release.yml`) reads those prefixes on `main`, opens a
`chore(main): release X.Y.Z` PR and merges it right away, so every merged `feat` / `fix` / `perf` / `!` PR is released on
its own: the workflow bumps `quickshell/Version.qml`, `.release-please-manifest.json` and `CHANGELOG.md`, tags `vX.Y.Z`
and publishes the GitHub Release. Before 1.0, `feat` and `!` bump the minor, `fix` / `perf` the patch; `docs`, `chore`,
`ci`, `refactor`, … release nothing. Never edit the version by hand.

A commit that landed without a prefix can be corrected after the fact: put a block like this in the body of its
merged PR, with a blank line between entries, and run the release workflow again (Actions > release > Run workflow):

```
BEGIN_COMMIT_OVERRIDE
feat(scope): what it should have said

fix: another change in the same PR
END_COMMIT_OVERRIDE
```

The block replaces that PR's commit messages entirely. Don't write the marker word anywhere else in the body (not even
in prose or code spans before the block): release-please takes the text after its first occurrence.
