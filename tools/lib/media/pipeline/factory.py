"""Still, pixel, sheet, and compare. The subject's saved workflow, then deterministic finish.

A recipe is ``data/pipeline/prompts/recipes/<type>/<step>.json``: the workflow,
the prompt layer, and the checklist role. Character body and model reuse the
T-pose graph. Every other generate, tune, variant, and icon step has its own
prompt on that same Qwen Image 2.1 int8 graph. Those roles are isolated, fill,
plan, or place, not the mannequin checklist. The text encoder stays on CPU.
Pixel finish is nearest integer downscale, a palette snap, and hard alpha.
Ship size stays 128. A picture step generates at 256, then that downscale.

``--dry-run`` writes a plate and does not call Comfy. A real still fails if
Comfy is down. This module does not start Comfy.
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageChops, ImageFilter

from imglib import color, geom
from imglib.key import key_to_alpha

from . import comfy_run, layouts, smooth, store

SCHEMA = "wdb.recipe/1"
_BUNDLED = Path(__file__).resolve().parents[4] / "data" / "pipeline" / "prompts" / "recipes"
FOE_TYPES = ("enemy", "sub-boss", "boss")
FOE_STILL_STEP = "description"
_FOE_WITH_SPRITE = (
    "Picture 1 is the creature to redraw. Keep its species, weapon, colours, and amount of detail. "
    "Do not copy the person."
)
_FOE_STYLE_ONLY = "The pictures are style only. Do not copy the person."


def recipes_dir(root: Path) -> Path:
    """Recipes shipped with the tool. A store that has its own copy wins."""
    local = root / "data" / "pipeline" / "prompts" / "recipes"
    if local.is_dir() and any(local.glob("*/*.json")):
        return local
    return _BUNDLED


def ready_keys(root: Path | None = None) -> set[str]:
    base = recipes_dir(root) if root is not None else _BUNDLED
    if not base.is_dir():
        return set()
    return {f"{path.parent.name}/{path.stem}" for path in base.glob("*/*.json")}


def load_recipe(root: Path, type_name: str, step: str) -> dict:
    path = recipes_dir(root) / type_name / f"{step}.json"
    if not path.is_file():
        raise ValueError(f"no recipe for {type_name}/{step}")
    doc = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(doc, dict) or doc.get("schema") != SCHEMA:
        raise ValueError(f"recipe {type_name}/{step} is not {SCHEMA}")
    if doc.get("workflow") != "qwen-image-2.1-int8":
        raise ValueError(f"recipe {type_name}/{step} needs the Qwen Image 2.1 graph")
    if doc.get("prompt_from") != "tpose" and not str(doc.get("prompt") or "").strip():
        raise ValueError(f"recipe {type_name}/{step} needs a prompt")
    return doc


def _gen(root: Path, name: str) -> Path:
    path = store.wip_dir(root) / "gen" / name
    path.parent.mkdir(parents=True, exist_ok=True)
    return path


def _plate(path: Path, size: int, rgb: tuple[int, int, int]) -> Path:
    """A clear plate with one opaque block. Dry-run only. Not a generated still."""
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    pixels = im.load()
    x0, x1 = size // 3, (2 * size) // 3
    y0, y1 = size // 5, (4 * size) // 5
    for y in range(y0, y1):
        for x in range(x0, x1):
            pixels[x, y] = (*rgb, 255)
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path)
    return path


def _source_edge(doc: dict) -> int:
    scale = int(doc.get("draw_scale") or 1)
    if scale not in (1, 2, 4):
        raise ValueError(f"draw scale {scale} is not 1, 2, or 4")
    return store.CANVAS * scale


def foe_still(doc: dict, step: str) -> bool:
    """The enemy identity still. Portrait and variant stay on their own recipes."""
    return doc.get("type") in FOE_TYPES and step == FOE_STILL_STEP


def foe_sprite(root: Path, subject_id: str) -> Path | None:
    """The live front-facing roster sprite. None when this id has no folder."""
    path = root / "assets" / "sprites" / "enemies" / subject_id / "idle_down.png"
    return path if path.is_file() else None


def foe_lead(has_sprite: bool) -> str:
    """Style note in front of the recipe. This is not the character pose lead."""
    return _FOE_WITH_SPRITE if has_sprite else _FOE_STYLE_ONLY


def foe_plan(root: Path, subject_id: str) -> dict:
    """Which pictures a foe still would attach. Does not crop, upload, or write.

    A live sprite is the only picture. Bible cells are people, and this model copies a picture it is shown.
    """
    sprite = foe_sprite(root, subject_id)
    cells = () if sprite is not None else ("front", "left", "back", "right")
    return {"sprite": sprite, "cells": cells, "lead": foe_lead(sprite is not None)}


def creature_plate(sprite: Path, dest: Path) -> Path:
    """Nearest-scale the live sprite onto a black picture-size plate. The sprite file stays."""
    if not sprite.is_file():
        raise ValueError(f"no sprite {sprite}")
    image = Image.open(sprite)
    try:
        rgba = image.convert("RGBA")
        side = store.PICTURE
        if rgba.size != (side, side):
            rgba = geom.scale_nearest(rgba, size=(side, side))
        plate = Image.new("RGB", (side, side), (0, 0, 0))
        plate.paste(rgba, mask=rgba.getchannel("A"))
    finally:
        image.close()
    dest.parent.mkdir(parents=True, exist_ok=True)
    plate.save(dest)
    return dest


def foe_files(root: Path, subject_id: str, dest_dir: Path) -> list[Path]:
    """Picture 1 is the live sprite when it exists. That still does not attach bible cells.

    The sprite is not keyed and is not written. A foe with no sprite still gets keyed cells in dest_dir.
    """
    plan = foe_plan(root, subject_id)
    if plan["sprite"] is not None:
        return [plan["sprite"]]
    files: list[Path] = []
    dest_dir.mkdir(parents=True, exist_ok=True)
    for slot in plan["cells"]:
        raw = dest_dir / f"style-{slot}.png"
        keyed = dest_dir / f"style-{slot}-keyed.png"
        smooth.bible_cell(root, slot, raw)
        smooth.reference_plate(raw, keyed)
        files.append(keyed)
    return files


def foe_clip_prompt(action: str, facing: str) -> str:
    """Seed text for one enemy clip. No character outfit lines and no walk lock."""
    motion = " ".join(str(action or "walk").split()) or "walk"
    face = " ".join(str(facing or "down").split()) or "down"
    return (
        f"The creature in this still, {motion}, facing {face}. "
        "Copy this creature. Keep its species, weapon, colours, and amount of detail. "
        "Do not turn it into a person. Flat magenta background. No text."
    )


def graph_for(
    root: Path,
    doc: dict,
    recipe: dict,
    *,
    step: str,
    seed: int,
    prompt: str | None,
    negative: str | None,
    steps: int | None,
    reference: str | list[str] | None = None,
    prefix: str | None = None,
    preface: str | None = None,
    match_size: bool | None = None,
) -> dict:
    """The subject's picture workflow. Does not run it. reference is a Comfy input name.

    The saved model, cfg, and denoise stay. steps is written only when the caller sends one.
    """
    if recipe.get("prompt_from") == "tpose":
        record = dict(store.asset_record(doc))
        record["id"] = doc["id"]
        record.setdefault("label", str(doc.get("name") or doc["id"]))
        built = smooth.workflow_for("front", record, seed=seed, reference=reference)
        spoken = str(built["4"]["inputs"]["prompt"])
        banned = str(built["4"]["inputs"]["negative_prompt"])
        extra = (recipe.get("layers") or {}).get("extra")
        if isinstance(extra, str) and extra.strip():
            spoken = spoken.rstrip() + " " + extra.strip()
        if prompt:
            text = prompt
            if reference:
                count = 1 if isinstance(reference, str) else len(reference)
                lead = smooth.reference_lead(count)
                if not text.startswith(lead[:24]):
                    text = lead + text
            spoken = text
        if negative:
            banned = negative
    else:
        spoken = prompt if prompt else str(recipe["prompt"])
        banned = negative if negative else str(recipe.get("negative") or "")
    vision_only = False
    if preface:
        head = " ".join(preface.split())
        if head and not spoken.startswith(head[:24]):
            spoken = head + " " + spoken
        # The creature plate stays a text-encoder picture. A VAE latent would splice its pixels.
        vision_only = "Picture 1 is the creature" in head
    sized = bool(reference) if match_size is None else match_size
    return layouts.qwen_still(
        spoken,
        banned,
        seed=seed,
        prefix=prefix or f"pipeline/{doc['id']}-{step}",
        layout=layouts.subject_layout(str(doc["type"])),
        unet=None,
        steps=steps,
        cfg=None,
        references=reference if isinstance(reference, (str, list)) else None,
        match_size=sized,
        vision_only=vision_only,
    )


def make_still(
    root: Path, subject_id: str, step: str, *, count: int = 1, dry: bool = False,
    seed: int | None = None, prompt: str | None = None, negative: str | None = None, steps: int | None = None,
    server: str | None = None,
) -> list[Path]:
    if count < 1 or count > 6:
        raise ValueError("count must be from 1 to 6")
    doc = store.load_subject(root, subject_id)
    recipe = load_recipe(root, doc["type"], step)
    edge = _source_edge(doc)
    paths: list[Path] = []
    reference = None
    preface = None
    sized: bool | None = None
    foe = foe_still(doc, step)
    if foe and not dry:
        style_dir = store.wip_dir(root) / "gen" / f"{subject_id}-style"
        files = foe_files(root, subject_id, style_dir)
        if files and files[0].name == "idle_down.png":
            files = [creature_plate(files[0], style_dir / "creature-plate.png"), *files[1:]]
        host = server or comfy_run.SERVER
        reference = [comfy_run.upload_image(host, path) for path in files]
        preface = foe_plan(root, subject_id)["lead"]
        sized = False
    for index in range(count):
        leaf = f"{subject_id}-{step}-front-still-{index + 1}.png" if foe else f"{subject_id}-{step}-still-{index + 1}.png"
        dest = _gen(root, leaf)
        if dry:
            paths.append(_plate(dest, edge, (180, 140, 110)))
            continue
        if reference is None and doc["id"] == "female" and recipe.get("prompt_from") == "tpose":
            gen = root / "data" / "pipeline" / "wip" / "gen"
            cell = gen / "female-bible-front.png"
            smooth.bible_cell(root, "front", cell)
            reference = comfy_run.upload_image(
                server or comfy_run.SERVER,
                smooth.reference_plate(cell, gen / "female-bible-front-keyed.png"),
            )
        graph = graph_for(
            root, doc, recipe, step=step, seed=(seed if seed is not None else 21 + index),
            prompt=prompt, negative=negative, steps=steps, reference=reference,
            prefix=f"pipeline/{subject_id}-{step}-{index + 1}",
            preface=preface, match_size=sized,
        )
        paths.append(comfy_run.run(server or comfy_run.SERVER, graph, dest))
    return paths


def make_variant(root: Path, subject_id: str, source: Path, text: str, *, step: str = "traits", dry: bool = False, seed: int = 21) -> Path:
    change = " ".join(text.split())
    if not change:
        raise ValueError("variant text is required")
    if not source.is_file():
        raise ValueError(f"no picture {source}")
    doc = store.load_subject(root, subject_id)
    recipe = load_recipe(root, doc["type"], step)
    dest = _gen(root, f"{subject_id}-{step}-variant.png")
    if dry:
        return _plate(dest, _source_edge(doc), (140, 110, 80))
    prompt = str(recipe.get("prompt") or "The same picture.") + " " + change
    negative = str(recipe.get("negative") or "")
    keyed = _gen(root, f"{subject_id}-{step}-variant-ref.png")
    ref_name = comfy_run.upload_image(comfy_run.SERVER, smooth.reference_plate(source, keyed))
    graph = layouts.qwen_still(
        prompt, negative, seed=seed, prefix=f"pipeline/{subject_id}-{step}-variant",
        layout=layouts.subject_layout(str(doc["type"]), edit=True),
        unet=None, steps=None, cfg=None, references=ref_name, match_size=True,
    )
    return comfy_run.run(comfy_run.SERVER, graph, dest)


def make_pixel(root: Path, subject_id: str, image: Path, *, size: int = store.CANVAS) -> Path:
    """Integer downscale to the ship size, palette snap, hard alpha."""
    if size != store.CANVAS:
        raise ValueError(f"ship size is {store.CANVAS}")
    if not image.is_file():
        raise ValueError(f"no picture {image}")
    im = Image.open(image).convert("RGBA")
    if im.getextrema()[3][0] == 255:
        im = key_to_alpha(im)
    if im.width % size or im.height % size:
        raise ValueError(f"{im.size[0]}x{im.size[1]} is not an integer multiple of {size}")
    if im.width // size != im.height // size:
        raise ValueError(f"{im.size[0]}x{im.size[1]} does not scale to a square of {size}")
    small = im if im.size == (size, size) else geom.scale_nearest(im, size=(size, size))
    snapped = color.quantize_palette(small, 16)
    finished = geom.alpha_policy(snapped, "hard")
    dest = _gen(root, f"{subject_id}-pixel.png")
    finished.save(dest)
    return dest


def make_icon(root: Path, subject_id: str, *, step: str = "portrait", dry: bool = False, image: Path | None = None) -> Path:
    if image is None:
        made = make_still(root, subject_id, step, count=1, dry=dry)
        image = made[0]
    return make_pixel(root, subject_id, image)


def pixel_frames(root: Path, subject_id: str) -> list[Path]:
    """Ship-size pixel frames already written for this subject."""
    folder = store.wip_dir(root) / "gen"
    if not folder.is_dir():
        return []
    out = []
    for path in sorted(folder.glob(f"{subject_id}-pixel*.png")):
        with Image.open(path) as im:
            if im.size == (store.CANVAS, store.CANVAS):
                out.append(path)
    return out


def make_sheet(root: Path, subject_id: str, images: list[Path], *, clip: str = "idle") -> tuple[Path, dict]:
    """One horizontal strip. Frame rects match content_pack.frame_rect."""
    if not images:
        raise ValueError("sheet needs at least one frame")
    frames: list[Image.Image] = []
    try:
        frames = [Image.open(path).convert("RGBA") for path in images]
        size = store.CANVAS
        for frame in frames:
            if frame.size != (size, size):
                raise ValueError(f"sheet frame is {frame.size[0]}x{frame.size[1]}, not {size}")
        sheet = Image.new("RGBA", (size * len(frames), size), (0, 0, 0, 0))
        for index, frame in enumerate(frames):
            sheet.paste(frame, (index * size, 0))
    finally:
        for frame in frames:
            frame.close()
    dest = _gen(root, f"{subject_id}-{clip}-sheet.png")
    sheet.save(dest)
    rel = dest.relative_to(root).as_posix()
    spec = {"count": len(frames), "columns": len(frames), "w": size, "h": size, "origin": [0, 0]}
    doc = store.load_subject(root, subject_id)
    data = doc["sections"]["animation"]["data"]
    if not isinstance(data, dict):
        data = {}
        doc["sections"]["animation"]["data"] = data
    held = data.get("frames") if isinstance(data.get("frames"), dict) else {}
    held[clip] = spec
    sheets = [item for item in (data.get("sheets") or []) if isinstance(item, (str, dict)) and item != rel]
    sheets.append(rel)
    data["frames"] = held
    data["sheets"] = sheets
    store.save_subject(root, doc, propagate=False)
    return dest, spec


def _fit(im: Image.Image, size: tuple[int, int]) -> Image.Image:
    if im.size == size:
        return im
    if im.width >= size[0]:
        if not im.width or im.width % size[0] or im.height % size[1] or (im.width // size[0]) != (im.height // size[1]):
            raise ValueError(f"{im.size[0]}x{im.size[1]} does not fit {size[0]}x{size[1]} on an integer scale")
    elif not im.width or size[0] % im.width or size[1] % im.height or (size[0] // im.width) != (size[1] // im.height):
        raise ValueError(f"{im.size[0]}x{im.size[1]} does not fit {size[0]}x{size[1]} on an integer scale")
    return geom.scale_nearest(im, size=size)


# Source frame, clay render, and a pixel that belongs to both borders.
# The stroke sits just outside the keyed pixels and follows that silhouette.
# A full-bleed plate has no outside pixel, so the stroke falls back to the image edge.
SOURCE_BORDER = (255, 0, 0, 255)
RENDER_BORDER = (0, 255, 0, 255)
SHARED_BORDER = (255, 255, 0, 255)


def _border_width(size: tuple[int, int]) -> int:
    # One pixel of a 128 frame. A scaled plate keeps that same edge.
    return max(1, min(size) // 128)


def _keyed_mask(im: Image.Image) -> Image.Image:
    return im.getchannel("A").point(lambda value: 255 if value >= 128 else 0)


def _edge_mask(mask: Image.Image, width: int) -> Image.Image:
    grown = mask.filter(ImageFilter.MaxFilter(width * 2 + 1))
    return ImageChops.multiply(grown, ImageChops.invert(mask))


def _paint(
    pixels: object,
    x: int,
    y: int,
    color: tuple[int, int, int, int],
    occupied: set[tuple[int, int]],
) -> None:
    if (x, y) in occupied:
        pixels[x, y] = SHARED_BORDER
    else:
        pixels[x, y] = color
        occupied.add((x, y))


def _paint_mask(
    target: Image.Image,
    mask: Image.Image,
    color: tuple[int, int, int, int],
    occupied: set[tuple[int, int]],
) -> int:
    pixels = target.load()
    src = mask.load()
    painted = 0
    width, height = target.size
    for y in range(height):
        for x in range(width):
            if not src[x, y]:
                continue
            _paint(pixels, x, y, color, occupied)
            painted += 1
    return painted


def _paint_edge_frame(
    target: Image.Image,
    width: int,
    color: tuple[int, int, int, int],
    occupied: set[tuple[int, int]],
) -> None:
    pixels = target.load()
    w, h = target.size
    for y in range(h):
        for x in range(w):
            if width <= x < w - width and width <= y < h - width:
                continue
            _paint(pixels, x, y, color, occupied)


def _apply_edge(
    target: Image.Image,
    source: Image.Image,
    color: tuple[int, int, int, int],
    occupied: set[tuple[int, int]],
) -> int:
    mask = _keyed_mask(source)
    if mask.getbbox() is None:
        return 0
    painted = _paint_mask(target, _edge_mask(mask, _border_width(target.size)), color, occupied)
    if painted == 0:
        _paint_edge_frame(target, _border_width(target.size), color, occupied)
    return painted


def _stamp_borders(target: Image.Image, ref: Image.Image, render: Image.Image) -> None:
    occupied: set[tuple[int, int]] = set()
    _apply_edge(target, ref, SOURCE_BORDER, occupied)
    _apply_edge(target, render, RENDER_BORDER, occupied)


def make_compare(root: Path, subject_id: str, ref: Path, render: Path, out: Path) -> tuple[Path, Path]:
    """50% overlay of the reference on the render, plus a side-by-side.

    The overlay traces the keyed edge of the source frame in #FF0000 and the
    render in #00FF00. A pixel in both edges is #FFFF00. The side-by-side is unmarked.
    """
    if not ref.is_file() or not render.is_file():
        raise ValueError("compare needs a reference and a render")
    base = Image.open(render).convert("RGBA")
    fitted = _fit(Image.open(ref).convert("RGBA"), base.size)
    red, green, blue, alpha = fitted.split()
    top = Image.merge("RGBA", (red, green, blue, alpha.point(lambda value: value // 2)))
    overlay = Image.alpha_composite(base, top)
    _stamp_borders(overlay, fitted, base)
    side = Image.new("RGBA", (base.width * 2, base.height), (0, 0, 0, 0))
    side.paste(fitted, (0, 0))
    side.paste(base, (base.width, 0))
    if not out.is_absolute():
        out = root / out
    out.parent.mkdir(parents=True, exist_ok=True)
    beside = out.with_name(out.stem + "-side" + out.suffix)
    overlay.save(out)
    side.save(beside)
    return out, beside


def _recipe_cases() -> list[str]:
    """Every generate, tune, variant, and icon step has a recipe. Non-character roles are not the mannequin checklist."""
    bad: list[str] = []
    from media.studio import registry as reg

    checks = json.loads((_BUNDLED.parent / "vision-checks.json").read_text(encoding="utf-8"))
    known = set(checks["roles"])
    root = Path("wdb-missing-recipe-root")
    for type_name, spec in reg.TYPES.items():
        for step, st in spec["steps"].items():
            if not any(reg.ACTIONS[action].get("recipe") for action in st["actions"]):
                continue
            key = f"{type_name}/{step}"
            try:
                doc = load_recipe(root, type_name, step)
            except ValueError as exc:
                bad.append(f"{key}: {exc}")
                continue
            role = doc.get("role")
            if role and role not in known:
                bad.append(f"{key} role {role} is unknown")
            if type_name != "character" and str(role).startswith("mannequin"):
                bad.append(f"{key} uses a mannequin checklist")
    return bad


def selftest() -> list[str]:
    """Pixel, sheet, and compare on a temp subject. No Comfy and no female id."""
    import tempfile

    bad: list[str] = []
    keys = ready_keys()
    for key in ("character/body", "character/model", "character/portrait", "character/traits", "character/defaults", "character/animation"):
        if key not in keys:
            bad.append(f"missing recipe {key}")
    bad.extend(_recipe_cases())
    with tempfile.TemporaryDirectory(prefix="wdb-factory-") as tmp:
        root = Path(tmp)
        doc = store.create_subject(root, "character", "Plate")
        if doc["id"] == "female":
            bad.append("factory subject used female")
            return bad
        try:
            stills = make_still(root, doc["id"], "body", count=1, dry=True)
        except ValueError as exc:
            bad.append(f"still {exc}")
            return bad
        if len(stills) != 1 or not stills[0].is_file():
            bad.append("dry still missing")
        foe = store.create_subject(root, "enemy", "Gob")
        spoken = graph_for(
            root, foe, load_recipe(root, "enemy", "description"), step="description",
            seed=3, prompt=None, negative=None, steps=None,
        )["4"]["inputs"]["prompt"]
        if "magenta" not in spoken:
            bad.append("enemy description lost its prompt")
        material = graph_for(
            root, store.create_subject(root, "biome", "Cave"), load_recipe(root, "biome", "art"),
            step="art", seed=3, prompt=None, negative=None, steps=None,
        )["4"]["inputs"]["prompt"]
        if "magenta" in material.lower():
            bad.append("a tile material asked for magenta")
        wide = _gen(root, "plate-wide.png")
        _plate(wide, 256, (20, 180, 40))
        try:
            pix = make_pixel(root, doc["id"], wide)
        except ValueError as exc:
            bad.append(f"pixel {exc}")
            return bad
        with Image.open(pix) as im:
            if im.size != (128, 128):
                bad.append(f"pixel size {im.size}")
            alpha = set(im.getchannel("A").getdata())
            if not alpha <= {0, 255}:
                bad.append(f"pixel alpha {sorted(alpha)[:6]}")
            if 255 not in alpha:
                bad.append("pixel dropped the figure")
        try:
            _sheet, spec = make_sheet(root, doc["id"], [pix], clip="idle")
        except ValueError as exc:
            bad.append(f"sheet {exc}")
            return bad
        if spec["count"] != 1 or spec["w"] != 128 or spec["origin"] != [0, 0]:
            bad.append(f"sheet spec {spec}")
        other = _gen(root, "plate-other.png")
        _plate(other, 128, (220, 30, 30))
        try:
            over, beside = make_compare(root, doc["id"], other, pix, store.wip_dir(root) / "gen" / f"{doc['id']}-compare.png")
        except ValueError as exc:
            bad.append(f"compare {exc}")
            return bad
        with Image.open(over) as im, Image.open(beside) as side, Image.open(pix) as render:
            if im.size != render.size or side.size != (render.width * 2, render.height):
                bad.append(f"compare sizes {im.size} {side.size}")
            pixel = im.getpixel((64, 64))
            source = render.getpixel((64, 64))
            if not isinstance(pixel, tuple) or pixel == source:
                bad.append("overlay did not mix the reference")
        bad.extend(_border_cases(root, doc["id"]))
    return bad


def _border_cases(root: Path, subject_id: str) -> list[str]:
    """The stroke follows the keyed edge. A bounding-box corner stays clear. A full-bleed plate uses the image edge."""
    bad: list[str] = []
    shape = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    shape_px = shape.load()
    for y in range(8, 51):
        for x in range(30, 34):
            shape_px[x, y] = (255, 255, 255, 255)
    for y in range(30, 34):
        for x in range(8, 51):
            shape_px[x, y] = (255, 255, 255, 255)
    traced = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    _apply_edge(traced, shape, SOURCE_BORDER, set())
    if traced.getpixel((7, 7)) == SOURCE_BORDER:
        bad.append("border used the bounding box")
    if traced.getpixel((31, 7)) != SOURCE_BORDER:
        bad.append("border missed the keyed edge")
    if traced.getpixel((31, 20)) == SOURCE_BORDER:
        bad.append("border covered the keyed figure")
    ref_path = _gen(root, "border-ref.png")
    render_path = _gen(root, "border-render.png")
    ref_im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    render_im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    ref_px = ref_im.load()
    render_px = render_im.load()
    for y in range(8, 41):
        for x in range(8, 41):
            ref_px[x, y] = (20, 40, 200, 255)
    for y in range(12, 49):
        for x in range(18, 51):
            render_px[x, y] = (200, 180, 160, 255)
    ref_im.save(ref_path)
    render_im.save(render_path)
    over, beside = make_compare(
        root, subject_id, ref_path, render_path,
        store.wip_dir(root) / "gen" / f"{subject_id}-border.png",
    )
    with Image.open(over) as im, Image.open(beside) as side:
        colors = set(im.getdata())
        if SOURCE_BORDER not in colors or RENDER_BORDER not in colors or SHARED_BORDER not in colors:
            bad.append("overlay borders missing a color")
        side_colors = set(side.getdata())
        if SOURCE_BORDER in side_colors or RENDER_BORDER in side_colors or SHARED_BORDER in side_colors:
            bad.append("side-by-side drew a border")
        if im.getpixel((24, 24)) in (SOURCE_BORDER, RENDER_BORDER, SHARED_BORDER):
            bad.append("border covered the figure")
    full_ref = _gen(root, "border-full-ref.png")
    full_render = _gen(root, "border-full-render.png")
    Image.new("RGBA", (32, 32), (10, 20, 30, 255)).save(full_ref)
    Image.new("RGBA", (32, 32), (30, 20, 10, 255)).save(full_render)
    full_over, full_side = make_compare(
        root, subject_id, full_ref, full_render,
        store.wip_dir(root) / "gen" / f"{subject_id}-border-full.png",
    )
    with Image.open(full_over) as im, Image.open(full_side) as side:
        if im.getpixel((0, 16)) != SHARED_BORDER:
            bad.append(f"full-bleed overlay border {im.getpixel((0, 16))}")
        if side.getpixel((0, 16)) != (10, 20, 30, 255):
            bad.append("full-bleed side changed the source")
        if side.getpixel((32, 16)) != (30, 20, 10, 255):
            bad.append("full-bleed side changed the render")
    return bad
