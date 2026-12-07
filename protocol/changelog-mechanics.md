# Changelog mechanics — proposal

Status: **proposal, awaiting Vira's approval** (drafted 2026-12-07).
Nothing here is in force yet. The open choices at the end are questions
for Vira, not decisions.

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

## The proposed scheme

### Entries ride in the PR

Each PR adds exactly one small entry file to an *unreleased* folder
alongside the changelog. The entry says, in plain words, what changed,
and declares how the change bumps the version (the vocabulary is an
open choice below). Because the entry merges with the change, the
merged tree already contains its own history — there is nothing left
for a bot to write afterwards. The first requirement is met by
construction.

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

### A release is a tag placed on a merge commit

Cutting a release is a deliberate act, not a background process:

1. A *release PR* assembles the unreleased entries into the changelog
   file for the new version (named for it, e.g. `0.2.0.md`), writes
   that version into the game's version file, and empties the
   unreleased folder. It is an ordinary PR — reviewed like any other,
   and merged in whatever style suits it.
2. The release tag (`v0.2.0`) is placed **on that merge commit**.
   Tagging creates no commits, so clones never drift from a release;
   they pick the tag up on any ordinary fetch.
3. The GitHub release notes are assembled from the same entry files,
   so the published notes and the in-repo changelog cannot disagree.

Between releases, the version file still shows the last released
version. A build that needs to name an in-between state derives it at
build time (latest tag plus the merged-entry count) and never writes
it back.

### CI's whole job

- On a PR: fail if a change that needs an entry adds none, adds more
  than one, or adds a malformed one (missing bump, empty summary, or a
  filename that collides with an existing entry).
- On a release PR: additionally check that the assembled changelog
  file's version equals the derived next version, and that the version
  file matches it.
- CI never commits, never edits an entry, and never moves a version
  on its own initiative.

## Numbering

This repo's versioning starts at **0.1.0**, and its changelog starts
with `0.1.0.md`, written when the first change ships (root
`AGENTS.md`). Releases after the first derive their numbers by the
rule above.

WhatDwellsBelow-tools adopts the **same mechanics** on its own
independent semver: the same entry-in-PR flow and tag-derived
versions, with its own tags and its own numbering.

## Open choices for Vira

1. **Entry file naming** — by PR number, by short slug, or by date
   plus slug? PR numbers are unique for free but are only known once
   the PR is open; slugs read better in a folder listing.
2. **Where the changelog lives** — under `design/` with the game docs,
   where the demo kept it, or in a top-level `changelog/` folder of
   its own? The unreleased-entries folder goes with it either way.
3. **Who places the release tag** — a person runs one command after
   the release PR merges, or CI places it when a release PR merges?
   Either way it is a tag on an existing commit, never a new commit.
4. **Bump vocabulary** — plain semver words (major / minor / patch),
   or the demo's epoch / series / patch labels?
5. **Which PRs are exempt from the entry requirement** — docs-only and
   protocol-only PRs are the obvious candidates; is anything else?
6. **Entry files at release time** — moved into the release changelog
   file and deleted from the unreleased folder (as proposed above),
   or kept in place and marked released?
