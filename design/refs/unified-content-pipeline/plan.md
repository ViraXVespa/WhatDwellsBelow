# Finish the content pipeline

## Pickup

2026-12-03. Steps 1-6 are done. The open work is the layout phase below, then step 7. The proportion sculpt tools stay.

A step that makes or checks a picture, mesh, clip, or sound is a saved ComfyUI workflow. `python tools/media.py pipeline` and the studio on port 8189 fill that workflow's inputs, queue it, and store the outputs. Vision is Comfy's Generate Text node on `qwen3vl_8b_int8_convrot.safetensors`. Ollama is not a pipeline runtime. This file is the only course plan.

`pipeline tune` edits the still it just measured. Picture 1 is that still. The VAE encodes it into the positive conditioning. The sampler latent is the blank canvas that same encoder emits, sized to the still. The prompt is only the current correction. Guidance stays at the graph cfg. The negative encode has no picture.

A four-turn trial used `data/pipeline/wip/gen/shape-proof-ref-qwen-int8-seq-front.png`, the Qwen Image 2.1 int8 front made from the locked bible cell. The report is `data/pipeline/wip/review/shape-proof-ref-qwen-int8-seq-front-tune/report.md`. The start measured head 0.67, thigh 0.42, calf 0.30. Turn 1 measured head 0.76, thigh 0.49, calf 0.31, inside the front bands, and failed `proportion_mismatch` against `data/pipeline/wip/gen/female-proportion-ref.json` (head 1.18, thigh 0.396, calf 0.266). That stored thigh is under the current front minimum of 0.44. The next prompt was the catalog line "Match the head, thigh, and calf widths of the other views of this pose." That edit left the front pose. Later turns measured a head near 5.8, with `head_wide`, `calf_thick`, and `no_ears`. Those stills are not the female. The look is unverified. The ref file was not rewritten.

This trial does not make step 7 redundant. The Hi3D and Direct3D comparison has not been run. Do not send this trial through Hunyuan.

## Outcome

The studio on port 8189 and `python tools/media.py pipeline` can create, review, and export every subject type. Every generative step is a Comfy layout the CLI queues. A character is a nude mannequin plus separate customization subjects and equipment subjects, loaded into one scene, animated together, then captured one piece at a time onto transparent 128 sheets. Restack at 0,0 matches the combined render. Body-shape options (bulk, breast size, hip width, and the same tool family for the other measures) can be created, exported, and selected before this task closes. Proof order is the female 8-direction walk, then a walking goblin, then a walking wisp, then the X-post character. Live sprites stay until a compare is accepted. Placeholdia, the dungeon, and combat keep their current code. They are rebuilt onto this pipeline after it is done, and that rebuild is not this task. The in-game player-creation screen is part of that rebuild. The workflows that feed it are part of this task.

## Why the last plans broke

The bookkeeping landed. The look work then changed the steps.

The paste-at-0,0 unit test and the trait rows on the female character were treated as the composite. They are not. They do not load a mesh. The dressed result was one fused shell in `female-dressed.glb`. A side overlay then picked the camera by overlap, so the profile faced the wrong way. A braid was built as a gold band. Proportion misses were sent back to a vision model as prompt text. A plate fitted to thigh 0.47 came back from Hunyuan at thigh 0.56. When a look failed, the next attempt invented another mesh method instead of staying on the subject that missed.

The docs then split the machine across two runtimes. The task says to prefer native ComfyUI nodes, and it also says to consume the open-code-skills Ollama Qwen3-VL wrappers. Step 2 required a Comfy query and an Ollama query. The registry marked vision ready as `Ollama qwen3-vl:8b (not Comfy)`. `studio --gaps` therefore treated review as finished and described tile, wang, frames, and sound as Python stand-ins. Later sessions filled those in `flows.py` and built the real graphs as dicts in `smooth.py`, `edit.py`, `body.py`, `factory.py`, and `tune.py`. The only tracked UI workflows are the legacy Character Studio graphs, which the door forbids for new art. There is no layout to open when a still, a mesh, or a review misbehaves.

This plan splits the machine from the look, and it keeps each generative step as a layout. A bad picture stays inside the subject that produced it. It does not change the scene format, the capture order, the ship size, or the body file. A proportion miss is repaired on the 2D still with a named tool, then measured again on the mesh. It is not handed to the vision model as a wish.

## Where we are

Leave this work alone:

