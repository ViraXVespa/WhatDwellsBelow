# WDB Unified Art & Content Pipeline – Standing Task
id: unified-content-pipeline
owner: build
status: open
done-when: All deliverables are complete, the entire system works as described, and the existing.
door: content_pipeline

## Goal
Build a single, project-wide art and content authoring system that every asset type in WhatDwellsBelow flows through. Users must be able to create, edit, and implement every aspect of a subject (visuals + structured data + behavior hooks + audio references) directly through one pipeline. Final outputs obey the art bible (128×128 integer grid, nearest-neighbor, palette snapping, clean alpha) and become the single source of truth for the game via JSON/YAML export. The mobile ComfyUI interface already in the repo is updated to serve as the clean primary UI for the entire system.

Users can also start from loose external references (image upload, URL, or X/Twitter post) and be walked through the full review/adjustment flow until a usable in-game character is produced. The pipeline can use local LLMs (including vision models) to automatically tune generations toward the locked female character artstyle.

**This outline is a baseline recommendation only.** Sections may be expanded, split, merged, or restructured during implementation as real usage reveals better shapes. Improvements are expected on the fly rather than treated as scope changes. You have complete design control over this system until the task is closed.

The final system should be feature complete and user friendly when accessed via the web on a mobile or desktop browser. The workflow should be logical and easy to follow.

This system should also be able to track what files/assets still need to be updated for the game to be feature complete.

## Context & Constraints from Prior Discussion
This task is the culmination of an extended design discussion. The following context is required for a clean implementation and is **not** fully discoverable from the repo alone:

- **Target hardware**: The user’s local machine has 16 GB VRAM. All generation paths must stay inside this limit via staging, INT8/GGUF weights, and explicit model unloading.
- **Repo anchors** (read these first): the content pipeline door (`design/content-pipeline.md`, then one sibling). Ship frames stay 128×128, nearest-neighbor, clean alpha, 8 directions. `python tools/media.py pipeline` is the CLI. Pack and rekey stay for the strips already in the game. The studio job is `design/content-pipeline-ui.md` (vanilla page on :8189, ComfyUI on :8188).
- **Models**: one family at a time on 16 GB. The list is under Visual Generation Stack and in `design/content-pipeline-mesh.md`.
- **Green-field game systems**: Many features the pipeline must support do not yet exist (full character customization/paperdoll, Enemy Log, multiple biomes, Vylenheim city buildings, conditional dialog, weapon skills, etc.). Gear/inventory and basic enemy systems do exist. “Reconfigure the game” includes making data-driven paths live.
- **Mannequin vs equipped-first rationale**:
  - Characters use a clean mannequin as the locked source of truth for modularity (paperdoll, 8-dir, animation, 3D). Equipped default-loadout is reference only.
  - Enemies use the fully equipped look as primary source. Enemy weapons stay hardcoded to that design.
  - New body/gender types are added by locking a new mannequin front+side pair.
- **Prompt philosophy**: Character-specific details + reusable operational/“skill-like” prompts. Shared prompt updates warn rather than silently invalidate.
- **Dirty-flag philosophy**: Never silently invalidate work. Immediate propagation on Local save. Flag re-shown on next regen attempt then cleared.
- **Preview expectation**: Heavy pack-to-worktree + in-game capture should reuse existing tooling (`shots.py`, `release.py`, etc.) where possible.
- **Export format**: JSON/YAML chosen for readability and pipeline ownership.
- **Artstyle target**: The current locked female character art is the style reference. The pipeline must be able to drive automatic tuning loops (via local LLMs + vision) so generations converge on that style with minimal manual prompt work.
- **Companion work**: An open-code-skills task is establishing Qwen3-VL as default eyes plus programmatic Ollama tool wrappers. This pipeline uses that same weight inside ComfyUI (`review.json`). It does not call those Ollama wrappers. Open-code-skills may still use Ollama. One Comfy weight family at a time.

## First-Slice Decisions & Explicit Deferrals
These close the gaps identified by a fresh-session review of the prior draft:

