"""Studio registry: the one source for what every subject type's steps hold and do.

For each type: the steps (one per store section), the fields the game needs on each, the actions
a step offers, and what a step needs before it can be approved. For each action: the command the
studio expects, its inputs and outputs, the model setup it needs, and whether it is wired.
The server reads this module; `media.py studio --gaps` writes the Build gap list from it.
Grounding: scripts/data (content_pack, balance/enemies, catalog, affixes, gear_roll, talk_lines),
scripts/combat/roster.gd, assets/, and the design docs named in each type's `source`.
"""
from __future__ import annotations

from media.pipeline import store

# ---- model setups ------------------------------------------------------------------------------
# status: ready (works in the pipeline today), partial (works for one case only), missing.
SETUPS: dict[str, dict] = {
    "qwen-still": {"label": "Picture from a description", "models": "Qwen Image 2.1 int8, text encoder staged on CPU", "status": "ready",
                   "note": "Each type has subject-<type>.json. pipeline still and pipeline icon queue that file. pipeline smooth still queues the shared qwen-still.json. Model, steps, cfg, and denoise stay as saved. A subject file that still matches the shared graph is named in the gap list. Do not rewrite a file just to leave that list. A sprite foe attaches only the creature plate. Bible cells stay off, because attaching them copied the person. The plate is nearest-scaled to 256 on black, stays on the positive text encoder, and is not a VAE latent. The negative encode stays picture-free and still bans pixel art. The sprite file stays. Two goblin queues with the bible cells showed the woman. Do not present those. The user confirmed goblin-description-front-still-1.png. It is a workable creature still, lower resolution than the female character. The text encoder stays on CPU. Picture resolution stays 256. A mesh step and a video step keep their own size. An edit that has a source picture keeps that picture's size."},
    "qwen-edit": {"label": "Change an existing picture", "models": "Qwen Image 2.1 int8 edit graph", "status": "ready",
                  "note": "Each type has subject-<type>-edit.json. pipeline variant queues that file. pipeline edit still queues the shared qwen-edit.json. pipeline tune starts from the subject still file, so a full denoise redraws. A subject edit file that still matches the shared graph is named in the gap list. Do not rewrite a file just to leave that list. The user confirmed goblin-alternates-variant.png. Brown clothes becoming blue did what they expected. The skin colour changed, and that can be tweaked later. Do not queue another variant unless asked. The user checks generated pictures."},
    "qwen3-vl": {"label": "Check a picture", "models": "Qwen3-VL int8 in Comfy (qwen3vl_8b_int8_convrot.safetensors, CLIP type stable_diffusion)", "status": "ready",
                 "note": "pipeline review, the check half of tune, and reference queue review.json."},
    "hunyuan-3d": {"label": "3D model from a front picture", "models": "Hunyuan3D 2.1", "status": "ready", "note": "pipeline body --mesh hunyuan queues hunyuan-body.json from the front picture. That is the default."},
    "hunyuan-mv": {"label": "3D model from four pictures", "models": "Hunyuan3D 2.0 multi-view (hunyuan3d-dit-v2-mv_fp16.safetensors)", "status": "ready",
                   "note": "pipeline body --mesh hunyuan-mv queues hunyuan-multiview.json once from front, left, back, and right."},
    "hunyuan-mv-turbo": {"label": "Faster 3D model from four pictures", "models": "Hunyuan3D 2.0 multi-view turbo (hunyuan3d-dit-v2-mv-turbo_fp16.safetensors)", "status": "ready",
                         "note": "pipeline body --mesh hunyuan-mv-turbo queues hunyuan-multiview-turbo.json once. FluxGuidance stays 3.5 and cfg stays 4."},
    "pixal-mv": {"label": "Pixal 3D model from four pictures", "models": "Pixal3D multiview int8, DINOv3, Trellis shape VAE", "status": "ready",
                 "note": "pipeline body --mesh pixal queues pixal-multiview.json once from four pictures and does not bake a texture."},
    "hi3d-refine": {"label": "Refine a 3D model from a picture", "models": "Hi3D v1.0 int8 (default) or Direct3D-V3 stage 1536", "status": "ready",
                    "note": "pipeline edit --refiner hi3d queues hi3d.json. --refiner direct3d queues direct3d.json. Default is Hi3D. The saved graphs use the live socket types. Load3D opens on 3d/probe-sphere.obj. The queue replaces that mesh and writes the preview."},
    "motion-8dir": {"label": "Animate a 3D model in 8 directions", "models": "Blender renders a posed blend. MotionBricks SOMA FP16 is on disk and does not drive this armature", "status": "partial",
                    "note": "pipeline animate. Capture stays in Blender. There is no Comfy layout for this step. Neutral stance copies one camera onto every facing. A non-walk clip does not need an armature. A walk uses the limb bones on the single armature in the subject's posed blend. The baseline is the goblin: one mesh, no equipment to hide. The female idle blend stays closed. A walk render is 256, then nearest-scaled to 128. A piece name hides every other mesh. Hands are not re-rolled."},
    "frames-2d": {"label": "Frames for a flat effect or object", "models": "frames.json", "status": "partial",
                  "note": "pipeline frames queues frames.json once per frame from one picture. There is no pixel-shift node. A missing picture fails. The file has not been run. MotionBricks is not called."},
    "overlay-fit": {"label": "Worn and held pictures per facing", "models": "restack.json", "status": "partial",
                    "note": "pipeline overlay queues restack.json. Twelve picture slots, source-over. Empty slots are transparent. More pieces than slots fails. A character missing a piece fails. The file has not been run. It loads no diffusion weight."},
    "tile-seamless": {"label": "Seamless ground and wall tiles", "models": "tile.json", "status": "partial",
                      "note": "pipeline tile queues tile.json. The Qwen still is 256, then nearest scale. The scale stays 128 unless Width or Height is set. There is no circular-wrap node. The file has not been run."},
    "wang-tiles": {"label": "Wang tilesets from two materials", "models": "Python packer paints every mask and writes a sheet, a preview, and a Godot TileSet when asked",
                   "status": "partial", "note": "pipeline wang. The two material pictures come from a still layout. The mask table stays in Python. Corner and edge sets are 16 tiles. Blob-47 is 47."},
    "stable-audio": {"label": "Sound effect", "models": "audio.json (stable_audio_3.safetensors)", "status": "partial",
                     "note": "pipeline sound queues audio.json and writes FLAC. Seconds, steps, and sampler stay as saved. The graph has not been run."},
    "auto-rig": {"label": "Auto-rig a mesh", "models": "Make-It-Animatable. SkinTokens when its Python is present", "status": "partial",
                 "note": "pipeline rig probes the checkout and does not launch. Comfy has no auto-rig node, so there is no rig graph. Make-It-Animatable needs data/Mixamo/bones.fbx. SkinTokens is listed only when its Python is on disk."},
    "i2v-seed": {"label": "Image-to-video seed", "models": "Nearest-neighbour scale and a magenta pad. Wan 2.2 TI2V 5B is on disk. Wan 14B does not fit 16 GB", "status": "partial",
                 "note": "pipeline i2v writes a seed and a prompt under wip and stops. A clip is a separate approval. Wan 2.2 TI2V 5B, wan2.2_vae.safetensors, and umt5_xxl_fp8_e4m3fn_scaled.safetensors are on disk. Wan 14B stays out. No video graph is saved."},
    # Other image weights. Not the 30 subject copies of the Qwen int8 graph. No action queues them.
    "qwen-bf16-still": {"label": "Picture from a description, heavier Qwen", "models": "qwen_image_2.1_bf16.safetensors", "status": "missing",
                        "note": "No saved UI file. still_models builds an API graph with this UNET and the int8 graph shape. The picture is 256. Do not rewrite qwen-still.json. Do not queue it. Save qwen-bf16-still.json."},
    "qwen-bf16-edit": {"label": "Change an existing picture, heavier Qwen", "models": "qwen_image_2.1_bf16.safetensors", "status": "missing",
                       "note": "No saved UI file. Picture tune and variant stay on qwen-edit.json. Do not queue it. Save qwen-bf16-edit.json."},
    "klein-still": {"label": "Picture from a description, Klein", "models": "flux-2-klein-base-4b-fp8.safetensors", "status": "missing",
                    "note": "No saved UI file. still_models builds the API graph, up to 8 references, held at the first timestep. The API latent is 256. klein-pose.json is the rejected pose test and is not this flow. The distilled flux-2-klein-4b-fp8.safetensors is on disk and is not this file. Do not copy qwen-still.json. Do not queue it. Save klein-still.json."},
    "klein-edit": {"label": "Change an existing picture, Klein", "models": "flux-2-klein-base-4b-fp8.safetensors", "status": "missing",
                   "note": "No saved UI file. This graph changes an existing picture. klein-pose.json is not that. Picture tune and variant stay on qwen-edit.json. Do not queue it. Save klein-edit.json."},
    "zimage-still": {"label": "Picture from a description, Z-Image", "models": "z_image_turbo_int8_convrot.safetensors", "status": "missing",
                     "note": "No saved UI file. still_models builds the API graph. The API latent is 256. One or two pictures use the Fun ControlNet. Three pictures stay text-only. Do not copy qwen-still.json. Do not queue it. Save zimage-still.json."},
    "zimage-edit": {"label": "Change an existing picture, Z-Image", "models": "z_image_turbo_int8_convrot.safetensors", "status": "missing",
                    "note": "No saved UI file. This graph changes an existing picture. Picture tune and variant stay on qwen-edit.json. Do not queue it. Save zimage-edit.json."},
    "krea-still": {"label": "Picture from a description, Krea", "models": "krea2_turbo_fp8_scaled.safetensors", "status": "missing",
                   "note": "No saved UI file. still_models builds the API graph, at most 3 references, CFG 1, negative through NAG. The API latent is 256. Do not copy qwen-still.json. Do not queue it. Save krea-still.json."},
    "krea-edit": {"label": "Change an existing picture, Krea", "models": "krea2_turbo_fp8_scaled.safetensors", "status": "missing",
                  "note": "No saved UI file. This graph changes an existing picture. Picture tune and variant stay on qwen-edit.json. Do not queue it. Save krea-edit.json."},
}