- Studio bookkeeping, the WIP store, the schemas, and the export field mapping. `pipeline check` has passed on a temp store. The export index lists no subjects. `content_pack.gd` has no game caller. Adoption is one accepted id at a time.
- All 23 studio actions are wired. Eight commands are still procedural stand-ins: `overlay` restacks sheets when they exist and otherwise the non-character path paints marks, `tile` and `wang` paint masks, `keyframes` copies extremes, `frames` shifts one picture, `sound` writes a placeholder wav, `preview` writes a contact sheet. They do not call Qwen, Stable Audio, MotionBricks, or Godot. `studio --gaps` lists zero unwired actions and eight partial model setups. The layout phase replaces the picture, the sound, and the vision call with a saved workflow. The wang mask table stays a lookup after the material pictures exist.
- Default recipes exist for every generate, tune, variant, and icon step. No still has been generated from the non-character recipes. `qwen-still` and `qwen-edit` stay partial until one graded still uses them.
- Hi3D is the refiner the command uses today when `--refiner` is omitted. Direct3D-V3 stage 1536 also fits this card. Neither has been run to completion on a character. That default is not settled. Step 7 compares them on the saved layouts. Do not download Direct3D stages 512 or 1024.
- Eyes, brows, nose, mouth, and ears are customization subjects linked both ways to `female`. Hoops are fields on the ears subject. Hair, neckband, coat, pants, and boots stay the five equipment subjects. Body-shape option names are on the character. The sheet files are a later step. Paperdoll offsets stay empty.
- `layers.py` paints three filled rectangles and proves paste order. That test stays. Filled shapes overlap, so a wrong order changes the pixels. The rectangles are not a picture of the female, and they are not the capture tool.
- `female-hunyuan-body-next.glb` passes the current proportion numbers (front head 1.15, thigh 0.48, calf 0.26) and is 1956016 bytes. The kept file `female-hunyuan-body.glb` stays 1915824 bytes. Neither file is a look approval. Do not clobber either file. Four text prompts missed the front gates. The thigh-0.47 plate that Hunyuan returned at 0.56 was not kept. Do not resend those prompts or mesh that plate again.
- The studio returns HTTP 403 for female edit, body, and smooth. The CLI may run `pipeline body` and `pipeline smooth` on id `female` only inside the mannequin step, and each run writes a new file.
- `studio --selftest` retries a dropped connection and records a RESULT line. On GitHub Actions it calls the API in process and does not bind a port or use a GPU. The female edit, body, and smooth checks still require HTTP 403.
- `female-idle.blend` is open in the GUI. Do not save it. Headless Blender writes a new file and never uses that name or `female.blend`.
- `female-dressed.glb` is the rejected shell and still contains the old gold torus. Do not present it. Do not call `dress.py` for the composite. The Pixal mesh `female-pixal-4view-tex_00001_.glb` is refused as a layer source. The walk draft under `data/pipeline/wip/review/female-walk/` is a stand-in render. Do not present it. Do not present `data/pipeline/wip/review/female-edit-head.png`. `female-hunyuan-body-edit.glb` does not exist.
- ComfyUI headless stays on `127.0.0.1:8188`. Comfy v0.47.1 is the install. Do not update Comfy or the Direct3D and WDB Character packs unless a layout fails to load. Stop the server only with `stop_comfyui`. One weight family at a time on 16 GB. The code today also asks Ollama and posts review bytes to `qwen3-vl:8b`. That split is what the layout phase removes. A second call that needs the same Comfy weight does not unload it.

## What done means

Ship frames stay 128, nearest-neighbor, no fixed palette cap. Finish is integer nearest downscale, merge only near-duplicate colors, hard edges, magenta plate. Exactly 8 directions. World units stay 64. Generate larger, then downscale. The finish nodes sit on the ship layout. Python checks that the file is 128 with a clean alpha.

A character sheet matches the Universal LPC generator's stack. Its art, its 64px frame, and its four-direction sheet stay out. Authoring is on the model. Each piece is its own file, parented in the scene, scaled by one factor. The full stack is animated together. Capture hides every other piece and shoots those same frames. Restack pastes at 0,0 in capture order and matches the combined render. Draw order is capture order.

Body shape is a set of body sheets, not a scale painted onto the default sheet. The player-facing options that must exist before close-out are bulk, breast size, and hip width. Head, neck, thigh, calf, waist, and shoulder are the same command with different targets, used both to fit a sheet to a locked plate and as later creation controls. Skin tone is a recolor of a body sheet. The first presented walk uses the default sheet. Before close-out, bulk is placed and captured on its own sheet, and breast size and hip width each have a measured sheet the testbed can select. Eyes keep one empty slot. Filling extra eye shapes is not required for close-out.

Enemies stay one equipped look. They do not get this stack. Goblin first, then wisp. Attack clips stay out.

A procedural command becomes ready when an example subject exports through its layout. `sound` becomes the Stable Audio layout, and the subject still stores placeholder versus recorded. `frames` becomes the flat-effect layout. Character motion is the stacked Blender animation. MotionBricks does not drive this armature.

The refiner default is whatever step 7 measures, per edit kind. Hunyuan stays the path that builds a body from one front plate.

## How a step runs

```
phone studio :8189  →  pipeline verb  →  saved layout JSON  →  Comfy :8188
                                              ↑
                                    open, edit, save in the Comfy UI
```

Layouts live in `tools/data/comfy-workflows/pipeline/`. One UI JSON file per step, so it opens from the Comfy workflow list. Node titles are the contract: `Prompt`, `Negative`, `Picture`, `Seed`, `Prefix`, `Max length`. The CLI binds by title. Node ids can change when the graph is edited.

The driver is `tools/lib/media/pipeline/layouts.py`. `mobile_ui_server.ui_to_api` is not this contract. It loads the layout, uploads pictures, sets the titled widgets, asks Comfy which weight is loaded, calls `/free` only when the next layout needs a different file, queues, and copies the image, glb, flac, or text into `data/pipeline/wip/`. A missing layout file fails the verb. `flows.selftest` still expects the old paint, shift, and placeholder wav. That selftest is rebuilt when the system is finished. CI stays in-process and does not bind a port.