1. **Model & VRAM**: Treat listed models as starting recommendations. First slice includes a verification pass (load at INT8/GGUF, measure peak VRAM on 16 GB card, confirm native nodes, document staging/unload order). Substitute and note if any fail the budget. No heavy orchestration before this pass. Include Qwen3-VL in the verification set.
2. **Mobile UI**: Stay with existing vanilla HTML/JS/CSS + Python proxy. Add lightweight state (client-side or JSON-file-backed via Python). No framework in first slice.
3. **WIP store**: Versioned JSON files under a new `pipeline/` (or `data/pipeline/`) directory. One file per subject + index. Dirty flags live in the subject record. Git is history.
4. **Condition system**: Pipeline emits simple explicit JSON rule lists (action, scenario, plain-language condition, target). Thin Godot importer turns them into AnimationTree conditions/parameters or dialog checks. JSON is the stable contract.
5. **Paperdoll contract**: Pipeline emits per body type / piece: slot, relative offset (x, y), layering order, optional scale/rotation. Game only consumes the numbers. Placeholder offsets acceptable in first slice; schema required.
6. **Section fields**: Enemy Items, biome layout and dungeon rooms, building interior, VFX attach points, and the resource Gather node are filled in the studio from the game's data. Export still writes them under `sections` until the contract maps them.
7. **Export hand-off**: Produce intermediates (or call functions) that current `media.py` key/fit/palette path expects, then invoke existing pack/rekey entry points. Prefer calling existing code.
8. **Heavy preview**: First slice wires existing `shots.py` / `release.py` (or closest) into one “Preview in game” action (temp worktree, pack current set, launch, capture). If messy, ship stills + spritesheet preview first and document the gap; do not block.
9. **Schemas**: First versioned JSON schemas (minimal but explicit) for every subject type, living next to the WIP store. These are the Godot importer contract.
10. **Green-field boundary**: First slice delivers JSON loading, basic paperdoll composition from offsets, condition-driven AnimationTree (or equivalent), and data-driven enemy/item/biome records. Full screens (Enemy Log UI, complete dialog UI, Vylenheim placement logic, etc.) may be stubbed. Success = data-driven and visually correct, old hardcodes no longer required for pipeline assets.
11. **Loose-reference verification**: Successfully ingesting the X post https://x.com/TheKingOfStank/status/2122638614454575113 (or its direct image) and walking it through the full Character flow to a packed, in-game-usable result is part of the done-when criteria.
12. **Style auto-tune**: Include a local-LLM-driven tuning loop that can compare generations against the locked female character artstyle (via Qwen3-VL or equivalent) and iteratively adjust prompts/operational parameters. This loop must be invocable automatically so Grok Build sessions are not required for routine style matching.

## Core Principles
- One pipeline, many subject types and templates
- Staged, 16 GB VRAM-friendly (prefer INT8 / GGUF / sequential unloading)
- Visual generation + structured data + audio references live together
- Templates own default settings and workflow routing
- Everything editable later through the same system
- Immediate dirty-flag propagation and dependency awareness
- Local WIP saves (full working-set snapshots + autosave) vs Export saves (commit to game)
- Full preview path always available (stills, spritesheets, approval queue, and pack-to-worktree + in-game capture). Reuse existing repo tooling.
- Reuse existing repo tools (pack/rekey, media.py, etc.) wherever possible
- Graceful failure reporting (with expandable debug details) and abort handling
- Modular navigation: home “What do you want to work on?” picker; hold-tap/right-click any linked object → “Edit this …” jumps directly into the correct scoped view
- Loose external references are first-class entry points
- Local vision + LLM loops can drive style convergence without constant human micro-management

## Autosave, Save Modes & Review
- Autosave triggers whenever something is generated or changed **and** focus moves elsewhere.
- Local save: full working-set snapshot (current subject + all linked dirty items). Pipeline-only; never touches the game.
- Export save: commits selected changes to the game as the new source of truth.
- Standardized Review step appears at the end of **every** section on save.
- “Potentially dirty” flags are stored and re-displayed (then cleared) the next time the user attempts to regenerate that specific asset.

