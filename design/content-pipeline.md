# Content pipeline

Status: current plan
Read when: unified content, export contract, asset types
Code: game reader `scripts/data/content_pack.gd` + `scripts/data/content_pack/` (code map row Content pipeline; gdhealth group `content_pipeline`); tools: DepthDriver, the submodule `tools/depthdriver` (`python tools/depthdriver/dd.py`; drivers `tools/depthdriver/depthdriver/drivers/`, workflows `tools/depthdriver/workflows/`), this game's settings `depthdriver.toml` + `depthdriver/`; contract `data/pipeline/export/`, schemas `data/pipeline/schemas/`

This file is the door. New art goes through this pipeline until it is complete. Do not run `bible-prompt`, `i2v-seeds`, `pack-loco`, `pack-oneshot`, `pack-turntable`, `plate-remap`, `comfy-character`, or an Imagine character, tile, UI, or I2V call for new game art. The strips already in the game stay. A fail is not presented.

| Job | Open |
|-----|------|
| pipeline subjects, proportion bands, clause checks | `design/content-pipeline-subjects.md` |
| hunyuan trellis pixal hi3d | `design/content-pipeline-mesh.md` |
| authoring phone studio | `design/content-pipeline-ui.md` |
| rekey manifests, shipped sprite sheets, retired generators | `design/content-pipeline-legacy.md` |

One command covers a kind of change. Do not add a script per body part, prop, or enemy. Counts and measures live on the subject. A missing list fails. Do not default a subject id.

Ship frames stay 128. Picture steps generate at 256, then integer-downscale. Image-to-3d and image-to-video keep the larger size those steps need. A character is animated with every piece visible, then each piece is captured alone through those same frames. The sheets share the camera, the pose, and the origin. Restack pastes them at 0,0 in capture order and has to match the combined render. A missing piece fails. A fused mesh is not a layer source. The layout matches the Universal LPC generator's sheet stack. Its art, its 64px frame, and its four-direction sheet stay out. The game reads an exported pack. No mesh, vision model, or Comfy run belongs in the game.

The unified content pipeline (DepthDriver, standing task `unified-content-pipeline`) replaces the old art pipeline. The old tools are the legacy job: in use for the art already shipped, closed for new art, each mapped to where it lands. Adoption is subject by subject: `content_pack.gd` has no game caller yet, and each game reader switches to it only when its subject id is in `data/pipeline/export/index.json`; until then it keeps its `assets/sprites/` path. No bulk switch.

## DepthDriver

The pipeline lives in DepthDriver, its own repo, checked out here as the submodule `tools/depthdriver` (github.com/ViraXVespa/DepthDriver). This game's settings are `depthdriver.toml` and the folder `depthdriver/` at the repo root (types, lists, recipes, style and checklists; `depthdriver/wip/` is ignored). Default prompts live only in those recipes. Its workflow-first rule applies: anything that makes pixels, meshes, audio or video is a saved ComfyUI workflow, and Python only fills nodes titled `DD:*`; Blender, rigging and fixed post-processing may be Python.

The first unified pipeline (its `media.py` subcommands, the phone studio on port 8189, the legacy Character Studio and the per-type workflow copies) was retired on 2026-12-05, ahead of the M9 switch. What was worth keeping is in DepthDriver: one shared still and edit workflow per model under `tools/depthdriver/workflows/` (the eight alternates included), the review, tune, proportion, views, mesh, refine, animate, turnaround, rig probe, digits and stage drivers under `tools/depthdriver/depthdriver/drivers/`, and `dd.py run KIND` to queue one workflow from a recipe (`--dry-run` prints the filled graph without ComfyUI). The studio is still at M2, practice mode only (store, approval gates, Working/Broken marks and notes); wiring its real actions to the drivers is the roadmap item `studio-drivers`. Until then a real run is `dd.py run` or a driver function. What the old tool wrote under `data/pipeline/` stays where it is. Marks and notes live in `status.json` in the game's `depthdriver/` folder; the generated Build list is `depthdriver/BUILD.md` (Broken first, then Untested, missing workflows and actions, this game's seams). Do not hand-edit it; regenerate with `python tools/depthdriver/dd.py build-list` (`--check` fails when stale, and CI on grok-build-w* runs that check).

After `git submodule update --init`: `python tools/depthdriver/dd.py check`, then `python tools/depthdriver/dd.py studio --simulate` (open the printed address on the phone).
