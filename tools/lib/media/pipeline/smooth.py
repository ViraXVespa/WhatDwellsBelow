"""T-pose stills for a mannequin mesh. The pose is shared. The body is not.

The bind pose is a T-pose. Idle is a later animation. The standing pixel plates
stay the pixel lock for the walk. A locked bible cell is a timestep-0 VAE reference for the still, and the
prompt says what to change. The front and the left use that cell. The back and
the right put that cell first and the partner still second. Picture 1 is the
view to draw. A later picture matches the body and does not set the camera.
The back prompt hides the chest, because a visible chest turns that view into
a front. Each reference is keyed off magenta onto black before upload. The
negative encode does not receive a picture.
Which body
the prompt describes comes from the subject: its label, its shape, and the
negative that belongs to that shape. A missing shape is an error.
"""
from __future__ import annotations

import tempfile
from pathlib import Path

from PIL import Image

from media.pipeline import layouts

_FACE = "Eyes may stay as simple marks. No eyebrows, no nose, no mouth, no lips. "
_POSE = (
    "T-pose. Both arms are straight out to the sides, horizontal, elbows locked, palms down. "
    "The thighs are apart with a clear gap. The knees are straight. "
    "The feet are apart, flat on the ground, toes forward, and do not touch. "
)
_SURFACE = (
    "Smooth continuous skin, like a clean sculpt, not a pixel drawing and not a voxel. "
    "The torso is a continuous curve, not a flat plane and not a thick tube. "
    "The skin is a neutral warm clay. It is not pink, not purple, and not magenta. "
    "Even skin tone, flat magenta background, no text, no border."
)
_NEGATIVE = (
    "bent elbows, hanging arms, A-pose, arms down, idle stance, hands on hips, "
    "arm pointing forward, arm in front of the chest, pointing pose, "
    "thighs together, legs fused, legs touching, feet together, feet touching, planted together, "
    "voxel, voxels, pixel art, pixels, lumpy, blocky, stepped, "
    "extra limbs, blurry, portrait crop, text, pink skin, purple skin"
)
_SIDE = (
    "T-pose seen from the side. Strict orthographic profile. "
    "Both arms are straight out from the shoulders, one toward the camera and one away from the camera. "
    "In this side view each arm reads as a small hand at the shoulder, with fingers. "
    "It is not a bar, not a tube, and not a stick, and neither arm crosses the picture. "
    "The arms are not hanging down. "
    "The chest is not turned toward the camera. No arm follows the face. No arm in front of the chest. "
    "The elbows are locked. The legs are straight, not a walk step. "
)
_BACK_POSE = (
    "T-pose seen from directly behind. "
    "Both arms are straight out to the sides, horizontal, elbows locked, palms down. "
    "The thighs are apart with a clear gap. The knees are straight. "
    "The feet are apart, flat on the ground, heels toward the camera, and do not touch. "
    "The face is hidden. The back of the head is smooth and bald. "
)
_FRONT_CHEST = "A female chest with breasts."
_BACK_CHEST = (
    "The chest faces away from the camera, so the breasts are hidden. "
    "This view shows the back of the ribcage, the shoulder blades, and the spine."
)
_CHEST_DEMAND = {"flat chest", "missing breasts"}
_SIDE_DROP = {"arm pointing forward", "pointing pose"}
_SIDE_BAN = ("bar arm", "tube arm", "cylinder arm", "stick arm", "featureless arm")
# slot, vision role, the view clause that follows "Full-body {label} game mannequin, "
_SLOTS = (
    ("front", "mannequin-smooth", "facing the camera. "),
    ("left", "mannequin-tpose-side", "strict orthographic side view, face pointing to screen right. "),
    ("right", "mannequin-tpose-side", "strict orthographic side view, face pointing to screen left. This is the mirror of the left view. "),
    ("back", "mannequin-tpose-back", "strict back view. No face, no eyes, no eyebrows, no nose, and no mouth. "),
)
_SEEDS = {"front": 21, "left": 31, "right": 41, "back": 51}
_BIBLE = Path("_src/new_bibles/female.png")
# 768 sheet, 256 cells. Row-major: up, then the side row, then down.
_CELL_ORIGIN = {"up": (256, 0), "left": (0, 256), "right": (512, 256), "down": (256, 512)}
_UNET = "qwen_image_2.1_int8_convrot.safetensors"
_KEEP_CAMERA = "Picture 1 is the view to draw. Keep its camera and which way the body faces. "
_REFERENCE = (
    _KEEP_CAMERA
    + "Redraw that person as a smooth bald mannequin. "
    "Remove the hair, the clothes, the armor, and the standing pose. "
)
_REFERENCE_PAIR = (
    _KEEP_CAMERA
    + "Picture 2 is the same body from another side. Match its proportions. Do not copy its camera. "
    "Redraw Picture 1 as a smooth bald mannequin. "
    "Remove the hair, the clothes, the armor, and the standing pose. "
)
_REFERENCE_MANY = (
    "Each picture is a different view of this character. "
    "Redraw every view as the same smooth bald mannequin. "
    "Remove the hair, the clothes, the armor, and the standing pose. "
    "Do not copy one view's camera onto another view. "
)


