# Hub — Vylenheim

Status: not started.

The hub is **Vylenheim**: the guild foothold the player returns
to between runs, where campaigns are prepared, spent on, and
grown. The demo's hub was Placeholdia, a static camp; its unit
structure carries (below), and the rework is the growth
dimension the demo explicitly excluded. The hub is an
**authored scene** (a structured space), per the hybrid stance
in `design/architecture.md` §12 — decided, not open (codemap
row: CM-ui-spaces).

This doc owns the place: its units, its growth shape, and its
surfaces. What growth costs belongs to
`design/systems/economy.md`; what growth means across a
campaign belongs to `design/systems/meta-progression.md`;
which character the growth belongs to is settled in
`design/systems/save.md` (codemap row: CM-world-hub).

## Settled: Vylenheim is a growing guild foothold, per character

Decided (Vira, 2026-12-07, hub talk-through):

- **Vylenheim starts as a camp and grows with the character.**
  It is a guild foothold, not a finished town: construction
  grows it stage by stage as the character's campaign
  progresses, so the place the player walks through is the
  visible record of how far that character has come.
- **Growth is per-character.** Each character's Vylenheim is
  their own — their buildings, their stages, their guild. The
  profile holds settings and anything shared between
  characters, and **nothing is shared yet**
  (`design/systems/save.md`), so a veteran character's hub
  does not stand built for a new one.
