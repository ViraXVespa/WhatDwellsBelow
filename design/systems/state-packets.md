# State packets (playtester contract)

Status: not started.

The machine-readable game-state packets the game emits for the
local AI playtester, and the contract the playtester consumes.
Settled stance: the playtester is **game-specific**, lives in
this repo's separated non-shipping area, consumes these packets,
and drives **real gameplay inputs** through the game's normal
input path — there is no second, test-only way into the game.
This doc designs the game's side of the contract: contents,
cadence, versioning, and the debugging surface. The packet
surface is Phase 8 of the DD-integration roadmap
(`protocol/dd-integration-roadmap.md`): schema design (8.1),
surface implemented (8.2), playtester built on it (8.3).

The demo had no contract at all: its playtester reached into
the running game's internals and the player code branched on
the tester existing. Everything in this doc exists so that
never happens again — **if the playtester needs a fact, the
packet grows a field by decision, in this doc, or the
playtester does without.**

## Settled: the packet has five blocks

Decided (Vira, 2026-12-07, quests & packets talk-through).
Every packet is one document with an envelope in the demo
journal's discipline — a `kind` and a `ver` — carrying:

1. **Identity & version header.** Packet schema version, game
   build identity, run id, run seed, fixture kind (fresh /
   progressed / campaign / human — the playtest fixtures of
   `design/systems/save.md`). Runs are seeded; the seed and
   build identity ride in every header so a run is reproducible
   from its packet log alone.
2. **Player state.** Position (floor, cell/coords), HP /
   stamina / adrenaline, status effects, equipped weapon and
   off-hand with their abilities (cooldowns and the equipped
   special included), a bag contents summary (count plus key
   items — potions, food), gold and resources carried vs
   banked, and the skills relevant to decisions. Enough to
   decide *fight / flee / heal / extract* without internals.
3. **World state — perceived, not omniscient** (see the
   perceived-by-default rule below). Current floor identity
   (floor number, biome); the **fog-limited** map picture —
   revealed cells and known rooms; known interactables with
   distances (Extraction Gates, stairs and their locked state,
   transport crystals bound/known, gathering nodes, chests,
   shrines, shops); visible and relevant enemies (type, named?,
   HP, distance, telegraph state); guardian and boss-door known
   state.
4. **Available actions / legal moves.** What can be done
   *now*: available interacts with target ids, ability
   availability, whether extraction is currently possible,
   menu state and its legal options. In the hub this block
   carries the hub affordances (board offers, forge and shop
   prices/affordability) — see the hub rule below. This is the
   block that turns a state dump into a playable contract.
5. **Goals & outcome events.** The active quest record (the
   record of `design/systems/quests.md`), current objectives,
   and the **event stream since the last packet** — kills,
   damage thresholds crossed, extraction, death, floor change,
   quest progress and completion — so no consumer has to diff
   snapshots to learn outcomes. Quest events use the canonical
   names settled in the quests doc (`enemy_killed`,
   `resource_extracted`, `item_retrieved`, `base_cleared`,
   `guardian_killed`, `quest_progressed`, `quest_completed`).

Packets also carry **game-state readiness** — the phase field
below doubles as it: the playtester acts only when the game is
in a state where acting is meaningful, and it learns that from
the packet, never by guessing from outside. (The demo's
ready-gate discipline, carried as a contract field.)

## Settled: the hub is a first-class packet state

Decided (Vira, 2026-12-07):

- Every packet carries a **phase**: `hub`, `dungeon`, `menu`,
  or `transition`.
- In the hub phase, the available-actions block carries the
  board's current offers, and forge/shop affordances with
  prices — the hub pass (forge, shop, equip, quest board) is
  half the playtester's value, and balance evidence includes
  the economy loop. A dungeon-only contract with a hub bolt-on
  is explicitly not the design.

## Settled: perceived by default; ground truth is fenced off

Decided (Vira, 2026-12-07):

- **The default packet is perceived state** — what the player
  could know. A tester that sees ground truth plays better
  than any human can, and its balance evidence is worthless.