# ---- actions -----------------------------------------------------------------------------------
# makes: still | mesh | clip | sound | check | data. recipe: needs a default recipe for the type and step.
ACTIONS: dict[str, dict] = {
    "reference": {"label": "Read the reference picture", "command": "pipeline reference ID --path P|--url U|--post U --json",
                  "inputs": "a local picture, or a picture already stored on the subject", "outputs": "{image, description, mannequin:[], traits:[], source}", "setup": "qwen3-vl", "wired": True, "makes": "still"},
    "generate": {"label": "Make pictures", "command": "pipeline still ID --step STEP --count N --json",
                 "inputs": "subject prompt layers, the step's adjusted settings, count", "outputs": "{stills:[path], prompt, seed}", "setup": "qwen-still", "wired": True, "makes": "still", "recipe": True},
    "tune": {"label": "Auto-tune a picture", "command": "pipeline tune --image P --role R --workflow W --turns N",
             "inputs": "start picture, checklist role, the step's recipe", "outputs": "{verdict, turns, review, stills:[path]}", "setup": "qwen3-vl", "wired": True, "makes": "still", "recipe": True},
    "review": {"label": "Check a picture", "command": "pipeline review --image P --role R",
               "inputs": "picture, checklist role", "outputs": "{verdict, failed:[], review}", "setup": "qwen3-vl", "wired": True, "makes": "check"},
    "frame": {"label": "Center and trim a picture", "command": "pipeline frame --image P --out P",
              "inputs": "picture", "outputs": "{out, height, canvas}", "setup": None, "wired": True, "makes": "still"},
    "proportion": {"label": "Measure proportions", "command": "pipeline proportion ID --image P|--glb G",
                   "inputs": "picture or 3D model, the subject's measures", "outputs": "{verdict, measures:{}}", "setup": None, "wired": True, "makes": "check"},
    "smooth": {"label": "Make the four body pictures", "command": "pipeline smooth ID",
               "inputs": "the subject's body measures", "outputs": "{stills:[front, left, back, right], glb}", "setup": "qwen-still", "wired": True, "makes": "still"},
    "body": {"label": "Build the 3D body", "command": "pipeline body ID --mesh hunyuan|hunyuan-mv|hunyuan-mv-turbo|pixal",
             "inputs": "an approved front picture. hunyuan uses that front. The four-view choices need front, left, back, and right paths",
             "outputs": "{glb, verts}", "setup": "hunyuan-3d", "wired": True, "makes": "mesh"},
    "mesh": {"label": "Check the 3D model", "command": "pipeline mesh --glb G",
             "inputs": "3D model", "outputs": "{verdict, pieces, bands}", "setup": None, "wired": True, "makes": "check"},
    "edit": {"label": "Change something", "command": "pipeline edit ID --text TEXT --refiner hi3d|direct3d",
             "inputs": "what should change, the kept 3D model", "outputs": "{still, glb}", "setup": "hi3d-refine", "wired": True, "makes": "mesh"},
    "variant": {"label": "Make a variant", "command": "pipeline variant ID --from P --text TEXT --json",
                "inputs": "approved picture, what should differ", "outputs": "{stills:[path]}", "setup": "qwen-edit", "wired": True, "makes": "still", "recipe": True},
    "icon": {"label": "Make the inventory icon", "command": "pipeline icon ID --json",
             "inputs": "approved picture or description", "outputs": "{stills:[icon 128 png]}", "setup": "qwen-still", "wired": True, "makes": "still", "recipe": True},
    "overlay": {"label": "Make the worn pictures", "command": "pipeline overlay ID --body female|male --json",
                "inputs": "body female or male. A character needs one captured sheet per piece. Anything else needs one picture", "outputs": "{stills:[restack png], layout:restack}", "setup": "overlay-fit", "wired": True, "makes": "still"},
    "tile": {"label": "Make a seamless tile", "command": "pipeline tile ID --kind floor|wall|path|roof --json",
             "inputs": "tile kind", "outputs": "{stills:[tile png]}", "setup": "tile-seamless", "wired": True, "makes": "still"},
    "wang": {"label": "Make Wang tileset", "command": "pipeline wang ID --kind seamless|wang-corner-16|wang-edge-16|blob-47 --from A --to B --size 64|128|256 --layout sheet|terrain|both --json",
             "inputs": "two material names, the variant, tile size, layout",
             "outputs": "{stills:[sheet png, preview png], tileset: .tres with a terrain set when the layout asks, tiles:[{index, mask}]}",
             "setup": "wang-tiles", "wired": True, "makes": "still"},
    "keyframes": {"label": "Make reference frames", "command": "pipeline keyframes ID --clip CLIP --json",
                  "inputs": "clip frames already on disk, or three procedural poses when none exist", "outputs": "{clip, frames:[png], picked:[]}", "setup": None, "wired": True, "makes": "still"},
    "animate": {"label": "Make the animation", "command": "pipeline animate ID --clip CLIP --dirs N --json",
                "inputs": "a posed blend, clip name, directions", "outputs": "{clip, dirs, frames:{dir:[png]}, strip}", "setup": "motion-8dir", "wired": True, "makes": "clip"},
    "rig": {"label": "Probe the rigger", "command": "pipeline rig ID",
            "inputs": "optional 3D model. The probe does not launch a rigger",
            "outputs": "{status, reason}", "setup": "auto-rig", "wired": True, "makes": "check"},
    "i2v": {"label": "Prepare a video seed", "command": "pipeline i2v ID --image P --facing down --clip walk",
            "inputs": "a picture or an approved front. Writes a seed and a prompt and stops",
            "outputs": "{seed, prompt}", "setup": "i2v-seed", "wired": True, "makes": "still"},
    "flatanim": {"label": "Make flat frames", "command": "pipeline frames ID --clip CLIP --frames N --json",
                 "inputs": "one picture, clip name, frame count. A missing picture fails", "outputs": "{clip, frames:[png], strip, layout:frames}", "setup": "frames-2d", "wired": True, "makes": "clip"},
    "pixel": {"label": "Turn into pixel art", "command": "pipeline pixel ID --image P --size 128 --json",
              "inputs": "picture or frames", "outputs": "{out, palette}", "setup": None, "wired": True, "makes": "still"},
    "sheet": {"label": "Pack the frames for the game", "command": "pipeline sheet ID --json",
              "inputs": "approved clips", "outputs": "{sheets:[png], frames:{clip:{count, columns, w, h, origin}}}", "setup": None, "wired": True, "makes": "data"},
    "sound": {"label": "Make a sound", "command": "pipeline sound ID --cue CUE --text TEXT --json",
              "inputs": "cue name, description", "outputs": "{sound:flac, cue, placeholder:false, layout:audio}", "setup": "stable-audio", "wired": True, "makes": "sound"},
    "preview": {"label": "Preview in the game", "command": "pipeline preview ID --json",
                "inputs": "pictures already in review", "outputs": "{shots:[png]}", "setup": None, "wired": True, "makes": "still"},
    "export": {"label": "Send to the game", "command": "pipeline export ID", "inputs": "every approved step", "outputs": "{path: data/pipeline/export/<kind>/<id>.json}",
               "setup": None, "wired": True, "makes": "data"},
}

