# Changelog mechanics

Status: **the carried form, adopted 2026-12-18** (issue #396, plan
step 49, changelog half). This tree's changelog now runs on
GameRight's changelog capability — `gameright doc changelog` — in
the carried form's own layout, adopted under the course-correction
plan's carry-over settlement: the demo's substance, generalized in
GameRight, comes back as one system and each consumer adopts it in
the carried form rather than authoring a local one. The scheme's
origin is this repo's own settlement of 2026-12-07 (the earlier
form of this document); GameRight's tooling docstring names it as
such. What that settlement decided, what the adoption keeps of it,
and what it supersedes are all recorded at the end.

## The carried form

- **Layout.** Entries live in `changelog/unreleased/` at the repo
  root; the assembled record is the root `CHANGELOG.md`. These are
  the capability's constants — there is no path setting — and the
  changelog moved to meet them (see the supersession of decision
  #3, below). The scheme's local record is `changelog/README.md`,
  written once at the adoption; nothing reads it.
- **Entries.** Every change — code, docs, CI, anything; there are
  no exempt changes — lands as exactly one entry file in
  `changelog/unreleased/`, in the same PR as the change. An entry
  carries three header lines, a blank line, and a plain-words
  summary:
  - `bump:` — `major`, `minor`, or `patch`, the compatibility the
    change declares. Patch is the default for routine work; a
    minor bump happens at a Grok Build week start, and a major
    bump at release milestones (decision #8, standing). That
    discipline is prose over declarations: the carried form reads
    the declarations but does not govern the choosing.
  - `ship:` — `yes` if the change affects the game build, `no`
    if it does not. A release rebuilds the game and uploads it to
    itch.io only when at least one of its entries says `ship: yes`
    (decision #6, standing).
  - `kind:` — the entry's Keep a Changelog category (`added`,
    `changed`, `deprecated`, `removed`, `fixed`, `security`), the
    group its summary stands under when a release assembles it.
    Under the carried form `kind:` is **required** of every entry
    the judge reads as a pool member — see the differences, below.
  - `reset:` — optional; declares a version-line restart. A
    capability the carried form adds (see the differences).
- **Mode.** The capability derives and names entries under a mode
  declared in `changelog/mode`: `sequential` (the default),
  `pooled`, or `labelled`. **This tree declares no mode file.**
  The sequential default stands — the shape issue #168's ruling
  records for this repo — and the mode question itself (sequential
  or pooled) stands open as the Author's, undecided and
  undeclared: nothing in this adoption chooses it. Under
  sequential, an entry may go out under the working name
  `next-<slug>.md` and be numbered by the landing step
  (`gameright doc changelog land`) when the change lands, or the
  author claims the chain-step label and the check verifies it.
  The standing pool keeps the names it already carries.
- **The entries toggle.** `changelog/entries` declares the
  per-change entry requirement `on` or `off`. This tree declares
  no file: absent means **on**, the settled posture (decision #6 —
  no change is exempt).
- **Commands.** `gameright doc changelog` is the whole surface:
  - `check` — with `--diff`/`--range` and `--base-ref`, judges one
    change set (exactly one well-formed new entry, or a
    well-formed release, or a pool assignment); with no change
    set, judges the standing pool on the landed tree.
  - `next` — prints the pool arithmetic's suggested version, as
    advice only. It names nothing and gates nothing.
  - `land` — the landing step: assigns each versionless
    `next-<slug>.md` entry its chain number from the live chain
    at `--base-ref`, and verifies or corrects claimed labels, as
    one commit.
  - `assemble --version M.m.p` — the release act, under the
    version the releaser names: inserts the pending entries as
    one `## [M.m.p]` section at the head of `CHANGELOG.md`,
    re-renders the compare-link block, deletes the entry files,
    and stamps every version file it discovers.

## CI's whole job

- **On a PR:** the generated `changelog` job in
  `.github/workflows/gameright.yml` runs the carried check over
  the PR's diff. (This is issue #160's fold, discharged by this
  adoption: the PR check leaves its hand-owned workflow,
  `changelog-pr.yml`, deleted in the same act, for the one
  generated workflow.)
- **On a push to main:** the hand-owned push audit
  (`.github/workflows/changelog-audit.yml`, re-pointed at the
  carried check in range form) re-checks the push; a push whose
  changes arrive without their entry fails on main and opens a
  tracking issue naming the push; a follow-up PR supplies the
  entry (decision #1, standing).
- **When a release PR merges:** the hand-owned release-tag
  workflow (`.github/workflows/changelog-release.yml`, re-pointed
  to GameRight's release-tag pattern) runs the carried check over
  the merged PR's diff; a passing verdict in release mode names
  the version, and CI places the tag `v<version>` on the merge
  commit and reports whether the release ships (decision #4,
  standing). A tag is a ref, not a commit.
- CI checks; it never writes a commit to the repo.

## The differences, recorded

The adoption is not a silent swap. Every place the carried form
and this tree's former discipline differ stands here, as adopted
discipline or as a named deviation:

1. **Location — decision #3 superseded.** The carried form's
   paths are constants (root `changelog/unreleased/`, root
   `CHANGELOG.md`); the capability offers no configuration to
   meet the tree halfway. The Author ruled the move on
   2026-12-18, on the carry-over settlement's strength, and the
   changelog moved to root. Decision #3 (2026-12-07 — changelog
   location under `design/`) is superseded by that ruling and is
   recorded as such in the Decided section below: the move names
   the decision it replaces, never buries it.
2. **`kind:` — required, where it was optional.** The former
   rule (absent stands as `added`) is not held by the carried
   parser: an entry without `kind:` is a problem wherever the
   record is judged as a pool, and no release can assemble over
   one. The classification pass (PR #411) read each standing
   summary and added its `kind:` line to all 152 then-unclassified
   fragments; every future entry declares its category. This is
   a discipline tightening, adopted and recorded — not a loss
   discovered later.
3. **The blank-line rule — lapsed.** The former judge refused a
   summary line standing in header position (a PR once failed CI
   on exactly that); the carried parser tolerates the absence and
   simply starts the summary at the first non-header line. The
   standing corpus complies in full, so the cost is the rule, not
   any file. Entries still carry the blank line by the format's
   own shape; no local lint replaces the lapsed enforcement.
4. **The version is named, not derived.** The 2026-12-07
   scheme's derivation (latest tag raised by the largest pending
   bump; the release check refusing a non-derived name) is
   superseded by the Author's later ruling (GameRight #1192,
   2026-12-18): the releaser names the version at assembly, and
   the carried check judges a release's internal consistency
   only. The derivation survives as `next`'s advice. Bump
   selection (decision #8) still disciplines what authors
   declare; it no longer names anything by itself.
5. **Entry names are labels the landing step settles.** Under
   the sequential default, the former authoring-time derivation
   check is replaced: in-flight names are claims the landing step
   verifies or corrects, or working names it numbers. Decision
   #2's naming (the version the entry will release as, plus a
   slug) stands as the pool's standing shape — the migration rule
   is the carried check's standing-record tolerance, and existing
   pools keep their names.
6. **Committed state — a local-habit difference, no CI
   consequence.** The former `check-pr` read each added entry's
   text from the committed tree (`git show HEAD:<path>`). The
   carried check reads the new tree's entries from the filesystem
   at `--root`, and the base side from the base ref; the change
   set itself comes from `--diff`/`--range`. In CI the checkout
   *is* the PR head commit, so the two judge the same state
   there; locally, the carried check also judges uncommitted
   edits.
7. **`version.json` — the release act's local remainder.** The
   carried stamper discovers `pyproject.toml` and `__init__.py`
   versions only; the game's version file is neither, so under
   the carried form nothing stamps it at a release. Either the
   game build learns to read the version from the changelog and
   tags (builds already derive in-between states at build time),
   or `version.json` is updated by hand in the release PR. Named
   here so the first release chooses, not finds, its handling.
8. **Release leftovers have semantics now.** The former assemble
   consumed the whole pool and leftovers were unjudged. The
   carried release check scopes them: later-version labels are
   tolerated; under a named release, leftover `ship: no` entries
   are held (counted and named in the verdict, excluded from the
   no-pending rule) while `ship: yes` leftovers still block
   (GameRight #1212). For a tree whose releases are deliberate
   and whole-pool this is inert today; it becomes live the first
   time a release is cut under a name while entries stand
   pending.
9. **`reset:` — gained.** A version-line restart declaration is
   a capability the tree did not have (the former judge refused
   the header). No standing entry uses it. When a restart is
   declared, `changelog/README.md`'s anchor record is updated in
   the same change.
10. **Standing problems stand beside the verdict.** In a
    change-set verdict, problems belonging to the standing corpus
    are reported as standing problems, never inherited into the
    verdict (GameRight #872's jurisdiction split). A PR is judged
    on its own entry; the pool's standing state is judged by the
    landed-tree check.
11. **The seed.** The carried commands refuse on a virgin tree
    (no `v*` tags and no version in `CHANGELOG.md`). This tree
    had neither, so `CHANGELOG.md` was seeded with one heading,
    `## [0.0.0]` — the version standing in `version.json` — so
    the derivation has a base. The first release is named 0.1.0
    at assembly regardless of the pool arithmetic's suggestion;
    this repo's numbering starts at 0.1.0.

## A named remainder: the Updates screen

The title screen's what's-new layer (`game/menus/updates_screen.gd`,
codemap row CM-ui-menus-and-hud) reads the former mechanics' output:
the assembled per-release files the old release step wrote. Under
the carried form, releases assemble into `CHANGELOG.md` — no
per-release file will ever be written again. The screen's state
today is its honest one (no release has assembled, so nothing has
shipped), and it stays in that state, reading a directory that no
longer exists and finding nothing — it fails safe, it does not
crash. Its re-point — reading the newest section of `CHANGELOG.md`
— is follow-up work for the first release, when there is an
assembled section to show; it is named here so the first release
meets it as a known act, not a discovery. This adoption does not
touch the game code.

## What stands of the 2026-12-07 settlement

The settlement's substance stands wherever the carried form holds
it: the plain-words entry per change, riding in the PR; inclusions,
not exclusions; the push audit; the tag on the merge commit; the
bump vocabulary and its selection discipline; entry files deleted
at assembly. Issue #168's substance — the mode machinery in
exactly the ruled shape (sequential default; pooled and labelled
by declaration) — is discharged by this adoption; its residue, the
tree's own mode choice, stands open as recorded above.

The local tooling (`tools/changelog.py`, `tools/changelog_render.py`)
and its suites stood until the retirement act that followed this
one, which removed them (issue #396, the adoption's third act);
the carried behaviour is judged by GameRight's own changelog
suites, not by a local copy.

## Decided

Settled by Vira, 2026-12-07:

1. **Direct pushes to main** — allowed, and covered by the push
   audit: CI re-checks every push, fails on main, and opens a
   tracking issue when changes arrive without their entry; a
   follow-up PR supplies it. *(Standing.)*
2. **Entry file naming** — the `M.m.p` version the entry will
   release as, derived when the PR is written, plus a short slug
   suffix so entries targeting the same version stay distinct.
   *(Standing as the pool's shape; the landing step now settles
   names, per difference 5.)*
3. **Changelog location** — under `design/` (`design/changelog/`),
   with the unreleased-entries folder alongside it.
   ***(Superseded 2026-12-18 by the Author's ruling on issue
   #396: the changelog moves to the repo root — `changelog/`
   and `CHANGELOG.md` — the carried form's constants, revisited
   on the carry-over settlement's strength.)***
4. **Release tag** — CI places it on the release PR's merge
   commit when the release PR merges. No human step, and no bot
   commits: a tag is a ref, not a commit. *(Standing.)*
5. **Bump vocabulary** — major / minor / patch. *(Standing.)*
6. **Inclusions, not exclusions** — no change is exempt from the
   entry requirement, docs and protocol changes included. Each
   entry declares whether it ships; a release triggers a game
   rebuild and an itch.io upload only when it contains at least
   one game-affecting entry. *(Standing.)*
7. **Entry files at release time** — assembled into the release's
   changelog file and deleted from the unreleased folder.
   *(Standing; the changelog file is now the root `CHANGELOG.md`,
   per the supersession of #3.)*
8. **Bump selection** — patch is the default for routine work; a
   minor bump happens at a Grok Build week start, and a major
   bump at release milestones (Vira, 2026-12-07). *(Standing, as
   prose discipline over declarations, per difference 4.)*

Adopted 2026-12-18 (issue #396, the Author's rulings as recorded
on its face):

9. **The carried form** — the changelog runs on GameRight's
   changelog capability, in its layout, judged by its check; the
   local tool retires in the following act.
10. **The mode stands undeclared** — sequential by default; the
    mode choice is the Author's and stands open.