_MISSED_SHAPE = (
    "The skull is a smooth oval and broader than the chest. "
    "The neck is short and clear under the jaw. "
    "The sides of the skull stay a smooth oval, with no lobe beside the jaw. "
    "Ears are a later piece. Each thigh stays near half the chest width. "
    "The calves are narrower than the thighs. The chest is female, with breasts. "
    "The waist is narrow and the hips are wider. The belly is slim. "
    "Bald. No hair, no circlet, no neckband, no coat, no pants, no boots."
)
_HEAD_BAN = {"huge head", "giant head"}
_THIGH_BAN = {"fashion figure", "long legs", "thin thighs", "slim thighs", "skinny legs"}
_MISSED_SHAPES = (
    _MISSED_SHAPE,
    "The head is a large smooth oval, wider than the torso, with a short bare neck and no ear beside the jaw. "
    "Each thigh is broad, about half as wide as the chest, and each calf is thinner than that thigh. "
    "Female breasts, a slim belly, a narrow waist, and hips wider than the waist. "
    "Bald. No hair, no circlet, no neckband, no coat, no pants, no boots.",
    "Heavy wide thighs under the hips, each one a thick column, with calves that taper below them. "
    "The head is a smooth oval a bit wider than the chest, with a short neck and no ears. "
    "Female breasts, a slim belly, a narrow waist, and hips wider than the waist. "
    "Bald. No hair, no circlet, no neckband, no coat, no pants, no boots.",
    "Each thigh is just under half the chest width, and each calf is slimmer than that thigh. "
    "The head is a smooth oval wider than the chest, with a short neck and no ears. "
    "Female breasts, a slim belly, a narrow waist, and hips wider than the waist. "
    "Bald. No hair, no circlet, no neckband, no coat, no pants, no boots.",
)


def _listed_minimum(spec: dict, measure_id: str) -> bool:
    rows = spec.get("measures")
    if not isinstance(rows, list):
        return False
    return any(isinstance(row, dict) and row.get("id") == measure_id and "min" in row for row in rows)


def _relax_head_ban(text: str, spec: dict) -> str:
    """A listed minimum already rejects the body the ban was trying to stop."""
    banned: set[str] = set()
    if _listed_minimum(spec, "head"):
        banned.update(_HEAD_BAN)
    if _listed_minimum(spec, "thigh"):
        banned.update(_THIGH_BAN)
    if not banned:
        return text
    kept = [part.strip() for part in text.split(",") if part.strip() and part.strip().lower() not in banned]
    return ", ".join(kept)


def shape_for(spec: dict, prompt: str | None, negative: str | None = None) -> dict:
    """Use a new shape sentence for this run. The subject record is not written."""
    text = " ".join((prompt or "").split())
    supplied = None if negative is None else " ".join(str(negative).split())
    if supplied == "":
        raise ValueError("negative prompt is empty")
    current_negative = str(spec.get("shape_negative") or "")
    base_negative = current_negative if supplied is None else supplied
    relaxed = _relax_head_ban(base_negative, spec)
    if not text and supplied is None and relaxed == current_negative:
        return spec
    out = dict(spec)
    if text:
        current = " ".join(str(spec.get("shape") or "").split())
        if text == current:
            raise ValueError("that prompt is already the subject shape")
        if "shoulders wider than the ribcage" in text.lower():
            raise ValueError("that sentence widened the chest")
        if text in {" ".join(item.split()) for item in _MISSED_SHAPES}:
            raise ValueError("that prompt already missed the front gates")
        out["shape"] = text
    if supplied is not None or relaxed != current_negative:
        if not relaxed.strip():
            raise ValueError("negative prompt is empty")
        out["shape_negative"] = relaxed
    return out