# Default recipes on disk, keyed "type/step". The files are the list.
def _recipe_keys() -> set[str]:
    from media.pipeline.factory import ready_keys
    return ready_keys()


RECIPES_READY: set[str] = _recipe_keys()

# Seams that are not one action.
# Artifact lists on the text RESULT line are a Grok Bot gap (studio-bot-gaps.md). --json already has them.
SEAMS: list[dict] = [
    {"id": "wang-game", "want": "The game draws a Wang tileset where two materials meet. Today floors and walls are one seamless texture each, sampled by world position (ground_shader.gd, wall_shader.gd), and two grounds meet with a shader fade (`GroundShader.feathered`); there is no TileSet or TileMap. How it is drawn is for Build to decide: either the packed sheet is read in the ground shader by a per-cell mask, or a TileMap/terrain path is added for the flat areas.", "seam": "scripts/graphics/ground_shader.gd, scripts/world/dungeon_geo.gd, scripts/world/camp/layout_spec.gd"},
    {"id": "vfx-attach", "want": "The game places an effect at the chosen attach point (feet, aimed point, projectile tip, target, and planned hand and weapon tip). Today effects spawn at a world position with no attach-point table, and hand and weapon tip have no code path yet.", "seam": "scripts/combat/player_hit/hit_atk.gd _spawn_fx"},
]

# ---- fields ------------------------------------------------------------------------------------
def f(key: str, label: str, kind: str = "text", help: str = "", **kw) -> dict:
    return {"key": key, "label": label, "kind": kind, "help": help, **kw}


DIRS = f("directions", "Directions", "choice", "How many facings the game needs.", options=["8", "4", "1"], default="8")
RULES = f("rules", "When to use a different version", "table", "Plain rules the game checks, first match wins.",
          columns=[f("when", "When", "choice", options=["always", "equipped", "health_below", "has_item", "quest_complete"]),
                   f("value", "Which (slot:tag, 0.3, item or quest id)"), f("use", "Use this version")])
SOUNDS = f("sounds", "Sounds", "table", "Each cue the game plays. Placeholder until a recorded sound replaces it.",
           columns=[f("cue", "Cue"), f("describe", "What it sounds like"), f("recorded", "Recorded", "bool")])
NOTES = f("notes", "Notes", "long")
SUMMARY = f("summary", "What it is", "long", "One or two sentences.", required=True)
WEAPONS = ["great_axe", "staff", "longbow"]
SKILL_IDS = ["axe", "staff", "bow", "str", "mag", "rng", "def", "hp", "mine", "wood", "smith"]
# Display names exactly as the game shows them (scripts/data/locale/en.po, skill.*).
SKILL_NAMES = {"axe": "Great Axe", "staff": "Staff", "bow": "Longbow", "str": "Strength", "mag": "Magic", "rng": "Ranged", "def": "Defense",
               "hp": "Hitpoints", "mine": "Mining", "wood": "Woodcutting", "smith": "Smithing"}
# Plain step names where the store section id is not the plain word. Ids stay: they are the store and export contract.
STEP_LABELS = {"recipes": "Gather node", "interior": "Interior", "attach": "Attach points", "rooms": "Dungeon rooms", "place": "Placement"}
AFFIXES = ["dmg", "def", "hp", "crit_chance", "crit_dmg", "move_spd", "atk_spd", "atk_range", "hp_on_hit", "hp_on_kill", "gather_spd", "gather_pow", "yield_chance"]
ROSTER = ["slime", "goblin", "orc", "skeleton", "bat", "spider", "archer", "shaman", "imp", "wolf", "beetle", "wisp"]
PROPS = ["anvil", "banner", "barrel", "boss_door", "campfire", "chest", "coins", "crack_wall", "crystal", "dumpster", "extract_gate", "fence", "gate",
         "lever", "notice_board", "ore", "plate", "pot", "shrine", "sign", "stairs", "torch", "tree"]
