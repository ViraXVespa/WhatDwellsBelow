# Story and dialogue

Status: not started.

The full game **tells a story** — this is new scope. The
demo had flavor lines only: story cutscenes and dialogue
trees were explicit non-goals there. This doc owns the
story's shape, the dialogue system that delivers it, and
the mysteries the narrative is built on. **The story
itself — its answers, its beats, its cast beyond the
carried three — is Vira's**, recorded here as she settles
it; this doc settles the frame it must fit.

## Settled: a full narrative with branching dialogue

Decided (Vira, 2026-12-07, story talk-through):

- **The full game has a full narrative, delivered through
  branching dialogue.** Story is a real system at full-game
  scope: authored narrative, dialogue trees with choices
  and branches, not flavor-only texture with a few scripted
  scenes on top.
- **The two-tier linear shape was considered and not
  adopted.** The design audit proposed carrying the demo's
  talk pools plus a second tier of *linear* scripted scenes
  at milestones, and argued against branching trees on
  line-count and quest-design grounds. Vira declined it.
  Recorded here so the proposal does not resurface as if it
  were still open.
- **Why branching, recorded with the decision:** branching
  narrative is **vital so DepthDriver's dialogue-related
  systems are exercised and proven at full complexity**.
  The story system is a deliberate DepthDriver field-test
  surface — the same stance the rebuild takes toward
  DepthDriver everywhere (the integration is the field
  test, per `protocol/dd-integration-roadmap.md`). A linear
  dialogue format would leave the dialogue machinery
  unproven at exactly the complexity a real narrative
  needs.
- **Dialogue trees are a real DepthDriver-integration
  surface.** Trees, their branching structure, and their
  text are content, and content comes from DepthDriver's
  export only (the subject-attachment rule,
  `design/architecture.md` §3). How dialogue trees are
  represented as DepthDriver-side data is integration work,
  flagged for the DD-integration roadmap — it is not
  designed in this doc, and this doc settles nothing about
  the tree format's specifics.
- **The line-count cost is accepted.** Branching multiplies
  lines, and every line is written in the English source
  and carried into the nine starter languages through the
  localization pipeline (below). That cost was on the table
  when the decision was made and is taken deliberately.

## Settled: the tone law carries verbatim, as product law

Decided (Vira, 2026-12-07, story talk-through):

- **The demo's tone law carries verbatim and is product
  law, not flavor guidance:** tone is **light and slightly
  irreverent on the surface, serious in the depths, never
  grimdark**. Placeholdia's register — safe, slightly
  absurd, mildly hopeful — and the dungeon's — dangerous,
  reactive, oppressive — are the two poles; **the contrast
  between them is intentional and MUST be preserved**, and
  presentation (lighting, density, audio, copy) grows
  darker with depth.
- The full game's story is written **under** this law. A
  branch, a beat, or a character that breaks it is wrong
  however good it is in isolation — the same standing the
  law had in the demo, where it survived the whole build
  as law.

## Settled: the lore answers land as process — mysteries recorded as questions

Decided (Vira, 2026-12-07, story talk-through):

- **This doc records the story's load-bearing mysteries
  as questions, not answers.** The demo's flavor already
  planted them, and carrying the *questions* gives the
  full game's story continuity with what demo players
  absorbed:
  - **The crystal's origin.** The Floor Crystal "just
    randomly appeared one day" — nobody in-fiction knows
    where it came from or what it is.
  - **The living dungeon.** Is the dungeon alive — or an
    alien artifact that, in the receptionist's words,
    "harvests the emotional energy of the suffering of
    death"? What does it want, if anything?
  - **Floor 100's identity.** What the descent's end *is* —
    the thing the big bad guards, embodies, or is
    imprisoned by — and what reaching it means.
  - **Death and return.** Delvers die each run and come
    back; consciousness transfer is in-fiction fact. Why
    it works, and what it costs, is unanswered.
  - **The guild/lord arrangement and the gates.** The
    land's lord owns the dungeon and leaves it to the
    Adventurer's Guild; nobody knows how the Extraction
    Gates work. Both are planted, neither is explained.
- **Vira settles the answers as she designs, in this
  doc.** An answer lands here when she records it, in her
  words — no worker invents one, and the beat list cannot
  be built ahead of the answers it depends on.
- **Once an answer is recorded, beats may not contradict
  it.** Branches may withhold, mislead in-fiction, or
  approach an answer from different sides — that is what
  branching is for — but the recorded answer is canon, and
  a beat that contradicts canon is a defect, not an
  interpretation.

## Settled: the talk-pool system carries as the ambient layer

Decided (Vira, 2026-12-07, story talk-through):

