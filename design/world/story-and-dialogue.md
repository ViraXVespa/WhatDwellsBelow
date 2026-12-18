# Story and dialogue

Status: not started.

The full game **tells a story** — this is new scope. The
demo had flavor lines only: story cutscenes and dialogue
trees were explicit non-goals there. This doc owns the
story's shape, the dialogue system that delivers it, and
the mysteries the narrative is built on (codemap row:
CM-world-story-and-dialogue). **The story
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
    back; consciousness transfer is in-fiction fact — what
    the delver pilots below is a **Vestige**, settled in
    its own section below. Why it works, and what it
    costs, is unanswered.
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

## Settled: the Vestige — what a delver pilots

Decided (Vira, 2026-12-09):

- **A delver enters the dungeon in a Vestige.** Delvers do
  not descend in their own bodies: a delver pilots a
  **Vestige** — a recreation of their own body — into the
  dungeon, while their real body remains in Vylenheim.
  This is the consciousness transfer the mysteries above
  record as in-fiction fact, given its object. What a
  Vestige *is* is settled here; **why the transfer works,
  and what it costs, stays unanswered** — that part of the
  death-and-return mystery stands exactly as recorded
  above, and no beat may invent its answer.
- **A Vestige leaves nothing behind.** When a Vestige dies
  or is Dispelled, it leaves **no corpse and no remains**
  in the dungeon — nothing of it stays below. There is no
  body to recover, bury, or stumble on. (What a run's end
  does to the delver's records — the XP fragment, the
  at-risk goods — is the mechanics docs' subject; this
  settles the fiction those outcomes happen to.)
- **The name is the delvers' own, and its logic runs
  inward.** In Vira's words: "From the perspective of the
  in universe delvers, they are piloting what becomes a
  Vestige to them in hindsight through their accumulated
  XP. Part of them live on in the delver after the run is
  done." The remnant direction is **inward, not
  downward**: nothing of the Vestige remains in the
  dungeon; what remains is in the delver — the run's
  accumulated XP, the part of that piloted body which
  lives on in them once the run is done. That is why the
  name fits the settled progression shape
  (`design/systems/progression.md`): XP resolves at run
  end, and death or Dispel keep the 20% fragment — **even
  a failed run leaves its vestige in the delver**.
- **Terminology.** The recreation is a **Vestige** (plural
  **Vestiges**), in design and copy alike; no other name
  stands for it. Public copy written before this naming
  still carries an older term — bringing that copy in
  line rides the ship's page-framing pass, not this
  record.

## Settled: the 0.1.0 planting set — minimal, asked in the opening hour

