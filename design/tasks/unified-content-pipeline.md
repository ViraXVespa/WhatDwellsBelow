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
- **Repo anchors** (read these first):
  - The content pipeline door (`design/content-pipeline.md`, then one sibling). Ship frames stay 128×128, nearest-neighbor, clean alpha, 8 directions.
  - `python tools/media.py pipeline` is the CLI. Pack and rekey stay for the strips already in the game. Do not use them for new art.
  - The mobile UI (`tools/lib/media/mobile_ui/` + `tools/lib/media/mobile_ui_server.py`, served on :8189, proxies ComfyUI on :8188). The pipeline studio job is `design/content-pipeline-ui.md`.
- **Models on this PC** (16 GB, one family at a time):
  - Qwen Image 2.1 int8 writes stills. Qwen3-VL (`qwen3-vl:8b`) checks the prompt that was sent, one check at a time.
  - Hunyuan3D 2.1 builds the body from a passing text-only front still. The shape graph is image-only.
  - Pixal3D int8, Pixal3D multiview int8, and TRELLIS.2 int8 (plus both VAEs) are on disk. They copy the plate.
  - A text edit is a Qwen still plus a refiner on a copy of the kept mesh. `--refiner hi3d` is the default (Hi3D v1.0 INT8, DINOv2 Large and CLIP ViT-L/14). `--refiner direct3d` is Direct3D-V3 stage 1536 (DINOv3 ViT-H+). Neither reads the prompt. Neither will invent detail the still does not show.
  - MotionBricks SOMA FP16 is on disk and is not wired. Stable Audio was measured and is not the character path.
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
- **Companion work**: An open-code-skills task is establishing Qwen3-VL as default eyes plus programmatic Ollama tool wrappers. This pipeline should consume that vision capability (and the same unload/reload discipline) rather than reinventing it. If the skills task has not landed, implement the minimal Qwen3-VL vision calls needed here and note the overlap.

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
- Text edit: `pipeline edit ID --text --refiner hi3d|direct3d` draws the change in a Qwen still of the whole body, then the chosen refiner builds a new glb from that still and a copy of the kept mesh. The default refiner is Hi3D v1.0 INT8. Direct3D-V3 is stage 1536 only. The kept body file stays. Neither refiner reads the prompt. Neither will invent detail the still does not show. Hi3D encoders are public DINOv2 Large and CLIP ViT-L/14. Direct3D's encoder is DINOv3 ViT-H+. Generated meshes can ship. The weights stay on this machine.
- Direct3D-V3 INT8 shape weights for stage 1536 are on disk (1403608874 bytes). Its DINOv3 ViT-H+ encoder is on disk (`image_encoder/model.safetensors`, 3362432800 bytes). A stand-in sphere at the 150000 token cap finished 8 steps. The card peak was 12233 MiB. The sphere was not kept.
- Pixal3D and TRELLIS.2 are on disk. They rebuild from images and copy the plate.
- Motion: one image-to-video clip per action. The user picks frames from that clip. Those frames are the MotionBricks keyframes. MotionBricks SOMA FP16 is on disk and is not wired. A Blender pass renders the directions. The clip is not the shipped sprite. Flat effects stay a separate frames step. Notes that match this path are in [sprite-forge-notes](../refs/unified-content-pipeline/sprite-forge-notes.md).
- Pixel finish is a post step. Ship frames stay 128. Sub-boss default base generation size 2×, Boss 4× (user-adjustable). Final pixel output remains 128×128.
- Vision: Qwen3-VL (`qwen3-vl:8b`) checks the sent prompt, one check at a time. The review context is 65536. The reply cap is 16384. A vision pass does not override proportion or the OpenCV match.
- Tune: `pipeline tune` reviews with Qwen3-VL, restates a miss, and regenerates until the checklist passes or the turn limit.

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
- Only one Ollama model active at a time when using the local agent path (unload/reload discipline shared with open-code-skills)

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