- **The demo's talk-pool machinery carries as the ambient
  dialogue layer.** Per-NPC line pools with rotation (each
  hub entry advances an NPC to a line not yet seen this
  cycle; the cycle restarts without repeating the last
  line first), seen-tracking, a once-line that plays on
  the first Talk ever and never again, and persistence of
  the pool state in the save — a complete, shipped,
  lightweight flavor-delivery system, carried with no
  redesign.
- **It is one format the branching system supports, not a
  separate silo.** Ambient talk and authored branching
  dialogue are two modes of one dialogue system: an NPC's
  pools are what they say when no story beat is speaking,
  and the same presentation serves both. The demo's other
  flavor channels — recap lines, signage and object
  flavor, locked micro-copy such as "Dispel" — remain the
  texture layer underneath both.
- The receptionist's **Ask?** pattern (paged instructional
  content hosted by an NPC) carries with the pools, per
  the hub doc — the hub can host paged text, and the
  dialogue system is what presents it.

## Settled: all dialogue text flows through the localization string layer

Decided (Vira, 2026-12-07, story talk-through; the layer
itself settled in `design/systems/localization.md`):

- **Every dialogue line — branching trees and talk pools
  alike — is a string in the localization string layer,
  referenced by its stable key.** Trees and pools hold
  keys and structure; the words live in the string tables.
  No dialogue text is baked into art, and none is embedded
  in code.
- This is what makes the accepted line-count cost
  tractable: a branch added in the source language enters
  the same pipeline (source strings out, translated sets
  in, a review step) as every other string in the game,
  under the layer's one-door lookup and fail-loud fallback.

## Settled: the demo cast carries and grows

Decided (Vira, 2026-12-07, story talk-through):

- **The carried cast is three:** the **receptionist** (the
  guild's face and the hub's guide host), the **vendor**,
  and the **ghost shopkeep** — the demo's two speaking
  NPCs and its one silent presence in the dungeon's ghost
  shops.
- **The ghost shopkeep is developed as the depths'
  voice.** In the demo it never speaks; in the full game
  it is the narrative's voice *inside* the dungeon — the
  cast member who can carry story beats below the surface,
  where the hub cast cannot go. Its mystery is part of
  the lore questions above, not a separate invention.
- **The cast grows from there — by Vira's design.** New
  cast beyond the carried three is hers, added as the
  narrative needs them and recorded here; this doc does
  not invent them.

## Character notes: Ikael, the receptionist

Recorded (Vira, 2026-12-07, via the design inbox) for the
receptionist — her name is **Ikael**; her design carries
over from the demo receptionist, and she is the fixed cast
member of the post-creation dumpster-intro scene (see the
hub doc), so these notes govern her scene dialogue as well
as her hub presence. They are also carried into her
DepthDriver subject record's data/personality notes when
her subject is created during the game's DD configuration:

- **Bluntly macabre, no filter.** She casually states her
  dark thoughts as they come.
- **Disinterested beyond her own little world.** Anything
  that isn't part of it barely registers with her.
- **She laughs by saying "Kek."**

## Questions this doc must still answer

- **The lore answers themselves.** The crystal's origin,
  the living dungeon, floor 100's identity, death and
  return, the guild/lord arrangement — recorded above as
  questions; Vira settles them here as she designs.
- **The beat list.** Where story beats attach — hub,
  biome ends, milestones, floor 100 — and in what order
  they land. The list waits on the answers it depends on;
  it is not built ahead of them.
- **New cast beyond the carried three.** Who else the
  narrative needs, hub or dungeon, is Vira's to design.
- **The branching tree format's specifics.** How trees,
  choices, and branch state are represented as
  DepthDriver-side content, and how branch state persists
  in the save (the save doc's store discipline applies) —
  integration-time work, with DepthDriver, flagged for the
  DD-integration roadmap.
- **The story/errand seam.** Quests are a rework of the
  rolled-errand model (`design/systems/quests.md`);
  authored story content and rolled errands must agree on
  their line — whether errands can carry story texture,
  and whether any story beats ride the quest channel, is
  a joint question for this doc and the quests doc.

## Demo reference

The demo's story material was **flavor only, by explicit
non-goal** — its overview forbade story cutscenes and
mandatory dialogue trees beyond short flavor lines. What
it shipped was four flavor channels: NPC talk lines (the
receptionist's 11-line pool and the vendor's 8-line pool,
run by the pool machinery described above; the ghost
shopkeep present but silent), the receptionist's Ask?
pages, recap-screen lines with locked special-case copy,
and signage/object flavor. Its text plumbing was
localization keys in a single English locale in practice.
What carries is the **tone law** (verbatim, as product
law), the **talk-pool machinery** (as the ambient layer),
the **lore questions** its lines planted, the **flavor
channels** as texture, and the **three cast members**.
Everything else about story — narrative, branching,
answers, beats — is new.