- **Hub growth is where cross-run growth is seen.** The other
  meta pieces are numbers on a character; the hub is where
  the player watches them become a place
  (`design/systems/meta-progression.md` records that the
  presentation role is the hub's).

## Settled: the growth model — milestone-gated construction

Decided (Vira, 2026-12-07, hub talk-through):

- **Descent milestones unlock buildable tiers; construction
  executes them.** Reaching a milestone in the descent opens
  the next tier of what *can* be built; spending the typed
  resources (and gold) actually builds it. Neither half works
  alone: resources without the milestone buy nothing new, and
  the milestone without resources leaves the tier unbuilt.
- **The milestone set is the descent's own beats** — Gate
  Masters at biome ends, the additional boss types at floors
  25/50/75 and the big bad at floor 100, and deepest-floor
  bands (boss placement is settled in
  `design/systems/dungeon-generation.md`). The principle is
  settled here; **the exact tier list and which milestone
  opens which tier is design detail still to pin** (below).
- **Soulshard guild upgrades are their own track, alongside.**
  Soulshards buy guild function at the guild's upgrades
  surface, on their own terms — they are not construction
  costs and construction does not gate them (Soulshards are
  guild-upgrades-only, `design/systems/economy.md`). The
  division of labour, in one line: **milestones gate what can
  be built; resources build it; Soulshards buy guild
  function.**
- **Construction is an economy driver, not a side cost.** Hub
  construction is one of the two driving sinks the economy is
  sized against (`design/systems/economy.md`); this doc owns
  what gets built and in what order the tiers open, the
  economy doc owns what each stage costs.

## Settled: the roster — carried units, carried disciplines, new surfaces

Decided (Vira, 2026-12-07, hub talk-through; the roster and
disciplines are the demo's, carried):

- **The demo's Placeholdia roster carries:** the **Floor
  Crystal**, the **forge/anvil**, the **vendor**, the **guild
  hall with its receptionist**, the **notice board**, the
  **test dummy**, and the **dumpster**. The unit structure was
  sound in the demo; full scope grows these units rather than
  replacing them.
- **The single-layout-spec discipline carries.** Every hub
  placement, size, and presentation number lives in one layout
  source of truth, as in the demo. Growth changes what the
  spec must express — the camp's stages are layout states of
  one place, not separate scenes — but the discipline is the
  same: one spec, no scattered numbers.
- **The wake-block rule carries.** Entry events are
  distinguished: a **run-end return** rerolls and restocks
  (and plays its wake sequence), while **title entry** loads
  the hub as it was. The demo proved the distinction
  necessary; it carries unchanged.
- **New surface: Farming's dedicated area.** Farming has a
  dedicated, skill-focused area in Vylenheim (settled with
  the Farming skill, `design/systems/skills/farming.md`).
  This doc owns the place; that doc owns the skill; the
  area's shape has to satisfy both.
- **New surface: the character roster/creation home.**
  Creating and selecting among a campaign's characters lives
  in the hub — the full game homes multi-character
  create/select here, where the demo kept character type as a
  pause-menu setting. Character creation itself is designed
  in `design/ui/character-creation.md`; this doc owns that
  the hub is its home.
- **New surface: the guild's upgrades surface.** Where
  Soulshard purchases live — the guild hall is where the
  guild's upgrade track is browsed and bought (the track
  itself is settled in `design/systems/economy.md`; the
  upgrade list is not, below).
- **The guild hall's secret back door — an easter egg that is
  also a test (Vira, 2026-12-07).** The guild building has a
  **secret back door**: walking into the building **from the
  top**, where the player is hidden from view, enters by the
  back door and leads to a recreation of the **"I AM ERROR"**
  NPC (Zelda II, NES). Its purpose is deliberately double:
  it is the standing test that **multiple entry points on
  one building are handled properly** — each entry routing
  the player to its correct interior location (the game-side
  half of the view-travel work; the DepthDriver half is the
  linked interior/exterior view-pair support, DD issue #269,
  where the guild hall is the acceptance case) — **and it
  stays in the final game as an easter egg.** The front door
  remains the guild hall's normal entry; the back door's
  destination is its own small interior, not the hall proper.
  **The recreation is to be accurate** (Vira, 2026-12-07): a
  faithful recreation of the original scene — the red-brick
  room, the NPC in his purple-and-black garb, and the
  blue-bordered black text box carrying his one line, "I AM
  ERROR." — not a loose homage. Vira's reference screenshot
  of the original is held in the rebuild hub's goal files
  (`i-am-error-reference.jpg`) as the accuracy target for
  whoever builds the room (its art flows through DepthDriver
  like everything else; the fidelity lock's style governs
  how the original's elements are rendered, not whether they
  are the original's elements). **The room is also the
  designated first end-to-end test of DepthDriver's dialogue
  systems** (Vira, 2026-12-07): ERROR's line is dialogue
  content — authored as dialogue in DepthDriver, exported
  through the pipeline, and presented by the game's dialogue
  runtime — so building the room proves the DD dialogue
  machinery on the smallest possible case before the story's
  real branching trees depend on it, alongside the room's
  view-travel test role.

## Settled: within a tier, upgrade existing units before new construction

Decided (Vira, 2026-12-07, hub talk-through):

- **Growth prefers deepening over sprawl.** When a tier
  opens, upgrading a unit the hub already has comes before
  building a new one, so Vylenheim grows by its camp becoming
  more itself — a better forge, a fuller guild hall — before
  it grows by footprint. New construction is for genuinely new
  functions (the surfaces above), not for re-housing existing
  ones.

## Questions this doc must still answer

- **The tier list and the exact milestone mapping.** Which
  tiers exist, what each tier contains, and which descent
  milestone opens which tier — the growth model's principle
  is settled above; its table is not.
- **Construction costs.** What each stage costs, in which
  resource types and gold, is open; the economy doc owns the
  rates and this doc's tier table is what they are sized
  against.
- **NPC staffing growth.** Who populates Vylenheim as it
  grows — whether the camp gains new people with its stages,
  and who they are — is undecided. The receptionist carries;
  everyone beyond the carried roster is open.
- **The guild upgrade list itself.** What Soulshards buy, in
  what order and at what prices, belongs to the guild design
  across this doc, the economy doc, and the
  meta-progression ledger; none of the individual upgrades
  are settled yet.

## Demo reference

The demo's hub design docs and camp scene (Placeholdia): one
static authored yard, the unit roster above, a single layout
spec as the source of truth for every placement, and the
wake-block distinction between run-end return and title entry.
Hub upgrades and growth were an explicit demo non-goal — the
demo supplies the place and its disciplines; the growth that
is this doc's subject is new.

## Consolidation disposition (2026-12-14)

Ruled in the design-consolidation programme (Vira, 2026-12-14): Vylenheim and the hub design settled here stand. The demo's bake/bench/guild/yard specifics and its camera and presentation design do not port now; they are parked for a dedicated hub workshop at implementation time.
