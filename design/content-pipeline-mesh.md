# Mesh models

Status: current plan
Read when: hunyuan trellis pixal hi3d
Code: DepthDriver `python tools/depthdriver/dd.py run mesh|edit|refine` and the drivers `tools/depthdriver/depthdriver/drivers/mesh.py`, `tools/depthdriver/depthdriver/drivers/animate.py` and `tools/depthdriver/depthdriver/drivers/rig.py`; workflows under `tools/depthdriver/workflows/`

## On disk

Qwen Image 2.1 int8 writes the still through `tools/depthdriver/workflows/still/qwen-int8.json`. Hunyuan3D 2.1 (`hunyuan_3d_v2.1.safetensors`) builds the body from one front still through `tools/depthdriver/workflows/mesh/hunyuan-2.1.json`. Its shape graph is image-only. There is no text field. Pixal3D int8 and Pixal3D multiview int8 are on disk. TRELLIS.2 int8, its shape VAE, and its texture VAE are on disk. Pixal and TRELLIS rebuild a mesh from images. They copy the plate. A mitten plate stays a mitten.

The mesh driver (`dd.py run mesh`, workflow `hunyuan-2.1`) queues that file: one front still, latent 4096, octree 256, 30 steps, cfg 5, surface net. A fit failure retries latent 3072 and octree 128 once. A fragmented mesh stops. Do not load Hunyuan in the edit graph.

Four-view compares are their own workflows and are not the default; pick one with `--workflow`. `hunyuan-2.0-mv` uses `hunyuan3d-dit-v2-mv_fp16.safetensors` (4,928,151,562 bytes), cfg 7.5, latent 3072. `hunyuan-2.0-mv-turbo` uses `hunyuan3d-dit-v2-mv-turbo_fp16.safetensors` (4,930,777,530 bytes), FluxGuidance 3.5, cfg 4. `pixal3d-mv` uses the Pixal3D multiview int8 weight and the Trellis shape VAE. It skips the turnaround sheet and the texture bake. Direct3D multiview refine uses the installed stage-1536 weight. Stages 512 and 1024 stay undownloaded.

The goblin body is `depthdriver/wip/gen/goblin-hunyuan-body.glb`, prompt `ca07466d-368d-4881-8cf9-5c9ed88b5119`, 384056 vertices, one piece, 13828320 bytes, span 1.966. The gate was aspect max 3. The file has no image. Its material is a dark gray Principled shader, and the blend has no light, so the first walk rendered black. A walk gives a mesh that is not already emission the capture clay. It is bound to the armature in `goblin-idle.blend`. The block mesh stays in `goblin-block.blend`. It is not a look approval. The kept female body is `depthdriver/wip/gen/female-hunyuan-body.glb`, prompt `bb26c107`, 52936 vertices, one piece, 1915824 bytes, span 1.9659. Front head 1.11, thigh 0.44, calf 0.30. Side head 1.74, thigh 0.74, calf 0.42. It is the first compare candidate. A regen writes a new file and leaves this one in place until the new one wins. A pass is not a look approval. A small bump at the back of the jaw can stay until ears are a piece. Blender is already running for this pipeline. Do not save over a blend this work did not open. Hidden meshes stay hidden.

The subject's front plate is `depthdriver/wip/gen/female-mannequin-tpose-front-slimcalf.png` (calf factor 0.70). It has mitten hands and one-mass feet. Do not pass it as an edit reference. The backup `female-hunyuan-body-c5f67d50.glb` stays as it is.

## Closed prompts

Do not resubmit or present these:

- Neck gap or pillar: `918e696e`, `5b5de309`, `d3e0b159`, `fcc6c199`, `004e9412`, `ffec9ef8`.
- Aligned structure and its standing shape: `a89468e1`, `1e889747`. A mesh-gate pass on `a89468e1` only allows a shape stage.
- Fragment cloud: `07176358`.
- Lumpy square head, flat front plane, ears, missing breasts: `ef7de895`.
- Bind pose rejected (bent arms, thighs together, feet together, thick abdomen): `75f81c41`.
- T-pose kept and scale rejected: `c5f67d50`.
- Proportion miss, review copies only: `2e90b57c`, `c855bdf0`, `45195711`.
- Rod fingers: `female-hunyuan-body-digits.glb`.