def match_facing(slot: str) -> str:
    """Grade facing for one T-pose slot. The name is the direction the nose points on the plate."""
    facing = {"front": "down", "back": "up", "left": "right", "right": "left"}.get(slot)
    if facing is None:
        raise ValueError(f"unknown T-pose slot {slot}")
    return facing


def _text(spec: dict, key: str) -> str:
    value = spec.get(key) if isinstance(spec, dict) else None
    if not isinstance(value, str) or not value.strip():
        raise ValueError(f"body data needs {key}")
    return value.strip()


def _shape_for_slot(slot: str, shape: str) -> str:
    """A back view cannot show the chest. Asking for it turns the figure around."""
    if slot != "back" or _FRONT_CHEST not in shape:
        return shape
    return shape.replace(_FRONT_CHEST, _BACK_CHEST)


def _negative_for_slot(slot: str, negative: str) -> str:
    """A back must not demand a visible chest. A side must not ban the arm that points at the camera."""
    drop: set[str] = set()
    extra: list[str] = []
    if slot == "back":
        drop |= _CHEST_DEMAND
        extra = ["face", "eyes", "front view", "chest facing the camera", "navel"]
    if slot in ("left", "right"):
        drop |= _SIDE_DROP
        extra = list(_SIDE_BAN)
    if not drop and not extra:
        return negative
    kept = [
        part.strip()
        for part in negative.split(",")
        if part.strip() and part.strip().lower() not in drop
    ]
    kept.extend(extra)
    return ", ".join(kept)


def sheet_negative(spec: dict) -> str:
    """A turnaround sheet has a back cell and two side cells, so those bans cannot be global."""
    negative = workflow_for("front", spec)["4"]["inputs"]["negative_prompt"]
    drop = _CHEST_DEMAND | _SIDE_DROP
    kept = [
        part.strip()
        for part in negative.split(",")
        if part.strip() and part.strip().lower() not in drop
    ]
    kept.extend(_SIDE_BAN)
    return ", ".join(kept)


# One 1024 square. Each cell is 512. The prompt and the crop use this same grid.
SHEET_SIZE = 1024
SHEET_CELL = 512
SHEET_GRID = (
    ("front", 0, 0),
    ("back", 1, 0),
    ("left", 0, 1),
    ("right", 1, 1),
)
_SHEET_WHERE = {
    "front": "Top-left cell, the front, facing the camera. ",
    "back": "Top-right cell, the strict back. ",
    "left": "Bottom-left cell, the left side, face pointing to screen right. ",
    "right": "Bottom-right cell, the right side, face pointing to screen left. This is the mirror of the left view. ",
}
_SHEET_PICTURE = {
    "front": "the clothed front",
    "left": "the clothed left side",
    "back": "the clothed back",
    "right": "the clothed right side",
}
# Picture order when a model can take more than one reference. Right is last.
SHEET_REFERENCES = ("front", "left", "back", "right")


def sheet_box(slot: str) -> tuple[int, int, int, int]:
    """Pixel box of one cell in the 1024 turnaround sheet."""
    for name, col, row in SHEET_GRID:
        if name == slot:
            x = col * SHEET_CELL
            y = row * SHEET_CELL
            return (x, y, x + SHEET_CELL, y + SHEET_CELL)
    raise ValueError(f"unknown T-pose slot {slot}")


def sheet_prompt(spec: dict, pictures: int) -> str:
    """One image of four T-pose cells. pictures is how many clothed references are attached, in SHEET_REFERENCES order."""
    if pictures < 0 or pictures > len(SHEET_REFERENCES):
        raise ValueError(f"a turnaround sheet takes 0 to {len(SHEET_REFERENCES)} pictures")
    _text(spec, "id")
    shape = _text(spec, "shape")
    # The chest sentence stays on the front and the sides. On the back it turns the figure around.
    chest = ""
    back_pose = _BACK_POSE
    if _FRONT_CHEST in shape:
        chest = _FRONT_CHEST + " "
        shape = " ".join(shape.replace(_FRONT_CHEST, " ").split())
        back_pose = _BACK_POSE + _BACK_CHEST + " "
    poses = {
        "front": _POSE + _FACE + chest,
        "back": back_pose,
        "left": _SIDE + _FACE + chest,
        "right": _SIDE + _FACE + chest,
    }
    lines = [
        "One square image split into four equal cells. No border, no gutter, and no text.",
    ]
    for slot, _col, _row in SHEET_GRID:
        lines.append(_SHEET_WHERE[slot] + poses[slot])
    lines.append("All four cells are the same body. " + shape + " " + _SURFACE)
    if pictures:
        named = [
            f"Picture {index} is {_SHEET_PICTURE[slot]}."
            for index, slot in enumerate(SHEET_REFERENCES[:pictures], start=1)
        ]
        lines.append(" ".join(named))
        lines.append(
            "Redraw every pictured view as the mannequin cell named above. "
            "Remove the hair, the clothes, the armor, and the standing pose. "
            "Do not copy one view's camera onto another cell."
        )
    return " ".join(lines)


