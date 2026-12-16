# Changelog

Every change to this repo is recorded here, in plain words, one entry
per change. The mechanics are settled in
`protocol/changelog-mechanics.md`; this file is the working guide.

## The layout

- `unreleased/` — entry files for changes that have merged but not yet
  been released. One file per change.
- `<M.m.p>.md` — one file per release, assembled from the entries it
  shipped (e.g. `0.1.0.md`). Written by the release step, never by
  hand. The assembled file follows Keep a Changelog: a
  `## [<version>] - <date>` heading (linked to the release or the
  compare view) and the entries grouped as bullets under
  `### Added` / `### Changed` / `### Deprecated` / `### Removed` /
  `### Fixed` / `### Security`, empty groups omitted.
- The repo's `version.json` (at the root) carries the last released
  version. Between releases it keeps showing that version; nothing
  stamps an in-between version into the tree.

## Writing an entry

Every PR adds **exactly one** entry file to `unreleased/`. There are
no exempt changes — docs and protocol changes get entries too.

**Filename:** `M.m.p-<slug>.md`, where `M.m.p` is the version the entry
will release as and `<slug>` is a few lowercase words joined with
hyphens, e.g. `0.2.0-lantern-light-falloff.md`. The version is derived
when you write the PR: run

```
python3 tools/changelog.py next-version
```

and use what it prints. The name is a label, not a promise — if a
bigger bump lands before the release, the release takes the bigger
version, and the release step assembles entries by their contents,
not their filenames.

**Contents:** a two-line header, a blank line, then the summary:

```
bump: minor
ship: yes

Adds the lantern light falloff curve so hub lamps fade with distance
instead of cutting off at the edge of their radius.
```

- `bump:` is one of `major`, `minor`, or `patch` — how much this
  change raises the version when it releases. Choosing one: `patch`
  is the default for routine work; minor and major are deliberate,
  on-demand bumps — the policy is in
  `protocol/changelog-mechanics.md` ("Choosing the bump").
- `ship:` is `yes` if the change affects the game build, `no` if it
  does not (docs, protocol, tooling). A release rebuilds the game
  and uploads it to itch.io only when at least one of its entries
  says `ship: yes`.
- `kind:` (optional, after `ship:`) is the entry's Keep a Changelog
  category — one of `added`, `changed`, `deprecated`, `removed`,
  `fixed`, `security`. The assembled release file groups entries
  under these headings. An entry with no `kind:` stands as `added`;
  name the category when the change is one (a fix, a removal, a
  behaviour change).
- The summary is plain words a player or a teammate could read: what
  changed, and why if it is not obvious. One or two sentences is
  normal.

Check an entry before you push:

```
python3 tools/changelog.py validate design/changelog/unreleased/<your-entry>.md
```

## What CI does with entries

- **On a PR** (`changelog-pr` workflow): the PR fails if it adds no
  entry, more than one entry, or a malformed one (missing bump,
  missing ship declaration, empty summary, bad filename, or a name
  that collides with an existing entry).
- **On a push to main** (`changelog-audit` workflow): the same check
  runs over the commits the push brought in. A direct push that
  arrives without its entry fails the check on main and opens a
  tracking issue naming the push; the fix is a small follow-up PR
  adding the missing entry. PR merges pass naturally — the entry
  rides in with the merge.
- **On a release PR**: CI additionally checks that the assembled
  changelog's version equals the derived next version and that
  `version.json` matches it.

## Cutting a release

A release is a deliberate PR, cut when the unreleased pool should
become a version:

1. Run `python3 tools/changelog.py assemble`. It derives the next
   version from the latest `v*` tag plus the largest pending bump
   (the very first release is always `0.1.0`), writes
   `design/changelog/<version>.md` from the pending entries, writes
   the version into `version.json`, and deletes the entry files.
2. Open a PR with those changes. CI validates it as a release PR.
3. When it merges, the `changelog-release` workflow places the tag
   `v<version>` on the merge commit — no human step, and no bot
   commit: a tag is a ref, not a commit. The workflow also reports
   whether the release contains a `ship: yes` entry, which is the
   decision the game rebuild / itch.io upload step keys off (that
   step itself is future work).