Approved plan: the session `plan.md` for this Build session. Resume from this task, then the content_pipeline door and the job file for the work.

The live rules are `design/content-pipeline.md`, `design/content-pipeline-subjects.md`, `design/content-pipeline-mesh.md`, and `design/content-pipeline-ui.md`. A gitignored session log is a local pointer and is not required.

WIP is local until export. `data/pipeline/wip/` is gitignored, including subject JSON. Export (`data/pipeline/export/` plus the sheets it names) is what enters Git. Schemas and the tool code are the system and are committed.

Proof order: female 8-direction walk, presented for review, then a walking goblin, then a walking wisp, then the X-post character. Do not start a later proof before the earlier one has been presented. An enemy walk comes from one reference still plus its movement and behavior fields. Attack clips stay out.

## Live

The kept body is `data/pipeline/wip/gen/female-hunyuan-body.glb` (prompt `bb26c107`, 52936 verts, 1915824 bytes). It is the first compare candidate. A regen writes a new file and leaves this one in place until the new one wins. The female front head minimum on her subject record is 0.73. The edit still `data/pipeline/wip/review/female-edit-head.png` is in that band and its checklist failed, including separated fingers. Do not queue a mesh refine on it. Do not present it. Do not use it as a regen source. `female-hunyuan-body-edit.glb` does not exist.

The studio on port 8189 has the bookkeeping seams. The idle overlays were measured with the OpenCV shape grade. Two text-edit still attempts missed the front head minimum and the front thigh band. Hi3D was not run on those stills. `pipeline edit` may run again on id `female` after the prompt changes. It writes a new glb and leaves `female-hunyuan-body.glb` in place. The named on-model regen may run `pipeline body` and `pipeline smooth` on id `female`. It writes a new file and leaves this body in place until the new one wins. The studio still returns HTTP 403 for female edit, body, and smooth. That regen keeps tuning until the views match the source stills, tighter than the 0.85 shoulder and thigh gates, with smaller vision asks plus the OpenCV measure. An axis the source plate itself misses on the proportion gates is not copied. While a proportion gate fails, that source match is recorded and not added to the prompt. A proportion miss states the measured number and asks for a little change. A listed head minimum removes a giant-head ban from that run's negative, and a listed thigh minimum removes a fashion-figure ban. Four text prompts missed those front gates on the int8 still model. The front plate's thigh band can be scaled in pixels toward the listed ratio. That fitted plate measured front head 1.16, thigh 0.47, calf 0.18. Hunyuan from it measured front thigh 0.56 and was not kept. Scaling that mesh's front thigh band wrote `female-hunyuan-body-next.glb` with front head 1.15, thigh 0.48, calf 0.26, and the side gates still passing. The kept file is still 1915824 bytes. Neither file is a look approval. A fused file, `female-dressed.glb`, was written and is not the composite. Equipment and customization are separate subjects, each tuned on its own, then loaded with the nude body. The crown braid is part of the hair subject. There is no gold band. The arms are lowered. The kept body and `female-hunyuan-body-next.glb` stay. `female-idle.blend` stays. The dressed blend is `female-dressed.blend`. A half-mix of the front, the side, and the back against the bible cells is under `data/pipeline/wip/review/female-dressed/`. The hair is still a cap and a tail, and the coat is still the body shell, so the side silhouette is short of the bible. That mix is not a look approval. A Comfy weight stays loaded until a run asks for a different weight file. Do not queue a refine on `female-edit-head.png` or on a still that missed the measure. Live sprites stay until a compare is accepted.

`pipeline reference`, `overlay`, `tile`, `wang`, `keyframes`, `frames` (`flatanim`), `sound`, and `preview` are wired. Reference copies a local picture and records that vision was not run. Overlay restacks a character's captured piece sheets. Any other subject still gets four facing marks. Tile paints a seamless tile. Wang packs a sheet and a preview, and a Godot TileSet when the layout asks. Keyframes copy extremes when a clip folder exists and otherwise write three procedural poses. Frames shift one key picture into a strip. Sound writes a placeholder wav. Preview writes a contact sheet. Qwen, Stable Audio, MotionBricks, and Godot are not called by these commands.

