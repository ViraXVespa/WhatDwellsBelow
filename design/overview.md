# Overview — vision and pillars

Status: not started.

The full game's vision document: what the game is at full scope,
and the pillars every other design doc is checked against.
Settled stance: the demo's core fantasy, pillars 1–3, and tone
law carry; pillar 4 is rewritten for the finite descent; a
growth pillar is added; the demo's non-goals list is replaced
by an explicit scope section (the demo's bounds are all lifted,
`design/architecture.md` §9). (The hub itself is
`design/world/hub.md`; the descent is
`design/systems/dungeon-generation.md`.) Codemap row:
CM-overview.

## The core fantasy carries

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **The core fantasy carries.** You are a dungeon delver
  employed by a known and trusted guild. You repeatedly descend
  into a shifting underground complex, fight, gather, and
  attempt to extract resources and gear. Death loses almost
  everything you were carrying; successful extraction banks
  permanent progress. The surface is slightly absurd and
  hopeful; the depths are dangerous and increasingly hostile.
- The one framing change: the surface camp is **Vylenheim** —
  not a temporary camp but the guild's foothold, which **grows**
  with the character (the hub doc owns how). The fantasy's
  pronoun is settled under *Who the player is*, below.

## The loop: two rings

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **The per-run ring carries** from the demo: hub → loadout at
  the Floor Crystal → descend at a chosen floor → explore,
  fight, gather, interact → extract via an Extraction Gate, die,
  or voluntarily "Dispel" → recap → wake up in the hub with the
  run's permanent gains (or losses).
- **The full game adds the per-character ring the demo
  excluded:** across runs, the character's skills and combat
  progression grow permanently, the descent opens deeper
  (deepest-floor unlocks, biome by biome), the hub is built up
  by milestone-gated construction, and the guild is upgraded
  with Soulshards. A complete session moves around both rings:
  the run is the heartbeat; the campaign is the arc. (The
  pieces are owned by `design/systems/progression.md`,
  `design/systems/meta-progression.md`, and
  `design/world/hub.md`; this doc only draws the two rings
  together.)

## The pillars

Decided (Vira, 2026-12-07, flow/UI talk-through). Every design
doc is checked against these words.

