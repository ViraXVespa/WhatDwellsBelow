bump: patch
ship: no
kind: changed

Regenerated the GameRight checks workflow on the generator's
classify-job form (issue #451): a changes job classifies each
pull request's changed paths ahead of the jobs, and the
affected-tests job's steps stand down inside it when the change
stands entirely in the no-tests class — fail-safe, inside the
run, with no trigger path filters, so every required context is
still carried on a docs-only change. The declared deviations
stand as before (the file-cap and script-cap jobs stay removed,
carried by caps.yml), and design/ci-deviations.toml now also
carries the remainder register: the three hand-carried Godot
provisioning workflows and the push and merged-close trigger
classes stand named beside the deviations.