def views_for(spec: dict) -> tuple[dict, ...]:
    """Four T-pose views. The pose is shared. The shape sentence is the asset's."""
    _text(spec, "id")
    label = _text(spec, "label")
    shape = _text(spec, "shape")
    seeds = spec.get("seeds") or {}
    if not isinstance(seeds, dict):
        raise ValueError("seeds must be an object")
    plates = spec.get("plates") or {}
    if not isinstance(plates, dict):
        raise ValueError("plates must be an object")
    pixels = spec.get("pixels") or {}
    if not isinstance(pixels, dict):
        raise ValueError("pixels must be an object")
    rows = []
    for slot, role, lead in _SLOTS:
        prompt = f"Full-body {label} game mannequin, {lead}"
        if slot == "back":
            prompt += _BACK_POSE
        elif slot in ("left", "right"):
            prompt += _SIDE
        else:
            prompt += _POSE
        if slot != "back":
            prompt += _FACE
        prompt += _shape_for_slot(slot, shape) + " " + _SURFACE
        seed = seeds.get(slot, _SEEDS[slot])
        rows.append({
            "slot": slot,
            "role": role,
            "seed": int(seed),
            "prompt": prompt,
            "pixel": str(pixels.get(slot) or plates.get(slot) or ""),
            "plate": str(plates.get(slot) or ""),
        })
    return tuple(rows)


def bible_cell(root: Path, slot: str, dest: Path) -> Path:
    """Crop the locked female bible cell whose nose matches this T-pose slot."""
    cell = match_facing(slot)
    origin = _CELL_ORIGIN.get(cell)
    if origin is None:
        raise ValueError(f"no bible cell for {slot}")
    sheet = root / _BIBLE
    if not sheet.is_file():
        raise ValueError(f"missing bible sheet {_BIBLE.as_posix()}")
    image = Image.open(sheet).convert("RGB")
    if image.size != (768, 768):
        raise ValueError(f"bible sheet is {image.size[0]}x{image.size[1]}, expected 768x768")
    x, y = origin
    dest.parent.mkdir(parents=True, exist_ok=True)
    image.crop((x, y, x + 256, y + 256)).save(dest)
    return dest


def reference_plate(src: Path, dest: Path) -> Path:
    """Key a magenta plate onto black RGB.

    LoadImage's IMAGE socket is RGB. A transparent pixel whose color is still
    magenta is encoded as magenta. Black is the plate the VAE is allowed to see.
    """
    from imglib.key import key_to_alpha, looks_like_plate

    if not src.is_file():
        raise ValueError(f"no reference {src}")
    image = Image.open(src)
    try:
        rgba = image.convert("RGBA")
        corner = rgba.getpixel((0, 0))
        if looks_like_plate(corner[:3]):
            rgba = key_to_alpha(image)
    finally:
        image.close()
    base = Image.new("RGB", rgba.size, (0, 0, 0))
    base.paste(rgba, mask=rgba.getchannel("A"))
    dest.parent.mkdir(parents=True, exist_ok=True)
    base.save(dest)
    return dest


def reference_lead(count: int) -> str:
    """The edit instruction that sits in front of the still prompt."""
    if count < 1:
        raise ValueError("reference lead needs a picture")
    if count == 1:
        return _REFERENCE
    if count == 2:
        return _REFERENCE_PAIR
    return _REFERENCE_MANY


def _reference_names(reference: str | list[str]) -> list[str]:
    names = [reference] if isinstance(reference, str) else [str(item) for item in reference]
    if not names or any(not item for item in names):
        raise ValueError("reference image is required")
    if len(names) > 16:
        raise ValueError("Qwen Image 2.1 takes at most 16 references")
    return names