1. **Combat is readable, weighty, and juiced** — telegraphs,
   hit-stop, knockback, crits, Adrenaline Rush, clear range and
   active indicators on every player attack. *(Carries
   verbatim; it is also the combat doc's settled feel law.)*
2. **Extraction is meaningful** — the tension of what to keep
   vs. what to risk is the heart of every run. *(Carries
   verbatim.)*
3. **Permanent progression is visible and satisfying after a
   single good run.** *(Carries verbatim — and at full scope it
   covers both rings: a good run moves the character and the
   campaign, not just the bank.)*
4. **The descent is a journey.** One hundred floors, twenty
   biomes: depth is travel through distinct places, each biome
   with its own feel, art, and roster (per-biome DepthDriver
   data), the complex growing more ornate and less worldly the
   deeper it goes. *(Rewritten: the demo's pillar spoke of
   floor size and target times for an endless five-floor cycle;
   the full game's descent is finite, and this pillar is about
   the journey, not the floor plan. Generation owns the
   mechanics.)*
5. **Tone is light and slightly irreverent on the surface,
   serious in the depths, never grimdark.** *(Carries, with the
   tone law below attached as its expanded form.)*
6. **Growth is visible.** The guild, the hub, and the delver
   all visibly grow across a campaign. *(Added: pillar 3 was
   written for per-run permanence; hub growth and the thin meta
   layer needed a pillar of their own to be checked against.)*

**Story gets no pillar.** The pillars are play-feel
statements; narrative is checked differently, and the story
doc (`design/world/story-and-dialogue.md`) owns its own
ambitions. Story's *delivery* principle is stated under the
tone law, below.

## The tone law

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **The tone law carries as law, not just as pillar 5.**
  Vylenheim is safe, slightly absurd, and mildly hopeful (the
  dumpster, the notice board, the ghost shop are tone carriers,
  and their full-game successors carry the same charge). The
  dungeon is dangerous, reactive, and oppressive, with
  lighting, enemy density, audio, and recap copy growing
  darker with depth. **The contrast is intentional and MUST be
  preserved.**
- **Story is delivered in the world, not in mandatory
  cutscenes or trees.** The player learns the fantasy the way
  the demo taught it — environmental flavour text (signs, the
  notice board), minimal receptionist lines, recap titles and
  subtitles, and the mechanical consequences of death vs.
  extraction. Story and branching dialogue are in scope (the
  story doc owns them); this principle governs *how* they
  reach the player, and no design may make exposition a gate
  the player must sit through to play.

## Who the player is

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **The player *is* each character directly. There is no
  meta-identity.** One profile holds multiple characters, each
  with its own campaign (`design/systems/save.md`); the
  profile is a save container, not a fiction. When you play a
  delver, you are that delver — character creation, hub
  fiction, and story all inherit this: no doc may invent a
  guild-master, handler, or other stand-in the player
  supposedly "really" is.
- *Considered and not adopted:* the player as the guild's
  directing hand, with characters as individual delvers under
  them. It would have given the roster a fiction, at the cost
  of a layer between the player and the character they are
  playing. Declined.

## Scope

Decided (Vira, 2026-12-07, flow/UI talk-through). This section
replaces the demo's non-goals list: every demo bound is lifted
(`design/architecture.md` §9), so the full game states what is
**in** instead.

- **In scope:** the finite 100-floor, 20-biome descent with
  its endgame cycle mode; meta progression and hub growth;
  rarity above blue and endgame gear; story and branching
  dialogue; multiple characters under one profile; the full
  skill landscape. (Each is owned by its design doc; §9 of the
  architecture is the standing list.)
- **Co-op is in scope.** Online **and** local co-op, for **up
  to 4 players**. This is stated here, in the overview, as a
  scope fact — netcode shapes save, flow, and combat design,
  so it may not stay ambiguous in any doc. One settled design
  already presupposes it: the co-op-only skill synergy in
  `design/systems/skills/cooking.md` (a fishing player cooks
  in-dungeon only with a geared woodcutting partner present,
  no solo fallback) is written against this scope.
  - **The follow-ons are settled** (Vira, 2026-12-07, hub
    chat) in `design/systems/co-op.md`, which owns the
    session shape: the host model is **runs only** (hubs and
    campaigns stay solo; the run is the shared space); the
    session persists across runs, with **ready-up between
    runs** from each player's own hub; the **party is locked
    for the run** once it starts; guests bring **their own
    characters** from their own campaigns; progression is
    gated by a **reward cap** (anyone may join any run, but
    gains resolve at the character's own depth band); and
    **spawning scales with party size** — more enemies and
    tougher ones. The pieces co-op touches stay owned by
    their docs (boot-and-flow, progression, enemy-ai, save),
    implemented under the co-op doc's law.

## Locked flavour

Decided (Vira, 2026-12-07, flow/UI talk-through). Locked
flavour is named so it survives rewrites on purpose, not by
accident.

- **The floor-1 empty-bag death/"Dispel" recap line carries,
  locked:** "They lived just to die. What a waste."
- **The voluntary exit is always written "Dispel"**
  (quotation marks included) in player-facing text.
- **The credit splash's vandalized "Shamelessly Vibecoded
  with Grok" line carries, locked.** This pass first
  recorded the gag as not carried (demo-build flavour);
  Vira reversed that the same day (2026-12-07) — the gag
  is restored as locked flavour in the full game. The
  three locks above are the current list; new locks are
  added by decision, here.

## Acceptance bars

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **The performance bar is the Xbox performance budget** on
  target hardware (the demo's "60 FPS on the couch bar,"
  restated for the primary platform). Systems are designed
  against it from the start, not optimized toward it at the
  end.
- **All numbers are tunable** — balance lives in data
  (DepthDriver subject records and gamewide data, per the
  subject-attachment rule), never in constants a design doc
  has blessed.
- **No design doc may quietly re-impose a demo bound**
  (`design/architecture.md` §9, echoed here because this is
  the doc docs are checked against). Where a demo limit is
  genuinely wanted at full scope, it is adopted by decision
  and recorded — as the HUD's element law and the input
  system's carries were — never inherited by silence.
