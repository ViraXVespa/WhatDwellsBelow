# Produced export fixture — a real export of a scratch store, not content

This folder is a **test fixture** for the export reader
(`game/services/export_reader.gd`, CM-content). Unlike its hand-made
siblings, this tree is a **real DepthDriver export**: it was produced
by the DepthDriver this repo carries itself — the carried
DepthDriver at
`ad880872f702f4e46b9b5f57bb8d8e13fc9501ee` (DepthDriver main;
DepthDriver 0.2.0) — from a scratch
store built for this purpose. That sha is the producing commit's
rewritten counterpart under the 2026-12-15 G-3 history scrub:
the export was produced at
da29bc762d77ddd5d0a97bf768b88602a23fedb7, which the scrub
rewrote as the sha above (the mapping stands in the scrub's
commit-map, preserved in its mirror records); the provenance
check reads the current-history sha. It is **not** game content: the three
subjects (`pin-check-lantern`, `pin-check-token`,
`pin-check-keeper`) exist only to exercise the producer's
machinery, nothing in the running game loads this tree except the
reader's behavioural check, and no subject here is authored
content for the game (that is roadmap item 1.5, against the
game's own store).

What the scratch store exercised, beyond the three documents'
guaranteed shapes:

- `depthdriver/progression.yaml` declaring a plain flag
  (`pin-check-plain`), a stage flag (`pin-check-quest`, stages
  started/advanced/done), and a compound condition
  (`pin-check-gate`: an `all` tree over a stage-flag leaf, a
  `history` leaf, and an `any` of a game `key` leaf and a `not`
  leaf) — so `data.json` carries real `flags` and `conditions`
  keys, the definitions DepthDriver PR #297 added to
  `dd.data-export/1`.
- `depthdriver/relations.yaml` declaring one relation (`wards`,
  decoration → item) with recordable `interactions` (`lit`,
  `watched`) and a typed prop (`strength: number`) — so
  `data.json` carries a real `relations` key, and the lantern's
  record carries the link with its prop value.
- An npc subject (`pin-check-keeper`) whose dialog step carries
  one line (`pitch`), a `decisions` row offered after it
  (`tend-the-lantern`), and three `options` rows — one carrying
  the per-option extras (a `check` marker and a `consequence`
  tag), one plain, one gated by a `when` key — the authored
  decisions tables of DepthDriver PR #320, riding the subject
  document's dialog section while the lifted `dialog` key stays
  the lines list. The catalog gained two conditions for them
  (roadmap item 1.7): `pin-check-warded` (a `history` leaf over
  the `watched` interaction — the gated option's `when`), and
  `pin-check-picked`, whose whole tree is a bare `picked` leaf
  (DepthDriver PR #326) naming the keeper's decision and its
  `light-it` option.

To regenerate (when the submodule's DepthDriver moves, in a scratch
directory — never
against the game's store): `dd init` a throwaway game with the
carried DepthDriver, write the two catalog files above into its
`depthdriver/` folder, create the three subjects, the keeper's
dialog tables and the link through DepthDriver's data layer,
export each subject, run `dd data export`, and copy the export
tree (`index.json`, `data.json`, `<type>/<id>.json`) over this
folder. The subject documents' `exported_at` stamps are the
producer's clock and will differ on regeneration; everything
else is deterministic.