The phone page does not grow a graph editor and does not grow review sliders. Debugging a step is opening that JSON on `:8188`.

These stay outside a model graph. The docs say so in this section so a later session does not hide them in another script or push them into a diffusion prompt.

| Work | Where | Why |
|---|---|---|
| WIP store, schemas, links, dirty flags, export, studio HTTP | Python, as now | Bookkeeping. Steps 1-5 stay. |
| Proportion measure and the sculpt tools in `proportion.py` (head oval, neck, thigh taper, calf, hips, waist, shoulder, breast) | Python | A measured geometric edit. The 2026-12-01 tune left the front pose. The sculpt writes a new still. Hunyuan is the layout that consumes that still. |
| Mesh measure in `mesh_check.py` | Python | Numeric gate after the mesh layout. |
| 8-direction idle and walk, piece capture, the one camera, light, and scale | Headless Blender in `animate.py` | Parented meshes, planted feet, facing-axis camera. MotionBricks stays unwired. The video seed is not this capture. `female-idle.blend` stays unsaved. |
| Mesh rig probe | `pipeline rig` | Names a missing `data/Mixamo/bones.fbx`. It does not launch a rigger. Comfy has no auto-rig node. |
| Image-to-video seed | `pipeline i2v` | Nearest scale and a prompt, then stop. Wan nodes are installed and no Wan weight is on disk. |
| Restack pixel match and the `layers.py` rectangle test | Python assertion | The restack itself is `restack.json`. The test checks the pixels match. |
| Wang mask table and the Godot TileSet write | Python after the material layout | The two materials are pictures from a layout. The 16 or 47 masks are a lookup. |
| Preview and the testbed | Godot `shots.py` and `scripts/debug/pipeline_bed.gd` | Gamepad-first scene. No Comfy run belongs in the game. |
| Fetch of an upload, a URL, or an X post | Python, then the picture enters the review layout | Network only. The description is the vision layout. |

Nodes already on this machine. No new custom pack.

- Still and edit: `CLIPLoader` (`qwen3vl_8b_int8_convrot.safetensors`, type `qwen_image`, device `cpu`) + `UNETLoader` (`qwen_image_2.1_int8_convrot.safetensors`) + `VAELoader` (`qwen_image_2.1_vae_bf16.safetensors`) + `TextEncodeQwenImage21` + `KSampler`. This is today's `qwen_graph`, saved as a file. The encoder stays on CPU.
- Vision: `CLIPLoader` on that same int8 file with device `default`, and no UNET in the graph, into `TextGenerateV2` (display name Generate Text). Inputs are the prompt, `images.image1`, `max_length` (the node cap is 32768; start at 16384), and `thinking`. Outputs are `generated_text` and `thinking`. Crop and the line or edge filter are nodes in that graph. The subject's `review.filter` selects the branch. The full frame stays on disk.
- Body: today's Hunyuan chain. Checkpoint `hunyuan_3d_v2.1.safetensors`, then `Hunyuan3Dv2Conditioning`, `VAEDecodeHunyuan3D`, `VoxelToMesh`, `SaveGLB`.
- Refine: the Hi3D and Direct3D-V3 stage 1536 graphs already built in `edit.py`, saved as files.
- Sound: `checkpoints/stable_audio_3.safetensors` through the native Stable Audio nodes. The saved file writes FLAC. It has not been run.
- Tile: the Qwen still plus a nearest scale. There is no circular-wrap node.
- Flat frames: one edit of one picture, queued once per frame. There is no pixel-shift node.
- Restack: twelve picture slots, source-over. Empty slots are a transparent plate. More pieces than slots fails.

The first GPU check, before any female still, is `review.json` on a known non-female picture. `qwen_image` loads the DiT text encoder and has no Generate Text. The review layout uses CLIP type `stable_diffusion` on the same int8 file, device `default`, and no UNET. A 512 square picture of a red circle, a blue square, and a green triangle replied with those three names at `max_length` 16384. A second queue of the same CLIP did not unload it. The card peak was 12502 MiB, recorded in `design/content-pipeline-subjects.md`. The review layout and the still layout do not run together. Switching layouts is the free.

Ollama `num_ctx` 65536 does not move over. Generate Text's `max_length` is the reply cap. One check per queue stays. A vision pass does not override a proportion number. The think output is read the same way the think trace is read today.

Klein, Z-Image, and Krea graphs in `still_models.py` stay unused until a subject asks for that weight. They are not a second default.

