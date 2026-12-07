# UI art

Status: not started.

UI art as DepthDriver content. Settled stance: **rebuild around
DepthDriver** — UI art was the demo's largest asset bucket (210 of
its 687 PNGs) and came through the legacy path; DepthDriver has a
dedicated `ui` content type in the export contract's starting list
(`design/content/content-pipeline.md`). This doc owns the art
*pieces* — what is generated, what is drawn, what is hand-made,
and under what rules. Where the pieces are consumed (layout,
flow, HUD arrangement) is `design/ui/menus-and-hud.md`'s design;
this doc does not own layout.

## Settled: generated UI art is text-free

Decided (Vira, 2026-12-07, content-production talk-through):

- **Hard rule: no generated UI art carries text.** Every displayed
  string is rendered by the game from the localization string
  tables, through the one lookup door
  (`design/systems/localization.md`). Art that "needs" words gets
  **wordless art plus a string overlay** — a poster is a wordless
  image with its text drawn over it by the game.
- The demo baked text into UI stills (posters, prompt art,
  mockups). Under the settled nine-language string layer that is
  not a style choice, it is a **localization bug**: a baked word
  silently freezes its surface in one language. Baked-text UI art
  is therefore ditched **as a category**, not merely discouraged.

## Settled: three buckets

Decided (Vira, 2026-12-07, content-production talk-through) —
every piece of UI art is in exactly one bucket:

- **(a) DepthDriver-generated subjects** — icons, item and gear
  art, and decorative pieces, produced through the `ui` content
  type and arriving through the export like all content.
- **(b) Engine-drawn** — frames, panels, bars, dividers, and
  nine-slices. These are geometry, not pictures: the game draws
  them from a minimal frame set or by pure engine rendering
  instead of generating dozens of bespoke images. Much of the
  demo's 210-piece bucket was this bucket wearing generated art's
  clothes; the demo never made this cut, which is how UI became
  its largest bucket.
- **(c) Hand/platform sets** — logos and legal/credit marks.
  These are brand and platform furniture, not game content in
  the subject sense (see the glyphs settle and the bounded
  exception below).
- **Mockups are design references, not shipped content.**
  Full-screen mockup stills may exist as references; they are
  not content subjects and do not land in the shipped bucket.

## Settled: icons are produced in subject batches

Decided (Vira, 2026-12-07, content-production talk-through):

- **An equipment or item subject and its icon are produced in the
  same DepthDriver flow.** There is no separate icon pass. The
  full game needs an icon for every item, equipment, and
  resource subject — plausibly more icons than the demo's whole
  UI bucket — and a separate pass guarantees icon/subject drift:
  renamed subjects, reworked art, icons for things that no
  longer exist. Batching subject and icon in one flow is the
  mechanism that prevents it.
- **The icon brief shape carries** from the demo's proven prompt
  discipline: **no text, front-on, single object**. A HUD icon is
  a front-on still; it does not use the shared world camera.
- **Cohesion comes from the `ui` type's style lock**, authored
  from a written UI style doc — the demo's staged style-doc
  mechanism carries, with the style lock as its DepthDriver form,
  not improvised per icon. Until Vira's fidelity references
  exist (roadmap 10.1), the demo's shipped UI is the interim
  baseline, per the content pipeline's field-test stance
  (`design/content/content-pipeline.md`): the baseline to beat,
  with the aim more cohesive and more polished.

## Settled: icon canvas and import discipline

Decided (Vira, 2026-12-07, content-production talk-through):

- **Icons use the standard DepthDriver canvas — 128 px, source
  256 px** — like every other subject, displayed at native or
  integer-fit sizes. One convention for all subjects beats a
  UI-specific one.
- **UI textures import with mipmaps off.** The canvas texture
  filter governs HUD rendering, not the world-sprite rules; this
  is an engine-side fact carried unchanged from the demo. (World
  sheets differ — mipmaps on; see
  `design/content/tilesets.md`.)

## Settled: glyphs are DepthDriver content

Decided (Vira, 2026-12-07, flow/UI talk-through):

- **The approved button glyph sets — Xbox and PlayStation — are
  DepthDriver content**, produced to each platform's first-party
  requirements and arriving through the export like other `ui`
  content. Prompt and binding presentation consumes them through
  the input system's prompt schemes
  (`design/systems/input.md`).
- The alternative — glyphs as a small hand-maintained set kept in
  the game repo, outside the export — is recorded as
  **considered and superseded** by the ruling above.
- **Logos and legal/credit marks (bucket (c)) remain the one
  bounded exception** to "the export is the only content
  source": they are engine/platform furniture, named here
  deliberately and narrowly. The exception covers brand and
  platform marks only; it is not a crack for other hand-placed
  art, and anything else proposed for it needs its own decision.

## Settled: how UI art reaches the menus and HUD

Decided (Vira, 2026-12-07, content-production talk-through):

- Bucket (a) art arrives **through DepthDriver's export and the
  single reader**, like all content
  (`design/content/content-pipeline.md`; codemap rows
  CM-content-ui-art and CM-content). Bucket (b) pieces are drawn
  by the engine at runtime; bucket (c) sets ship as the game's
  own furniture. No UI art is referenced by ad-hoc paths, and
  the legacy isolated-media `ui` job path is ditched — there is
  no second generation route.

## Questions this doc must still answer

- **The written UI style doc's contents.** The mechanism is
  settled (style lock authored from the doc); the doc itself is
  authoring work that lands with the first `ui` flow, against
  the demo baseline — and is re-measured against Vira's fidelity
  references when they exist (roadmap 10.1).

## Demo reference

The demo's UI art set (210 PNGs — its largest bucket), its
staged UI style doc and style-lock mechanism, its icon brief
discipline (no text, front-on, single object), and its canvas
import rules. What carries is the style mechanism, the brief
shape, and the import discipline. What is new: the text-free
hard rule, the three-bucket cut that keeps the bucket from
regrowing, icons batched with their subjects, and glyphs as
DepthDriver content under the flow/UI ruling. The demo's art is
the baseline to beat, not to copy.
