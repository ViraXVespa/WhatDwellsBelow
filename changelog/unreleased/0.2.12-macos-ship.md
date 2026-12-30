bump: patch
ship: no
kind: added

The macOS build joins the release scope, on the Author's ruling
on issue #460 (2026-12-30: "Sure. We have the capacity now.").
A "macOS" export preset stands in export_presets.cfg — a
universal (arm64 + x86_64) bundle, ad-hoc signed, bundle
identifier io.itch.viraxvespa.whatdwellsbelow — exported by
name through the carried ship form and uploaded beside the
Windows build at release time; the platform sweep's
boot-and-export case now exports all three presets and boots
the exported macOS build on macOS, and the ship records (the
routes declaration's comment, the itch ship pipeline, the
roadmap, the check surface) carry macOS in the release scope.