def _image_node(index: int) -> str:
    """LoadImage ids. Node 9 is the negative encode."""
    if index == 0:
        return "8"
    return str(9 + index)


def attach_qwen_reference(graph: dict, reference: str | list[str], *, match_size: bool) -> None:
    """VAE-encode pictures into Qwen Image 2.1 as timestep-0 references.

    Comfy reads them from images.image_1 onward. The encoder's VAE stays
    connected, so each cell is spliced into the sequence and held at timestep 0.
    The sampler denoises a separate latent, and the decode VAE writes that
    latent. The negative encode does not receive a picture, or both CFG sides
    show the same pixels.
    """
    names = _reference_names(reference)
    encoded = graph["4"]["inputs"]
    if encoded.get("vae") is None:
        raise ValueError("the reference encoder needs a VAE")
    for index, name in enumerate(names):
        nid = _image_node(index)
        encoded[f"images.image_{index + 1}"] = [nid, 0]
        graph[nid] = {"class_type": "LoadImage", "inputs": {"image": name}}
    if match_size:
        encoded["resolution"] = 0
    graph["9"] = {
        "class_type": "TextEncodeQwenImage21",
        "inputs": {
            "clip": ["1", 0],
            "prompt": encoded["negative_prompt"],
            "negative_prompt": encoded["negative_prompt"],
            "resolution": encoded["resolution"],
        },
    }
    graph["5"]["inputs"]["negative"] = ["9", 0]


def qwen_graph(
    prompt: str,
    negative: str,
    *,
    seed: int,
    prefix: str,
    unet: str = _UNET,
    steps: int = 12,
    cfg: float = 1.5,
    references: str | list[str] | None = None,
    match_size: bool = False,
) -> dict:
    """Qwen Image 2.1 still. The default weight is the int8 pipeline UNET."""
    return layouts.qwen_still(
        prompt,
        negative,
        seed=seed,
        prefix=prefix,
        unet=unet,
        steps=steps,
        cfg=cfg,
        references=references,
        match_size=match_size,
    )


def workflow_for(slot: str, spec: dict, *, seed: int | None = None, reference: str | list[str] | None = None) -> dict:
    """Qwen Image 2.1 graph for one T-pose view. Encoder on CPU. A reference is the bible cell."""
    view = next((row for row in views_for(spec) if row["slot"] == slot), None)
    if view is None:
        raise ValueError(f"unknown T-pose slot {slot}")
    extra = spec.get("shape_negative") or ""
    if not isinstance(extra, str):
        raise ValueError("shape_negative must be a string")
    negative = _NEGATIVE
    if extra.strip():
        negative = extra.strip().rstrip(",") + ", " + _NEGATIVE
    negative = _negative_for_slot(slot, negative)
    subject_id = _text(spec, "id")
    prompt = view["prompt"]
    if reference:
        prompt = reference_lead(len(_reference_names(reference))) + prompt
    return qwen_graph(
        prompt,
        negative,
        seed=view["seed"] if seed is None else seed,
        prefix=f"pipeline/{subject_id}-mannequin-tpose-{slot}",
        references=reference,
    )


def front_workflow(spec: dict, *, seed: int = 21) -> dict:
    """Front T-pose graph for one subject."""
    return workflow_for("front", spec, seed=seed)


