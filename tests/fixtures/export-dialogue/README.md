# Dialogue fixture export — hand-made, shaped to the settled contract

A **test fixture** for the dialogue runtime
(`game/services/dialogue.gd`) and the story service's evaluator
(`game/services/story.gd`), hand-made to the settled export
contract (DepthDriver's `docs/EXPORT.md`) in the style of the
sibling `tests/fixtures/export` tree. It is **not** game
content: the two NPCs exist only to exercise the runtime, and
nothing in the running game loads this tree except the
dialogue checks and the boot smoke's dialogue section.

What the tree carries, and why:

- **`fixture-keeper`** (npc) — a dialog section whose lines
  exercise the whole selection matrix of DepthDriver's landed
  dialog model (the npc type's dialog step: line rows with
  `key` / `text` / `once` / `when`):
  - `gate-line` — gated by `when: keeper-gate`, a **defined
    condition** in this tree's data document (a stage-flag
    leaf at-or-past `advanced`, under a `not` over a plain
    flag).
  - `craft-line` — gated by `when: skill:mining>=2`, a
    **game key** (the progression family's permanent-level
    check).
  - `first-words` — the talk pool's **once-line** (`once:
    true`): the first Talk ever, and never again.
  - `pool-one`, `pool-two` — plain pool lines, the rotation.
  - `"fixture-keeper.loose-line"` — a **bare string line**:
    the string is its own text key (the older shape the
    contract carries).
  The lines' `text` fields are the authored source wording,
  carried as a real export carries it. The runtime never
  displays them — displayed text is the string tables',
  through the localization door — and this fixture's subject
  strings are deliberately NOT in the tables (the
  subject-string ingest is roadmap item 3.3, not yet built),
  so the checks pin the loc layer's terminal behaviour for
  them: the key renders, the miss is counted.
- **`fixture-silent`** (npc) — an empty dialog list: a subject
  with nothing to say (the ghost shopkeep's shipped state).
  Talking to it answers "silent".
- The data document's catalogs (`flags`, `conditions`,
  `relations`, the DepthDriver PR #297 keys) are this tree's
  own small set — a plain flag, a stage flag, the one
  condition, and a `knows` relation declaring `talked` /
  `greeted` — mirroring the pinned fixture's shapes at
  dialogue scale.