Every generate, tune, variant, and icon step has a default recipe on the Qwen Image 2.1 int8 graph. Non-character recipes use the `isolated`, `fill`, `plan`, or `place` checklist. Those checks are not the mannequin checks. No new still was generated.

Female default equipment is on the local subject: `female-hair`, `female-neckband`, `female-coat`, `female-pants`, and `female-boots`, each linked with wears. The outfit is hair with a crown braid, a short green neckband with no tail, a maroon coat, dark pants, and brown boots. The braid is hair. There is no gold band. There is no start weapon. Paperdoll x, y, and scale are unset. The trait categories that are on are eyes, brows, nose, mouth, ears, hair, bulk, and skin tone. Eyes and bulk each have one empty slot. Bulk is another body sheet, not a scale. Skin tone is a recolor of the body sheet. The default capture order is body, pants, boots, coat, neckband, eyes, brows, nose, mouth, ears, hair. Gold hoops are not a clothes record. The Pixal mesh `data/pipeline/wip/gen/female-pixal-4view-tex_00001_.glb` is rejected as the clothed look: the front face and chest are melted, and the side face is cut open. Do not refine it. Do not pose it as the root. Clothed captures are one transparent layer per piece on the shared 128 frame grid, same camera and pose, stacked in z order the way the Universal LPC generator stacks sheets. Body thickness is a body variant. Eye shape is its own sheet. Customization chooses which sheets stack. LPC art and its 64px four-direction sheet are not imported. The kept body file stays the root until a new one wins. Character capture animates the full stack, then shoots one piece at a time on those same frames. `pipeline overlay` for a character pastes those sheets at 0,0 in capture order and fails when a piece is missing. The fused Pixal mesh is refused as a layer source. The check draws parented stand-ins named body, eyes, and coat. It does not launch Blender. Blender can hide every mesh except one named piece when a later capture asks.

The catalog is a full game. JSON files stay the source of truth and the web export (`wdb.export/1`), because the game reads those files. Subject links, section fields, and the export index are the associations. A tool that needs a catalog query rebuilds an index from those files. A SQLite file under `data/pipeline/wip/` is allowed as that index and is never read by the game.

Text RESULT lines stay scalars. Artifact lists are a Grok Bot gap in `design/refs/unified-content-pipeline/studio-bot-gaps.md`. `--json` already carries `stills`, `glbs`, `clips`, `sounds`, `review`, and `step`.

## Progress