def selftest() -> list[str]:
    """The pose is shared. Breasts and an hourglass are whatever shape the asset passed in."""
    bad: list[str] = []
    female = {
        "id": "female",
        "label": "female",
        "shape": (
            "The head is a rounded oval only a little wider than the ribcage. "
            "Slim thighs and slim calves. "
            "The head has no ears. Ears are a later piece. "
            "The sides of the head are a smooth unbroken oval, with no ear lobes and no ear bumps. "
            "The widest part of the head is the upper skull, never a lobe beside the jaw. "
            "A female chest with breasts. A narrow waist and an hourglass figure. "
            "The abdomen is slim. The hips are wider than the waist. "
            "Bald. No hair, no circlet, no neckband, no armor, no pants, no boots."
        ),
        "shape_negative": (
            "ears, ear lobes, ear bumps, ear cartilage, visible ear, ear attached to the jaw, lobed skull, "
            "square head, box head, rectangular head, flat chest, missing breasts, "
            "flat plane, flat panel, thick abdomen, barrel torso, wide waist, no waist, rectangular torso, "
            "eyebrows, nose, mouth, lips, hair, circlet, neckband, scarf, scarf tail, hanging cloth, "
            "armor, coat, pants, boots, clothes, weapon, "
            "huge head, giant head, thick thighs, thick calves, long legs, fashion figure"
        ),
    }
    brute = {"id": "brute", "label": "brute", "shape": "A heavy chest and thick arms. Bald."}
    try:
        workflow_for("front", {"id": "brute", "label": "brute"})
        bad.append("a missing shape was accepted")
    except ValueError:
        pass
    slots = [row["slot"] for row in views_for(female)]
    if slots != ["front", "left", "right", "back"]:
        bad.append("T-pose views are not front, left, right, back")
    seen: set[str] = set()
    for row in views_for(female):
        graph = workflow_for(row["slot"], female)
        blob = str(graph)
        if "LoadImage" in blob or "keep picture" in blob.lower():
            bad.append(f"{row['slot']} still copies a plate")
        prompt = graph["4"]["inputs"]["prompt"]
        if "T-pose" not in prompt or "no ears" not in prompt or "hourglass" not in prompt:
            bad.append(f"{row['slot']} prompt dropped a required shape")
        if "feet together" in prompt or "a little away" in prompt:
            bad.append(f"{row['slot']} prompt still asks for the standing pose")
        if "Large rounded head" in prompt or "little wider than the ribcage" not in prompt:
            bad.append(f"{row['slot']} prompt still asks for a giant head")
        if "chibi" in prompt.lower() or "short legs" in prompt.lower():
            bad.append(f"{row['slot']} prompt still asks for a chibi head")
        if "Slim thighs" not in prompt or "slim calves" not in prompt:
            bad.append(f"{row['slot']} prompt dropped the slim legs")
        negative = graph["4"]["inputs"]["negative_prompt"]
        if "small head" in negative or "huge head" not in negative:
            bad.append(f"{row['slot']} negative still wants a large head")
        if "realistic proportions" in negative or "chibi" in negative.lower():
            bad.append(f"{row['slot']} negative still pushes a chibi head")
        if "Shrink the head" in prompt or "Narrow each thigh" in prompt:
            bad.append(f"{row['slot']} prompt already contains a retry sentence")
        if graph["1"]["inputs"]["device"] != "cpu":
            bad.append(f"{row['slot']} encoder is not on CPU")
        prefix = graph["7"]["inputs"]["filename_prefix"]
        if not prefix.startswith("pipeline/female-mannequin-tpose-"):
            bad.append(f"{row['slot']} prefix is not the subject id")
        if prefix in seen:
            bad.append(f"duplicate prefix {prefix}")
        seen.add(prefix)
    front = workflow_for("front", female)["4"]["inputs"]["prompt"]
    if "facing the camera" not in front or "clear gap" not in front:
        bad.append("front prompt is not a gapped T-pose")
    fresh = shape_for(female, "A clean mannequin with a separated neck so a piece can sit there.")
    if fresh["shape"] == female["shape"] or female["shape"] != (
        "The head is a rounded oval only a little wider than the ribcage. "
        "Slim thighs and slim calves. "
        "The head has no ears. Ears are a later piece. "
        "The sides of the head are a smooth unbroken oval, with no ear lobes and no ear bumps. "
        "The widest part of the head is the upper skull, never a lobe beside the jaw. "
        "A female chest with breasts. A narrow waist and an hourglass figure. "
        "The abdomen is slim. The hips are wider than the waist. "
        "Bald. No hair, no circlet, no neckband, no armor, no pants, no boots."
    ):
        bad.append("a new shape rewrote the fixture")
    if "separated neck" not in workflow_for("front", fresh)["4"]["inputs"]["prompt"]:
        bad.append("a new shape did not reach the still")
    if shape_for(female, None) is not female:
        bad.append("an empty override copied the subject")
    for refused in (
        female["shape"],
        "Shoulders wider than the ribcage, and a narrow waist.",
        *_MISSED_SHAPES,
    ):
        try:
            shape_for(female, refused)
        except ValueError:
            continue
        bad.append("a failed sentence was accepted")
    capped = dict(female)
    capped["measures"] = [{"id": "head", "view": "front", "min": 0.73, "max": 1.2}]
    capped["shape_negative"] = female["shape_negative"]
    relaxed = shape_for(capped, None)
    if "huge head" in relaxed["shape_negative"] or "giant head" in relaxed["shape_negative"]:
        bad.append("a head minimum kept a giant-head ban")
    if "thick calves" not in relaxed["shape_negative"] or "ears" not in relaxed["shape_negative"]:
        bad.append("a head minimum dropped a real ban")
    if "huge head" not in capped["shape_negative"]:
        bad.append("the subject negative was rewritten")
    if "huge head" in workflow_for("front", relaxed)["4"]["inputs"]["negative_prompt"]:
        bad.append("a relaxed negative still banned a large head")
    legged = dict(capped)
    legged["measures"] = list(capped["measures"]) + [{"id": "thigh", "view": "front", "min": 0.44, "max": 0.5}]
    legged_out = shape_for(legged, None)
    if "fashion figure" in legged_out["shape_negative"] or "long legs" in legged_out["shape_negative"]:
        bad.append("a thigh minimum kept a thin-leg ban")
    if "thick calves" not in legged_out["shape_negative"] or "huge head" in legged_out["shape_negative"]:
        bad.append("a thigh minimum dropped a real ban or kept a giant head")
    if "fashion figure" not in legged["shape_negative"]:
        bad.append("the subject negative was rewritten")
    locked = dict(female)
    locked["pixels"] = {"front": "stand.png"}
    locked["plates"] = {"front": "tpose.png"}
    front_row = views_for(locked)[0]
    if front_row["pixel"] != "stand.png" or front_row["plate"] != "tpose.png":
        bad.append("the standing lock was used as the T-pose source")
    if match_facing("front") != "down" or match_facing("back") != "up":
        bad.append("a front plate was graded as a side")
    if match_facing("left") != "right" or match_facing("right") != "left":
        bad.append("a side plate was graded toward the wrong edge")
    front_prompt = workflow_for("front", female)["4"]["inputs"]["prompt"]
    if "flat magenta background" not in front_prompt or "not pink" not in front_prompt:
        bad.append("the still paints the figure the same color as the plate")
    if "screen right" not in workflow_for("left", female)["4"]["inputs"]["prompt"]:
        bad.append("left prompt does not face screen right")
    left_prompt = workflow_for("left", female)["4"]["inputs"]["prompt"]
    left_negative = workflow_for("left", female)["4"]["inputs"]["negative_prompt"]
    if "near hand is large" in left_prompt or "small hand" not in left_prompt or "not a bar" not in left_prompt:
        bad.append("left prompt is not an orthographic profile")
    if "thin horizontal line" in left_prompt:
        bad.append("left prompt still asks for a bar arm")
    if "arm pointing forward" in left_negative or "bar arm" not in left_negative:
        bad.append("left negative still bans the near arm or allows a bar")
    if "arm pointing forward" not in workflow_for("front", female)["4"]["inputs"]["negative_prompt"]:
        bad.append("front negative dropped the pointing ban")
    right_prompt = workflow_for("right", female)["4"]["inputs"]["prompt"]
    if "screen left" not in right_prompt or "mirror of the left view" not in right_prompt:
        bad.append("right prompt does not mirror the left view")
    back_prompt = workflow_for("back", female)["4"]["inputs"]["prompt"]
    back_negative = workflow_for("back", female)["4"]["inputs"]["negative_prompt"]
    if "No face" not in back_prompt or "breasts are hidden" not in back_prompt:
        bad.append("back prompt still shows the chest")
    if _FRONT_CHEST in back_prompt or "toes forward" in back_prompt:
        bad.append("back prompt still asks for a front")
    if "flat chest" in back_negative or "missing breasts" in back_negative:
        bad.append("back negative still demands a visible chest")
    if "front view" not in back_negative:
        bad.append("back negative still allows a front view")
    if _FRONT_CHEST not in workflow_for("front", female)["4"]["inputs"]["prompt"]:
        bad.append("front prompt hid the chest")
    if "missing breasts" not in workflow_for("front", female)["4"]["inputs"]["negative_prompt"]:
        bad.append("front negative dropped the chest")
    sheet_ban = sheet_negative(female)
    if "missing breasts" in sheet_ban or "flat chest" in sheet_ban:
        bad.append("a turnaround sheet still demands a visible chest")
    if "huge head" not in sheet_ban:
        bad.append("a turnaround sheet dropped a real ban")
    brute_prompt = workflow_for("front", brute)["4"]["inputs"]["prompt"].lower()
    brute_negative = workflow_for("front", brute)["4"]["inputs"]["negative_prompt"].lower()
    for word in ("breast", "hourglass", "female"):
        if word in brute_prompt or word in brute_negative:
            bad.append(f"a brute prompt inherited {word}")
    if "t-pose" not in brute_prompt:
        bad.append("a brute prompt dropped the shared pose")
    if not workflow_for("front", brute)["7"]["inputs"]["filename_prefix"].startswith("pipeline/brute-"):
        bad.append("a brute graph used another subject's prefix")
    if workflow_for("front", female)["2"]["inputs"]["unet_name"] != _UNET:
        bad.append("the default still left the int8 weight")
    wired = workflow_for("front", female, reference="female-bible-down.png")
    encoded = wired["4"]["inputs"]
    if encoded.get("images.image_1") != ["8", 0] or encoded.get("vae") != ["3", 0]:
        bad.append("a bible reference was not encoded")
    if wired["5"]["inputs"]["negative"] != ["9", 0] or "vae" in wired["9"]["inputs"]:
        bad.append("the negative encode was shown the reference")
    if wired["8"]["inputs"]["image"] != "female-bible-down.png":
        bad.append("a bible reference dropped its image")
    if not str(encoded["prompt"]).startswith("Picture 1 is the view to draw."):
        bad.append("a bible reference dropped the edit instruction")
    if wired["6"]["inputs"]["vae"] != ["3", 0]:
        bad.append("a referenced still dropped the decode VAE")
    pair = workflow_for("back", female, reference=["female-bible-up.png", "front.png"])
    pair_inputs = pair["4"]["inputs"]
    if pair_inputs.get("images.image_1") != ["8", 0] or pair_inputs.get("images.image_2") != ["10", 0]:
        bad.append("a second reference was not encoded")
    if pair["8"]["inputs"]["image"] != "female-bible-up.png" or pair["10"]["inputs"]["image"] != "front.png":
        bad.append("the view reference was not the first image")
    if pair["5"]["inputs"]["negative"] != ["9", 0] or "vae" in pair["9"]["inputs"] or "images.image_1" in pair["9"]["inputs"]:
        bad.append("the negative encode was shown a second reference")
    if not str(pair_inputs["prompt"]).startswith("Picture 1 is the view to draw."):
        bad.append("two references dropped the view instruction")
    if "Do not copy its camera." not in str(pair_inputs["prompt"]):
        bad.append("a second reference was allowed to set the camera")
    if "breasts are hidden" not in str(pair_inputs["prompt"]):
        bad.append("a paired back still asked for a visible chest")
    if pair["2"]["inputs"]["unet_name"] != _UNET:
        bad.append("a paired reference changed the default weight")
    repo = Path(__file__).resolve().parents[4]
    with tempfile.TemporaryDirectory(prefix="wdb-bible-") as tmp:
        dest = Path(tmp) / "front.png"
        try:
            bible_cell(repo, "front", dest)
        except ValueError as exc:
            bad.append(str(exc))
        else:
            with Image.open(dest) as image:
                if image.size != (256, 256):
                    bad.append(f"bible cell is {image.size[0]}x{image.size[1]}")
            keyed = Path(tmp) / "front-keyed.png"
            reference_plate(dest, keyed)
            with Image.open(keyed) as image:
                if image.mode != "RGB" or image.getpixel((0, 0)) != (0, 0, 0):
                    bad.append("a keyed reference kept the magenta plate")
                colors = image.getcolors(maxcolors=image.size[0] * image.size[1]) or []
                if not any(pixel != (0, 0, 0) for _count, pixel in colors):
                    bad.append("a keyed reference deleted the figure")
                if any(pixel == (255, 0, 255) for _count, pixel in colors):
                    bad.append("a keyed reference kept a magenta pixel")
        plain = Path(tmp) / "plain.png"
        kept = Image.new("RGB", (8, 8), (0, 0, 0))
        kept.putpixel((4, 4), (200, 180, 160))
        kept.save(plain)
        reference_plate(plain, Path(tmp) / "plain-keyed.png")
        with Image.open(Path(tmp) / "plain-keyed.png") as image:
            if image.getpixel((4, 4)) != (200, 180, 160) or image.getpixel((0, 0)) != (0, 0, 0):
                bad.append("a black plate was recolored")
    return bad