| File | Replaces | CLI verb | Registry setup |
|---|---|---|---|
| `qwen-still.json` | `smooth.qwen_graph`. Baseline copy for the subject still files | `smooth` | `qwen-still` |
| `subject-<type>.json` | `factory.graph_for` | `still`, `icon`. `tune` starts here when no workflow file is given | `qwen-still` |
| `qwen-edit.json` | `edit.build_still`. Baseline copy for the subject edit files | `edit` (the still half) | `qwen-edit` |
| `subject-<type>-edit.json` | `factory.make_variant` | `variant` | `qwen-edit` |
| `review.json` | `vision_review._ask` | `review`, `tune` (the check half), `reference` | `qwen3-vl` |
| `hunyuan-body.json` | `body.build_workflow` | `body` (default) and `body --mesh hunyuan` | `hunyuan-3d` |
| `hunyuan-multiview.json` | four-view body | `body --mesh hunyuan-mv` | `hunyuan-mv` |
| `hunyuan-multiview-turbo.json` | four-view body | `body --mesh hunyuan-mv-turbo` | `hunyuan-mv-turbo` |
| `pixal-multiview.json` | four-view body | `body --mesh pixal` | `pixal-mv` |
| `hi3d.json` | `edit.build_refine` | `edit --refiner hi3d` | `hi3d-refine` |
| `direct3d.json` | `edit.build_direct3d` | `edit --refiner direct3d` | `hi3d-refine` |
| `restack.json` | `flows.overlay` | `overlay` | `overlay-fit` |
| `tile.json` | `flows.tile` | `tile` | `tile-seamless` |
| `frames.json` | `flows.frames` | `frames` | `frames-2d` |
| `audio.json` | `flows.sound` | `sound` | `stable-audio` |

`subject-<type>.json` and `subject-<type>-edit.json` exist for every content type, including customization. They start as copies of the two shared Qwen files. Model, steps, cfg, sampler, and denoise stay as saved unless the caller sends steps. None of the subject files, `tile.json`, `frames.json`, `restack.json`, or `audio.json` have been run. Wang masks and 8-direction motion stay outside these graphs. `pipeline rig` and `pipeline i2v` are not layout files. Comfy has no auto-rig node. Wan image-to-video nodes are installed and no Wan weight is on disk.

`pipeline reference` uploads the picture into `review.json` with the reference prompt and stores the description, the mannequin notes, and the traits. `tune` stays a loop in `tune.py`: queue `review.json`, and on a checklist miss queue `qwen-edit.json` with only the correction, then review again. A proportion miss goes to the sculpt tool, then a new mesh file.

## Closed

These are already decided. A later step does not reopen them.

- The composite is separate subjects in one scene. A fused mesh, a boolean, a clay shell, and a hull fit are closed methods.
- Placement is a parent and one scale. Paperdoll x, y, and scale do not fake a placement the model did not have.
- The side camera is the one whose face points the same way as the bible cell. Overlap does not choose it.
- The crown line is a braid on the hair subject. There is no gold band. Hoops sit on the ears subject. They are not a clothes record and not an id `female-hoops`.
- A frame that misses the 3D pose is redrawn or re-keyed. It is not scaled or squeezed onto the render.
- The image model is not asked to paint pixels. Pixel is the deterministic finish on the ship layout. If a step ever does ask, the read-back is the check and the integer downscale stays the ship path.
- One family at a time on 16 GB. `pipeline body` defaults to Hunyuan3D 2.1 from one front picture. `--mesh hunyuan-mv`, `hunyuan-mv-turbo`, and `pixal` each queue that saved four-view layout once. Hi3D and Direct3D stay refiners. `pipeline rig` probes Make-It-Animatable and does not launch it. Comfy has no auto-rig node. `pipeline i2v` writes a seed and a prompt and stops. Wan image-to-video nodes are installed and no Wan weight is on disk, so no video graph is saved.
- Proportion bands stay where they are. Do not raise the front thigh max or lower the front head min. Front head 0.73–1.20, thigh max 0.50, calf max 0.32. Side head 0.90–1.90, thigh max 0.95, calf max 0.72.
- The gen job still publishes the maze. Wang tiles that are pure edge colors stay on the wang packer. How the game draws that seam (shader mask or TileMap) is asked when the tile example is built. It is not decided here.
- Loose references (upload, URL, the X post, a JPEG, an upscaler) go through a grid detect. Renders we place keep the integer downscale.
- Characters, props, tiles, and effects share one camera, one light, and one world scale. A HUD icon may stay front-on and is marked as such. Each asset is still its own subject.
- A generated picture is not an approval. Gates pass is a file or measure check. Visuals stay unverified until you confirm them.
- Live sprites, Placeholdia, the dungeon, and combat stay as they are until you accept a replace.
- Do not vendor GameFactory, the gamedev skills, pixel-art-fixer, WaveFunctionCollapse, MarkovJunior, or SpriteCast. Do not install those skills. Do not call their paid APIs. Their sample tiles, PICO-8 palette, 48-color cap, 96px size, and isometric default stay theirs.
- Vylenheim, the Enemy Log screen, the full dialog UI, and the in-game player-creation screen are data and workflows here, and screens later.
- The phone studio page does not gain the review sliders. That UI is a Grok Bot gap in `studio-bot-gaps.md`. Build ships the command parameters the page will call.
- Close-out `gate.py build` and load-graph wait until the system is in place, unless a check is required to land the current change. Commit each landed step. A report that mentions a commit opens with `Did not work: gate not run (close-out gates wait until the pipeline system is in place)`. Do not push unless asked. Do not hand-edit `studio-build-gaps.md`.
- Ollama is not a pipeline runtime. Open-code-skills may still use it. This pipeline asks Comfy which weight is loaded.
- Proportion sculpt stays the Python tools. Blender stays the rigged capture. The vision layout does not repaint a proportion.