## Subject Types
Character, NPC, Enemy, Sub-boss, Boss, Equipment, Item, Projectile, Decoration, Resource, UI, Biome, Building, VFX.

### Shared Patterns Across All Subjects
- Selection (create new or template from existing) → Details (name required gate) → domain sections → standardized Review on save → Export (Select / Review / Run).
- Export Select lists every area edited since last export and lets the user pick subsets.
- Bidirectional links everywhere.
- Operational prompts in three layers (Global → Subject-type → Step-specific). All editable in-pipeline. Broad changes show impact warnings.
- Additional prompt layering (especially Characters): character-specific details slot + reusable operational/skill prompt. Per-step override allowed; generic prompt change flags warning (not hard regen).
- Dependency / dirty flagging propagates immediately on Local save.
- Front + side approval lock + programmatic proportion checks where multi-view is used.
- All models configurable/swappable.
- Style-reference images (especially the locked female character set) can be attached to any generation step for conditioning or auto-tune comparison.

## Visual Generation Stack (16 GB staged)
- Stills: Qwen Image 2.1 int8. A reference image can condition the still.
- Body: Hunyuan3D 2.1 from one passing front still. The shape graph is image-only.
- Text edit: `pipeline edit ID --text --refiner hi3d|direct3d` draws the change in a Qwen still of the whole body, then the chosen refiner builds a new glb from that still and a copy of the kept mesh. The default refiner is Hi3D v1.0 INT8. Direct3D-V3 is stage 1536 only. The kept body file stays. Neither refiner reads the prompt. Neither will invent detail the still does not show. Weight paths and the stand-in peaks are in `design/content-pipeline-mesh.md`.
- Pixal3D and TRELLIS.2 are on disk. They rebuild from images and copy the plate.
- Motion: one image-to-video clip per action. The user picks frames from that clip. Those frames are the MotionBricks keyframes. MotionBricks SOMA FP16 is on disk and is not wired. A Blender pass renders the directions. The clip is not the shipped sprite. Flat effects stay a separate frames step. Notes that match this path are in [sprite-forge-notes](../refs/unified-content-pipeline/sprite-forge-notes.md).
- Pixel finish is a post step. Ship frames stay 128. Sub-boss default base generation size 2×, Boss 4× (user-adjustable). Final pixel output remains 128×128.
- Vision: Qwen3-VL inside Comfy (`review.json`) checks the sent prompt, one check at a time. The CLIP is `qwen3vl_8b_int8_convrot.safetensors`, type `stable_diffusion`. Generate Text starts at `max_length` 16384. The node cap is 32768. A vision pass does not override proportion or the OpenCV match.
- Tune: `pipeline tune` reviews with that layout, restates a miss, and edits the measured still until the checklist passes or the turn limit. It does not redraw the still from the bible.

## Audio
- Placeholder SFX via Stable Audio 3 Small-SFX (native, light, swappable).
- Explicit “placeholder vs recorded” flags.

## Condition System (Animations & Dialog)
Plain-language rules → JSON rule lists → thin Godot importer → AnimationTree conditions/parameters (or dialog checks).  
- Action = shared behavior grouping  
- Scenario = conditional variant  
Examples: “when two-handed axe equipped”, “when health < 30%”, “when quest X complete”, “when player has item Y”.  
Same system for dialog. Non-technical UI.

## Subject Flow Baselines

### Character
Mannequin-first (clean T-pose front+side lock → full views → 3D).  
Sections: Base (Details, Body Shape, Model, Portrait), Customization (Traits with shared categories + relative placement, Defaults, Equipment), Animation (Direction, Picker with Actions+Scenarios, Specialization, Keyframes, Generation), Export.  
8-dir walk minimum. Paperdoll pre-computation in pipeline. Defaults from current art bibles.

#### Loose Reference Ingestion
Users can start from imperfect external references:
- Direct image upload
- Image URL
- X/Twitter post URL (extract attached media)