- 2026-11-25: Plan approved. Weights are linked and visible to the headless ComfyUI on `127.0.0.1:8188` (local `comfy-mcp`). `python tools/media.py pipeline` is the store CLI. Measure pass is in `design/content-pipeline-subjects.md`. A Qwen front still of the locked woman is at `data/pipeline/wip/gen/female-front_00001_.png`. Four keyed bible views produced an equipped Pixal3D body (`female-pixal-4view-tex_00001_.glb`). That mesh is the default loadout reference. The character root is a clean mannequin; hair, neckband, armor, and boots stay modular pieces. The neckband has no tail. The locked mannequin front is the blank `data/pipeline/wip/gen/female-mannequin-front.png` (prompt `43a41238`): eyes may stay, and eyebrows, the nose, and the mouth are later pieces. Block feet fail. `pipeline tune` is the turn-limited review and regenerate loop. Both side tunes passed on turn 1. The four-view featureless rebuild (`918e696e`) has an empty neck band and is not the root. Front and back alone connect into one pillar. Widening only the side necks (`004e9412`) opened a larger gap. A 64-grid pass (`ffec9ef8`) still had an empty neck. A speck above the front head had shortened that plate. `pipeline frame` now keeps the largest mass, and `pipeline mesh` fails a coarse glb with an empty height band. The aligned 32-grid mesh (`a89468e1`) passes that check. It is not a look approval. Shape and texture on those plates finished as prompt `1e889747`. The shape is a standing figure. It is not the walk proof. The painted mannequin mesh failed feet and is not the root. The 32-grid structure path is paused. Four-view Hunyuan surface net (`07176358`) is a fragment cloud and is not the root. `pipeline mesh` fails a fragmented mesh. `pipeline body` builds a Hunyuan3D surface-net mesh from the locked front plate. Prompt `ef7de895` is rejected for those notes. Ears are a later piece. `pipeline smooth` passed a smooth still on turn 2 and built prompt `75f81c41`. That mesh is rejected for the bind pose: the upper arms are bent, the thighs and the feet are together, the abdomen is thick, and the hourglass is missing. The bind pose for every character and enemy is a shared T-pose. Idle is a later animation, not the rest pose. `pipeline smooth` tunes four T-pose bible stills and builds the body from the front only. Prompt `c5f67d50` kept the T-pose and was rejected for scale: the head was too large, and the thighs and calves were too thick. `pipeline proportion` is the size gate. Front and back share head/ribcage 0.75 to 1.20, thigh 0.50, calf 0.32. A lower-head lobe fails as ears. A vision pass does not override it. Prompt `bb26c107` passed that gate and replaced the body (`female-hunyuan-body.glb`, 52936 verts, one piece). It is not a look approval and it is not the walk. Her left side still pointed an arm forward and is not the side lock. Pixel-art stays a post step. The live rules are the content_pipeline job files.
- 2026-11-26: Proportion and the T-pose prompt no longer assume the female body. A subject lists its own measures. Head, thigh, calf, and ears are body measures. Aspect is a general one. Breasts and the hourglass are optional vision checks the subject opts into. The female shape, bands, and checks live on the local female subject until export. The kept mesh was not rebuilt for this.
- 2026-11-26: Qwen3-VL checks the prompt that was sent. Positive sentences must be visible. Comma-separated negative tags must be absent. The asks go out four at a time, then a miss goes back through `pipeline tune`. The clauses are that prompt, so a building does not inherit a body checklist. The kept mesh was not rebuilt for this.
- 2026-11-26: The Bible, I2V, pack, review, and attack-keyframe docs are removed. New art is this pipeline. TRELLIS.2 and both Pixal3D int8 weights were already on disk. A text change is a Qwen still plus a Hi3D v1.0 refine of the kept mesh. Programmatic digits are not the method. The modular voxel walk task and its WIP folder are deleted. The kept body file is not overwritten. Direct3D-V3 shape weights are on disk, and its DINOv3 encoder access is awaiting author review.
- 2026-11-26: `pipeline edit ID --text` is the text-edit command. It writes one Qwen whole-body still, then Hi3D v1.0 refines a copy of the kept mesh into `{id}-hunyuan-body-edit.glb`. The kept body file stays. A failed mesh stays in the review report.
- 2026-11-26: Qwen3-VL review calls use context 8192. One review image and a four-check batch fit in that window. The ask is the checks.
- 2026-11-26: Qwen3-VL review calls use context 65536 and a reply cap of 16384. That uses part of the free VRAM and the model stays on the GPU. A short reply is asked again for the check ids it left out.
- 2026-11-26: The closest female edit still measured front head 0.74, 103 px on a 140 px chest. Later seeds of the same head line measured 0.64 to 0.71. A stronger head line measured 0.70 and failed the thigh maximum.
- 2026-11-26: The female front head minimum is 0.73. The 0.74 still is in band. Its checklist failed the separated-fingers sentence, the head-width sentence, and four other lines. Hi3D has not run. The kept body file stays unchanged.
- 2026-11-27: A back still uses the measures listed for the back view. A later-piece sentence is not a visibility check. A review JSON object in the think trace is parsed when the content has none. The female edit still was not regenerated. The kept body file stays.
- 2026-11-27: The live rules from the session log are in the content_pipeline job files. The open implementation is the pipeline studio (`design/content-pipeline-ui.md`). Weights, the WIP store, Qwen stills, Hunyuan body, the text-edit command, and Qwen3-VL review and tune are in the tool. MotionBricks is on disk and the pipeline does not call it. Capture, pixel finish, the Godot sheet, and the other subject shells are still open. The export index lists no subjects. The finger still stays in review.
- 2026-11-30: The DINOv3 ViT-H+ encoder is on disk (3362432800 bytes). Direct3D-V3 and Hi3D both stay text-edit refiners. The stage-1536 peak is not measured, and `pipeline edit` still runs Hi3D. Bookkeeping is in: `pipeline clear`, export `--bypass-hard`, `pipeline cancel` via `stop_comfyui` (no pid kill), the shared model lock, `pipeline step`, adjusted step settings on the CLI, `pipeline review-latest`, `--json` payloads for list, show, status, and coverage, and export copies packed stats, dialog, audio, rules, paperdoll, frames, and sheets when the value has the right type. `pipeline check` and `studio --selftest` passed. Female edit, body, and smooth were not run. The kept body file was not replaced.
- 2026-11-30: `pipeline edit --refiner hi3d|direct3d` chooses the mesh refiner. Hi3D stays the default. Direct3D-V3 runs stage 1536 only. A stand-in sphere, not a character, finished that stage at a card peak of 12233 MiB. The failed finger still was not refined. Female edit, body, and smooth were not run. The kept body file was not replaced.
- 2026-11-30: The store stays JSON for a full game. A rebuilt index, including a SQLite file under WIP, is a tool index and is not a game database. Text RESULT artifact lists are Bot's gap. Agent Sprite Forge was reviewed for the pixel finish and the measured gates. Its cloud routes and SpriteFrames export are not this pipeline. One image-to-video clip per action stays the reference for MotionBricks keyframes. The clip is not the shipped sprite. Matches from Agent Sprite Forge are in [sprite-forge-notes](../refs/unified-content-pipeline/sprite-forge-notes.md). `pipeline still`, `pixel`, `sheet`, and `compare` are the still factory. Character recipes are on disk. Female edit, body, and smooth stay unrun.
- 2026-11-30: `compare` traces the keyed pixel edge on the overlay only: source frame #FF0000, render #00FF00, and #FFFF00 where both edges land. The side-by-side is unmarked. The eight idle overlays were rebuilt with that outline. `grade` asks Qwen3-VL for stance, silhouette, proportion, parts, and facing, each 0 to 4. Proportion or silhouette at 2 or below marks a rebuild and does not write a mesh. The kept body file was not replaced.
- 2026-11-30: `grade ID --ref SPRITE --render CLAY` measures the keyed alpha with OpenCV. It flags narrow shoulders, a head that is large for those shoulders, thin thighs, a wider leg gap, and a side lean toward the nose. A torso line is reported beside that lean. A miss is a report and does not write a mesh. The command does not call Qwen3-VL. All eight idle facings missed on shoulders and thighs. The front and the back also missed on the leg gap. The sides, the diagonals, and the back missed on the head. The sides and the diagonals missed on forward lean. The front skull is narrower than the hair, so that facing is not a head miss. The kept body file was not replaced.
- 2026-11-30: A stand-in sphere finished the Hi3D refine chain 512, then 1024, then 1536. The card peak was 11267 MiB. The decoded mesh had 6775734 vertices and was deleted. It is not a character. Direct3D-V3 stage 1536 remains measured at 12233 MiB. Both refiners fit this card. The kept body file was not replaced.
- 2026-11-30: The first spec edit was killed during its vision pass. Its three stills measured front head 0.63, 0.67, and 0.59, and the thighs got thinner. The local shape no longer asks for shoulders wider than the ribcage. The front thigh minimum on that subject is 0.44. A proportion miss now skips the vision pass. A second edit, two corrections, measured head 0.64, 0.68, and 0.63 and thigh 0.42, 0.37, and 0.38. Hi3D did not run. `female-hunyuan-body-edit.glb` does not exist. `pipeline animate female --clip walk` wrote an 8-direction, 8-frame draft under `data/pipeline/wip/review/female-walk/` from a copy of the stand-in blend and did not save that blend. Opposite phases match from the side because the mannequin is symmetric, and the front frames mirror. MotionBricks did not drive it. Image-to-video was not used. Stance `neutral` copies the front camera onto every facing. A non-walk clip renders without the female armature. A walk still needs those bones. `pipeline rig` finds Make-It-Animatable weights and SkinTokens `.ckpt` files and does not write a mesh. Mixamo bones stay gated. The SkinTokens runtime is not installed. The kept body file was not replaced. Live sprites were not touched.
- 2026-11-30: `pipeline reference`, `overlay`, `tile`, `wang`, `keyframes`, `frames` (`flatanim`), `sound`, and `preview` write files. Reference copies a local picture and records that vision was not run. Overlay paints four facing canvases. Tile paints a seamless tile. Wang packs a sheet and a preview, and a Godot TileSet when the layout asks. Keyframes copy extremes when a clip folder exists and otherwise write three procedural poses. Frames shift one key picture into a strip. Sound writes a placeholder wav. Preview writes a contact sheet. Qwen, Stable Audio, MotionBricks, and Godot are not called. The kept body file was not replaced. Live sprites were not touched.
- 2026-11-30: Every generate, tune, variant, and icon step has a default recipe under `data/pipeline/prompts/recipes`. Non-character recipes use `isolated`, `fill`, `plan`, or `place`. Those checklists are not the mannequin checks. No new still was generated. The kept body file was not replaced. Live sprites were not touched.
- 2026-11-30: The female default loadout is five local equipment subjects linked with wears: hair, neckband, coat, pants, and boots. The gold band is part of the hair piece. There is no start weapon, and paperdoll offsets are empty. The clothed picture is the existing Pixal mesh `female-pixal-4view-tex_00001_.glb`, one fused piece, not posed as the root. It faces +Y, so the face is the yaw-0 plate. Opaque boxes were scaled to the bible height and centered. Front IoU is 0.925, back 0.935, right 0.921, and left 0.910. The shape grade is clear on all four. Front shoulders are 1.035, thighs 1.080, and head delta +0.013. A clear grade means the mesh is not narrower than the still and the head is not large for the shoulders. Hair on the mesh is one mass. The gold hoops stay on the bible and are not their own piece. Overlays are under `data/pipeline/wip/review/female-equipped/`. The kept body file was not replaced. Live sprites were not touched.
- 2026-11-30: That equipped compare is rejected. The front face and chest are melted, and the side face is cut open. The opaque-box grade does not see either failure. Do not refine `female-pixal-4view-tex_00001_.glb`. Clothed captures are one transparent layer per piece on the shared 128 frame grid, same camera, pose, and origin, stacked in z order. The layout matches the Universal LPC generator (`sheet_definitions`: a `zPos` per layer, and a separate sheet per body type such as female, muscular, and pregnant). Body thickness is a new body sheet, and garments that follow that outline are rendered again. Eye shape is its own sheet. Customization chooses the stack. LPC art, the 64px frame, and the four-direction sheet are not imported. The kept body file was not replaced. Live sprites were not touched.
- 2026-11-30: `pipeline overlay` on a character pastes captured piece sheets at 0,0 in capture order. A missing piece fails. Other subjects still get four facing marks. The check draws parented stand-ins named body, eyes, and coat, animates them together, captures them apart, and matches the restack to the combined frames. A name that is both female and pixal is refused. `pipeline animate --piece` hides every mesh except that name. The check does not launch Blender. The kept body file was not replaced. Live sprites were not touched.
- 2026-11-30: The female subject now has the trait categories eyes, brows, nose, mouth, ears, hair, bulk, and skin tone turned on. Eyes and bulk each keep an empty slot. Bulk is another body sheet. Skin tone is a recolor of the body sheet. The default preset names the five clothes records plus those defaults. The capture order is body, pants, boots, coat, neckband, eyes, brows, nose, mouth, ears, hair. Gold hoops are not a clothes record. Paperdoll offsets stay empty. No glb was written. The kept body file was not replaced. Live sprites were not touched.
- 2026-12-01: `dress` lowers the arms of a body mesh and writes pants, boots, coat, neckband, eyes, brows, nose, mouth, ears, and hair as named meshes in a new glb. Hoops are on the ears. The gold band is on the hair. The source file stays. On `female-hunyuan-body-next.glb` that file is `female-dressed.glb`. The half-mix against the bible cells is front 0.799, back 0.780, side 0.649, and the portrait 0.888. The hair is a cap and a tail, and the coat is the body shell, so the side is short of the bible. That mix is not a look approval. The kept body file was not replaced. `female-idle.blend` was not written. Live sprites were not touched.
- 2026-12-01: That fused glb is not the composite, and the crown line is a braid, not a gold band. Equipment subjects stay `female-hair`, `female-neckband`, `female-coat`, `female-pants`, and `female-boots`. Customization pieces are their own subjects, tuned apart from the nude body, then loaded into one scene. The kept body file was not replaced. Live sprites were not touched.