Decided (Vira, 2026-12-08, identity-audit ruling R4;
issue #127):

- **The mystery hook is not copy-only at ship.** A minimal
  set of planting beats ships in 0.1.0's core, so the
  opening hour — title, hub, first delve — asks at least
  the headline question. The set is filled from demo
  material where it fits and grows organically from
  there; it is a floor, not the lore pass.
- **Planting asks and hints; it never explains.** No beat
  in the set records or implies an answer — the questions
  above stay questions, per the process rule.
- **The set, per question:**
  - **Floor 100's identity — the headline question, what
    dwells below.** Planted on the **title screen**: the
    tagline under the title (`game.tagline`: "Nobody
    knows what dwells below."). The game's name is the
    question; the line states the not-knowing. The title
    screen's text is game-side, so this beat is built
    game-side, landed with issue #127.
  - **The crystal's origin.** Planted in the **hub** by
    Ikael's talk pool: the line sourced from the demo
    receptionist's pool — "We don't know much about the
    dungeon. The crystal just randomly appeared one
    day." DepthDriver-authored npc content: specced as
    checklist entry 7.05, riding her subject (entry
    4.32).
  - **The living dungeon.** Planted in the **hub** by
    the same pool: the line sourced from the demo — "The
    dungeon changes every time someone enters… It almost
    makes it feel like it's alive." Same spec, entry
    7.05.
- **Not in the minimal set, deliberately:** death and
  return (the recap's carried flavour — the locked
  floor-1 line, the fragment subs — already gives the
  first death its texture; a spoken beat waits for the
  organic growth), the guild/lord arrangement, and the
  Extraction Gates. They stay recorded as questions
  above, unplanted in 0.1.0 beyond what the carried
  flavour already does.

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
  in code (codemap row: CM-systems-loc).
- This is what makes the accepted line-count cost
  tractable: a branch added in the source language enters
  the same pipeline (source strings out, translated sets
  in, a review step) as every other string in the game,
  under the layer's one-door lookup and fail-loud fallback.

## Settled: the runtime's game-side shape

Landed (the dialogue-runtime build, against DepthDriver's
interaction-history design, DD PR #297 — the representation
this doc's tree-format question waited on):

- **The boundary is DepthDriver's design's own.**
  DepthDriver authors the vocabulary — interaction kinds
  declared on relations, the progression-flag catalog (plain
  flags and ordered stage flags), and named compound
  conditions (trees of `all` / `any` / `not` over flag,
  history and key leaves) — exported on `dd.data-export/1`
  as the `flags` / `conditions` / `relations` catalogs. The
  game owns the facts and the judgement: a per-character
  **story store** holds the flag values (a plain flag set or
  unset; a stage flag at its furthest stage reached) and
  the **interaction log** (one entry per relation +
  interaction + subject pair, with a tally — DepthDriver
  never stores entries), and the **evaluator** walks the
  exported trees against that state. Nothing else writes
  the story state; systems change it through the story
  service's doors (set/clear a flag, advance a stage, record
  an interaction), each validated against the catalogs.
- **Content names conditions by key.** A line's `when` (and
  a story scene's trigger, when scenes land) names a key: a
  key matching a defined condition id means that condition;
  any other key is the game's own, resolved through the
  **game-key registry** — the flat vocabulary of the game's
  own facts (`skill:<track><op><level>` on permanent levels,
  `deepest-floor<op><n>`, `quest:<id>:<state>` and
  `quest-progress:<id><op><n>` over the quest service,
  `chose:<choice-id>` and `visits:<subject-id><op><n>` over
  the dialogue runtime's own state), where game systems may
  register further named checks. Unknown keys and malformed
  trees are data problems, answered false and recorded —
  never silently true or false. A `{key:}` leaf inside a
  tree is the same door; it may not name a defined condition
  (trees are self-contained, per the design).
- **Line selection.** A subject's dialog lines are read from
  the export as DepthDriver authors them. On a Talk:
  state-dependent lines first — the first line in authored
  order whose `when` key evaluates true — and otherwise the
  talk pool above (the once-line on the first Talk ever,
  then rotation through unseen lines, a cycle restarting
  without repeating the previous cycle's last line first).
  A subject with no lines, or none whose state holds, is
  silent when it has no pool either — no conversation
  starts. Presentation is a modal dialogue box over the
  runtime; a presented line counts a visit and persists the
  pool state at once.
- **Text through the junction.** A line row's `key` is the
  line's id; its string key is derived, never authored —
  `subject.<subject-id>.dialog.<line-id>` — and displayed
  text comes only from the string tables through the
  localization door. The row's authored `text` is the
  source wording the export carries for the ingest
  (roadmap 3.3); the runtime never displays it. A bare
  string line is its own text key (the older shape the
  export contract carries).
- **Authored decisions, landed since.** DepthDriver's
  dialogue-choices design gives a conversation authored
  decision points: `decisions` and `options` tables on the
  dialog step — and the same tables on a story scene's
  script step — under the settled vocabulary (decision,
  option, picked). The game presents a decision's eligible
  options after its anchor line, records a pick as a
  (subject, decision, option) fact in the dialogue store,
  and the evaluator answers the `picked` condition leaf
  from those records; a choice leads onward through lines
  whose `when` names a condition testing what was picked —
  there are no next-pointers, by design. The interim
  `chose:` keys keep their spelling and stay blind to
  authored picks, so conditions move between the routes one
  at a time, at the game's pace. A `picked` leaf's
  declarations are confirmed against the **decision-name
  index** the data export carries (DepthDriver issue
  #1911): every authoring subject's decision names and
  option names in the one data document, covering scene
  decisions exactly as it covers dialog ones, so the leaf
  keeps one dialect and its targets are confirmed without
  opening subject files. The full tables — an option's
  wording, check marker, consequence tag, icon — ride the
  subject documents, where the presentation reads them.
  The "Text key" label recorded here earlier as feedback
  was settled DepthDriver-side: the column is the line's
  id, and its label says so now.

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
- **The branching tree format's specifics.** Settled by
  the landed runtime (see "the runtime's game-side shape"
  above): condition trees are DepthDriver's
  interaction-history design, branch state is the story
  store's facts, lines branch by condition selection, and
  the authored choice structure — how a line offers
  choices and where a choice leads — is DepthDriver's
  dialogue-choices design, adopted by the runtime
  including its decision-name index.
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