## Stop rule

Used at every step below.

- One review shows one subject, or the one composite the step names. Do not add the next piece, the walk, or the next enemy while a review is waiting.
- A miss names the subject. That subject is redone. The scene loader, the capture order, the ship size, and every other subject stay.
- A body miss is the only miss that sends the later pieces back through placement. A coat miss does not regenerate the body.
- A proportion miss is a 2D tool on the still, then a new mesh file, then a measure of that mesh. The vision model is not asked to repaint the proportion. The spent prompts and the thigh-0.47 plate stay unused.
- Each subject gets two attempts with the method that step names. The second attempt uses a new file. A third attempt stops and asks. It does not invent a new mesh method.
- A mesh that leaves the band the still just hit is a failed attempt. Do not present that mesh, and do not send that still through Hunyuan again.
- Two attempts that produce the wrong object (a person inside a coat, a boot file that is a whole body, a ground slab, a gold band, a mirrored side) are a failed attempt each. Do not present them as the character.

## Course

### 1. Studio selftest connection [Done]

CPU only. No generation.

Find why `python tools/media.py studio --selftest` dies with `http.client.RemoteDisconnected: Remote end closed connection without response` on the nightly. `call()` in `tools/lib/media/studio/selftest.py` lets that exception escape. The server in that test binds an ephemeral port, so this is not the live studio on 8189.

The client retries a dropped call a small fixed number of times while that temp server is still up. A drop that succeeds on retry does not fail the nightly. A drop that remains prints a RESULT FAIL line naming the path. It is not an uncaught traceback. The female edit, body, and smooth checks still require HTTP 403. Do not skip the type walk to make the nightly green.

Done when: a forced drop in the selftest produces a RESULT line, a retry that then succeeds produces RESULT PASS, and the 403 checks still fail the run if they return anything else.

### 2. Which model is loaded [Done]

No generation required. One real load is enough to prove the query.

Before any local model call, ask the running ComfyUI and the running Ollama which model is loaded. Stop a loaded model only when it is not the model this call needs. Leave it loaded when the call ends. Update the resident note from that answer. Do not trust the note when the server disagrees with it.

A second call that needs the same model does not unload and does not reload. A call that needs a different family unloads the one that is loaded, then loads the new one. Qwen3-VL and a Comfy weight still do not share this card.

The layout phase keeps the leave-it-loaded rule and drops the Ollama query. From that phase on, the caller asks Comfy which weight file is loaded.

Done when: two calls to the same weight leave it resident, and a call that names a different family is the one that unloads. `pipeline check` covers both cases without a GPU if the query is stubbed, plus one live check that the query matches the server.

### 3. Subject files [Done]

CPU only. No new art and no Blender.

Add the store type `customization`. Eyes, brows, nose, mouth, and ears become their own subjects, linked both ways to `female`. Hoops are fields on the ears subject. Hair, neckband, coat, pants, and boots stay the five equipment subjects. The hair summary stays "Long brown waves with a crown braid. The braid is hair. There is no gold band." The character record keeps the category list, the preset, and the capture order, and each category points at the subject id. Skin tone stays a recolor name. Paperdoll offsets stay empty.

Body-shape options are body sheets linked from the character, not customization meshes. The schema names bulk, breast size, and hip width, plus the tool targets head, neck, thigh, calf, waist, and shoulder. Creating the sheets is step 13. This step only makes the ids and the links legal.

Each piece subject stores its own mesh file name, parent socket, facing axis, and one scale. A missing parent is an error. `female-hoops` is rejected as an equipment id.

Done when: `pipeline show female` lists the categories, the preset, the capture order, the linked subject ids, and the body-shape option names. `pipeline check` and `studio --selftest` pass. Female edit, body, and smooth still return 403. No glb is written.

### 4. Scene capture [Done]

CPU and headless Blender. The pictures are labeled stand-ins. They are not the female.

A new blend, under a new name, holds three mesh objects parented in known sockets: body, eyes, coat. They bob together for a few frames. The same cameras and the same origin then shoot the stack, then each object alone. Restack of the isolated sheets matches the combined frames. A missing piece fails. A Pixal file name is refused. The open `female-idle.blend` is not saved and not written.

The compare records the facing axis and selects the camera from that record. A selftest fails if the mirrored side camera is chosen. A magenta plate is keyed from the corner color, not from a brightness cutoff.

The filled rectangles in `layers.py` stay the paste-order test. This step is the Blender path. Outline highlighting is not added here.

Done when: the temp restack matches on disk, the facing selftest fails on the mirrored camera, and `pipeline check` and `studio --selftest` pass. The studio 403 stays. You are not asked to approve the blocks.

### 5. One camera, one light, one scale [Done]

CPU only.

Write one record the later subjects read: camera, light, pixels per world unit, ship size, alpha, filter, frame count. The stand-in scene from step 4 and a second throwaway prop mesh both report that same pixels-per-unit. A HUD icon is marked front-on and does not use the character camera.

Done when: both renders name the same scale record. No game art is written.

### 6. Review tools [Done]

CPU for the crop and the filter. The vision caller moves to `review.json` in the layout phase. This step's crop and filter behavior stays.