## First Actions for a New Session
1. Read this task's Live section, then `design/content-pipeline.md` and the job file for the work.
2. The open implementation is the pipeline studio. Do not rerun a finished phase, and do not refine the female edit still.
3. Update this Live section and Progress when a fact lands.

## Next Steps (User Only)
python tools/slice.py open content_pipeline --task unified-content-pipeline

## UI gaps for Build
Generated by `python tools/media.py studio --gaps` from `tools/lib/media/studio/registry.py`. The full list per type, step and action, with commands, inputs, outputs and setups: [studio-build-gaps](../refs/unified-content-pipeline/studio-build-gaps.md). In real mode each gap answers 501 `not_wired=<seam>` and the page says "not set up yet"; simulate fakes it.

- Actions not wired (0).
- Default recipes to write: 0 type/step pairs.
- Model setups to build or finish (8):
  - `qwen-still` Picture from a description (partial): Qwen Image 2.1 int8, text encoder staged on CPU.
  - `qwen-edit` Change an existing picture (partial): Qwen Image 2.1 int8 edit graph.
  - `motion-8dir` Animate a 3D model in 8 directions (partial): Blender renders a posed blend. MotionBricks SOMA FP16 is on disk and does not drive this armature.
  - `frames-2d` Frames for a flat effect or object (partial): OpenCV shifts one key picture into a strip.
  - `overlay-fit` Worn and held pictures per facing (partial): A character restacks captured sheets. Other subjects get an item mark on four facing canvases.
  - `tile-seamless` Seamless ground and wall tiles (partial): A wrapped paint so opposite edges match.
  - `wang-tiles` Wang tilesets from two materials (partial): Python packer paints every mask and writes a sheet, a preview, and a Godot TileSet when asked.
  - `stable-audio` Placeholder sound effect (partial): A short placeholder wav.
- Seams:
  - `wang-game`: The game draws a Wang tileset where two materials meet. Today floors and walls are one seamless texture each, sampled by world position (ground_shader.gd, wall_shader.gd), and two grounds meet with a shader fade (`GroundShader.feathered`); there is no TileSet or TileMap. How it is drawn is for Build to decide: either the packed sheet is read in the ground shader by a per-cell mask, or a TileMap/terrain path is added for the flat areas.
  - `vfx-attach`: The game places an effect at the chosen attach point (feet, aimed point, projectile tip, target, and planned hand and weapon tip). Today effects spawn at a world position with no attach-point table, and hand and weapon tip have no code path yet.
