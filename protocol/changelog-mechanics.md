# Changelog mechanics

Status: **settled — decided by Vira, 2026-12-07.** This takes effect
when this PR merges. The decisions are recorded at the end.

## Why the demo's scheme is not carried over

The demo's changelog discipline is worth keeping; its mechanics have
two defects, both named by Vira:

1. **Versioning writes a commit after the merge.** The demo's CI stamps
   the new version into the tree once a PR lands, so every merge is
   followed by a bot commit that local clones then have to pull. Clones
   drift after every version bump, and the tree that was reviewed and
   merged is not the tree that carries the version.
2. **Versioning dictates the merge style.** The demo's version labels
   are derived in a way that only works when PRs are squash-and-merged,
   so every PR must land the same way whether or not that suits the
   change.

Any scheme adopted here has to avoid both: **no commit exists because
versioning happened**, and **the version comes out right no matter how
a PR was merged**.

## What carries over from the demo

- One **plain-words entry per change**, written by the change's author
  and shipped in the same PR as the change.
- **One label per change** — the entry is the unit of history, not a
  commit and not a PR description.
- **CI validates** that a PR carries its entry. CI checks; it never
  writes to the repo.

## The scheme

### Entries ride in the PR

Each PR adds exactly one small entry file to the *unreleased* folder,
`design/changelog/unreleased/`, alongside the changelog itself in
`design/changelog/`. There are no exempt changes: docs and protocol
changes get entries like everything else (see "Inclusions, not
exclusions" below).

The entry says, in plain words, what changed, and declares two things:

- **Its bump** — one of **major**, **minor**, or **patch**.
- **Whether it ships** — whether the change affects the game build
  (`ship: yes`) or not (`ship: no`, for docs- and protocol-only
  changes).

An entry may also declare a third thing: its **kind**, the Keep a
Changelog category the assembled release file groups it under —
`added`, `changed`, `deprecated`, `removed`, `fixed`, or
`security` (`kind:` header line). No `kind:` stands as `added`.
The assembled file itself is Keep a Changelog form — a bracketed,
dated, linked version heading and the entries as bullets under
the six category headings — as rendered by
`tools/changelog_render.py`. The fragment mechanics above are
towncrier's pattern and stand as they are; the assembled format
is the part that follows the public convention (adopted
2026-12-16, from the house's homebrew-conventions audit).

The entry file is named for the version it will release as, in the
same `M.m.p` shape used everywhere else, plus a short slug so several
entries aiming at the same version stay distinct files:
`0.2.0-lantern-light-falloff.md`. The version in the name is the one
derived when the PR is written — the latest tag raised by the largest
pending bump, the entry's own included. The name is a label, not a
promise: if a larger bump lands before the release, the release still
takes the larger version, and the release PR assembles entries by
their contents, not by their filenames.

Because the entry merges with the change, the merged tree already
contains its own history — there is nothing left for a bot to write
afterwards. The first requirement is met by construction.

### Choosing the bump

**Patch is the default.** Routine work — fixes, docs, batch ports,
incremental additions of the ordinary kind — declares `bump: patch`,
the third number. Minors and majors are incremented only on demand:
a **minor** bump happens at a **Grok Build week start**; a **major**
bump happens at **release milestones**. Because the derived version
takes the largest pending bump, one stray minor in the pool pulls
the whole release up with it — the larger bumps are deliberate acts,
not habits.

### Inclusions, not exclusions

Nothing is exempt from the entry requirement, so there is no
exemption list to argue about. Instead, the `ship` declaration sorts
out what a release *does*:

- A release whose entries include at least one `ship: yes` change
  triggers a **game rebuild and an itch.io upload**, as releases
  normally do.
- A release made only of `ship: no` entries — docs, protocol, and
  other changes that do not touch the game build — is still recorded,
  versioned, and tagged, but it **does not rebuild or upload the
  game**. Nothing ships because nothing changed in the build.

The version derivation below is the same either way; the `ship` flags
only decide whether a release rebuilds the game.

### The version is derived, not stamped

No tooling ever writes the current version into the tree. It is
computed from two things that already exist:

- the **latest release tag**, and
- the **entry files merged since that tag**, each carrying its bump.

The next version is the latest tag's version raised by the largest
bump among those entries. Both inputs are files and refs — nothing is
read from the shape of the commit graph — so the answer is the same
whether PRs landed as squash merges, merge commits, or rebases. The
second requirement is met by construction.

### Direct pushes to main: the audit

Entries normally arrive by PR, where CI checks them before merge. A
direct push to main skips that gate, so the same check also runs as
an **audit on every push to main**, over the commits the push brought
in:

- If the push changed things and no entry arrived in the same push,
  **CI fails on main and opens a tracking issue naming the push**.
  Failing checks and opening issues are CI's only teeth — it still
  never writes a commit.
- The remedy is a small follow-up PR that adds the missing entry. It
  joins the unreleased pool like any other entry, and the derived
  version comes out exactly as it would have if the entry had ridden
  in with the change — the audit delays the paperwork, never the
  arithmetic.
- PR merges pass the audit naturally, because the entry rides in with
  the merge. A release merge passes because the assembled changelog
  file accounts for the entries it consumed.

So a direct push is never silently unrecorded: either its entry is
with it, or the omission is a red check and an open issue until the
follow-up lands.

### A release is a tag placed on a merge commit

Cutting a release is a deliberate act, not a background process:

1. A *release PR* assembles the unreleased entries into the changelog
   file for the new version (named for it, e.g.
   `design/changelog/0.2.0.md`), writes that version into the game's
   version file, and deletes the entry files from the unreleased
   folder. It is an ordinary PR — reviewed like any other, and merged
   in whatever style suits it.
2. When the release PR merges, **CI places the release tag**
   (`v0.2.0`) **on that merge commit** — no human step. Tagging
   creates no commits, so clones never drift from a release; they
   pick the tag up on any ordinary fetch.
3. The GitHub release notes are assembled from the same entry files,
   so the published notes and the in-repo changelog cannot disagree.
4. Whether the release also rebuilds the game and uploads it to
   itch.io follows the entries' `ship` flags, as described above.

Between releases, the version file still shows the last released
version. A build that needs to name an in-between state derives it at
build time (latest tag plus the merged-entry count) and never writes
it back.

### CI's whole job

- On a PR: fail if a change adds no entry, adds more than one, or
  adds a malformed one (missing bump, missing `ship` declaration,
  empty summary, or a filename that collides with an existing entry).
- On a push to main: run the audit described above — fail and open a
  tracking issue if changes arrived without their entry.
- On a release PR: additionally check that the assembled changelog
  file's version equals the derived next version, and that the
  version file matches it.
- When a release PR merges: place the release tag on the merge
  commit.
- CI never commits, never edits an entry, and never moves a version
  on its own initiative. Placing a tag is none of those things — a
  tag is a ref, not a commit.

## Numbering

This repo's versioning starts at **0.1.0**, and its changelog starts
with `0.1.0.md`, written when the first change ships (root
`AGENTS.md`). Releases after the first derive their numbers by the
rule above.

WhatDwellsBelow-tools adopts the **same mechanics** on its own
independent semver: the same entry-in-PR flow and tag-derived
versions, with its own tags and its own numbering.

## Decided

Settled by Vira, 2026-12-07:

1. **Direct pushes to main** — allowed, and covered by the push
   audit: CI re-checks every push, fails on main, and opens a
   tracking issue when changes arrive without their entry; a
   follow-up PR supplies it.
2. **Entry file naming** — the `M.m.p` version the entry will release
   as, derived when the PR is written, plus a short slug suffix so
   entries targeting the same version stay distinct.
3. **Changelog location** — under `design/` (`design/changelog/`),
   with the unreleased-entries folder alongside it.
4. **Release tag** — CI places it on the release PR's merge commit
   when the release PR merges. No human step, and no bot commits: a
   tag is a ref, not a commit.
5. **Bump vocabulary** — major / minor / patch.
6. **Inclusions, not exclusions** — no change is exempt from the
   entry requirement, docs and protocol changes included. Each entry
   declares whether it ships; a release triggers a game rebuild and
   an itch.io upload only when it contains at least one
   game-affecting entry.
7. **Entry files at release time** — assembled into the release's
   changelog file and deleted from the unreleased folder.
8. **Bump selection** — patch is the default for routine work; a
   minor bump happens at a Grok Build week start, and a major bump
   at release milestones (Vira, 2026-12-07).