A vision check names one region. The image sent to the vision pass is cropped to that region. A foot check sends the feet. A thigh check sends the thighs. The full frame is kept on disk and is not the image for that check. One check at a time stays. Vision still does not override a proportion measure.

The same review call accepts a filter setup: which operation, and its parameters. The first operations are the ones that outline a feature (line and edge). The filtered image is what the vision call sees when a setup is set. The unfiltered image is kept. A selftest shows that changing a parameter changes the filtered image, and that a check with no setup sends the crop alone.

The phone page does not grow sliders. When this command lands, add a Grok Bot gap to `studio-bot-gaps.md`: sliders for those parameters, a live preview, and the filtered image sent on the review. Build does not implement that page.

Done when: a region check sends a crop, a parameter change changes the filtered image, and the Bot gap is recorded. No female still is regenerated.

### Layout phase

Open. CPU for the docs and the driver. One GPU check for the vision layout, on a non-female fixture. Do not start step 7 until this phase has saved the five existing graphs and the review layout.

Comfy was stopped when this phase was written. Start the existing headless server for the vision check. Do not stack a second job.

1. Write the rule down. Update the sentences that send vision to Ollama and that describe the Python stand-ins as the implementation: this task's Live section, `design/content-pipeline-subjects.md`, `design/content-pipeline-ui.md`, `design/content-pipeline-mesh.md`, and `tools/lib/media/studio/registry.py`. The `qwen3-vl` setup names `review.json`. Each partial setup's note names its layout file. Regenerate `studio-build-gaps.md` from `studio --gaps`. A reader of the task Live section and the registry cannot conclude that review runs on Ollama, or that tile, frames, and sound are meant to stay as paint code.

2. Save the graphs that already exist. Export `qwen-still.json`, `qwen-edit.json`, `hunyuan-body.json`, `hi3d.json`, and `direct3d.json` from the current builders into UI JSON with the titled widgets. Point `still`, `variant`, `body`, and `edit` at those files. The builders stay as thin wrappers that call `layouts`. They are not deleted, because the verbs and `tune.py` call them. `comfy_run.hold` reads the layout's loader node. Pipeline review, tune, and generate do not query Ollama. `resident.py` keeps an Ollama kind for callers outside this pipeline. Female edit, body, and smooth still return HTTP 403 from the studio. The kept body and `female-hunyuan-body-next.glb` are not overwritten.

3. `review.json` is saved. `review`, the check half of `tune`, and `reference` queue it. The shapes fixture named the red circle, the blue square, and the green triangle. The peak was 12502 MiB. The CLIP type is `stable_diffusion`. A second queue did not unload that CLIP. `reference` asks for one JSON object with `description`, `mannequin`, and `traits`. A dry run does not call Comfy. Crop and the saved filter are nodes in the layout. No female still is regenerated.

`pipeline check` and `studio --selftest` pass with no GPU. The layouts open in Comfy. A dropped selftest call still prints a RESULT line.

### 7. Proportion tools, then the refiner comparison

Open after the layout phase. The 2026-12-01 tune trial in Pickup edited the still and did not hold the front pose, so the sculpt tools stay and this step is not done.

The 2D tools are CPU. The mesh and the refiners are GPU, one family at a time, through the layouts.

On a generated T-pose still that has a locked source with detectable proportions, the sculpt tools edit the still so its measures match that source. The tools are:

- Head, as an oval whose width is the target.
- Neck length, without growing an ear lobe.
- Thighs, tapered so the hip end is wider than the knee end.
- Calves, narrower than the thigh.
- Hips, waist, shoulder bulk, and breast size, each one target.

The tool writes a new still. It does not paint into the mesh and it does not change the bible. Measure the still. If the still is in band, queue `hunyuan-body.json` for a new mesh from that front still only. Measure the mesh. The mesh has to land in band as well. A mesh that leaves the band is a failed attempt, and that still is not sent again. The thigh-0.47 plate is already that failure. Do not rerun it.

Then compare refiners on copies, not on the female character. Same source mesh, same edited still, `hi3d.json` and `direct3d.json` stage 1536. Three edit kinds: a tapered thigh change, a breast-size change, and one small feature the still actually shows. Do not use `female-edit-head.png`. Do not download stages 512 or 1024. Record which refiner wins each kind on the proportion measure and on `pipeline mesh`. The winner is the default for that kind. Hunyuan stays the builder for a new body from a plate. The refiner is the edit path. Neither result is presented as the female.

Done when: one still-then-mesh pair holds its measures, the three edit kinds each have a recorded winner, and the command's default follows that record. You are shown the numbers. You are not asked to approve a look.

If a tool cannot hold a measure through Hunyuan twice: stop and ask. Do not return to prompt-only proportion fixes.

### 8. Mannequin file

Uses step 7. No nude beauty review. You asked to judge the body with the clothes on. This step only names the file the clothes attach to.

If `female-hunyuan-body-next.glb` still passes the bands when remeasured, it may stay the scene body. If it misses, the 2D tools edit a new front still and `hunyuan-body.json` writes a new file. The kept body and `-next` are not overwritten. The studio 403 stays. Record the facing axis once. Do not present `turn-0.glb`.

Done when: one body file is named on the female subject, the still and the mesh both pass the bands, and the facing axis is stored. The walk and the clothes do not start from a file that failed them.