PLAYER_CLIPS = ["idle", "idle_to_walk", "walk", "walk_to_idle", "atk_great_axe", "atk_staff", "atk_longbow", "spc_great_axe", "spc_staff", "spc_longbow",
                "gather_mine", "gather_wood", "hurt", "death", "dispel"]
ENEMY_CLIPS = ["idle", "idle_combat", "walk", "flee", "attack", "death"]
MEASURES = f("measures", "What to measure", "multi", "Checked on every body picture and 3D model.", options=["head", "thigh", "calf", "ears", "aspect"], required=True)
BANDS = f("bands", "Allowed ranges", "group", "Width ratios the proportion check allows.", fields=[
    f("front_head_min", "Front head, min", "number", step=0.01), f("front_head_max", "Front head, max", "number", step=0.01),
    f("front_thigh_max", "Front thigh, max", "number", step=0.01), f("front_calf_max", "Front calf, max", "number", step=0.01),
    f("side_head_min", "Side head, min", "number", step=0.01), f("side_head_max", "Side head, max", "number", step=0.01),
    f("side_thigh_max", "Side thigh, max", "number", step=0.01), f("side_calf_max", "Side calf, max", "number", step=0.01)])
SHAPE = f("shape", "Body shape", "long", "Plain description the pictures follow.", required=True)

BODY_ACTIONS = ["generate", "tune", "review", "frame", "proportion", "smooth", "body", "mesh", "edit"]
ART_ACTIONS = ["generate", "tune", "review", "frame", "variant", "pixel"]


# Tile set + decor used by a building interior and by a biome's dungeon rooms. Same shape; help differs.
ROOM_ACTIONS = ["generate", "tune", "review", "frame", "tile", "wang", "variant", "pixel", "sound"]
TILE_HELP = "Each is seamless. The ground draws 128 pixels per metre by default, so a 128 pixel tile repeats every metre."
WANG_KINDS = ["seamless", "wang-corner-16", "wang-edge-16", "blob-47"]

def TILES(help: str = TILE_HELP) -> dict:
    return f("tiles", "Tile set pieces", "table", help, required=True, columns=[
        f("piece", "Piece", "choice", options=["floor", "wall", "path", "roof", "other"]), f("name", "Name"),
        f("seamless", "Seamless", "bool"), f("tint", "Tint", "color")])

def WANG() -> dict:
    return f("wang", "Wang tilesets", "table",
             "Tiles that change where two materials meet, like floor to wall or grass to path. Kind is chosen per tileset: a corner or edge set is 16 tiles; blob-47 also matches inside corners.", columns=[
        f("name", "Name"), f("kind", "Kind", "choice", options=WANG_KINDS, default="wang-corner-16",
                             labels={"seamless": "Single seamless tile", "wang-corner-16": "Wang 2-corner (16)", "wang-edge-16": "Wang 2-edge (16)", "blob-47": "Blob (47)"}),
        f("from", "From material"), f("to", "To material"),
        f("size", "Tile size (pixels)", "choice", options=["64", "128", "256"], default="128"),
        f("layout", "Output", "choice", options=["sheet", "terrain", "both"], default="sheet",
          labels={"sheet": "Sheet picture", "terrain": "Godot terrain set", "both": "Sheet and Godot terrain set"})])

def DECOR(help: str, hits_help: str, *, loot: bool = False) -> dict:
    cols = [f("name", "Name"), f("decoration", "Decoration", "subject", of=["decoration"]), f("count", "How many", "number", step=1),
            f("destructible", "Breaks when hit", "bool"),
            f("hits", "Hits to break", "number", hits_help, min=1, max=20, step=1)]
    if loot:
        cols += [f("gold_chance", "Chance of gold", "number", min=0, max=1, step=0.05),
                 f("orb_chance", "Chance of a health orb", "number", min=0, max=1, step=0.05),
                 f("opens_chest", "Opens a hidden chest", "bool")]
    return f("decor", "Decor objects", "table", help, columns=cols)

def S(fields: list[dict], actions: list[str] | None = None, needs: list[str] | None = None, group: str | None = None, open_question: str | None = None) -> dict:
    return {"fields": fields, "actions": actions or [], "needs": needs or [], "group": group, "open": open_question}


def _foe(kind: str) -> dict:
    big = kind != "enemy"
    scale = {"enemy": 1, "sub-boss": 2, "boss": 4}[kind]
    steps = {
        "details": S([SUMMARY, f("family", "Family", "choice", "How it fights.", options=["melee", "ranged", "mage"], required=True),
                      f("floors", "Floors", "multi", "Floors it can appear on.", options=["1", "2", "3", "4", "5"], required=True),
                      f("draw_scale", "Drawn size", "choice", "Base size the art is made at; ship frames stay 128.", options=["1", "2", "4"], default=str(scale))]
                     + ([f("guards", "Guards", "choice", "Floor Guardian (1-4) or Gate Master (5).", options=["floor guardian", "gate master", "none"])] if big else [])),
        "description": S([f("look", "Look", "long", "The fully equipped design; this is the identity. Front and side first, then back.", required=True),
                          f("weapon", "Weapon", "text", "Weapons stay on this design."), f("palette", "Colours", "text")], ART_ACTIONS, ["pictures"]),
        "model": S([MEASURES, SHAPE, BANDS], BODY_ACTIONS, ["mesh"]),
        "portrait": S([f("crop", "Crop", "choice", options=["head", "bust", "full"], default="bust"), f("expression", "Expression", "text")], ART_ACTIONS, ["pictures"]),
        "behavior": S([f("role", "Role", "choice", options=["melee", "ranged", "mage"], required=True),
                       f("move", "Moves by", "choice", options=["walk", "hop", "fly", "float"], required=True),
                       f("temperament", "Temperament", "choice", options=["aggressive", "passive", "fearful"], default="aggressive"),
                       f("telegraph", "Wind-up", "choice", "What the player sees before an attack.", options=["wind-up then lunge", "draw then release", "charge then cast"], required=True),
                       f("arc", "Attack arc (degrees)", "number", min=0, max=360, step=1), f("size", "Body size", "number", min=0.5, max=8, step=0.05),
                       f("attack", "Attack pattern", "long", "What it does, in plain words.")]
                      + ([f("phases", "Phases", "table", "States or transformations.", columns=[f("when", "When (e.g. health below 0.5)"), f("change", "What changes")])] if big else [])
                      + [SOUNDS], ["sound"]),
        "stats": S([f("hp", "Health", "number", min=5, max=200 * scale, step=1, required=True), f("dmg", "Damage", "number", min=1, max=80, step=1, required=True),
                    f("spd", "Speed", "number", min=0.4, max=8, step=0.05, required=True), f("range", "Reach", "number", min=0.4, max=12, step=0.05, required=True),
                    f("def", "Defence", "number", min=0, max=40, step=1, required=True)]),
        "animation": S([f("clips", "Clips", "multi", "Every clip here needs an approved animation. An 8-direction walk is the minimum.", options=ENEMY_CLIPS + (["phase_change"] if big else []),
                          default=list(ENEMY_CLIPS), required=True, must=["walk"]),
                        DIRS, f("attacks", "Attacks", "table", "Different attacks can use different clips.", columns=[f("attack", "Attack"), f("clip", "Clip")]), RULES, f("direction", "Prompt for every clip", "long")],
                       ["keyframes", "animate", "rig", "i2v", "pixel", "sheet", "review"], ["clips"]),
        "items": S([f("drops", "Can drop", "multi", "Each rolls its own chance per kill.", options=["gold", "hp orb", "mana orb", "gear"], required=True)]
                   + ([f("special_chest", "Special chest", "bool", "Guaranteed gear and one Artifact.", default=True)] if big else [])),
    }
    if not big:
        steps["alternates"] = S([f("swaps", "Versions by place", "table", "Colour-swapped versions that appear elsewhere, with their own attacks and behaviour.",
                                  columns=[f("where", "Where (biome or floors)"), f("colours", "Colours"), f("changes", "Attack or behaviour changes"), f("stat_scale", "Stat scale", "number", step=0.05)], required=True)],
                                ["variant", "review"], ["pictures"], group="variants")
        steps["diversity"] = S([f("hue", "Colour shift (degrees)", "number", "Subtle per-spawn colour change.", min=0, max=60, step=1, required=True),
                                f("size_min", "Smallest size", "number", min=0.5, max=1.5, step=0.05, default=0.9, required=True),
                                f("size_max", "Largest size", "number", min=0.5, max=2, step=0.05, default=1.1, required=True),
                                f("applies_to", "Also for", "multi", options=["alternates", "named"])], ["variant", "review"], [], group="variants")
        steps["named"] = S([f("scale", "Size", "number", "Named monsters are slightly larger.", min=1, max=2, step=0.05, default=1.15, required=True),
                            f("stronger", "Stronger attacks", "long", "e.g. three arrows at the normal rate.", required=True),
                            f("custom_art", "Own art", "bool", "Quest named monsters may have custom art.")],
                           ["variant", "review"], ["pictures"], group="variants")
    return steps


