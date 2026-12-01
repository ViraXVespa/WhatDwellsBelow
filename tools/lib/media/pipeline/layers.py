"""Restack piece sheets that were shot from one shared animation.

The stand-in draws body, eyes, and coat parented together, then each piece
alone, on the same poses and the same origin. Restack pastes those sheets
at 0,0 in capture order. A fused Pixal mesh is not a layer source. Blender
is not launched.
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw

from . import store

CAPTURE_ORDER = (
    "body", "pants", "boots", "coat", "neckband",
    "eyes", "brows", "nose", "mouth", "ears", "hair",
)
# On for the female bible. Bulk is another body sheet. Skin tone recolors the body sheet.
# A trailing comma is an empty slot. Anchors stay unset: placement is on the model.
_FEMALE_TRAITS = (
    ("eyes", "picker", "default,"),
    ("brows", "picker", "default"),
    ("nose", "picker", "default"),
    ("mouth", "picker", "default"),
    ("ears", "picker", "default"),
    ("hair", "picker", "female-hair"),
    ("bulk", "picker", "default,"),
    ("skin tone", "colour", "default"),
)
_FEMALE_CLOTHES = (
    ("hair", "female-hair"),
    ("neckband", "female-neckband"),
    ("coat", "female-coat"),
    ("pants", "female-pants"),
    ("boots", "female-boots"),
)
_FEMALE_OUTFIT = (
    "Hair with a thin gold band, a short green neckband with no tail, "
    "a maroon coat, dark pants, and brown boots."
)
_FACE_PIECES = ("eyes", "brows", "nose", "mouth", "ears")
STAND_IN = ("body", "eyes", "coat")
_BOB = (0, 4, 8)
STAND_FRAMES = len(_BOB)
_BODY = (186, 140, 110, 255)
_EYES = (20, 40, 90, 255)
_COAT = (120, 32, 48, 255)


def refuse_source(name: str) -> None:
    """A fused clothed mesh is not split into layers."""
    low = Path(name).name.lower()
    if "female" in low and "pixal" in low:
        raise ValueError("a fused mesh is not a layer source")


def layer_name(subject_id: str, piece: str, frame: int) -> str:
    return f"{subject_id}-layer-{piece}-{frame:02d}.png"


def overlay_name(subject_id: str, body: str, frame: int) -> str:
    return f"{subject_id}-overlay-{body}-{frame:02d}.png"


def piece_frame(name: str, frame: int) -> Image.Image:
    """One piece on a transparent 128 frame. Eyes and the coat use the body's bob."""
    if frame < 0 or frame >= len(_BOB):
        raise ValueError(f"missing piece {name}")
    if name not in STAND_IN:
        raise ValueError(f"missing piece {name}")
    image = Image.new("RGBA", (store.CANVAS, store.CANVAS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    bob = _BOB[frame]
    if name == "body":
        draw.rectangle((46, 24 + bob, 82, 112 + bob), fill=_BODY)
    elif name == "eyes":
        draw.rectangle((54, 34 + bob, 60, 40 + bob), fill=_EYES)
        draw.rectangle((68, 34 + bob, 74, 40 + bob), fill=_EYES)
    else:
        draw.rectangle((40, 58 + bob, 88, 100 + bob), fill=_COAT)
    return image


def restack(sheets: list[Image.Image]) -> Image.Image:
    """Paste each sheet at 0,0. Later sheets cover earlier ones."""
    if not sheets:
        raise ValueError("missing piece")
    size = sheets[0].size
    if size != (store.CANVAS, store.CANVAS):
        raise ValueError(f"sheet is {size[0]}x{size[1]}")
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    for sheet in sheets:
        if sheet.mode != "RGBA" or sheet.size != size:
            raise ValueError(f"sheet is {sheet.size[0]}x{sheet.size[1]}")
        canvas.alpha_composite(sheet)
    return canvas


def combined_frame(frame: int) -> Image.Image:
    """The full stack for this pose, in capture order."""
    sheets = [piece_frame(name, frame) for name in STAND_IN]
    try:
        return restack(sheets)
    finally:
        for sheet in sheets:
            sheet.close()


def female_records() -> dict:
    """Trait rows, the default preset, and the capture order. No art and no mesh."""
    categories = [
        {"category": name, "control": control, "options": options, "on": True}
        for name, control, options in _FEMALE_TRAITS
    ]
    choices = ", ".join(
        [f"{name}:{option}" for name, option in _FEMALE_CLOTHES]
        + [f"{name}:default" for name in ("eyes", "brows", "nose", "mouth", "ears", "bulk")]
        + ["skin tone:default"]
    )
    return {
        "categories": categories,
        "preset": {"name": "default", "choices": choices},
        "capture_order": list(CAPTURE_ORDER),
        "pieces": list(_FACE_PIECES),
        "body_type": "female",
        "outfit": _FEMALE_OUTFIT,
    }


def apply_female_records(doc: dict) -> None:
    """Record the bible categories on the female character. Paperdoll offsets stay empty."""
    if doc.get("id") != "female" or doc.get("type") != "character":
        raise ValueError("these records belong on the female character")
    records = female_records()
    traits = doc["sections"]["traits"]["data"]
    defaults = doc["sections"]["defaults"]["data"]
    if not isinstance(traits, dict) or not isinstance(defaults, dict):
        raise ValueError("traits or defaults data is missing")
    traits["categories"] = records["categories"]
    defaults["presets"] = [dict(records["preset"])]
    defaults["capture_order"] = list(records["capture_order"])
    defaults["outfit"] = records["outfit"]
    defaults.pop("start_weapon", None)
    doc["sections"]["model"]["data"]["pieces"] = list(records["pieces"])
    doc["sections"]["details"]["data"]["body_type"] = records["body_type"]
    equipment = doc["sections"]["equipment"]["data"]
    if isinstance(equipment, dict):
        equipment.pop("paperdoll", None)


def summary_lines(doc: dict) -> list[str]:
    """Plain lines for pipeline show. Empty when the subject has no customization records."""
    lines: list[str] = []
    traits = ((doc.get("sections") or {}).get("traits") or {}).get("data") or {}
    categories = traits.get("categories") if isinstance(traits, dict) else None
    if isinstance(categories, list):
        names = [
            str(row["category"])
            for row in categories
            if isinstance(row, dict) and row.get("on") and row.get("category")
        ]
        if names:
            lines.append("categories " + ", ".join(names))
    defaults = ((doc.get("sections") or {}).get("defaults") or {}).get("data") or {}
    if isinstance(defaults, dict):
        presets = defaults.get("presets")
        if isinstance(presets, list) and presets and isinstance(presets[0], dict) and presets[0].get("name"):
            choices = presets[0].get("choices") or ""
            lines.append(f"preset {presets[0]['name']} {choices}".rstrip())
        order = defaults.get("capture_order")
        if isinstance(order, list) and order:
            lines.append("capture " + ", ".join(str(part) for part in order))
    return lines


def capture_order(pieces: set[str]) -> list[str]:
    """Known pieces in capture order. An unknown name fails."""
    if not pieces:
        raise ValueError("missing piece")
    unknown = sorted(pieces - set(CAPTURE_ORDER))
    if unknown:
        raise ValueError(f"missing piece {unknown[0]}")
    return [name for name in CAPTURE_ORDER if name in pieces]


def selftest() -> list[str]:
    """Parented stand-ins. Restack matches the combined frames. Blender is not launched."""
    bad: list[str] = []
    opened: list[Image.Image] = []
    try:
        combined = []
        isolated: dict[str, list[Image.Image]] = {name: [] for name in STAND_IN}
        for frame in range(len(_BOB)):
            for name in STAND_IN:
                isolated[name].append(piece_frame(name, frame))
            combined.append(restack([isolated[name][frame] for name in STAND_IN]))
        opened.extend(combined)
        for frames in isolated.values():
            opened.extend(frames)
        for frame, image in enumerate(combined):
            stacked = restack([isolated[name][frame] for name in STAND_IN])
            opened.append(stacked)
            if stacked.tobytes() != image.tobytes():
                bad.append("restack missed the combined frame")
                break
        if combined[0].tobytes() == combined[1].tobytes():
            bad.append("the stack did not move")
        eye = isolated["eyes"][0]
        moved = isolated["eyes"][1]
        if eye.getpixel((57, 36))[3] == 0 or moved.getpixel((57, 36))[3] != 0:
            bad.append("eyes did not move with the body")
        if moved.getpixel((57, 40))[3] == 0:
            bad.append("eyes left the body")
        wrong = restack([isolated[name][0] for name in ("eyes", "body", "coat")])
        opened.append(wrong)
        if wrong.tobytes() == combined[0].tobytes():
            bad.append("capture order did not matter")
        if combined[0].getpixel((57, 36))[:3] != _EYES[:3]:
            bad.append("the eyes were covered")
        if wrong.getpixel((57, 36))[:3] == _EYES[:3]:
            bad.append("a later body did not cover the eyes")
        try:
            piece_frame("hoop", 0)
            bad.append("a missing piece was drawn")
        except ValueError:
            pass
        try:
            capture_order(set())
            bad.append("an empty stack was accepted")
        except ValueError:
            pass
        try:
            refuse_source("female-pixal-4view-tex_00001_.glb")
            bad.append("the fused mesh was accepted")
        except ValueError:
            pass
        try:
            refuse_source("female-hunyuan-body.glb")
        except ValueError:
            bad.append("the kept body was refused")
        try:
            refuse_source("pixal-sphere.glb")
        except ValueError:
            bad.append("a pixal name without the female mesh was refused")
    finally:
        for image in opened:
            image.close()
    records = female_records()
    on = [row["category"] for row in records["categories"] if row["on"]]
    if on != ["eyes", "brows", "nose", "mouth", "ears", "hair", "bulk", "skin tone"]:
        bad.append("the female categories drifted")
    bulk = next(row for row in records["categories"] if row["category"] == "bulk")
    eyes = next(row for row in records["categories"] if row["category"] == "eyes")
    tone = next(row for row in records["categories"] if row["category"] == "skin tone")
    if bulk["control"] != "picker" or eyes["options"].split(",")[-1].strip() or bulk["options"].split(",")[-1].strip():
        bad.append("bulk or the empty eye slot was not a picker of sheets")
    if tone["control"] != "colour":
        bad.append("skin tone was not a recolor")
    if any("x" in row or "y" in row for row in records["categories"]):
        bad.append("a trait anchor was invented")
    if records["capture_order"] != list(CAPTURE_ORDER):
        bad.append("the capture order drifted")
    choices = records["preset"]["choices"]
    if records["preset"]["name"] != "default":
        bad.append("the default preset was renamed")
    for token in ("female-hair", "female-neckband", "female-coat", "female-pants", "female-boots"):
        if token not in choices:
            bad.append("a clothes record left the default preset")
            break
    if "hoop" in choices or "female-hoops" in choices:
        bad.append("hoops were recorded as clothes")
    if "slider" in {row["control"] for row in records["categories"]}:
        bad.append("a trait used a scale")
    sample = {
        "sections": {
            "traits": {"data": {"categories": records["categories"]}},
            "defaults": {"data": {"presets": [records["preset"]], "capture_order": records["capture_order"]}},
        }
    }
    lines = summary_lines(sample)
    if not lines or not lines[0].startswith("categories eyes, brows") or not any(line.startswith("preset default ") for line in lines):
        bad.append("show did not list the categories and the preset")
    if not any(line.startswith("capture body, pants, boots, coat, neckband, eyes") for line in lines):
        bad.append("show did not list the capture order")
    if summary_lines({"sections": {}}) :
        bad.append("an empty subject printed customization lines")
    held = {
        "id": "female",
        "type": "character",
        "sections": {
            "traits": {"data": {}},
            "defaults": {"data": {"outfit": "keep", "start_weapon": "sword"}},
            "model": {"data": {}},
            "details": {"data": {}},
            "equipment": {"data": {"paperdoll": [{"slot": "body", "x": 3}]}},
            "body": {"data": {"shape": "kept"}},
        },
    }
    apply_female_records(held)
    if held["sections"]["body"]["data"]["shape"] != "kept":
        bad.append("the records rewrote the body")
    if held["sections"]["equipment"]["data"].get("paperdoll"):
        bad.append("the records invented a paperdoll offset")
    if "start_weapon" in held["sections"]["defaults"]["data"]:
        bad.append("the records kept a start weapon")
    if held["sections"]["defaults"]["data"]["outfit"] != _FEMALE_OUTFIT:
        bad.append("the outfit text changed")
    try:
        apply_female_records({"id": "goblin", "type": "enemy", "sections": {}})
        bad.append("enemy records used the female table")
    except ValueError:
        pass
    return bad
