# Pipeline subjects

Status: current plan
Read when: pipeline subjects, proportion bands, clause checks
Code: DepthDriver (`tools/depthdriver`, drivers in `tools/depthdriver/depthdriver/drivers/`), this game's `depthdriver/`, `data/pipeline/export/` + `schemas/`, `scripts/data/content_pack.gd` + `scripts/data/content_pack/`

WIP under `depthdriver/wip/` stays local until export. Subject JSON, generations, and meshes stay off Git. Export JSON under `data/pipeline/export/` and the sheets it names are the game contract. Schemas and the tool code are the system. An id missing from the export index stays on today's sprite paths. The export index lists no subjects. `scripts/data/content_pack.gd` reads an exported id. Live sprites stay on their old paths until a caller asks for one.

## Hardware

RTX 3080 Laptop, 16384 MiB. One model family at a time. Comfy is `127.0.0.1:8188`. Stop it with `stop_comfyui`. Do not kill a pid. A headless start passes `--extra-model-paths-config` for the shared `wdb-model-paths.yaml` beside the Comfy install. Before a local model call, ask Comfy which weight file is loaded. Stop that weight only when the next layout needs a different file, and leave it loaded when the call ends. The review layout and a still layout do not run together.

Qwen Image 2.1 bf16, FLUX.2 Klein base 4B, Z-Image Turbo, and Krea 2 Turbo are on disk. Each one needs its own saved still file and its own saved edit file. Their saved still and edit workflows are in DepthDriver (`workflows/still/` and `workflows/edit/`). They are not queued by default. Picture tune and variant stay on the Qwen int8 edit graph. The distilled Klein 4B file is on disk and is not one of those rows.

Qwen Image int8 and its int8 text encoder do not stay on the GPU together. Stage the encoder on CPU. Measured peaks: Qwen staged still 8024 MiB, Pixal3D 4580, TRELLIS.2 3620, Hunyuan3D 2.1 7494, Direct3D-V3 stage 1536 12233, Stable Audio 3 1830. An earlier Ollama Qwen3-VL load, with Comfy unloaded, was 15261 MiB. That runtime is not this pipeline. A 512 square picture of a red circle, a blue square, and a green triangle queued the review workflow at `max_length` 16384. The reply named those three. A second queue of the same CLIP did not unload it. The card peak was 12502 MiB. Wan 14B does not fit this GPU and stays out. Wan 2.2 TI2V 5B is on disk with wan2.2_vae.safetensors and umt5_xxl_fp8_e4m3fn_scaled.safetensors. `pipeline i2v` writes a seed and a prompt and stops. A gray two-step mesh is one vertex and is not a usable mesh. Review queues the review workflow. The CLIP is `qwen3vl_8b_int8_convrot.safetensors`, type `stable_diffusion`, device `default`, with no UNET. Generate Text starts at `max_length` 16384. The node cap is 32768.

## Subject

Measures, shape text, and digit counts live on the subject, in `sections.body.data` for a character and `sections.model.data` for an enemy, or whichever section carries `measures`. The tool does not assume a female body. A missing measure list fails. Do not default the id. Breasts and an hourglass are optional checks the subject opts into.

The female record is local WIP, id `female`. Her bands, while that record is the one open: front head 0.73–1.20, thigh max 0.50, calf max 0.32; side head 0.90–1.90, thigh max 0.95, calf max 0.72. Deltas: head 0.15, thigh 0.12, calf 0.10. Digits on that record: 4 fingers, a thumb, 2 toes. Do not copy those numbers into the tool. The goblin record lists one measure: aspect, any view, max 3. It does not list head, thigh, or calf.

The character root is a clean mannequin in a shared T-pose: arms out, feet apart, simple eyes. Brows, nose, mouth, and ears are later pieces. Eyes may stay. Feet are feet, not blocks. A square head, a flat plane on the torso, and a lumpy voxel surface fail. Bent elbows, thighs together, feet together, a thick abdomen, and a missing hourglass fail on a subject that opts into those checks. Idle is a later animation. A thumb, fingers, and a toe shape belong on the 3D source.

The default outfit is hair with a crown braid, a short green neckband with no tail, a maroon coat, dark pants, and brown boots. The braid is hair. There is no gold band. Do not call the neckband a scarf. Female Up does not mention it. Do not resume hair job `1cc4698a`. Do not pose a clothed mesh as the root.

The female trait categories that are on are eyes, brows, nose, mouth, ears, hair, bulk, and skin tone. Eyes, brows, nose, mouth, and ears are customization subjects linked both ways to `female`. Hair, the neckband, the coat, the pants, and the boots stay equipment subjects. Each piece stores a mesh file name, a parent socket, a facing axis, and one scale. A missing parent is an error. Hoops are fields on the ears subject. `female-hoops` is not an equipment id. Bulk, breast size, and hip width are body sheets, and so are the tool targets head, neck, thigh, calf, waist, and shoulder. They are not customization meshes. Those sheet files are a later step. Skin tone names a recolor of the body sheet. The default capture order is body, pants, boots, coat, neckband, eyes, brows, nose, mouth, ears, hair. Eyes and bulk each keep one empty slot. Paperdoll x, y, and scale stay empty. The five clothes records stay.

`depthdriver/wip/gen/female-pixal-4view-tex_00001_.glb` is rejected as the clothed look. The front face and chest are melted, and the side face is cut open. An opaque-box overlap does not accept it. Do not refine that file.