TYPES: dict[str, dict] = {
    "character": {"source": "design/player.md, design/content-pipeline-subjects.md, assets/sprites/player", "steps": {
        "details": S([SUMMARY, f("body_type", "Body type", "choice", "A new type needs its own locked front and side.", options=["female", "male", "new"], required=True),
                      f("voice", "Voice set", "text", "Each body type needs a full voice set.")]),
        "body": S([MEASURES, SHAPE, BANDS, f("digits", "Hands and feet", "group", fields=[f("fingers", "Fingers", "number", min=0, max=5, step=1),
                  f("thumb", "Thumb", "bool"), f("toes", "Toes", "number", min=0, max=5, step=1)]),
                   f("checks", "Optional checks", "multi", options=["breasts", "hourglass"]),
                   f("body_shapes", "Body sheets", "table", "Another body sheet, not a scale and not a customization mesh. The sheet files are a later step.",
                     columns=[f("id", "Id"), f("name", "Name")])], BODY_ACTIONS, ["mesh"]),
        "model": S([f("pieces", "Pieces added on the model", "multi", "Later pieces go on the 3D source.", options=["eyes", "brows", "nose", "mouth", "ears", "fingers", "toes"]), NOTES],
                   BODY_ACTIONS, ["mesh"]),
        "portrait": S([f("crop", "Crop", "choice", "HUD portrait.", options=["head", "bust"], default="bust", required=True), f("expression", "Expression", "text")], ART_ACTIONS, ["pictures"]),
        "traits": S([f("categories", "What the player can change", "table", "Shared categories can be turned on per character type. Anchor is where the piece sits on this body.",
                        columns=[f("category", "Category", "choice", options=["hair", "eyes", "mouth", "nose", "brows", "ears", "head adornment", "skin tone", "bulk", "body slider"]),
                                 f("control", "Control", "choice", options=["picker", "colour", "slider"]), f("options", "Options (comma separated)"),
                                 f("on", "On for this type", "bool"), f("subject", "Subject", "text", "Customization or equipment id. Empty for a body sheet or a recolor."),
                                 f("x", "Anchor X", "number"), f("y", "Anchor Y", "number")], required=True),
                     f("palette", "Palette", "list", "Colours the pixel finish keeps.")], ["generate", "variant", "review"], ["pictures"]),
        "defaults": S([f("presets", "Starting looks", "table", "What the player first sees. The first row is the default.",
                         columns=[f("name", "Name"), f("choices", "Choices (category: option, ...)")], required=True),
                       f("start_weapon", "Starting weapon", "choice", options=WEAPONS, required=True), f("outfit", "Default outfit", "long", "From the locked bibles: hair, neckband, coat, pants, boots.")],
                      ["generate", "review"], ["pictures"]),
        "equipment": S([f("paperdoll", "Where worn things sit", "table", "Per slot: offset, layer, scale, rotation.",
                          columns=[f("slot", "Slot", "choice", options=["weapon", "tool", "head", "body", "legs"]), f("x", "X", "number"), f("y", "Y", "number"),
                                   f("layer", "Layer", "number", step=1), f("scale", "Scale", "number", step=0.05), f("rotation", "Rotation", "number")], required=True)],
                       ["overlay", "review"], []),
        "animation": S([f("clips", "Clips", "multi", "Every clip here needs an approved animation. An 8-direction walk is the minimum.", options=PLAYER_CLIPS,
                          default=["idle", "idle_to_walk", "walk", "walk_to_idle"], required=True, must=["walk"]),
                        DIRS, RULES, f("direction", "Prompt for every clip", "long", "Character-wide details sent with every animation."),
                        f("avoid", "What to avoid in every clip", "long"), SOUNDS], ["keyframes", "animate", "rig", "i2v", "pixel", "sheet", "review", "sound"], ["clips"]),
    }},
    "customization": {"source": "design/content-pipeline-subjects.md", "steps": {
        "details": S([SUMMARY, f("kind", "Kind", "choice", options=["eyes", "brows", "nose", "mouth", "ears"], required=True),
                      f("hoops", "Hoops", "group", "Only the ears subject. Hoops are not their own subject and not an equipment id.",
                        fields=[f("on", "Worn", "bool"), f("look", "Look", "text")])]),
        "place": S([f("mesh", "Mesh file", "text", "Empty until this piece is built."),
                    f("parent", "Parent socket", "text", "Where this piece attaches. A missing parent is an error once the piece is placed.", required=True),
                    f("facing", "Facing axis", "choice", "The axis this piece faces. The body mesh faces +Z.", options=["+z", "-z", "+y", "-y", "+x", "-x"], required=True),
                    f("scale", "Scale", "number", "One scale for the whole piece.", step=0.01, default=1, required=True)],
                   ["review", "proportion", "mesh"], []),
    }},
    "npc": {"source": "scripts/data/talk_lines.gd, design/hub-guild.md, design/interactables.md", "steps": {
        "details": S([SUMMARY, f("role", "Role", "choice", options=["vendor", "receptionist", "shopkeep", "ghost shop", "quest giver", "townsperson"], required=True),
                      f("where", "Where", "choice", options=["hub", "dungeon safe room", "city"], required=True), f("stationary", "Stays in place", "bool", default=True)]),
        "body": S([MEASURES, SHAPE], BODY_ACTIONS, ["mesh"]),
        "portrait": S([f("expressions", "Expressions", "multi", options=["neutral", "happy", "sad", "angry", "surprised"], default=["neutral"], required=True),
                       f("bust_cut", "Bust cut-off (0-1)", "number", "Where a window bust is clipped, e.g. 0.5.", min=0, max=1, step=0.05)], ART_ACTIONS, ["pictures"]),
        "dialog": S([f("lines", "Lines", "table", "Shown one per hub visit, never repeating until all are seen.",
                       columns=[f("key", "Text key (talk.ID.NN)"), f("text", "English text"), f("once", "First talk only", "bool"), f("when", "Only when (optional)")], required=True),
                     f("voice", "Voice", "choice", options=["text only", "text + sound"], default="text only"), SOUNDS], ["sound"]),
        "animation": S([f("clips", "Clips", "multi", "Every clip here needs an approved animation.", options=["idle", "idle_variant", "talk", "walk"], default=["idle", "talk"], required=True),
                        f("directions", "Directions", "choice", options=["1", "4", "8"], default="1")], ["animate", "pixel", "sheet", "review"], ["clips"]),
    }},
    "enemy": {"source": "scripts/combat/roster.gd, scripts/data/balance/enemies.gd, design/enemies.md", "steps": _foe("enemy")},
    "sub-boss": {"source": "design/enemies.md (Floor Guardians), design/content-pipeline-subjects.md (draw scale 2)", "steps": _foe("sub-boss")},
    "boss": {"source": "design/enemies.md (Gate Master), design/content-pipeline-subjects.md (draw scale 4)", "steps": _foe("boss")},
    "equipment": {"source": "scripts/data/gear_roll.gd, affixes.gd, item_names.gd, catalog.gd, design/skills.md, assets/ui/gear", "steps": {
        "details": S([SUMMARY, f("slot", "Slot", "choice", options=["weapon", "tool", "head", "body", "legs", "potion", "food", "artifact"], required=True),
                      f("kind", "Kind", "choice", "Weapon or tool type.", options=WEAPONS + ["pickaxe", "hatchet", "none"]),
                      f("set", "Artifact set", "choice", options=["cinder", "tide", "root", "ash", "spark", "bone", "veil", "iron", "none"]),
                      f("rarities", "Rarities", "multi", options=["white", "green", "blue"], default=["white", "green", "blue"]),
                      f("place", "Placement", "group", "One parent socket and one scale for a worn piece. Paperdoll offsets stay on the offsets step.",
                        fields=[f("mesh", "Mesh file", "text"), f("parent", "Parent socket", "text"),
                                f("facing", "Facing axis", "choice", options=["+z", "-z", "+y", "-y", "+x", "-x"]),
                                f("scale", "Scale", "number", step=0.01)])]),
        "skin": S([f("look", "Look", "long", required=True), f("carry", "Shown on the character", "bool", "Carry art over the body clips.", default=True)],
                  ["generate", "tune", "review", "frame", "icon", "overlay", "pixel"], ["pictures"]),
        "skills": S([f("xp", "Skills it trains", "multi", options=SKILL_IDS, labels=SKILL_NAMES, required=True), f("basic", "Basic attack", "long"), f("special", "Special", "long"),
                     f("clips", "Character clips it uses", "multi", options=[c for c in PLAYER_CLIPS if c.startswith(("atk_", "spc_", "gather_"))])], [], [], group="setup"),
        "offsets": S([f("offsets", "Placement per body and facing", "table", "Paper-doll numbers the game reads.",
                        columns=[f("body", "Body", "choice", options=["female", "male"]), f("facing", "Facing", "choice", options=["down", "down_left", "left", "up_left", "up", "up_right", "right", "down_right"]),
                                 f("x", "X", "number"), f("y", "Y", "number"), f("layer", "Layer", "number", step=1), f("scale", "Scale", "number", step=0.05), f("rotation", "Rotation", "number")], required=True)],
                     ["overlay", "review"], [], group="setup"),
        "stats": S([f("primary", "Main stat", "choice", options=["dmg", "def", "hp"], required=True), f("bonus_pool", "Bonus stats it can roll", "multi", options=AFFIXES),
                    f("charges", "Charges (potion)", "number", min=1, max=4, step=1), f("heal", "Heal", "number", min=0, max=160, step=1),
                    f("seconds", "Effect seconds", "number", min=0, max=30, step=0.5), f("cooldown", "Cooldown seconds", "number", min=0, max=12, step=0.5)], [], [], group="setup"),
        "hooks": S([f("when_used", "Shows during", "multi", options=PLAYER_CLIPS), RULES, f("vfx", "Effect it triggers", "text", "Name of a VFX subject."), SOUNDS], ["sound"]),
    }},
    "item": {"source": "design/tunables-combat.md (consumables), design/inventory-bag.md, assets/ui/gear", "steps": {
        "details": S([SUMMARY, f("kind", "Kind", "choice", options=["food", "potion", "snack", "pickup", "artifact", "material"], required=True),
                      f("stack", "Stack size", "number", min=1, max=99, step=1), f("price", "Price (gold)", "number", min=0, step=1)]),
        "art": S([f("look", "Look", "long", required=True), f("pickup", "Lies on the ground", "bool", "Needs a world picture as well as the icon.")],
                 ["generate", "tune", "review", "frame", "icon", "pixel", "sound"], ["pictures"]),
        "stats": S([f("heal", "Heal", "number", min=0, max=160, step=1), f("mana", "Mana", "number", min=0, max=100, step=1), f("seconds", "Over seconds", "number", min=0, max=30, step=0.5),
                    f("bonus", "Bonus", "choice", options=["none", "defense", "move speed", "max health"]), f("bonus_amount", "Bonus amount", "number", step=0.01), SOUNDS], ["sound"]),
    }},
    "projectile": {"source": "design/combat.md (Longbow, Lightning Staff), assets/fx/arrow.png", "steps": {
        "details": S([SUMMARY, f("source", "Fired by", "choice", options=["player weapon", "enemy"], required=True), f("by", "Which weapon or enemy", "text", required=True)]),
        "art": S([f("look", "Look", "long", required=True), f("frames", "Frames", "number", min=1, max=16, step=1, default=1), f("faces_travel", "Points where it flies", "bool", default=True)],
                 ["generate", "tune", "review", "frame", "flatanim", "pixel"], ["pictures"]),
        "motion": S([f("speed", "Speed", "number", min=0, step=0.1, required=True), f("range", "Range", "number", min=0, step=0.1, required=True),
                     f("count", "Shots per use", "number", min=1, max=12, step=1, default=1), f("spread", "Spread (degrees)", "number", min=0, max=180, step=1),
                     f("pierce", "Can glance into one more", "bool"), f("trail", "Trail effect", "text", "Name of a VFX subject."), f("hit", "Hit effect", "text", "Name of a VFX subject."), SOUNDS], ["sound"]),
    }},
    "decoration": {"source": "design/interactables.md, scripts/world/dungeon_props.gd, assets/sprites/props", "steps": {
        "details": S([SUMMARY, f("where", "Where", "multi", options=["hub", "dungeon", "safe room", "city"], required=True),
                      f("use", "What it does", "choice", options=["nothing", "breakable", "chest", "lever", "shrine", "sign", "notice board", "extract gate", "boss door", "light"], required=True),
                      f("size", "Size (metres)", "group", fields=[f("w", "Width", "number", step=0.1), f("d", "Depth", "number", step=0.1), f("h", "Height", "number", step=0.1)]),
                      f("states", "States", "list", "e.g. on, off, broken.")]),
        "art": S([f("look", "Look", "long", required=True), SOUNDS], ["generate", "tune", "review", "frame", "variant", "flatanim", "pixel", "sound"], ["pictures"]),
    }},
    "resource": {"source": "design/interactables.md, design/tunables-combat.md (Gathering), scripts/world/gather/gather_node.gd, gather/rules.gd, dungeon_props.gd, props_place.gd", "steps": {
        "details": S([SUMMARY, f("kind", "Kind", "choice", "Ore is mined with a pickaxe, wood is chopped with a hatchet.", options=["mine", "wood"], required=True)]),
        "art": S([f("look", "Look", "long", "The whole node standing in the world, before anyone has hit it.", required=True),
                  f("height", "Height (metres)", "number", "Ore is about 1.05, a tree about 1.55.", min=0.3, max=4, step=0.05)],
                 ["generate", "tune", "review", "frame", "variant", "pixel"], ["pictures"]),
        "recipes": S([
            f("tool", "Tool it needs", "choice", "The wrong tool is refused for the whole run.", options=["pickaxe", "hatchet"], required=True),
            f("skill", "Skill that helps", "choice", "Its level raises the reward chance.", options=["mine", "wood"], labels=SKILL_NAMES, required=True),
            f("hits", "Hits before it breaks", "number", "Ore takes 3 to 5, wood 6 to 10.", min=3, max=10, step=1, default=4, required=True),
            f("interval", "Seconds between hits", "number", "A faster tool shortens it. Ore 2.4, wood 1.2.", min=0.3, max=6, step=0.1, required=True),
            f("chance", "Chance each hit pays out", "number", "Ore 0.65, wood 0.32. Skill, tool and gear add to it; it never goes below 0.05 or above 0.95.", min=0.05, max=1, step=0.01, required=True),
            f("rewards", "What a hit can give", "table", "Each row rolls on a successful hit.", required=True, columns=[
                f("item", "Item", "choice", options=["ore", "wood", "gold", "root", "other"]), f("min", "Least", "number", step=1), f("max", "Most", "number", step=1),
                f("chance", "Chance", "number", min=0, max=1, step=0.01)]),
            f("xp", "Skill XP per payout", "number", min=0, max=40, step=0.5, default=6, required=True),
            f("states", "Pictures it needs", "multi", "Made from the node's art. The game flashes a hit and fades a broken node today.", options=["full", "hit", "broken", "rubble"], default=["full", "broken"], required=True),
            f("after_break", "After it breaks", "choice", "Today a broken node is gone for the rest of the floor.", options=["gone for the floor", "leaves rubble", "grows back"], default="gone for the floor", required=True),
            f("regrow", "Seconds until it grows back", "number", "Only used when it grows back. The game does not do this yet.", min=0, max=600, step=5),
            f("per_floor", "Nodes per floor", "number", "Ore 18, wood 14 in the live game.", min=1, max=40, step=1, required=True),
            f("vein", "Nodes in a vein room", "number", "A vein room is filled with one kind.", min=1, max=12, step=1),
            f("rooms", "Rooms it can stand in", "multi", "Never near the spawn, and never in safe, boss, gate or puzzle rooms.", options=["normal", "base"], default=["normal", "base"], required=True),
            f("biomes", "Biomes", "list", "One per line. Empty means the dungeon."),
            f("hit_vfx", "Effect on each hit", "subject", "A VFX subject.", of=["vfx"]),
            f("break_vfx", "Effect when it breaks", "subject", "A VFX subject.", of=["vfx"]),
            f("sounds", "Sounds", "table", "Today one cue per swing: mine or wood.", columns=[f("cue", "Cue"), f("describe", "What it sounds like"), f("recorded", "Recorded", "bool")]),
        ], ["variant", "flatanim", "pixel", "sound", "review"], ["pictures"]),
    }},
    "ui": {"source": "design/ui-style.md, design/ui-theme.md, assets/ui", "steps": {
        "details": S([SUMMARY, f("kind", "Kind", "choice", options=["panel (stretches)", "button", "icon", "HUD piece", "frame", "background"], required=True),
                      f("skin", "Skin", "choice", options=["neutral", "title", "journal", "dungeon"]),
                      f("size", "Size (px)", "group", fields=[f("w", "Width", "number", step=1), f("h", "Height", "number", step=1)])]),
        "art": S([f("look", "Look", "long", required=True), f("stretch", "Stretch edges (px)", "group", "9-slice margins for a panel or button.",
                  fields=[f("left", "Left", "number", step=1), f("top", "Top", "number", step=1), f("right", "Right", "number", step=1), f("bottom", "Bottom", "number", step=1)]), SOUNDS],
                 ["generate", "tune", "review", "frame", "pixel", "sound"], ["pictures"]),
    }},
    "biome": {"source": "design/dungeon.md, design/dungeon-gen.md, design/interactables.md, assets/tiles, scripts/world/dungeon_geo.gd, breakable.gd", "steps": {
        "details": S([SUMMARY, f("where", "Used for", "multi", options=["dungeon floors", "hub", "city", "open area"], required=True), f("floors", "Floors", "multi", options=["1", "2", "3", "4", "5"])]),
        "overview": S([f("mood", "Mood", "long", required=True), f("light", "Light", "multi", options=["torches", "crystals", "campfires", "sun"]), f("music", "Music", "text")], ["generate", "review"], ["pictures"]),
        "features": S([f("enemies", "Enemies", "multi", options=ROSTER, required=True), f("props", "Flavour props", "multi", options=PROPS), f("resources", "Resources", "multi", options=["ore", "tree"]),
                       f("traps", "Traps and puzzles", "list"), f("ghost_shop", "Ghost shop chance", "number", min=0, max=1, step=0.01, default=0.33)]),
        "art": S([f("tiles", "Tiles", "multi", options=["floor", "wall", "path", "roof"], required=True), f("palette", "Palette", "list"), WANG()], ["tile", "wang", "generate", "review", "pixel"], ["pictures"]),
        "layout": S([f("grid", "Floor size (cells)", "number", min=24, max=432, step=8, default=432), f("rooms", "Rooms", "number", min=6, max=200, step=1, default=128),
                     f("room_min", "Smallest room", "number", min=3, max=20, step=1, default=5), f("room_max", "Largest room", "number", min=3, max=30, step=1, default=9),
                     f("loops", "Extra loops", "number", min=0, max=40, step=1, default=8), f("hall_min", "Narrowest hall", "number", min=1, max=6, step=1, default=2),
                     f("hall_max", "Widest hall", "number", min=1, max=8, step=1, default=4), f("open_edges", "Open edges instead of walls", "bool"),
                     f("backdrop", "Backdrop in the empty space", "text", "e.g. a city parallax for a Sky City.")], ["generate", "review"], []),
        "rooms": S([TILES("Floor, wall and other tiles for dungeon rooms. " + TILE_HELP.split(". ", 1)[1]), WANG(),
                    DECOR("Things that stand in a dungeon room, like pots, barrels and a cracked wall. Link one to a decoration you already made.",
                          "Pots and barrels break in one. A cracked wall takes 8.", loot=True),
                    SOUNDS], ROOM_ACTIONS, ["pictures"]),
    }},
    "building": {"source": "design/hub.md, design/hub-guild.md, scripts/world/camp/layout_spec.gd", "steps": {
        "details": S([SUMMARY, f("where", "Where", "choice", options=["hub", "city"], required=True), f("use", "What happens there", "text")]),
        "art": S([f("look", "Look", "long", required=True), f("faces", "Faces drawn", "multi", options=["front", "side", "roof", "awning"], default=["front"]), WANG()],
                 ["generate", "tune", "review", "frame", "tile", "wang", "pixel"], ["pictures"]),
        "dimensions": S([f("size", "Size (metres)", "group", "Buildings are real 3D boxes.", required=True,
                           fields=[f("w", "Width", "number", step=0.1), f("d", "Depth", "number", step=0.1), f("h", "Height", "number", step=0.1)]),
                         f("roof", "Roof", "bool", default=True), f("door", "Door side", "choice", options=["south", "east", "west", "north", "none"]),
                         f("window_bust", "NPC shown in a window", "text", "Name of the NPC subject, if any.")]),
        "interior": S([TILES(), WANG(),
                       DECOR("Things that stand inside a hub or city building: a notice board, anvil, stall goods, a dumpster or a banner. Link one to a decoration you already made.",
                             "Most of these do not break. Set this only if they do."),
                       SOUNDS], ROOM_ACTIONS, ["pictures"]),
    }},
    "vfx": {"source": "design/combat.md (telegraphs, trails, crack), assets/fx", "steps": {
        "details": S([SUMMARY, f("trigger", "Plays on", "choice", options=["hit", "slam crack", "lightning strike", "arrow trail", "smash", "pickup", "level up", "telegraph", "other"], required=True)]),
        "art": S([f("look", "Look", "long", required=True), f("frames", "Frames", "number", min=1, max=24, step=1, default=6), f("fps", "Frames per second", "number", min=1, max=30, step=1, default=12),
                  f("loop", "Loops", "bool"), f("blend", "Blend", "choice", options=["normal", "add"], default="normal"), SOUNDS],
                 ["generate", "tune", "review", "flatanim", "pixel", "sheet", "sound"], ["pictures"]),
        "attach": S([
            f("points", "Attach points", "table", "Where the effect is placed when it plays.", required=True, columns=[
                f("point", "Where", "choice", "Feet: under the player. Aimed point: where the staff is aimed. Projectile tip: travels with an arrow. Target: on the enemy or breakable it hits. Hand and weapon tip are planned; the game does not support them yet.",
                  options=["feet", "aimed point", "projectile tip", "target", "hand", "weapon tip"]),
                f("flat", "Lies flat on the ground", "bool"), f("size", "Size (metres)", "number", min=0.2, max=8, step=0.1), f("lift", "Height above the ground", "number", step=0.05),
                f("fade", "Fade out (seconds)", "number", min=0, max=5, step=0.05), f("follows", "Moves with its parent", "bool")]),
        ]),
    }},
}