If it misses twice: stop and ask.

### 9. One piece at a time

On the mannequin from step 8. Order: pants, boots, coat, neckband, eyes, brows, nose, mouth, ears, hair.

Each piece is generated and tuned on its own subject through `qwen-still.json`, `qwen-edit.json`, and `review.json`. The plate is a crop of that region from the bible, one image in and one mesh out. The prompt asks for that object. It does not ask for a person with the other clothes removed. The mesh is a new file on that subject. It is parented to the socket and scaled by one factor. It is not stretched to a box, not booleaned into the body, and not written into the body file. A proportion miss on that piece uses the step 7 tool that matches it, on that piece's still, then a new mesh for that subject only.

A vision check on a piece uses the step 6 crop, and a filter setup when the feature is a line the model has been missing. The full frame is not the check image.

Render the body plus that one piece from the front and from the side camera recorded in step 4. Overlay those renders on the matching bible cells. The piece's own checks: the file is the named object, it does not contain a second torso, a ground slab over 40% of the triangles is reported and kept rather than deleted, hair has no gold, hoops exist only on the ears subject, and the facing matches the record on that file.

Stop after each piece. You confirm that piece before the next one starts. A miss reworks that subject only. The second attempt is a new file. A third attempt stops and asks.

Done when: every default piece has your confirmation, each in its own subject file, all parented in the scene.

If a piece cannot be made from its crop: stop and ask before any other method. The closed methods stay closed.

### 10. Standing composite

Load the nude body and every confirmed piece into the one scene. Render front, the matching side, and back, with the bible overlay on each. This is the first full look review.

The walk does not start until you accept this composite. A miss names the piece and returns to step 9 for that piece only. A miss you name as the body returns to step 8, and the pieces are placed again on the new file. The scene format does not change.

Done when: you accept the standing composite. Live sprites are untouched.

### 11. Combined motion

Only after step 10.

Animate idle and the 8-direction walk with every accepted piece visible. Blender keys the walk on a new blend. The open idle file is not saved. MotionBricks is not fed. Image-to-video is not the source. Mixamo is not used. Feet are planted from the contact foot. Head size stays even across the clip. The review is the joined clip, idle into the walk and back, not one frame.

Neutral stance (one camera copied onto every facing) is for an object with no front. The female walk is not neutral.

Done when: you accept the combined idle and the combined walk. Sheets are not captured yet.

If it misses: re-key the action. Do not rebuild a piece mesh because a pose is wrong. Do not present the old walk draft.

### 12. Capture and the female walk proof

Hide every piece except one and shoot the accepted frames again. Same cameras, same poses, same origin. Pixel-finish each sheet to 128 on the ship layout. `restack.json` pastes at 0,0 and matches the combined render. A missing piece fails.

Compare the restack to the combined render and to `assets/sprites/player/female/walk_DIRECTION_N.png`. Present that compare. A one-piece miss returns to step 9 for that piece, then the stack is animated and captured again. A body miss returns to step 8 and the pieces that follow are placed again.

Done when: you have been shown the 8-direction, 8-frame restack. Live female sprites are not overwritten.

Report gates pass for the file match. The picture stays unverified until you confirm it.

### 13. Body-shape options

Only after the default walk has been presented. Same tools as step 7. Each option is a new body sheet. The default sheet stays the accepted one.

Bulk is carried through placement and capture on its own outline, with the pieces that follow that outline placed again. Breast size and hip width each produce a still and a mesh that pass their measures, and a standing capture the testbed can select. They use the same capture command as bulk. A full second walk is required for bulk, because that is the proof that a second outline recaptures. Breast size and hip width do not each need their own walk once that command has passed. The export contract names all three. The testbed can switch sheets. The in-game player-creation screen is not built here.

Done when: bulk has a captured sheet, breast size and hip width each have a measured selectable sheet, and `pipeline show female` lists them as options. Live sprites stay.

### 14. Goblin, then wisp

Only after the female walk has been presented. Step 13 may land before this step. It does not replace the walk.

Each enemy is one equipped mesh from one reference still, plus its movement and behavior fields. The description generate, the mesh choice, the rig probe, and the video seed are wired and were not run. The still uses the live roster sprite as the creature and female bible cells as style. No piece stack. Same camera, light, and scale as the female. Draw the enemy beside the accepted female so height and pixel size match. Walking is in scope. Attack clips stay out. The wisp uses neutral stance where a pose has no facing change. Its walk still has facing. A proportion miss uses the step 7 tools on that enemy's still.

Present the goblin walk before the wisp starts. A bad miss reworks that enemy's source. Two failures stop and ask. Do not export the other enemies. `gate_master` stays boss scale and `guardian` stays sub-boss scale when those ids are run later.

Done when: each has a walking export presented for review. Live enemy PNGs are unchanged.

### 15. Testbed

A gamepad-first debug scene, `scripts/debug/pipeline_bed.gd`, on a flat floor. It lists exports, spawns one id, and cycles clip and facing. A character is shown as the restacked sheets. It can switch the body sheets from step 13. It does not boot Placeholdia or the dungeon. `pipeline preview` launches it and takes a `shots.py` capture. The contact sheet remains the still preview.

