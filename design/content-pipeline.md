# Content pipeline

Status: current plan
Read when: unified content, export contract, asset types
Code: game reader `scripts/data/content_pack.gd` + `scripts/data/content_pack/` (code map row Content pipeline; gdhealth group `content_pipeline`); tools `python tools/media.py pipeline`, `python tools/media.py studio`, `tools/lib/media/pipeline/`, `tools/lib/media/studio/`; contract `data/pipeline/export/`, schemas `data/pipeline/schemas/`

This file is the door. New art goes through this pipeline until it is complete. Do not run `bible-prompt`, `i2v-seeds`, `pack-loco`, `pack-oneshot`, `pack-turntable`, `plate-remap`, `comfy-character`, or an Imagine character, tile, UI, or I2V call for new game art. The strips already in the game stay. A fail is not presented.

| Job | Open |
|-----|------|
| pipeline subjects, proportion bands, clause checks | `design/content-pipeline-subjects.md` |
| hunyuan trellis pixal hi3d | `design/content-pipeline-mesh.md` |
| authoring phone studio | `design/content-pipeline-ui.md` |
| rekey manifests, shipped sprite sheets, retired generators | `design/content-pipeline-legacy.md` |

One command covers a kind of change. Do not add a script per body part, prop, or enemy. Counts and measures live on the subject. A missing list fails. Do not default a subject id.

Ship frames stay 128. Picture steps generate at 256, then integer-downscale. Image-to-3d and image-to-video keep the larger size those steps need. A character is animated with every piece visible, then each piece is captured alone through those same frames. The sheets share the camera, the pose, and the origin. Restack pastes them at 0,0 in capture order and has to match the combined render. A missing piece fails. A fused mesh is not a layer source. The layout matches the Universal LPC generator's sheet stack. Its art, its 64px frame, and its four-direction sheet stay out. The game reads an exported pack. No mesh, vision model, or Comfy run belongs in the game.

The unified content pipeline (the studio plus `media.py pipeline`, standing task `unified-content-pipeline`) replaces the old art pipeline. The old tools are the legacy job: in use for the art already shipped, closed for new art, each mapped to where it lands. Adoption is subject by subject: `content_pack.gd` has no game caller yet, and each game reader switches to it only when its subject id is in `data/pipeline/export/index.json`; until then it keeps its `assets/sprites/` path. No bulk switch.

## DepthDriver (new home)

The pipeline is moving into DepthDriver, its own repo, checked out here as the submodule `tools/depthdriver` (github.com/ViraXVespa/DepthDriver). This game's settings are `depthdriver.toml` and the folder `depthdriver/` at the repo root (types, lists, recipes, style; `depthdriver/wip/` is ignored). Its workflow-first rule applies: anything that makes pixels, meshes, audio or video is a saved ComfyUI workflow, and Python only fills nodes titled `DD:*`. DepthDriver is at M2: the studio runs in practice mode only (store, approval gates, Working/Broken marks and notes), and the live pipeline above stays in use until the M9 switch removes the old pipeline and studio. Marks and notes live in `depthdriver/status.json`; the generated Build list is `depthdriver/BUILD.md` (Broken first, then Untested, missing workflows and actions, this game's seams). Do not hand-edit it; regenerate with `python tools/depthdriver/dd.py build-list` (`--check` fails when stale, and CI on grok-build-w* runs that check).

After `git submodule update --init`: `python tools/depthdriver/dd.py check`, then `python tools/depthdriver/dd.py studio --simulate` (open the printed address on the phone).