- **Per-frame omniscient perception is ditched.** The demo's
  ground-truth scene scanning is not a consumption mode.
- Ground truth, when builders need it for debugging, ships
  only as a distinctly-named **`debug_truth`** block in the
  packet. The playtester is **forbidden by its own rules from
  consuming `debug_truth` for decisions**, and the block's
  presence in a run is **recorded in that run's telemetry** —
  evidence gathered with truth exposed is marked as such.

## Settled: versioning fails loud; there are no packet migrations

Decided (Vira, 2026-12-07):

- The packet schema carries an **integer envelope version**,
  versioned **independently** of the game version and of save
  versioning, bumped by decision. The game states the version
  it emits; the playtester states the range it can consume.
- **On mismatch, the session fails loud and stops the run** —
  both versions printed, one plain-words refusal line in the
  run log. The game refuses to start a packet session outside
  the tester's declared range. A mismatch is a build error,
  never a runtime condition to absorb silently.
- **There are no packet migrations, and there must never be.**
  The contrast with saves is deliberate and is stated here so
  it survives: saves are *player property* — long-lived,
  per-store schema versions, append-only migrations, golden
  saves in CI, a plain-words refusal below a floor version
  (`design/systems/save.md`). Packets are a *same-repo
  developer contract* — short-lived (one run), always built
  from the same tree as their only consumer. Giving packets a
  migration chain would import save discipline where it buys
  nothing and would let game and tester drift apart quietly,
  which is the failure this contract exists to prevent.

## Settled: cadence, sim-time, and the transport boundary

Decided (Vira, 2026-12-07):

- **Decision-cadence packets** — emitted on the playtester's
  think tick or on change, whichever comes first — **plus
  event packets** for outcomes. Not a per-physics-frame
  firehose.
- **Timestamps are sim-time, not wall-clock.** The playtester
  may run slower than real time without the contract changing
  meaning.
- **The contract specifies contents and cadence only.**
  Transport — file, stdout, socket — is chosen at
  implementation (roadmap 8.2) and must not leak into the
  schema. The bias, from project precedent (the journal, the
  telemetry spool, smoke result lines), is **newline-delimited
  JSON** on a file/stdout stream, which also makes packet logs
  diffable evidence. Deciding contents as if transport were
  files is the safe posture; a transport fashion must not
  reshape the schema.

## Settled: schema discipline

Decided (Vira, 2026-12-07):

- The schema is designed in this doc and **mechanically
  validated the way the data layer's schemas are**
  (`design/systems/data-model.md`): a schema file, a check
  that emitted packets validate against it, and a **golden
  packet fixture per schema version** — the save system's
  golden-fixture discipline, reused.
- Schema changes ride normal PR discipline, like the roadmap's
  other contracts. The packet surface itself is codemap row
  CM-systems-state-packets.

## Settled: the stream is its own debugging surface

Decided (Vira, 2026-12-07):

- **The emitted stream is the log.** Debugging the contract
  means reading packets, not reaching past them.
- **One debug view** renders the latest packet human-readably.
- There is **no second inspector that reads internals** —
  inspect the contract, not the game.

## Settled: human runs emit the same packets

Decided (Vira, 2026-12-07):

- The game emits the same packet stream **regardless of who is
  driving** — a human at the pad produces a packet stream the
  playtester could have consumed. Emission is a game surface,
  not a tester feature.
- Human-vs-bot evidence is therefore directly comparable, run
  for run.

## Ditched, by name

Decided (Vira, 2026-12-07) — the demo's consumption modes,
none of which carry:

- **Direct internal access as a consumption mode** — no global
  state-hub reads, no scene/group scans, no reach-in caches.
- **The test-only input path in player code.** The player never
  knows a tester exists. The replacement: **synthetic input
  events injected through the game's normal input path**
  (`design/systems/input.md`) — indistinguishable from device
  input.
- **Arbitrary code-execution state surfaces** (the demo's web
  eval hook and its kin).