**Flow**:
1. User supplies the reference (upload, URL, or X post such as https://x.com/TheKingOfStank/status/2122638614454575113).
2. System extracts image(s) (and/or searches for relevant desciption/prompt text in the link) and runs a vision pass (Qwen3-VL) to produce a structural description, suggested mannequin adjustments, and visible traits.
3. User enters the normal Character flow with the reference pinned for side-by-side comparison.
4. Guided (skippable) steps: edit extracted description → generate conditioned front+side mannequin → proportion tweaks → feature extraction into traits → continue through Model, Customization, Animation, Export.
5. Original reference is stored in the subject record.
6. Auto-tune loop may be invoked at any generation step to pull results toward the locked female character artstyle.
7. Dirty-flag and Review behavior identical to standard generation.

Output is always a normal pipeline Character.

Note: This section is intended to be used as a robustness test of the pipeline after everything else has been implemented to test how cleanly the system works with a baseline goal of making a usable character from a vague reference. The supplied link is meant to be the reference to test with.

### NPC
Optional directional + walk (pre-skipped for stationary but reachable). Richer idles, speaking close-ups, facial expressions. Dialog editor with condition system. Loose-reference entry optional.

### Enemy
Equipped-first. Weapons hardcoded.  
Sections: Design, Configuration (Behavior, Stats), Animation (simpler Picker), Items (skeleton), Variants (Alternates, Diversity, Named), Export.  
Loose-reference entry supported.

### Sub-boss / Boss
Separate types. 2× / 4× default base size. Higher detail, states/transformations as described.

### Equipment
Skins, Skills (link to Character scenarios), Compatibility/offsets (Characters only), Stats, Animation Hooks. Enemies excluded.

### Item / Projectile / Decoration / Resource / UI / Biome / Building / VFX
As previously specified. Biome must support future extensibility (e.g. Sky City parallax + open boundaries). Building has first-class Dimensions & Layout. Several detailed subsections are intentional skeletons. Loose-reference ingestion available where it adds value (e.g. Item, Equipment, Decoration).

## Export & Godot Integration (in scope)
- JSON/YAML source of truth + versioned schemas.
- Selective export.
- First-slice consumption: loading, paperdoll from offsets, condition-driven animation, data-driven records. Full new screens may be stubbed.
- Reuse existing pack/rekey/`media.py` by producing expected intermediates or calling existing functions.
- Preview reuses `shots.py` / `release.py` where possible.

## Interface Requirements
Extend existing mobile UI (vanilla JS) into primary modular interface with:
- Home picker
- “Start from reference” action (upload / URL / X post) on Character and other relevant subjects
- Scoped views, “Edit this” jumps
- Always-available Preview
- Standardized Review
- Local vs Export distinction
- Dirty/regen filters
- One-click “Auto-tune to female artstyle” on generation steps

## Constraints
- 16 GB VRAM via staging
- 128×128 integer grid, nearest-neighbor, palette snap, clean alpha
- Prefer native ComfyUI nodes
- Baseline — improve on the fly
- First slice follows the explicit decisions above
- Only one Ollama model active at a time when using the local agent path (unload/reload discipline shared with open-code-skills). This pipeline does not call Ollama.

## Deliverables
- Verified model staging notes (including Qwen3-VL)
- Working workflows/orchestration for subject types (skeletons marked)
- Versioned JSON schemas + WIP store
- Updated mobile interface with loose-reference entry and auto-tune controls
- Godot data-consumption path (per first-slice boundary)
- Integration with existing pack/rekey tools
- Test examples of each subject type
- **Female walk proof, before the X post**: an 8-direction female walk generated by this pipeline and presented for review. Compare it with `assets/sprites/player/female/walk_DIRECTION_N.png`. The walk should read as the current in-game female, on model, and continuous instead of the choppy live frames. The modular voxel walk is not part of this pipeline.
- **Verified end-to-end, after the walk proof**: the X post https://x.com/TheKingOfStank/status/2122638614454575113 successfully ingested and walked through the full Character flow to a packed, game-usable result that has been auto-tuned toward the female character artstyle
- Documented deferrals
- Notes on overlap / hand-off with the open-code-skills Qwen3-VL work

## Session

The course plan is [plan](../refs/unified-content-pipeline/plan.md). There is no second session plan. Resume from this task, then the content_pipeline door and the job file for the work.

The live rules are `design/content-pipeline.md`, `design/content-pipeline-subjects.md`, `design/content-pipeline-mesh.md`, and `design/content-pipeline-ui.md`. A gitignored session log is a local pointer and is not required.

WIP is local until export. `data/pipeline/wip/` is gitignored, including subject JSON. Export (`data/pipeline/export/` plus the sheets it names) is what enters Git. Schemas and the tool code are the system and are committed.

Proof order: female 8-direction walk, presented for review, then a walking goblin, then a walking wisp, then the X-post character. Do not start a later proof before the earlier one has been presented. An enemy walk comes from one reference still plus its movement and behavior fields. Attack clips stay out.

## Live

The kept body, the closed prompts, and the edit-still ban are in `design/content-pipeline-mesh.md`. The female front head minimum on her subject record is 0.73. Do not refine or present `data/pipeline/wip/review/female-edit-head.png`. `female-hunyuan-body-edit.glb` does not exist. A regen writes a new file and leaves `female-hunyuan-body.glb` in place until the new one wins.

`studio --selftest` on GitHub Actions calls the API in process and does not bind a port or use a GPU. A dropped HTTP call retries, then records a result line. The studio returns HTTP 403 for female edit, body, and smooth. The CLI regen may run `pipeline body` and `pipeline smooth` on id `female`, and each writes a new file. The kept body stays 1915824 bytes. `female-hunyuan-body-next.glb` is 1956016 bytes (front head 1.15, thigh 0.48, calf 0.26). Neither file is a look approval. Four text prompts missed the front gates. A fitted plate measured thigh 0.47, Hunyuan from that plate measured thigh 0.56, and that mesh was not kept. Do not resend those prompts or mesh that plate again. A proportion miss states the measured number. While a gate fails, that source match is recorded and is not added to the prompt.

The composite is the nude body plus separate customization and equipment subjects, each tuned on its own, then loaded into one scene. `female-dressed.glb` is a fused shell and is not that composite. Do not present its half-mix. That side mix faced the opposite way from the bible's left cell. A side compare uses the camera that faces the same way as that cell. Overlap does not choose the camera. The camera name comes from the recorded facing axis. A plate is keyed from its corner color. A stand-in of three parented blocks is shot together, then each block alone, and restack at 0,0 matches those frames. That shot does not open the idle blend. Characters, props, tiles, and effects read one camera, one light, and one world scale. A HUD icon is front-on and does not use that camera. A feet check sends the feet and a thigh check sends the thighs. The full frame stays on disk. An OpenCV line or edge filter is saved on the subject as `review.filter`, and the next review of that subject uses it. The phone page does not grow sliders. The crown braid is part of the hair subject. There is no gold band. `female-idle.blend` stays unsaved. The walk draft under `data/pipeline/wip/review/female-walk/` is a stand-in render, not the proof. Do not present it. A model call asks Comfy which weight file is loaded, stops that weight only when the next layout needs a different file, and leaves it loaded. Review queues `review.json`. Ollama is not a pipeline runtime. Live sprites stay until a compare is accepted. Notes on this composite are in [gamefactory-notes](../refs/unified-content-pipeline/gamefactory-notes.md). Wider art and layout notes are in [pipeline-survey-notes](../refs/unified-content-pipeline/pipeline-survey-notes.md).

`pipeline reference`, `overlay`, `tile`, `wang`, `keyframes`, `frames` (`flatanim`), `sound`, and `preview` are wired. Reference copies a local picture and queues `review.json` for the description. Overlay queues `restack.json` (12 picture slots, source-over). A character still refuses a missing piece. Any other subject needs one picture. Tile queues `tile.json` (nearest scale, no wrap node). Wang packs a sheet and a preview, and a Godot TileSet when the layout asks. The mask table stays in Python. Keyframes copy extremes when a clip folder exists and otherwise write three procedural poses. Frames queue `frames.json` once per frame from one picture. There is no pixel-shift node. A missing picture fails. Sound queues `audio.json` and writes FLAC. That graph has not been run. Preview writes a contact sheet. MotionBricks and Godot are not called. 8-direction motion stays in Blender.

Each content type has `subject-<type>.json` and `subject-<type>-edit.json`. `pipeline still` and `pipeline icon` queue the still file. `pipeline variant` queues the edit file. `pipeline tune` starts from the still file when no workflow is given, so a full denoise redraws. `pipeline smooth` and `pipeline edit` still use the shared `qwen-still.json` and `qwen-edit.json`. The subject files are copies of those two and have not been run. Studio gaps name each subject file that still matches that shared graph. Prompts are edited in the studio. `flows.selftest` still expects the old paint, shift, and placeholder wav. Leave it. The selftest is rebuilt when the system is finished.

Every generate, tune, variant, and icon step has a default recipe on the Qwen Image 2.1 int8 graph. Non-character recipes use the `isolated`, `fill`, `plan`, or `place` checklist. Those checks are not the mannequin checks. No new still was generated.

Female equipment, trait categories, capture order, the rejected Pixal mesh, and the sheet stack are in `design/content-pipeline-subjects.md`. Customization subjects for eyes, brows, nose, mouth, and ears are linked both ways to `female`. Hoops are fields on the ears subject. Equipment subjects are the five clothes. Body sheets named on the character are bulk, breast size, hip width, head, neck, thigh, calf, waist, and shoulder. Skin tone stays a recolor of the body sheet.

The catalog is a full game. JSON files stay the source of truth and the web export (`wdb.export/1`), because the game reads those files. Subject links, section fields, and the export index are the associations. A tool that needs a catalog query rebuilds an index from those files. A SQLite file under `data/pipeline/wip/` is allowed as that index and is never read by the game.

Text RESULT lines stay scalars. Artifact lists are a Grok Bot gap in `design/refs/unified-content-pipeline/studio-bot-gaps.md`. `--json` already carries `stills`, `glbs`, `clips`, `sounds`, `review`, and `step`.

The course plan is [plan](../refs/unified-content-pipeline/plan.md). Steps 1-6 are done. `pipeline body --mesh` chooses `hunyuan` (default, one front picture, `hunyuan-body.json`), `hunyuan-mv`, `hunyuan-mv-turbo`, or `pixal`. The four-view layouts queue once. Hi3D and Direct3D stay refiners. `hi3d.json` and `direct3d.json` use the live socket types. Load3D opens on `3d/probe-sphere.obj`. The queue still replaces that mesh and writes the preview. Step 7 has not started. Pose prompt iteration stopped after the Klein redraw. Do not queue `pose.json` or `klein-pose.json` again unless asked. An enemy description still uses the live roster sprite as the creature and female bible cells as style only. `pipeline rig` probes and does not launch. Comfy has no auto-rig node. `pipeline i2v` writes a seed and a prompt and does not make a clip. Wan nodes are installed and no Wan weight is on disk. None of these were queued. `pipeline tune` edits the measured still: the VAE encodes that still as Picture 1, and the sampler latent is the blank canvas of that still's size. A proportion drift replaces the library sentence with this view's measured width and its reference. That check is `tools/pipeline-trials/tune_reference.py`. It is not part of `pipeline check`. A four-turn trial on the bible-referenced Qwen int8 front put turn 1 inside the front bands (head 0.76, thigh 0.49, calf 0.31) and the next edit left the front pose. The proportion sculpt tools stay. That trial is not the female. The report is `data/pipeline/wip/review/shape-proof-ref-qwen-int8-seq-front-tune/report.md`.

## Progress

Closed prompts, rejected meshes, and refiner peaks are in `design/content-pipeline-mesh.md`. Equipment, traits, and capture order are in `design/content-pipeline-subjects.md`. Current rules are in Live. A Progress line does not override Live. Older diary entries stay in git history.

- 2026-12-03: A pipeline model call asks Comfy which weight is loaded. Review queues `review.json`. The CLIP type is `stable_diffusion`. Ollama is not a pipeline runtime. Saved layouts are `qwen-still.json`, `qwen-edit.json`, `review.json`, `hunyuan-body.json`, `hi3d.json`, and `direct3d.json`. Hunyuan3D 2.1 takes one image. The body layout is still the front still.
- 2026-12-03: Hunyuan3D 2.0 multi-view and its turbo checkpoint are in the shared Comfy checkpoints folder. Pixal3D multiview was already there. The three compare layouts are saved. New checks go in `tools/pipeline-trials/` and stay out of `pipeline check` until the pipeline is finished.
- 2026-12-03: The back checklist and the back turnaround cell leave the chest hidden. `tools/pipeline-trials/bible_route.py` compares the five still models. Step 7 has not started.
- 2026-12-03: The one-shot mannequin run was stopped. The still path now edits the pixel bible cell into a T-pose and keeps the clothes. Output larger than the cell is snapped back to the 256 source grid and palette. Removals come after that pose, one subject at a time.
- 2026-12-03: The first side pose turned into a three-quarter because the prompt said both arms go out to the sides. The side prompt now keeps one shoulder in profile. Denoise stays at 1. The edit node returns an empty latent, and a lower denoise samples that empty latent instead of the source. The front pose is kept.
- 2026-12-03: `pose.json` is the neutral pose layout. The female bible is the baseline subject. Enemies use the same graph with their own cells. Other still models wait until the Qwen pose holds all four views.
- 2026-12-03: The side pose stayed in profile and still drew one arm. The source cell hides the far arm, and a negative of both shoulders tells the edit to leave that arm out. The side prompt now says to draw the hidden arm pointing back. The negative bans a missing arm and no longer bans both shoulders. Right and back wait on this left result.
- 2026-12-03: The left plate still has one foot forward and a slight turn. That pose is in the raw edit, before the color snap. The side prompt had told the edit to keep the silhouette and to put one foot behind the other. It now squares the hips and the chest and sets both feet together under the hips. The color snap stays.
- 2026-12-03: The next left plate still has no arm behind the torso. Its near hand is an index finger. The raw plate has no pixels on the far side of the torso. The word points became the gesture. The side edit now also sends a pose diagram as Picture 2. The diagram is not a character.
- 2026-12-03: The pose diagram made the near hand a mitten and still added no far arm. The locked plate's back edge matches the source. The side cell is now sent with a flat bar on the back, using colors already in the cell. The edit is told to finish that bar as the far arm.
- 2026-12-03: The side arms were aimed along the face. That is the miss. A side T-pose aims the arms toward the camera and away from it. The far arm staying behind the body is fine. The mitten was an added glove. The bar was not sent. The side prompt now asks for foreshortened arms and bare hands.
- 2026-12-03: The next left plate bent both arms in front of the coat. The hands are bare. The side prompt now locks the elbows straight at shoulder height, with the near hand facing the viewer. A bent arm is in the negative.
- 2026-12-03: The left plate still has one boot stepped ahead, in the raw edit. The side prompt now tells the edit to slide that boot back so the boots overlap, and that this move is not blocked by the keep line. The hands have to sit level with the shoulders, not on the coat.
- 2026-12-03: The combined side prompt left the right boot ahead. The foot span did not close. The hands rose to the scarf and the elbows stayed bent. The next edit changes only the feet, from the source cell, and does not move the arms.
- 2026-12-03: The other arm was lying on the chest. The side prompt now keeps that arm off the chest, the scarf, and the coat, and behind the body.
- 2026-12-03: The arm left the chest and a hand stayed on the scarf. That hand is banned in the same edit. The test is one edit from the bible cell to the T-pose. There is no feet pass and no hand pass.
- 2026-12-03: The one-edit plate put that one hand on the scarf, with the elbow bent and the right boot still ahead. The same edit now also sends a pose diagram. The hand in the diagram is at the shoulder, not on the scarf. Picture 1 is still the bible cell.
- 2026-12-03: That diagram edit left the hand on the scarf. The next test is one Klein edit from the same bible cell. The layout is `klein-pose.json`. It has one picture and no second pass. `pose.json` stays the Qwen baseline.
- 2026-12-03: The Klein edit redrew the left cell. The raw plate is a front view on a cyan field, with different clothes and a floating boot. It does not keep the source. Pose prompt iteration stops. The next pipeline takes one enemy still and makes a walking in-game character. Prompts are edited in the studio, not by another unattended edit.
- 2026-12-03: Every content type has `subject-<type>.json` and `subject-<type>-edit.json`. `tile.json`, `frames.json`, `restack.json`, and `audio.json` are saved. The verbs queue those files. None of them have been run. There is no wrap node and no pixel-shift node. Restack has 12 slots. Sound is FLAC. `flows.selftest` still expects the old paint and was left unchanged. The enemy mesh, rig, and image-to-video steps are next.
- 2026-12-03: The enemy description still, mesh choice, rig probe, and video seed are wired. The still uses the live roster sprite and female bible cells as style. `pipeline body` defaults to one front picture and can queue a four-view layout once. `pipeline rig` does not launch. Comfy has no auto-rig node. `pipeline i2v` stops before the clip. No Wan weight is on disk. None of these were run. `tools/pipeline-trials/enemy_path.py` checks that path and is not part of `pipeline check`.
- 2026-12-04: `hi3d.json` and `direct3d.json` use the live socket types. Load3D opens on `3d/probe-sphere.obj`. The queue still replaces that mesh and writes the preview. Studio gaps name the 30 subject files that still match the shared Qwen graph. `frames.json`, `restack.json`, `tile.json`, and `audio.json` already match the live link types and have not been run. Motion and Wang have no Comfy layout. The rig and the video seed stay partial. None of these were queued. `tools/pipeline-trials/graph_gaps.py` checks the sockets and the copy list and is not part of `pipeline check`.

## First Actions for a New Session
1. Read this task's Live section, then [plan](../refs/unified-content-pipeline/plan.md), then `design/content-pipeline.md` and the job file for the work.
2. The enemy still, mesh choice, rig probe, and video seed are wired. Do not queue a still, a mesh, a rigger, or a clip unless asked. `hi3d.json` and `direct3d.json` already use the live socket types, and Load3D opens on `3d/probe-sphere.obj`. Do not empty the Load3D preview. Subject files that still match the shared Qwen graph are named by `studio --gaps`. `frames.json`, `restack.json`, `tile.json`, and `audio.json` match the live link types and have not been run. Do not mark the ten partial setups ready, and do not invent a rig graph or a Wan graph. Step 7 sculpt stays where it is. The female four-plate body call still uploads one front still. Do not rerun the 2026-12-01 tune trial as a body, and do not refine the female edit still.
3. Update this Live section and Progress when a fact lands.

## Next Steps (User Only)
python tools/slice.py open content_pipeline --task unified-content-pipeline

## UI gaps for Build
Generated by `python tools/media.py studio --gaps` from `tools/lib/media/studio/registry.py`. Unfinished setups and seams: [studio-build-gaps](../refs/unified-content-pipeline/studio-build-gaps.md). In real mode each gap answers 501 `not_wired=<seam>` and the page says "not set up yet"; simulate fakes it.

- Actions not wired (0).
- Default recipes to write: 0 type/step pairs.
- Model setups to build or finish (10): `qwen-still`, `qwen-edit`, `motion-8dir`, `frames-2d`, `overlay-fit`, `tile-seamless`, `wang-tiles`, `stable-audio`, `auto-rig`, `i2v-seed`.
- Seams: `wang-game`, `vfx-attach`.
- Subject workflows still copied from the shared Qwen graph (30). Names are in studio-build-gaps.