The painted mannequin mesh failed block feet. Do not present it.

## Text edits

No local model takes a mesh plus a text prompt and returns an edited mesh. `dd.py run edit` queues `tools/depthdriver/workflows/edit/qwen-int8-edit.json` for one whole-body still, then `dd.py run refine` queues `tools/depthdriver/workflows/refine/hi3d-int8.json` (default) or `tools/depthdriver/workflows/refine/direct3d-v3-1536.json`. The refiner writes a new glb from that still and a copy of the kept mesh (`<subject>-<step>.glb`, or `-next.glb` when that name is taken; it refuses when `-next` exists too). The kept body file stays. Neither refiner reads the prompt. Neither will invent fingers the still does not show. One command covers later tweaks. Do not add a generator per part.

Hi3D v1.0 is the default refiner on this card. The node is `ComfyUI-Hi3D`. The shared Comfy models root has `checkpoints/hi3d_v1_int8.safetensors` (4320712680 bytes), `clip_vision/dinov2-large.safetensors` (1217522888), and `clip_vision/clip-vit-large-patch14.safetensors` (1710540580). Those encoders are public DINOv2 Large and CLIP ViT-L/14. The default chain is 512, then 1024, then 1536, 25 steps. A fit failure retries 512 alone. The reference is the whole body with the change visible. A hand crop would pull the whole mesh toward a hand. Generated meshes can ship. The Hi3D weights stay on this machine. UltraShape is the same image-refine job and is not on this card. Cloud editors are not this path.

The female edit still in review is `depthdriver/wip/review/female-edit-head.png`. Proportion is in band: front head 0.736, thigh 0.386, calf 0.243, with the front head minimum at 0.73. The checklist failed the separated-fingers sentence, the head-width sentence, and the lines "Ears are a later piece", "visible ear", "A-pose", and "idle stance". The toes sentence passed. The T-pose role checks passed. Do not queue either refiner on this still. Do not present it. `female-hunyuan-body-edit.glb` does not exist. The change text on that still is one thumb and four separated fingers with a gap, a toe shape on each foot, and the whole figure in frame, appended to the front T-pose prompt. The workflow is text-only.

Direct3D-V3 is the other refiner. The Direct3D workflow (`--workflow direct3d-v3-1536`) runs one stage, 1536, 8 steps, guidance 4, lossless, marching cubes, token cap 150000. Stages 512 and 1024 are not on disk, and a fit failure does not drop to them. The INT8 shape weights are `shape_transformers_1536/model.safetensors` (1403608874 bytes). The image encoder is Meta DINOv3 ViT-H+ at that node's `models/Direct3D-V3/image_encoder/model.safetensors` (3362432800 bytes). Access is approved. The node reads the local folder and does not log in. A stand-in sphere at the 150000 token cap finished stage 1536 in 8 steps. The card peak was 12233 MiB, so the stage fits on this 16 GB card. The sphere was not kept. A second stand-in sphere finished the Hi3D chain 512, then 1024, then 1536. The card peak was 11267 MiB. The decoded mesh had 6775734 vertices and was deleted. It is not a character and not a look approval. Tune measures a body still before the vision pass. A proportion miss skips that pass. The animate driver renders a posed blend and does not save it. A subject stance of `neutral` copies the front camera onto every facing, for a blob or another object with no front. A non-walk clip renders that camera even when the blend has no armature. A walk uses the limb bones on the single armature in the subject's posed blend. A mesh that is not already emission is given the capture clay, so a missing light does not render it black. The baseline is the goblin: one mesh, no equipment to hide. The female idle blend stays closed. A turnaround orbits. MotionBricks does not drive this armature. The rig probe reports the two riggers and writes no mesh. SkinTokens checkpoints on disk are `.ckpt` files. Do not rerun the node setup into the login prompt.

## Fit

A gray view is not a usable mesh. A real still is the view. One model family at a time. Order on an edit: the still, then proportion, then vision if that measure passes, then the chosen refiner, then the mesh check (`tools/depthdriver/depthdriver/mesh/glb.py`) and the proportion driver.
