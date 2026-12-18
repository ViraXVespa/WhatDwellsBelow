# Co-op

Status: not started.

Co-op is in scope — online **and** local, for **up to 4
players** — stated as a scope fact in `design/overview.md`.
This doc owns the session shape: where co-op exists, how a
party forms up and launches a delve, what a guest brings,
how progression is gated, and how the dungeon answers party
size. The pieces co-op touches are owned by their own docs —
the flow legs and session scoping in
`design/systems/boot-and-flow.md`, XP resolution in
`design/systems/progression.md`, the spawn ecology in
`design/systems/enemy-ai.md`, the save shape in
`design/systems/save.md` — and this doc states the co-op law
those docs are implemented under (codemap row: CM-systems-co-op).

## Settled: co-op lives in the run — the host model is runs only

Decided (Vira, 2026-12-07, hub chat):

- **Co-op exists only inside dungeon runs.** The run is the
  shared space. Hubs and campaigns stay strictly solo: there
  is no shared hub, no visited hub, no co-op campaign.
- **The host's world — considered and not adopted.** One
  player's campaign hosting, with guests delving in the
  host's hub and descent progress, would make one campaign
  the party's world and the others' campaigns visitors in
  it. Declined: the settled model has no host world at all.
- **A shared campaign — considered and not adopted.** A
  joint campaign the group owns together, distinct from
  anyone's solo campaign, would split every player's
  progression across two campaigns. Declined.

## Settled: the session persists, and parties ready up between runs

Decided (Vira, 2026-12-07, hub chat):

- **A co-op session persists across runs.** Joining a
  session is not joining a single delve; the party stays
  together between delves.
- **Between runs, each player is in their own hub** — their
  own forge, vendor, farming, roster, and guild, with the
  full solo hub interaction every player has alone. The
  between-runs state is not a lobby screen standing outside
  the game; it is each player's own hub, lived in normally.
- **The next delve launches when the party readies up.** A
  delve target is proposed to the party, and readying up is
  the party's agreement to it; when everyone is ready, the
  run begins. Until then, nobody is pulled out of their hub.

## Settled: the party is locked for the run

Decided (Vira, 2026-12-07, hub chat):

- **Once a run starts, the party is fixed until the run
  resolves.** Nobody joins a run in progress, and the party
  that entered a floor together is the party that finishes
  it.
- **Leaving mid-run means abandoning the session.** A
  player who leaves does not step out and rejoin later; the
  departure ends their place in the session. The run itself
  is not dissolved by a departure — it continues for the
  party that remains.
- **Free drop-in/drop-out — considered and not adopted.**
  Players appearing mid-run and leaving at will would make
  the party a revolving door and the run's stakes
  unenforceable.
- **Joining between runs with a mid-run exit — considered
  and not adopted.** Entry only at ready-up, paired with
  leaving freely once inside, keeps the door one-way in the
  wrong direction: commitment at the threshold, none inside
  the run. The lock covers both directions.

## Settled: guests bring their own characters

Decided (Vira, 2026-12-07, hub chat):

- **Every player plays their own character from their own
  campaign.** There are no host-provided characters and no
  session characters; the character you delve with is the
  character of your own campaign, with its own progression,
  hub, and descent record.
- **There is no host world for a guest to be modified by.**
  Because co-op is runs only, nothing in another player's
  game reaches into a guest's hub or campaign. What a
  character gains from a co-op run arrives only through
  their own run resolution — extraction, death, or "Dispel",
  under the settled stakes and XP rules of their own
  campaign (`design/systems/progression.md`,
  `design/systems/inventory-and-gear.md`) — and under the
  reward cap, below.

## Settled: progression gating is a reward cap

Decided (Vira, 2026-12-07, hub chat):

- **Anyone may join any run, regardless of depth.** There
  is no gate on where a character may delve with a party.
- **Gains resolve at the character's own depth band.** XP
  and loot from a co-op run resolve as if the run were at
  the joining character's own band of the descent: riding a
  deeper run with stronger players is social, not a
  power-leveling elevator. A character's descent record —
  their deepest floor, and everything keyed to it, such as
  milestone-gated hub construction — advances no further
  than their own band on a capped run.
- **The cap composes with the settled rules; it replaces
  none of them.** Per-source rarity bands
  (`design/systems/inventory-and-gear.md`) apply per
  character under the cap — a source above a character's
  band yields what their band's sources yield. XP still
  resolves at run end, with the death/"Dispel" 20% fragment
  (`design/systems/progression.md`); venue rates and the
  fragment are untouched. Deepest-floor tracking stays the
  character's own record, read by the systems that already
  read it.
- **A join band — considered and not adopted.** Refusing
  entry to runs beyond a reach of the character's own
  progress would gate the social side of co-op to protect
  the progression side; the reward cap protects progression
  without closing the door.
- **Open detail (tuning, not design):** the cap's exact
  banding arithmetic — how a run's depth maps onto a
  character's band for XP and loot — is settled against
  real numbers at implementation, the way enemy scaling
  numbers are deferred.

## Settled: the dungeon scales with party size

Decided (Vira, 2026-12-07, hub chat):

- **Spawn scaling follows party size: more enemies, and
  tougher enemies, as the party grows.** A full party faces
  a dungeon that answers on both axes — count and threat —
  not the solo floor with extra hands in it.
- **The scaling acts on the spawn ecology.** The ecology's
  caps and budgets (`design/systems/enemy-ai.md`) are the
  surface party size moves; the ecology stays one capped,
  budgeted system, and safe rooms stay enemy-free at any
  party size.
- **Counts only — considered and not adopted.** More of the
  same solo-tuned enemies would scale the crowd without
  scaling the threat each enemy poses to a party.
- **No scaling — considered and not adopted.** A party of
  four walking an unscaled floor would trivialize the
  descent the solo tuning was built to make meaningful.
- **Scaling math is deferred tuning**, consistent with
  enemy scaling generally: the shapes are settled here and
  in `design/systems/enemy-ai.md`; the numbers land at
  implementation.

## Settled: the co-op synergy lives in these runs

Decided (Vira, 2026-12-07, hub chat, completing the design
in `design/systems/skills/cooking.md`):

- The one adopted co-op synergy — a fishing player cooking
  in-dungeon beside a geared woodcutting partner — **lives
  inside these locked-party runs**: the partner is a fellow
  party member in the same run, present under the party
  lock. There is no other session shape for it to occur in,
  and the no-solo-fallback rule is untouched.
- What counts as "present" within the run (same floor, same
  area, a nearer bound) remains `design/systems/skills/cooking.md`'s
  open question.

## Questions this doc must answer

- What does a mid-run departure do to the departing
  character's own run state — their AT RISK cargo, their
  pending XP under the fragment rule, their resumable run?
  The session law is settled (leaving abandons the session);
  the leaver's own resolution under the stakes rules is not
  yet stated anywhere.
- How does a party form — invitations, session discovery,
  and how local and online formation differ? The ready-up
  shape is settled; the road to a session is not.
- What is local co-op's character shape on one machine —
  several characters from one profile, or each player
  signed into their own profile? This touches the save
  doc's Xbox container specifics
  (`design/systems/save.md`), flagged there for
  certification prep.
- How is a delve target proposed, and by whom — and what
  happens when the party cannot agree on one? Readying up
  is agreement; the proposal's mechanics are open.

## Demo reference

The demo had no co-op — it was one of the demo's non-goals,
lifted for the full game (`design/overview.md`, Scope).
There is no demo implementation to reference; this is new
design work.
