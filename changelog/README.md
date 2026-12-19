# Changelog

This repo's release record, kept on GameRight's changelog
scheme. The tooling is `gameright doc changelog`; the
mechanics, and this tree's record of adopting the carried
form, are in `protocol/changelog-mechanics.md`. This file is
the scheme as this repo runs it — the local record a reader
of this folder finds first. Nothing reads it: the commands
work from the folder and `CHANGELOG.md` alone, so this record
is for the humans and agents who open the folder.

## The scheme

- Every change lands as one entry file in
  `changelog/unreleased/`, named for the version it will
  release as (`<version>-<slug>.md`), carrying three header
  lines — `bump:` (the compatibility the change declares:
  `major` breaking, `minor` additive, `patch` a fix),
  `ship:` (whether the change affects the game build), and
  `kind:` (its Keep a Changelog category — added, changed,
  deprecated, removed, fixed, or security, the group its
  summary stands under when a release assembles it) — a
  blank line, and a plain-words summary of the change.
- A release assembles the pending entries into
  `CHANGELOG.md` as one new version section, under the
  version the releaser names
  (`gameright doc changelog assemble --version M.m.p`),
  and deletes the entry files. The version is named, not
  derived: the pool's arithmetic is advice, and the
  releaser's name is the release.

## The version anchor

The base the version suggestion reads stands in the newest
version heading in `CHANGELOG.md`. This tree's changelog was
seeded with a `## [0.0.0]` heading — the version standing in
`version.json` before the first release — so the derivation
has a base to read from the day the scheme landed here. This
repo's numbering starts at **0.1.0**: the first release's
releaser names 0.1.0 at the first assembly, and every later
release is named the same way, against the newest heading
the last one left.

The anchor moves only when the line restarts. A restart is
declared by a `reset:` entry; when one is declared, update
this record in the same change, so the record and the line
never disagree. This file is create-once: it was written
when the scheme was adopted here and is never compared or
replaced by the tooling — keeping it true is the project's,
like the record it describes.
