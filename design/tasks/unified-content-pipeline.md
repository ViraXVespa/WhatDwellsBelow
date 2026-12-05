# WDB Unified Art & Content Pipeline – Standing Task
id: unified-content-pipeline
owner: build
status: open
done-when: Every model setup in the gap list is ready, course steps 7-18 are done, and the presented looks are accepted.
door: content_pipeline

## Resume

Read this file. The UI gaps section names the setup to start. Open [studio-build-gaps](../refs/unified-content-pipeline/studio-build-gaps.md) for that row's note and for the copied subject-file names. Do not open another pipeline ref. There is no session plan. The content_pipeline door stays the system spec. Open a job file only when the gap you are changing is about that fact.

## DepthDriver

The pipeline's new home is DepthDriver, the submodule `tools/depthdriver`, with this game's settings in `depthdriver.toml` and `depthdriver/`. It is at M1 (practice-mode studio, no real runs yet). This task still drives the live pipeline until the M9 switch. Try the new studio with `python tools/depthdriver/dd.py studio --simulate`. The content_pipeline door has the pointer.

## Do not

- Queue a still, a mesh, a rigger, or a clip unless asked. Do not queue `pose.json` or `klein-pose.json`. Those two files are not the still or edit flow for Qwen bf16, Klein, Z-Image, or Krea. Do not copy `qwen-still.json` onto those weights. Do not invent a rig graph, a Wan graph, or a per-type subject graph to clear a gap.
- Empty the Load3D preview in `hi3d.json`. The saved file opens `3d/probe-sphere.obj`. The queue replaces that mesh and writes the preview. comfy-cli still drops the preview dict and reports the `image` input missing. That report stays.
- Clobber `female-hunyuan-body.glb` (1915824 bytes) or `female-hunyuan-body-next.glb` (1956016 bytes). Neither is a look approval. A regen writes a new file. Do not refine or present `data/pipeline/wip/review/female-edit-head.png`. `female-hunyuan-body-edit.glb` does not exist.
- Resend the four missed front prompts, or mesh the plate that measured thigh 0.47 and came back at 0.56.
- Present `female-dressed.glb`, its half-mix, or `data/pipeline/wip/review/female-walk/`. Do not save `female-idle.blend`.
- Call the neckband a scarf in new copy. The crown line is a braid. There is no gold band.
- Update Comfy or its packs, or stop the server by killing a pid. Ollama is not a pipeline runtime. One weight family at a time.
- Run `pipeline check`, `studio --selftest`, or `gate.py` to close this task. `flows.selftest` still expects the old paint, shift, and placeholder wav. Leave it.
- Hand-edit `studio-build-gaps.md` or the UI gaps section. Regenerate with `python tools/media.py studio --gaps`.
- Push unless asked. Commit a landed step.
- Vendor GameFactory, agent-sprite-forge, pixel-art-fixer, WaveFunctionCollapse, MarkovJunior, or SpriteCast, or install those skills.
- Create a session plan.

## Held

- The studio returns HTTP 403 for female edit, body, and smooth. A CLI regen of those writes a new file.
- An enemy description still with a live sprite attaches that sprite only. Female bible cells stay off it, because attaching them copied the person. The filename includes front. The creature plate is nearest-scaled to 256 on black. It stays on the positive text encoder and is not a VAE latent. The negative encode stays picture-free and still bans pixel art. The sprite file stays. Two earlier goblin queues wrote the woman: `goblin-description-front-still-1-person.png` and `goblin-description-front-still-1-two-view.png`. Do not present those. You confirmed `data/pipeline/wip/gen/goblin-description-front-still-1.png`. It is a workable creature still, and it is lower resolution than the female character. That is accepted. Do not queue another description still unless asked.
- One goblin alternates variant queued the enemy edit graph from the confirmed still. The text asked for brown clothes to become blue. It wrote `data/pipeline/wip/gen/goblin-alternates-variant.png`. You confirmed it. The clothes change did what you expected. The skin colour changed, and that can be tweaked later. Do not queue another variant unless asked.
- The motion capture uses the goblin. `data/pipeline/wip/blend/goblin-idle.blend` is the Hunyuan mesh bound to that armature. The block mesh is `goblin-block.blend`. A walk uses those bones. No equipment piece is hidden. `female-idle.blend` stays closed. The goblin lists aspect only, max 3, and does not use the female head, thigh, or calf bands. The Hunyuan file has no image. The first walk rendered black. The recapture gives that mesh the capture clay. The walk frames are `data/pipeline/wip/review/goblin-walk/`. They are not a look approval. Do not queue another clip unless asked.
- `pipeline body --mesh` chooses `hunyuan` (default, one front, `hunyuan-body.json`), `hunyuan-mv`, `hunyuan-mv-turbo`, or `pixal`. Hi3D and Direct3D stay refiners.
- `pipeline rig` probes and does not launch. `data/Mixamo/bones.fbx` is missing. Comfy has no auto-rig node.
- `pipeline i2v` writes a seed and a prompt and stops. Wan 2.2 TI2V 5B is on disk with wan2.2_vae.safetensors and umt5_xxl_fp8_e4m3fn_scaled.safetensors. Wan 14B stays out. No video graph is saved.
- `pipeline tune` encodes the measured still as Picture 1. The sampler latent is the blank canvas of that still's size. Denoise stays 1.0. A proportion miss states the measured number and is not added to the prompt while a gate fails. The sculpt tools stay in Python.
- Proportion bands stay. The female front head minimum on her subject record is 0.73. Front thigh max is 0.50. Front calf max is 0.32.
- Review queues `review.json`. The CLIP type is `stable_diffusion`. A feet check sends the feet. A thigh check sends the thighs. The full frame stays on disk. `review.filter` is reused.
- Text RESULT lines stay scalars. The phone page does not grow sliders. Those gaps are [studio-bot-gaps](../refs/unified-content-pipeline/studio-bot-gaps.md).
- Ship frames stay 128. Characters, props, tiles, and effects share one camera, one light, and one world scale. A HUD icon is front-on. Live sprites stay until a compare is accepted.
- Picture steps generate at 256, then integer-downscale to the 128 ship frame. Image-to-3d and image-to-video keep the larger size those steps need. The locked four-cell turnaround crop stays on its 1024 sheet.
- You check generated pictures. Do not inspect or describe one. A passing file check is not a look approval. Hand over the path.
- Eyes, brows, nose, mouth, and ears are customization subjects linked both ways to `female`. Hoops are fields on the ears subject. Hair, neckband, coat, pants, and boots are the five equipment subjects.