START = {"fields": [], "actions": ["reference"], "needs": [], "group": None, "open": None}
EXPORT = {"fields": [], "actions": ["export", "preview"], "needs": [], "group": None, "open": None}


def step_spec(subject_type: str, step: str) -> dict:
    if step == "start":
        return START
    if step == "export":
        return EXPORT
    return TYPES[subject_type]["steps"][step]


def recipe_key(subject_type: str, step: str) -> str:
    return f"{subject_type}/{step}"


def available(action: str, subject_type: str, step: str, simulated: bool) -> tuple[bool, str | None]:
    """(ok, seam). Simulate runs everything; real mode needs the action wired and, if it reads one, the step's recipe."""
    spec = ACTIONS[action]
    if simulated:
        return True, None
    if not spec["wired"]:
        return False, f"action:{action}"
    if spec.get("recipe") and recipe_key(subject_type, step) not in RECIPES_READY:
        return False, f"recipe:{recipe_key(subject_type, step)}"
    return True, None


def check() -> list[str]:
    """Problems: registry steps must match the store sections, actions and setups must exist."""
    out = []
    for t, (rows) in store.SECTIONS.items():
        want = [s for s, _ in rows]
        have = list(TYPES.get(t, {}).get("steps", {}))
        if want != have:
            out.append(f"{t}: steps {have} != store sections {want}")
    for t, spec in TYPES.items():
        for sid, st in spec["steps"].items():
            for a in st["actions"]:
                if a not in ACTIONS:
                    out.append(f"{t}/{sid}: unknown action {a}")
            if not st["fields"]:
                out.append(f"{t}/{sid}: no fields")
    for a, spec in ACTIONS.items():
        if spec["setup"] and spec["setup"] not in SETUPS:
            out.append(f"action {a}: unknown setup {spec['setup']}")
    return out


def public(simulated: bool) -> dict:
    """The registry as the page and the gap list read it."""
    types = {}
    for t in store.TYPES:
        rows = []
        for sid in ["start", *TYPES[t]["steps"], "export"]:
            st = step_spec(t, sid)
            acts = []
            for a in st["actions"]:
                ok, seam = available(a, t, sid, simulated)
                acts.append({"id": a, "ok": ok, "seam": seam, "wired": ACTIONS[a]["wired"],
                             "recipe": recipe_key(t, sid) if ACTIONS[a].get("recipe") else None})
            rows.append({"id": sid, "label": STEP_LABELS.get(sid) or sid.replace("-", " ").replace("_", " ").capitalize(), "fields": st["fields"], "actions": acts, "needs": st["needs"], "group": st["group"], "open": st["open"]})
        types[t] = {
            "source": TYPES[t]["source"], "steps": rows,
            "workflow": f"subject-{t}.json", "edit_workflow": f"subject-{t}-edit.json",
        }
    return {"setups": SETUPS, "actions": ACTIONS, "types": types, "seams": SEAMS, "recipes_ready": sorted(RECIPES_READY)}