Character captures follow the Universal LPC generator's sheet stack. The full stack is animated together. Capture then hides every other piece and shoots those same frames. Each piece is one transparent sheet on the shared 128 frame grid, with the same camera, the same pose, and the same origin. The side camera is the one the recorded facing axis names for that cell. Characters, props, tiles, and effects share that camera, that light, and that world scale. A HUD icon is front-on and does not use it. Restack pastes those sheets at 0,0 in capture order and has to match the combined render. A plate is keyed from its corner color. A missing piece fails. Body thickness is a separate body sheet, and any garment that follows that outline is rendered again for that body. Eye shape, brows, nose, mouth, ears, and hair are their own sheets. A fused render cannot be split afterwards, and the Pixal mesh is refused as a layer source. Customization chooses which sheets stack. LPC sprites are not imported. Their 64px frame and four-direction sheet are not the ship format.

The T-pose prompt does not say chibi or short legs. The negative does not ban realistic proportions. The head line stays "only a little wider than the ribcage." The kept mesh was generated before that wording. Do not rebuild it only to drop a word.

## Locks

The pixel lock is `depthdriver/wip/gen/female-mannequin-front.png` (prompt `43a41238`): blank front, eyes may stay, feet passed. Do not copy prompt `64a7baac` over it. The back and both sides passed their checklists. Do not regenerate the blank front, the back, or those two sides. `pipeline frame` keeps the largest opaque mass. The framed plates match at solid height about 930. Those stills are the pixel lock. They are not the mesh source. The walk comparison is `assets/sprites/player/female/walk_DIRECTION_N.png`. Do not overwrite `assets/sprites/player/female/` until that walk is accepted.

## Commands

The commands below were subcommands of the old pipeline CLI. That tool was deleted on 2026-12-05; each job is a DepthDriver driver (`tools/depthdriver/depthdriver/drivers/`) or `dd.py run KIND` (`--dry-run` prints the filled workflow). Subject records, status, links, lists and export are DepthDriver's store and studio. The rules stay.

- **Review** (`tools/depthdriver/depthdriver/drivers/review.py`) asks whether each positive sentence is visible and each comma-separated negative tag is absent, four checks at a time, on the review workflow (`qwen3-vl-int8`). Roles and their checks are `depthdriver/style/checks.yaml`: `mannequin-front`, `mannequin-side`, `mannequin-back`, `mannequin-mesh`, `mannequin-smooth`, `mannequin-tpose-side`, `mannequin-tpose-back`, `isolated`, `fill`, `plan`, `place`. The last four are the default checklists for non-character recipes, not the mannequin checks. A sentence that calls a feature a later piece, or that says eyes may stay, is not a visibility check. A vision pass does not override proportion. A feet check sends the feet, a thigh check sends the thighs (`region`); a role's `view` picks which still it reads.
- **Correct** turns a miss into a prompt change and does not run Comfy.
- **Tune** (`tools/depthdriver/depthdriver/drivers/tune.py`) reviews the measured still and edits that still until the checklist passes or the turn limit (default 4). Picture 1 is that still and the prompt is only the correction. It does not redraw from the bible and does not lower guidance. At the limit it keeps the in-between images and writes a report. A fail is not a handoff. The old tune's source-plate match was not ported.
- **Proportion** (`tools/depthdriver/depthdriver/drivers/proportion.py`) measures the measures that subject lists. Head, thigh, calf, and ears are body measures. Aspect is a general one. A back still uses only measures listed for the back view. When ears are the only front miss, those lobes are clipped and measured again.
- **Frame** keeps the largest opaque mass (`tools/depthdriver/depthdriver/drivers/mesh.py`).
- **Mesh check** (`tools/depthdriver/depthdriver/mesh/glb.py`) reads a glb. An empty height band fails. The largest piece under 60 percent of the vertices fails. A pass is not a look approval.
- **T-pose stills** are the recipe views of `depthdriver/recipes/character/body.yaml` and `model.yaml` (front, left, right, back, with the sheet text). The skin is a neutral clay, not pink, so the flat magenta plate can be keyed off. The female front and left stills pass the locked bible cell as a timestep-0 VAE reference; the back and the right put that cell first and the partner still second, and Picture 1 is the view to draw. A later picture matches the body and does not set the camera. The back prompt hides the chest, because a visible chest turns that view into a front. Each reference is keyed off the magenta plate onto black before upload. The sampler denoises a separate latent and the negative encode does not receive a picture. A subject with no locked cell stays text-only.
- **Body** is `dd.py run mesh` (`hunyuan-2.1`) from the passing front still; the shape graph is image-only. **Edit** is `dd.py run edit` on one whole-body still, then `dd.py run refine` on a copy of the kept mesh; the kept body file stays. A failed mesh is not presented.
- Fingers and toes are not made by a tool. The old Python digit code was retired on 2026-12-05. Do not present `female-hunyuan-body-digits.glb`.

Report gates pass. Visuals stay unverified until the User confirms.

## Order

Stills, then proportion, then vision if that measure passes, then the mesh, then motion, then sound. MotionBricks SOMA FP16 is at `depthdriver/wip/motionbricks/mmm_v6_soma_fp16.onnx` (380327058 bytes). The pipeline does not call it. Zero poses are NaN. Stable Audio was measured and is not the character path. Sound is the Stable Audio workflow (`workflows/audio/`). The old placeholder wav and contact-sheet preview were not ported. Pixel finish is a post step. Voxelization stays paused. The 32-grid structure path stays paused.

Ship frames stay 128. Sub-boss draw scale is 2. Boss draw scale is 4. The goblin 8-direction walk frames are rendered from the Hunyuan mesh on that blend. They are not a look approval. The presented female walk still comes before the X-post character.