## Course

Steps 1-6 are done. The saved layouts are in place. The open model work is the gap list. Step 7 starts when that list has no open model setup, or when you name the step.

1. Studio selftest connection. Done.
2. Which model is loaded. Done.
3. Subject files. Done.
4. Scene capture. Done.
5. One camera, one light, one scale. Done.
6. Review tools. Done.
7. Sculpt a still with the proportion tools, mesh it once with Hunyuan from that front, then compare Hi3D and Direct3D on copies. Not on the female. Do not use `female-edit-head.png`. Do not download stages 512 or 1024.
8. Name one body file on the female subject after the still and the mesh both pass the bands. Store the facing axis.
9. One default piece at a time. Ask for that object. Each piece is its own subject, parented in the scene.
10. Standing composite of those subjects. `female-dressed.glb` is not that composite.
11. Combined idle and walk. The goblin walk frames are rendered from the Hunyuan mesh on that blend's armature. They are not a look approval. The female walk still uses her armature when that sheet is captured.
12. Capture the female 8-direction walk and show the restack. Do not overwrite live sprites.
13. Body-shape sheets. Bulk is captured. Breast size and hip width are measured and selectable.
14. Walking goblin, then walking wisp. Live enemy PNGs stay. This waits until the female walk has been presented.
15. Testbed spawns an exported id, shows a restacked character, and can select bulk, breast size, and hip width.
16. One exported example of each remaining type. The female coat is the equipment example and is not generated again.
17. The X post `https://x.com/TheKingOfStank/status/2122638614454575113`, only after the goblin and the wisp have been presented.
18. Close-out `gate.py build` and load-graph. Push only if asked.

## When a fact lands

Update the rule in this file that the fact changes. When a setup changes, change its registry note and run `python tools/media.py studio --gaps`. Update the content_pipeline job that already owns the fact in the same change. Do not add a ref.

## Next Steps (User Only)
python tools/slice.py open content_pipeline --task unified-content-pipeline

## UI gaps for Build
Generated by `python tools/media.py studio --gaps` from `tools/lib/media/studio/registry.py`. Notes and copied-file names: [studio-build-gaps](../refs/unified-content-pipeline/studio-build-gaps.md). In real mode each gap answers 501 `not_wired=<seam>` and the page says "not set up yet"; simulate fakes it.

- Start next: `motion-8dir`. Then `frames-2d`, `overlay-fit`, `tile-seamless`, `wang-tiles`, `stable-audio`, `auto-rig`, `i2v-seed`, `qwen-bf16-still`, `qwen-bf16-edit`, `klein-still`, `klein-edit`, `zimage-still`, `zimage-edit`, `krea-still`, `krea-edit`. Notes are in studio-build-gaps. Step 7 waits until these setups are ready, unless the User names that step.
- Actions not wired (0).
- Default recipes to write: 0 type/step pairs.
- Model setups to build or finish (16): `motion-8dir`, `frames-2d`, `overlay-fit`, `tile-seamless`, `wang-tiles`, `stable-audio`, `auto-rig`, `i2v-seed`, `qwen-bf16-still`, `qwen-bf16-edit`, `klein-still`, `klein-edit`, `zimage-still`, `zimage-edit`, `krea-still`, `krea-edit`.
- Seams: `wang-game`, `vfx-attach`.
- Subject workflows still copied from the shared Qwen graph (30). Names are in studio-build-gaps.
