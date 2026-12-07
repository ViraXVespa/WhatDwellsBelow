# Audio

Status: not started.

Music and sound for the full game. Settled stance: **rebuild
around DepthDriver** — the demo's audio set is placeholder-grade
(two music tracks and generation-era SFX names), DepthDriver's
catalogue carries a `sound` action, and the demo never wired it:
its shipped SFX came from a synth-placeholder path, and no sound
has ever been generated or exported through DepthDriver. This doc
settles audio's shape, its place in the integration pass, and its
review path. Music *direction* — what the music should be — is
Vira's open call and stays open here (see the last settled
section and the questions).

## Settled: gap 5.6 closes — audio has rungs, not a phase

Decided (Vira, 2026-12-07, content-production talk-through):

- The DD-integration plan named audio a **gap (item 5.6)**: no
  settled decision sequenced it into the integration pass. This
  doc closes that gap, and
  `protocol/dd-integration-roadmap.md` is amended with it: item
  5.6 is rewritten from a named gap into cross-references.
- **Audio enters the pass as two rungs of Phase 5:**
  - the **SFX flow rides Phase 5.2** (equipment / item /
    projectile / resource) — most event cues attach to actions,
    weapons, and items, so they flow with those subjects;
  - the **music and ambience flow rides Phase 5.3** (biome +
    tileset) — the direction questions are per-biome, so tracks
    and loops flow with the biomes they belong to.
  Both rungs are late enough that the shared pipeline is proven,
  and early enough that systems built afterwards wire cues as
  they go instead of retrofitting silence. There is no audio
  phase.