- **Flag/CLI sprawl as the playtester's configuration
  surface.** A run is configured by **one versioned
  run-configuration document** the playtester consumes; a
  handful of boot flags at most.
- **A parallel simulation of the game.** The playtester drives
  the real game — real combat, real forge, real saves (the
  demo's one good instinct, kept as a rule).

## Per-system packet contributions

The packet is only as good as its producers. Each system owes
the blocks below; system docs should name their contribution
as they are written or revised, so Phase 8.1 does not have to
rediscover them:

- **Combat** (`design/systems/combat.md`): player and enemy
  combat state, ability cooldowns and the equipped special,
  outcome events — kills, near-death, death attribution
  (including guardian/Gate Master tagging).
- **Dungeon generation & streaming**
  (`design/systems/dungeon-generation.md`): floor identity,
  the revealed-map (fog) state, the current floor's
  interactable registry, stairs/gate lock states.
- **Quests** (`design/systems/quests.md`): the active quest
  record(s) and progress/completion events, under the
  canonical event names both docs share.
- **Inventory & economy** (`design/systems/inventory-and-gear.md`,
  `design/systems/economy.md`): carried vs banked, bag
  capacity state, shop/forge affordances and prices for the
  hub pass.
- **Input** (`design/systems/input.md`): a normal input path
  that accepts synthetic events indistinguishably from device
  input. The packet surface (8.2) cannot land without it.
- **Save** (`design/systems/save.md`): the three playtest
  fixtures (fresh / progressed / campaign), loadable by the
  playtester without touching player saves; the campaign
  fixture's cross-dive persistence is what makes multi-dive
  packet testing possible.
- **Progression & skills** (`design/systems/progression.md`,
  `design/systems/skills.md`): levels and XP state — also what
  fixture definition needs (the progressed fixture is "full
  progression" and can only be authored once progression
  exists in some form).

## Deferred: telemetry and the recommendation loop

**Not settled here — deferred by decision** (Vira, 2026-12-07)
to the Phase 8.3 playtester design, and recorded so it is not
silently lost with the demo's implementation:

- The demo's playtester existed to produce **balance
  evidence**: a **capped telemetry set** (per-run outcome,
  success proxies such as time to first gate/extraction,
  combat load, per-weapon balance, light economy, playtest
  meta) consumed by tooling, plus a **recommendation loop**
  that turned telemetry into suggested configurations.
- The demo's discipline for that set — *implement the
  following; it must not grow into an analytics product* — is
  the starting point for the 8.3 decision, not a decision
  taken here.
- What 8.3 must decide: whether the capped set carries,
  is reworked, or is replaced, and what happens to the
  recommendation loop. Until then, no telemetry surface is
  designed by implication from this doc — the packets carry
  state and events; what evidence is *kept* is 8.3's question.

**Update (Vira, 2026-12-07): the "whether" is resolved.** The
game **will** send telemetry: the receiving infrastructure
already stands (Cloudflare Worker + D1, contract in
`protocol/telemetry-cloudflare-setup.md`), and the dreaded
setup was the blocker, not the idea. What remains 8.3's is
the *what and how* — which packets form the capped set, the
opt-in flow, cadence — under the discipline above (a capped
evidence set, not an analytics product) and the endpoint's
anonymity rules (the worker stores nothing the game does not
send; opt-in is a client-side duty). One more settled piece:
**a public dashboard** — a Pages site where people can view
the game's telemetry data, carrying fun public stats; the
launch set Vira named is **Total Floors Completed, Current
Active Players, and Total Time Played** (Current Active
Players implies a presence/session notion in what the game
sends — an explicit input to the 8.3 design, not an
afterthought).

## Demo reference

The demo's playtest AI inside its debug tree — the system
being replaced, and the source of what the packets must cover.
Its journal's envelope discipline (a `kind` + `ver` header on a
document written to be read later) and its ready-gate and
seeded-run discipline carry; its internal access, test-only
input path, omniscient perception, and flag sprawl are the
parts explicitly not carried.
