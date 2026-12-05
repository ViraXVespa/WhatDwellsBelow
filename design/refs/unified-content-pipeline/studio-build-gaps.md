# Studio: what is left to build

Retired 2026-12-05. This file was generated from the first studio's registry, which was deleted with the old pipeline. What is open now is DepthDriver's Build list (`depthdriver/BUILD.md`, from `python tools/depthdriver/dd.py build-list`) and its roadmap (`tools/depthdriver/docs/ROADMAP.md`).

Setups the old list named and where they stand in DepthDriver:

- Ready as workflows (`tools/depthdriver/workflows/`): the Qwen int8 and bf16, Klein, Z-Image and Krea still and edit files, the four mesh workflows, both refiners, review, seamless tile, Stable Audio.
- Not built: the Wang masked edit, 2D frames, image-to-video, the proportion-fix workflow (`tools/depthdriver/workflows/catalog.yaml` lists them with `file: null`).
- Drivers exist for animate, turnaround, rig probe, views, review, tune, proportion and mesh; wiring them to real studio actions is the roadmap item `studio-drivers`.
- The 30 per-type workflow copies are gone: one shared still and one shared edit workflow per model; the type changes only the recipe.