Done when: the testbed spawns an exported id, shows a restacked character, and can select bulk, breast size, and hip width. `studio --gaps` still lists no unwired action.

### 16. One example of each remaining type

npc, item, projectile, decoration, resource, ui, biome, building, and vfx. The female coat is the equipment example. It is not generated again. Buildings are shown in the testbed. The hub is not rebuilt. Each picture, mesh, frame strip, and sound queues the layout from the catalog.

While those examples are built:

- A loose reference runs the grid detect before anyone treats its pixels as the grid. An arbitrated detect is a person look. Cells under about 3 px, extreme jitter, and heavy dither have no lattice. Our own renders skip the detect.
- Each example gets a contact sheet, then a look in the testbed at native size. The subject records source and licence.
- A checkerboard or a flat backdrop left in the alpha is a fail. Bleed the sprite color into the transparent fringe and look at the cut-out on a contrasting ground.
- A tile is approved on a 3×3 repeat with 1–2 px of padding. Sizes that will be block-compressed are multiples of 4. Pixel art in the engine stays nearest, no mipmaps, integer camera scale. The tile picture is `tile.json`. Pure Wang stays on the wang packer after the two material stills.
- A set that needs extra neighbor bans is a tiled constraint model, built only if that example needs the bans. A motif grown from one accepted plate is the overlapping model, N often 3. Adjacency is symmetric. A contradiction is a failed run. Do not ship a half-filled map. The wang draw seam is the question asked at this step: packed sheet in the ground shader, or a TileMap. The gen job still publishes the maze either way.
- A biome or dungeon layout authored here is a short seeded program: rooms, maze on what is left, connect, a few cycles, delete dead ends. Flood-fill from the spawn. Also walk `(room, keys held)` so a key cannot sit behind its own door. Child streams for layout, loot, and dressing, so one new decoration roll does not reshuffle the rooms. Sweep about 200 seeds in two processes. Dress only after a seed plays. If a required join is impossible, the layout fails closed, including after a smoothing pass. This does not replace the gen job.
- UI words stay in code. A model's letters are not labels.
- A projectile stores `straight`, `arced`, or `serpentine`, and the release from the holding hand when a character holds it: frame, position, direction, speed. The projectile is its own picture. Combat flight waits.
- The vfx attach table stores feet, aimed point, projectile tip, target, and, when the model has them, hand and weapon tip. An effect pack is recolored and resized to the sprite. A swing trail is a separate effect, split so the far half draws behind the body. See-through passes a fraction of light. A trunk blocks a shot and the canopy does not. Wind moves whole clumps by one pixel. The trunk stays. The sprite is not warped. Flat effect frames queue `frames.json`.
- One graded Qwen still for each new recipe role (`isolated`, `fill`, `plan`, `place`) flips `qwen-still` and `qwen-edit` to ready when the checklist passes. A miss stays partial. Those checks use the step 6 crops through `review.json`.
- An edit on these examples uses the refiner step 7 recorded for that kind.
- A live caller uses `content_pack.gd` only when that id is in the export index and you have accepted the compare.

Done when: each type has one exported example, and the testbed can show it. No new unwired action.

### 17. X-post character

Only after the goblin and the wisp have been presented.

Ingest https://x.com/TheKingOfStank/status/2122638614454575113 through `pipeline reference`, which queues `review.json` for the description. Run the grid detect on that picture. Walk it through the same character flow as the female: mannequin file, proportion tools, one piece at a time, standing composite, combined motion, capture. Auto-tune may run at the generation steps and pulls toward the locked female style. Region checks use step 6. Compare the restacked idle to the locked female idle. Present the packed character in the testbed.

Done when: the result is a normal exported character. Live sprites stay unchanged unless you already accepted a replace.

### 18. Close-out

Run `gate.py build` and load-graph. Fix reds this work caused. Pre-existing reds that were already waived stay recorded. Update the task Live section. Push only if you ask.

This step is reached only after step 13 has selectable body-shape sheets and the layout phase has landed.

## Docs when a fact lands

- Task Live and Progress.
- `design/content-pipeline.md` and `design/content-pipeline-subjects.md` when a capture, a subject type, a body-shape option, a scale record, the vision CLIP type, or the review peak changes.
- `design/content-pipeline-mesh.md` when a refiner default, a peak, or the named body file changes. The per-kind refiner winner is written here.
- `design/content-pipeline-ui.md` when preview launches the testbed.
- Gap list regenerated from the registry. The registry note names the layout file.
- Review sliders and any other field the mobile page does not show go in `studio-bot-gaps.md`.

Godot edits stay in the `content_pipeline` group plus the debug bed. Load-graph runs in step 18, or sooner if a script add cannot land without it.

## Deferrals

Enemy Log screen, full dialog UI, the in-game player-creation screen, Vylenheim and the hub rebuild, combat flight for arced and serpentine shots, enemy attack clips, the voxel walk, MotionBricks retarget, making the image-to-video clip, extra eye shapes, the other enemies, and replacing live sprites before a compare is accepted. Breast size and hip width do not each get an 8-direction walk after the bulk recapture has passed. The game rebuild that consumes this pipeline comes after the pipeline is done. Klein, Z-Image, and Krea stay unused until a subject asks for that weight.
