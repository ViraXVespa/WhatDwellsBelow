# Produced export fixture — a real export of a scratch store, not content

This folder is a **test fixture** for the export reader
(`game/services/export_reader.gd`, CM-content). Unlike its hand-made
siblings, this tree is a **real DepthDriver export**: it was produced
by the pinned DepthDriver itself — pin
`59f9caf1279e315cbf402770e0e75c4c4fc2ba65` (DepthDriver main's merge
of PR #297, interaction-history; DepthDriver 0.2.0) — from a scratch
store built for this purpose. It is **not** game content: the two
subjects (`pin-check-lantern`, `pin-check-token`) exist only to
exercise the producer's machinery, nothing in the running game loads
this tree except the reader's behavioural check, and no subject here
is authored content for the game (that is roadmap item 1.5, against
the game's own store).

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

To regenerate (after a pin move, in a scratch directory — never
against the game's store): `dd init` a throwaway game with the
pinned DepthDriver, write the two catalog files above into its
`depthdriver/` folder, create the two subjects and the link through
DepthDriver's data layer, export each subject, run
`dd data export`, and copy the export tree (`index.json`,
`data.json`, `<type>/<id>.json`) over this folder. The subject
documents' `exported_at` stamps are the producer's clock and will
differ on regeneration; everything else is deterministic.