- **The one hard DepthDriver dependency is named:**
  DepthDriver's `sound` action is catalogued but **`wired:
  false`** (port M8). Wiring it is DepthDriver-side work,
  sequenced in the main chat through DepthDriver's own process;
  the export action already accepts sound as a kind, so the
  generation side is the larger half. Until it is wired, no
  audio flows — that is a stated dependency, not a workaround
  waiting to happen.

## Settled: the subject shape

Decided (Vira, 2026-12-07, content-production talk-through):

- **Event SFX attach to the subjects they belong to.** A weapon's
  swing rides the equipment subject; a biome's ambience cue
  rides the biome subject. An attached cue lives in that
  subject's DepthDriver record and flows in its export, under
  the subject-attachment rule (`design/architecture.md` §3) —
  most SFX are properties of an action or a subject, and they
  benefit from riding its record.
- **Music and ambience loops are standalone subjects** with
  their own metadata — loop points, attribution, slot (below).
  They are standalone works, not properties of another subject.
- **No new content type is created for the common case.** The
  export contract's 15 starting types contain no audio type, and
  this doc does not add a 16th: attached cues need no type of
  their own, and standalone tracks ride the subject machinery
  as authored works. The type list changes only by decision;
  this is not one.

## Settled: music's route is the authored file

Decided (Vira, 2026-12-07, content-production talk-through):

- **A music track subject's asset is an authored or uploaded
  file.** DepthDriver supports starting a subject from a
  reference upload; for music, DepthDriver is the **conduit and
  the record, not the generator** — the track is authored
  outside, carried by the subject, and exported like any other
  asset. This keeps "the export is the only content source"
  (`design/content/content-pipeline.md`) true for authored
  music, instead of letting music sneak around the pipeline —
  sneaking is how the demo got three pipelines.
- **The demo's audio content does not migrate.** Its two track
  files and its placeholder SFX set are placeholders, explicitly
  not carried forward (the demo's hub track was an admitted
  stand-in). What carries from the demo is discipline — the cue
  spec format, the loop and attribution rules below — not files.
- **Whether "Bitter" returns is Vira's music-direction call.**
  "Bitter" is Vira's own composition and the demo's dungeon
  track; whether the *piece* returns as full-game music is part
  of the still-open direction decision, not a carry. **If** it
  returns, its settled rules return with it: the credit line
  appears on the title screen and in the pause menu, and its
  loop discipline (below) applies.

## Settled: cue discipline

Decided (Vira, 2026-12-07, content-production talk-through). The
demo's wiring discipline carries whole, with its two demo-scale
habits replaced:

- **One cue table, one play door.** The cue table is game-side
  data — cue id → asset — and cues are played through one door,
  never by ad-hoc path. The table is data with a lookup, like
  other gamewide data, not a code table.
- **Naming derives from cue ids.** Cue ids are clean event names
  in the demo's own best style (`panel_open`, `stairs`,
  `enemy_die`), and asset names derive from them. The demo's
  generation-era prefixes — `p2_`, `p9_`, `sfx_`, `music_` — are
  **abolished**; the first exported cue does not christen a new
  era prefix.
- **Specified-but-silent stays silent until approved — per
  batch.** An event in the cue spec with no approved cue stays
  silent, as in the demo. What changes is the approval grain:
  approval is **per batch via the cue spec**, not the demo's
  per-cue "ask before wiring" habit, which does not scale.
- **An unresolvable cue id fails loud.** A cue id in the table
  that does not resolve to a real asset is a **boot-counted data
  problem**, named in plain words — the data layer's fail-loud
  mechanism, applied to audio. The demo's behaviour — a missing
  file loads silent, with a path check as the only guard — is
  **ditched by name**: silent audio failure is exactly the
  failure mode the new pipeline exists to kill.
- **The demo's cue tables carry as the first cue spec** — as a
  *spec*, not as content: its 19 required cues and its 6
  specified-but-silent events, in the demo's format (event,
  duration, character). That format is precisely what
  DepthDriver's `sound` action consumes — a cue name and what it
  sounds like — and the spec grows with the systems that
  generate cue events (combat and the dungeon first), which the
  5.2/5.3 rung placement makes natural.
- **Spec vocabulary carries:** **ALTS** (alternate recordings a
  cue randomizes between) and **LAYERS** (a cue composed of
  layered parts) are cue-spec terms, settled as the demo used
  them.
- **VO parity is a standing rule:** voice cues resolve to
  male/female performances of equal scope, as the demo's voice
  cues did. Neither performance is optional or derivative.

## Settled: audio review in the studio is a DepthDriver requirement

Decided (Vira, 2026-12-07, content-production talk-through —
Vira's amendment to the audit's framing):

- DepthDriver's review/tune loop is visual; a sound cannot be
  reviewed by looking. **The DepthDriver studio gets an audio
  review option**: audition a sound in the studio, approve or
  mark it like a still, with loudness and duration metadata
  shown alongside.
- This is stated as a **settled DepthDriver-side requirement**
  that the game's audio flow depends on — filed through
  DepthDriver's own process and sequenced in the main chat, not
  merely named as a gap. (The audit framed it as a gap to name;
  Vira's ruling makes it a requirement. It is written as one.)
- **Until it lands, the interim path is plain:** audio approval
  happens on generated files outside the studio. The interim
  path is stated so nobody pretends the visual loop covers
  audio in the meantime; it retires when the studio option
  lands.

## Settled: slots, buses, loops, attribution — around the open direction

Decided (Vira, 2026-12-07, content-production talk-through).
Music direction itself stays open (below); what is settled
*around* it, so production is a fill-in when direction lands:

- **Track slots:** hub; per-biome exploration; per-biome
  combat; boss; Gate Master; milestone bosses (25/50/75);
  final boss. A track subject names its slot in its metadata.
- **A minimal bus layout: music / sfx / voice**, at minimum —
  settled now, because retrofitting buses after hundreds of
  cue wirings is the painful version. The demo ran everything
  on Master with two sliders; that does not carry.
- **Loop-point discipline, for any looping track:** the musical
  rule comes first (first play from the top, including the
  intro; loops restart at the stated musical point), the
  measured offset second — and **if measurement and the score
  disagree, the score wins** until Vira locks a timestamp. The
  demo's dungeon track is the worked example (loop restart at
  the 1st beat of the 10th measure).
- **Attribution for authored and licensed music** is part of a
  track subject's metadata and is honoured where the slot
  plays: an authored track's credit appears on the title screen
  and in the pause menu, as the demo's rule required for its
  dungeon track.

## Ditched

- **The synth-placeholder generator as a production path.** The
  demo's procedurally synthesized cues were scaffolding. In the
  new game, placeholder cues — if needed at all before the
  `sound` action is wired — are a test-fixture concern, never
  shipped content.
- **The web music machinery.** The demo's browser-side playback,
  PCK exclusion, and postexport copying were web-target
  artifacts; the new game has no web target. Engine-native audio
  playback replaces it wholesale. No web constraint (formats,
  streaming, bus counts inherited from browser compromises)
  carries into this design.

## Questions this doc must still answer

- **Music direction.** What the full game's music is — per
  biome, hub, and combat states, and whether "Bitter" returns
  as part of it — is **Vira's call, still open**. Nothing in
  this doc schedules composition or generation before it lands;
  the slots, route, and discipline above are settled so that
  when it lands, production is a fill-in, not a design.

## Demo reference

The demo's two tracks ("Bitter", Vira's composition, with its
credit and loop rules; the hub stand-in), its 19-cue required
set and 6 specified-but-silent events, its one-table/one-door
wiring discipline with ALTS and LAYERS, its male/female VO
parity, and its unwired DepthDriver `sound` action. What carries
is the discipline: the cue tables as a spec, the loop and
attribution rules, VO parity. What is new: audio's rung in the
integration pass (closing gap 5.6), the attached/standalone
subject shape, the authored-file route for music, fail-loud cue
resolution, per-batch approval, and the studio audio-review
requirement. The demo's files, its era-prefixed names, and its
synth-placeholder path do not carry.
