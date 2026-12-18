# Meta progression

Status: not started.

Cross-run permanent growth: what the player keeps and builds
across runs (codemap row: CM-systems-meta-progression). **New
for the full game** — this was an explicit
demo non-goal, so there is no demo system to port; this is
fresh design.

This doc is the **coordination doc** for cross-run growth.
The pieces of that growth are designed and owned by their own
docs — progression, economy, the hub — and this doc owns what
sits between them: the interaction rules (what may stack, caps
as they get decided, how bonuses are shown to the player) and
the ledger of bonus decisions, so the pieces do not blur into
each other. Meta state is **its own store**, not a section of
the per-run stores (`design/systems/data-model.md`).

## Settled: thin meta — no separate system, no meta currency

Decided (Vira, 2026-12-07, meta-progression talk-through):

- **There is no separate meta-progression system, and no
  meta currency.** The settled pieces below *are* the layer;
  nothing is built on top of them and nothing new is minted
  to feed them.
- The pieces, each owned by its own doc:
  - **Permanent skill levels** — a character's skills and
    proficiencies persist across runs
    (`design/systems/progression.md`).
  - **Deepest-floor unlocks** — how far down a character has
    reached stays reached
    (`design/systems/dungeon-generation.md`).
  - **Guild upgrades bought with Soulshards** — the
    enemy-dropped currency, spent on guild upgrades only
    (`design/systems/economy.md`).
  - **Milestone achievements with permanent bonuses** —
    achievements key on the one stat layer's lifetime totals
    and pay permanent, character-specific bonuses
    (`design/systems/progression.md`).
  - **Hub growth** — the hub grows per character
    (`design/world/hub.md`, forthcoming).
- **Hub growth is where cross-run growth is seen.** The other
  pieces are numbers on a character; the hub is the place the
  player walks through and watches change. That presentation
  role is the hub doc's to design; this doc records that the
  role is the hub's.

## Settled: no standing bonus rule — bonuses are decided one by one

Decided (Vira, 2026-12-07, meta-progression talk-through):

- **Whether a meta bonus is horizontal (options, access,
  convenience) or raw power is decided bonus by bonus, as
  each bonus is designed.** There is deliberately **no
  blanket rule**. The design audit's "mostly horizontal"
  proposal was considered and **not adopted as a rule**; it
  is recorded here so it does not resurface as a settled
  constraint it never became.
- **This doc is the ledger.** Each bonus decision lands here
  when it is made — what the bonus is, which piece pays it,
  and which way its horizontal-or-power call went — so the
  accumulated shape of meta growth is readable in one place
  even though no rule governs it in advance.
- **The stakes question stands per bonus.** The stub's
  question — what stops meta progression from flattening
  run-to-run stakes — is not answered once, here. It is the
  standing consideration **each bonus decision must answer
  for itself** when it lands in the ledger: a question per
  bonus, not a settled rule.

## Settled: everything is per-character

Settled (Vira, 2026-12-07, the audit-flag rulings; the save
doc's settled shape):

- **No part of meta growth is profile-shared.** Guild
  upgrades, achievement bonuses, hub growth, unlocks — each
  character's is their own. The profile holds settings and
  anything shared between characters, and **nothing is
  shared yet** (`design/systems/save.md`). If a shared system
  ever arrives, the profile is its home and this doc's ledger
  records the change; nothing here assumes one.

## Questions this doc must still answer

- **The individual bonuses themselves.** Which milestone
  achievements pay which bonuses, what guild upgrades grant,
  what hub growth unlocks — each is designed with its owning
  system and lands in this doc's ledger when decided. None
  are settled yet.
- **Stacking specifics.** How bonuses from different pieces
  combine where they touch the same numbers is open, and is
  settled per interaction as the bonuses themselves land —
  under the coordination role above, not ahead of it.
- **How bonuses are shown to the player.** The presentation
  rules (where a bonus is surfaced, how its source is named)
  belong to this doc's interaction rules and are undecided;
  hub growth's visible role is settled above, its shape is
  not.
- **Hub growth's shape.** What grows, in what order, at what
  cost — that is the hub doc's talk-through
  (`design/world/hub.md`); this doc coordinates with its
  result rather than pre-empting it.

## Demo reference

None — the demo's overview lists meta progression among its
non-goals.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14; the tunables ruling as she corrected it the same morning): the meta-progression design settled here stands. The demo's tunables are not a blanket scrap — a lot of them will live in DepthDriver, and demo values may be ported over as reference where they would be handy as a baseline; she did not mean a full retune from zero.
