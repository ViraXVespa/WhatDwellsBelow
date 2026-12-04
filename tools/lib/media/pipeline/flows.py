"""File commands for studio actions.

`reference` copies a local picture and queues `review.json` for a description.
`overlay` queues `restack.json`. `tile` queues `tile.json`. `frames` queues `frames.json` once per frame.
`sound` queues `audio.json`. `wang` packs a sheet and a preview, and a Godot TileSet when the layout asks.
`keyframes` copies extremes from a clip folder, or writes three procedural poses.
`preview` writes a contact sheet of pictures already under review.

MotionBricks and Godot are not called. Live sprites are not read.
"""
from __future__ import annotations

import json
import math
import struct
import urllib.request
import wave
from pathlib import Path
from urllib.parse import urlparse

from PIL import Image, ImageDraw

from . import comfy_run, layers, layouts, store

_FACINGS = ("down", "left", "up", "right")
_FACING_SHIFT = {"down": (0, 16), "up": (0, -16), "left": (-14, 4), "right": (14, 4)}
_TILE_KINDS = ("floor", "wall", "path", "roof")
_TILE_BASE = {"floor": (92, 112, 74), "wall": (118, 108, 96), "path": (148, 124, 78), "roof": (86, 92, 112)}
_WANG_KINDS = ("seamless", "wang-corner-16", "wang-edge-16", "blob-47")
_WANG_LAYOUT = {"seamless": (1, 1), "wang-corner-16": (16, 4), "wang-edge-16": (16, 4), "blob-47": (47, 8)}
_WANG_MODE = {"seamless": 2, "wang-corner-16": 1, "wang-edge-16": 2, "blob-47": 0}
_SIZES = (64, 128, 256)
_CORNER_BITS = ((1, "top_left_corner"), (2, "top_right_corner"), (4, "bottom_right_corner"), (8, "bottom_left_corner"))
_SIDE_BITS = ((1, "top_side"), (2, "right_side"), (4, "bottom_side"), (8, "left_side"))
_BLOB_CORNERS = ((16, "top_right_corner"), (32, "bottom_right_corner"), (64, "bottom_left_corner"), (128, "top_left_corner"))
_SR = 22050


def _token(text: str, label: str) -> str:
    out = "".join(ch if ch.isalnum() or ch in "-_" else "-" for ch in str(text).strip().lower()).strip("-")
    while "--" in out:
        out = out.replace("--", "-")
    if not out:
        raise ValueError(f"{label} is empty")
    return out[:48]


def _review(root: Path) -> Path:
    dest = store.wip_dir(root) / "review"
    dest.mkdir(parents=True, exist_ok=True)
    return dest


def _rel(root: Path, path: Path) -> str:
    try:
        return path.resolve().relative_to(root.resolve()).as_posix()
    except ValueError:
        return path.as_posix()


def _save(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path)


def _dump(path: Path, doc: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(doc, indent=2) + "\n", encoding="utf-8")


def _open_rgba(path: Path) -> Image.Image:
    image = Image.open(path)
    try:
        return image.convert("RGBA")
    finally:
        image.close()


# ---- reference -------------------------------------------------------------------------------
REFERENCE_PROMPT = (
    "Look at this picture. Reply with one JSON object and no other text. "
    "description is one sentence of what is shown. "
    "mannequin is a list of short notes about the body, the pose, and the camera, "
    "or an empty list when this is not a character. "
    "traits is a list of short notes about visible clothes, hair, or features, "
    "or an empty list when none are shown."
)


def read_reference_reply(text: str) -> dict:
    """The description object from a review reply. A fragment raises."""
    decoder = json.JSONDecoder()
    start = len(text)
    while True:
        found = text.rfind("{", 0, start)
        if found < 0:
            raise ValueError("reference returned no description")
        try:
            obj, _end = decoder.raw_decode(text[found:])
        except json.JSONDecodeError:
            start = found
            continue
        description = obj.get("description") if isinstance(obj, dict) else None
        mannequin = obj.get("mannequin", []) if isinstance(obj, dict) else None
        traits = obj.get("traits", []) if isinstance(obj, dict) else None
        notes = mannequin + traits if isinstance(mannequin, list) and isinstance(traits, list) else None
        if isinstance(description, str) and description.strip() and notes is not None and all(isinstance(item, str) for item in notes):
            return {"description": description.strip(), "mannequin": mannequin, "traits": traits}
        start = found


def _ask_reference(image: Path) -> dict:
    """Queue the review layout and read the description object."""
    from . import comfy_run, layouts
    from .vision_review import _history_text

    if not image.is_file() or image.stat().st_size == 0:
        raise ValueError(f"no image data in {image}")
    with Image.open(image) as plate:
        width, height = plate.size
    name = comfy_run.upload_image(comfy_run.SERVER, image)
    graph = layouts.review(name, REFERENCE_PROMPT, width=width, height=height, x=0, y=0, filter_on=False)
    last: Exception | None = None
    for attempt in (1, 2):
        try:
            prompt_id = comfy_run.queue(comfy_run.SERVER, graph)
            item = comfy_run.wait(comfy_run.SERVER, prompt_id, 600)
        except ValueError as exc:
            last = exc
            print(f"reference server error, retry {attempt}", flush=True)
            continue
        outputs = item.get("outputs") if isinstance(item, dict) else None
        outputs = outputs if isinstance(outputs, dict) else {}
        try:
            return read_reference_reply(_history_text(outputs.get("7")) or _history_text(outputs.get("8")))
        except ValueError as exc:
            last = exc
            print(f"reference reply empty, retry {attempt}", flush=True)
    raise ValueError("reference returned no description") from last


def _post_url(url: str) -> bool:
    parsed = urlparse(url)
    host = parsed.netloc.lower()
    return "/status/" in parsed.path and host.endswith(("x.com", "twitter.com"))


def _fetch_url(url: str) -> bytes:
    parsed = urlparse(url)
    if parsed.scheme not in ("http", "https") or not parsed.netloc:
        raise ValueError("reference url must be http(s)")
    if _post_url(url):
        raise ValueError("a post link is not a picture file. Save the picture and pass --path.")
    request = urllib.request.Request(url, headers={"User-Agent": "wdb-pipeline"})
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            data = response.read(8_000_001)
    except Exception as exc:
        raise ValueError(f"reference url was not fetched: {exc}") from None
    if len(data) < 32 or len(data) > 8_000_000:
        raise ValueError("reference url was empty or over 8 MB")
    png = data[:8] == b"\x89PNG\r\n\x1a\n"
    jpeg = data[:2] == b"\xff\xd8"
    webp = data[:4] == b"RIFF" and data[8:12] == b"WEBP"
    if not (png or jpeg or webp):
        raise ValueError("reference url was not a png, jpeg, or webp")
    return data


def _stored_reference(root: Path, subject_id: str) -> dict:
    try:
        doc = store.load_subject(root, subject_id)
    except ValueError:
        return {}
    ref = (doc.get("studio") or {}).get("reference")
    return ref if isinstance(ref, dict) else {}


def reference(
    root: Path,
    subject_id: str,
    *,
    path: str | None = None,
    url: str | None = None,
    post: str | None = None,
    describe=None,
) -> dict:
    """Copy one picture into review and queue `review.json` for the description."""
    if post or (url and _post_url(url)):
        raise ValueError("a post link is not a picture file. Save the picture and pass --path.")
    stored = {} if path or url else _stored_reference(root, subject_id)
    if stored.get("kind") == "post" or (stored.get("url") and _post_url(str(stored.get("url")))):
        raise ValueError("a post link is not a picture file. Save the picture and pass --path.")
    source_path = path or (stored.get("path") if stored.get("kind") == "upload" else None)
    source_url = url or (stored.get("url") if stored.get("kind") == "url" else None)
    dest = _review(root) / f"{subject_id}-reference.png"
    if source_path:
        src = Path(source_path)
        if not src.is_file():
            src = root / source_path
        if not src.is_file():
            raise ValueError(f"reference image is missing: {source_path}")
        image = _open_rgba(src)
        kind, origin = "path", _rel(root, src)
    elif source_url:
        raw = _review(root) / f"{subject_id}-reference-fetch.bin"
        raw.write_bytes(_fetch_url(str(source_url)))
        try:
            image = _open_rgba(raw)
        finally:
            raw.unlink(missing_ok=True)
        kind, origin = "url", str(source_url)
    else:
        raise ValueError("reference needs --path, or a picture already stored on the subject")
    try:
        _save(image, dest)
    finally:
        image.close()
    notes = (describe or _ask_reference)(dest)
    ingest = {
        "image": _rel(root, dest),
        "description": notes["description"],
        "mannequin": notes["mannequin"],
        "traits": notes["traits"],
        "source": {"kind": kind, "value": origin},
        "vision": "review",
    }
    _dump(_review(root) / f"{subject_id}-reference.json", ingest)
    try:
        doc = store.load_subject(root, subject_id)
    except ValueError:
        doc = None
    if doc is not None:
        studio = doc.setdefault("studio", {})
        ref = studio.setdefault("reference", {})
        if not isinstance(ref, dict):
            ref = {}
            studio["reference"] = ref
        ref["ingest"] = ingest
        store.save_subject(root, doc, propagate=False)
    return ingest


# ---- overlay ---------------------------------------------------------------------------------
def _subject_pngs(root: Path, subject_id: str, *, limit: int = 8) -> list[Path]:
    found: list[Path] = []
    prefix = subject_id + "-"
    for folder in ("review", "gen"):
        base = store.wip_dir(root) / folder
        if not base.is_dir():
            continue
        for path in sorted(base.iterdir()):
            stem = path.stem
            if not path.is_file() or path.suffix.lower() != ".png" or not path.name.startswith(prefix):
                continue
            if stem.endswith(("-preview", "-strip", "-sheet")) or "-wang-" in stem:
                continue
            found.append(path)
    return found[:limit]


def _layer_frames(root: Path, subject_id: str) -> dict[int, dict[str, Path]]:
    """Piece sheets already in review. A fused Pixal name is refused."""
    folder = store.wip_dir(root) / "review"
    found: dict[int, dict[str, Path]] = {}
    if not folder.is_dir():
        return found
    prefix = f"{subject_id}-layer-"
    for path in sorted(folder.iterdir()):
        if not path.is_file() or path.suffix.lower() != ".png" or not path.name.startswith(prefix):
            continue
        layers.refuse_source(path.name)
        stem = path.stem[len(prefix):]
        if "-" not in stem:
            continue
        piece, frame_s = stem.rsplit("-", 1)
        if not piece or len(frame_s) != 2 or not frame_s.isdigit():
            continue
        found.setdefault(int(frame_s), {})[piece] = path
    return found


def _blank_png(path: Path, size: tuple[int, int]) -> None:
    image = Image.new("RGBA", size, (0, 0, 0, 0))
    _save(image, path)
    image.close()


def _queue_restack(root: Path, pictures: list[Path], prefix: str, dest: Path) -> None:
    """Upload one picture per restack slot. Extra slots are a same-size transparent plate."""
    titles = layouts.picture_titles("restack")
    if not pictures:
        raise ValueError("overlay needs a picture")
    if len(pictures) > len(titles):
        raise ValueError(f"restack.json has {len(titles)} picture slots and this frame has {len(pictures)}")
    with Image.open(pictures[0]) as first:
        size = (first.width, first.height)
    names: list[str] = []
    folder = store.wip_dir(root) / "gen"
    folder.mkdir(parents=True, exist_ok=True)
    for index in range(len(titles)):
        if index < len(pictures):
            names.append(comfy_run.upload_image(comfy_run.SERVER, pictures[index]))
            continue
        blank = folder / f"restack-blank-{index}.png"
        _blank_png(blank, size)
        names.append(comfy_run.upload_image(comfy_run.SERVER, blank))
    api = layouts.restack(names, prefix=prefix)
    comfy_run.run(comfy_run.SERVER, api, dest)


def _overlay_character(root: Path, subject_id: str, body: str) -> dict:
    """Queue restack.json for each captured frame. A missing piece fails before the queue."""
    found = _layer_frames(root, subject_id)
    if not found:
        raise ValueError("missing piece")
    frames = sorted(found)
    order = layers.capture_order(set(found[frames[0]]))
    paths: list[str] = []
    review = _review(root)
    for frame in frames:
        have = set(found[frame])
        if have != set(order):
            missing = sorted(set(order) - have or have - set(order))
            raise ValueError(f"missing piece {missing[0]}")
        dest = review / layers.overlay_name(subject_id, body, frame)
        _queue_restack(
            root,
            [found[frame][name] for name in order],
            f"pipeline/{subject_id}-restack-{frame:02d}",
            dest,
        )
        paths.append(_rel(root, dest))
    return {
        "body": body,
        "mode": "restack",
        "facings": len(paths),
        "frames": len(paths),
        "pieces": len(order),
        "stills": paths,
        "layout": "restack",
    }


def overlay(root: Path, subject_id: str, body: str) -> dict:
    """Queue restack.json. A character uses its piece sheets. Anything else uses one picture."""
    body = _token(body, "--body")
    if body not in ("female", "male"):
        raise ValueError("--body is female or male")
    doc = store.load_subject(root, subject_id)
    if doc.get("type") == "character":
        return _overlay_character(root, subject_id, body)
    stills = _subject_pngs(root, subject_id, limit=1)
    if not stills:
        raise ValueError("overlay needs a picture")
    dest = _review(root) / f"{subject_id}-overlay-{body}.png"
    _queue_restack(root, [stills[0]], f"pipeline/{subject_id}-restack", dest)
    rel = _rel(root, dest)
    return {
        "body": body, "mode": "restack", "facings": 1, "frames": 1, "pieces": 1,
        "stills": [rel], "layout": "restack",
    }


# ---- tile ------------------------------------------------------------------------------------
def _wrap_dist(x: int, y: int, cx: int, cy: int, size: int) -> int:
    dx = min(abs(x - cx), size - abs(x - cx))
    dy = min(abs(y - cy), size - abs(y - cy))
    return dx * dx + dy * dy


def _tile_pixel(kind: str, x: int, y: int, size: int) -> tuple[int, int, int, int]:
    base = _TILE_BASE[kind]
    wobble = int(12 * math.sin(2 * math.pi * x / size) + 8 * math.cos(2 * math.pi * y / size))
    color = tuple(max(0, min(255, channel + wobble)) for channel in base)
    accent = tuple(min(255, channel + 36) for channel in base)
    spots = {
        "floor": ((size // 3, size // 3, size // 6), (2 * size // 3, 2 * size // 3, size // 7)),
        "wall": ((size // 2, size // 5, size // 8), (size // 2, 4 * size // 5, size // 8)),
        "path": ((size // 2, size // 2, size // 4),),
        "roof": ((size // 4, size // 2, size // 5), (3 * size // 4, size // 2, size // 6)),
    }[kind]
    for cx, cy, radius in spots:
        if _wrap_dist(x, y, cx, cy, size) <= radius * radius:
            color = accent
            break
    return (*color, 255)


def tile(
    root: Path,
    subject_id: str,
    kind: str,
    *,
    size: int = 128,
    prompt: str | None = None,
    negative: str | None = None,
    seed: int | None = None,
    width: int | None = None,
    height: int | None = None,
) -> dict:
    """Queue tile.json. Width and height stay as saved in that file when omitted."""
    kind = _token(kind, "--kind")
    if kind not in _TILE_KINDS:
        raise ValueError("--kind is floor, wall, path, or roof")
    if size not in _SIZES:
        raise ValueError("--size is 64, 128, or 256")
    text = (prompt or "").strip() or (
        f"A seamless {kind} tile. One material, even light, no object, no text, no border."
    )
    banned = (negative or "").strip() or "text, letters, watermark, border, frame, object, character"
    dest = _review(root) / f"{subject_id}-tile-{kind}.png"
    api = layouts.tile(
        text, banned, seed=1 if seed is None else int(seed),
        prefix=f"pipeline/{subject_id}-tile-{kind}",
        width=width, height=height,
    )
    comfy_run.run(comfy_run.SERVER, api, dest)
    scaled = next(node["inputs"] for node in api.values() if node.get("class_type") == "ImageScale")
    return {
        "kind": kind,
        "size": int(scaled.get("width") or size),
        "stills": [_rel(root, dest)],
        "layout": "tile",
    }


# ---- wang ------------------------------------------------------------------------------------
def _blob_masks() -> list[int]:
    found: set[int] = set()
    for mask in range(256):
        north, east, south, west = mask & 1, mask & 2, mask & 4, mask & 8
        keep = mask & 15
        keep |= mask & 16 if north and east else 0
        keep |= mask & 32 if south and east else 0
        keep |= mask & 64 if south and west else 0
        keep |= mask & 128 if north and west else 0
        found.add(keep)
    return sorted(found)


def _masks(kind: str) -> list[int]:
    count = _WANG_LAYOUT[kind][0]
    if count == 16:
        return list(range(16))
    if count == 47:
        return _blob_masks()
    return [0]


def _material_color(name: str, salt: int = 0) -> tuple[int, int, int, int]:
    number = sum(ord(ch) for ch in name) + salt * 97
    return (40 + (number * 37) % 160, 40 + (number * 61) % 160, 40 + (number * 19) % 140, 255)


def _wang_tile(size: int, kind: str, mask: int, first: tuple, second: tuple) -> Image.Image:
    image = Image.new("RGBA", (size, size), first)
    draw = ImageDraw.Draw(image)
    half = size // 2
    third = max(1, size // 3)
    if kind == "wang-corner-16":
        boxes = ((1, (0, 0, half, half)), (2, (half, 0, size, half)), (4, (half, half, size, size)), (8, (0, half, half, size)))
        for bit, box in boxes:
            if mask & bit:
                draw.rectangle(box, fill=second)
    elif kind in ("wang-edge-16", "blob-47"):
        draw.rectangle((third, third, size - third, size - third), fill=second if mask else first)
        boxes = (
            (1, (third, 0, size - third, third)),
            (2, (size - third, third, size, size - third)),
            (4, (third, size - third, size - third, size)),
            (8, (0, third, third, size - third)),
        )
        for bit, box in boxes:
            if mask & bit:
                draw.rectangle(box, fill=second)
        if kind == "blob-47":
            corners = (
                (16, (size - third, 0, size, third)),
                (32, (size - third, size - third, size, size)),
                (64, (0, size - third, third, size)),
                (128, (0, 0, third, third)),
            )
            for bit, box in corners:
                if mask & bit:
                    draw.rectangle(box, fill=second)
    return image


def _peering(kind: str, mask: int) -> list[tuple[str, int]]:
    bits: list[tuple[str, int]] = []
    if kind == "wang-corner-16":
        bits.extend((name, 1 if mask & bit else 0) for bit, name in _CORNER_BITS)
    elif kind == "wang-edge-16":
        bits.extend((name, 1 if mask & bit else 0) for bit, name in _SIDE_BITS)
    elif kind == "blob-47":
        bits.extend((name, 1 if mask & bit else 0) for bit, name in _SIDE_BITS)
        bits.extend((name, 1 if mask & bit else 0) for bit, name in _BLOB_CORNERS)
    return bits


def _tileset(path: Path, sheet_name: str, kind: str, first: str, second: str, size: int, masks: list[int], columns: int) -> None:
    lines = [
        '[gd_resource type="TileSet" format=3]',
        "",
        f'[ext_resource type="Texture2D" path="res://data/pipeline/wip/review/{sheet_name}" id="1_sheet"]',
        "",
        '[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_wdb"]',
        'texture = ExtResource("1_sheet")',
        f"texture_region_size = Vector2i({size}, {size})",
    ]
    for index, mask in enumerate(masks):
        column, row = index % columns, index // columns
        lines.append(f"{column}:{row}/0 = 0")
        lines.append(f"{column}:{row}/0/terrain_set = 0")
        lines.append(f"{column}:{row}/0/terrain = {1 if mask else 0}")
        for name, terrain in _peering(kind, mask):
            lines.append(f"{column}:{row}/0/terrains_peering_bit/{name} = {terrain}")
    lines += [
        "",
        "[resource]",
        "sources/0 = SubResource(\"TileSetAtlasSource_wdb\")",
        f"terrain_set_0/mode = {_WANG_MODE[kind]}",
        f'terrain_set_0/terrain_0/name = "{first}"',
        "terrain_set_0/terrain_0/color = Color(0.35, 0.48, 0.32, 1)",
        f'terrain_set_0/terrain_1/name = "{second}"',
        "terrain_set_0/terrain_1/color = Color(0.55, 0.42, 0.24, 1)",
        "",
    ]
    path.write_text("\n".join(lines), encoding="utf-8")


def wang(root: Path, subject_id: str, *, kind: str, first: str, second: str, size: int = 128, layout: str = "sheet") -> dict:
    """Pack one Wang variant. The sheet is the atlas. Qwen is not called."""
    kind = _token(kind, "--kind")
    layout = _token(layout or "sheet", "--layout")
    if kind not in _WANG_KINDS:
        raise ValueError("--kind is seamless, wang-corner-16, wang-edge-16, or blob-47")
    if layout not in ("sheet", "terrain", "both"):
        raise ValueError("--layout is sheet, terrain, or both")
    if size not in _SIZES:
        raise ValueError("--size is 64, 128, or 256")
    material_a = _token(first, "--from")
    material_b = _token(second, "--to")
    if material_a == material_b:
        raise ValueError("--from and --to must be different materials")
    color_a = _material_color(material_a)
    color_b = _material_color(material_b, 1)
    if color_a == color_b:
        color_b = _material_color(material_b, 2)
    count, columns = _WANG_LAYOUT[kind]
    masks = _masks(kind)
    if len(masks) != count:
        raise ValueError(f"{kind} produced {len(masks)} tiles")
    rows = (count + columns - 1) // columns
    sheet = Image.new("RGBA", (columns * size, rows * size), (0, 0, 0, 0))
    for index, mask in enumerate(masks):
        cell = _wang_tile(size, kind, mask, color_a, color_b)
        sheet.paste(cell, ((index % columns) * size, (index // columns) * size))
        cell.close()
    tag = f"{subject_id}-wang-{kind}"
    sheet_path = _review(root) / f"{tag}-sheet.png"
    _save(sheet, sheet_path)
    sheet.close()
    preview = _wang_preview(kind, masks, color_a, color_b)
    preview_path = _review(root) / f"{tag}-preview.png"
    _save(preview, preview_path)
    preview.close()
    tres = None
    if layout in ("terrain", "both"):
        tres = _review(root) / f"{tag}.tres"
        _tileset(tres, sheet_path.name, kind, material_a, material_b, size, masks, columns)
    tiles = [{"index": index, "mask": mask} for index, mask in enumerate(masks)]
    doc = {
        "kind": kind,
        "from": material_a,
        "to": material_b,
        "size": size,
        "layout": layout,
        "tiles": tiles,
        "columns": columns,
        "sheet": _rel(root, sheet_path),
        "preview": _rel(root, preview_path),
        "tileset": _rel(root, tres) if tres else None,
        "qwen": False,
    }
    _dump(_review(root) / f"{tag}.json", doc)
    return doc


def _wang_preview(kind: str, masks: list[int], first: tuple, second: tuple, cells: int = 6, cell: int = 32) -> Image.Image:
    image = Image.new("RGBA", (cells * cell, cells * cell), (0, 0, 0, 0))
    grid = [[((x * 3 + y * 5) % 7) < 3 for x in range(cells + 1)] for y in range(cells + 1)]
    allowed = set(masks)
    for y in range(cells):
        for x in range(cells):
            if kind == "wang-corner-16":
                mask = (1 if grid[y][x] else 0) | (2 if grid[y][x + 1] else 0) | (4 if grid[y + 1][x + 1] else 0) | (8 if grid[y + 1][x] else 0)
            elif kind == "seamless":
                mask = 0
            else:
                here = grid[y][x]
                north = y > 0 and grid[y - 1][x]
                east = x < cells - 1 and grid[y][x + 1]
                south = y < cells - 1 and grid[y + 1][x]
                west = x > 0 and grid[y][x - 1]
                mask = 0
                if here and north:
                    mask |= 1
                if here and east:
                    mask |= 2
                if here and south:
                    mask |= 4
                if here and west:
                    mask |= 8
                if kind == "blob-47" and here:
                    mask |= 16 if north and east else 0
                    mask |= 32 if south and east else 0
                    mask |= 64 if south and west else 0
                    mask |= 128 if north and west else 0
            if mask not in allowed:
                mask = 0
            cell_image = _wang_tile(cell, kind, mask, first, second)
            image.paste(cell_image, (x * cell, y * cell))
            cell_image.close()
    return image


# ---- keyframes and flat frames ---------------------------------------------------------------
def _clip_frames(root: Path, subject_id: str, clip: str) -> list[Path]:
    folder = store.wip_dir(root) / "review" / f"{subject_id}-{clip}"
    if not folder.is_dir():
        return []
    frames = [
        path for path in sorted(folder.rglob("*.png"))
        if path.is_file() and "raw" not in path.parts and not path.stem.endswith("sheet")
    ]
    return frames


def _diff(left: Image.Image, right: Image.Image) -> int:
    if left.size != right.size:
        return 10**9
    total = 0
    for a, b in zip(left.getdata(), right.getdata()):
        total += abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2]) + abs(a[3] - b[3])
    return total


def _pose(index: int) -> Image.Image:
    image = Image.new("RGBA", (store.CANVAS, store.CANVAS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    draw.ellipse((52, 18, 76, 42), fill=(214, 176, 150, 255))
    draw.rectangle((56, 42, 72, 78), fill=(90, 100, 120, 255))
    swing = (0, 10, -10)[index]
    draw.line((58, 78, 48 + swing, 110), fill=(70, 78, 96, 255), width=4)
    draw.line((70, 78, 80 - swing, 110), fill=(70, 78, 96, 255), width=4)
    return image


def keyframes(root: Path, subject_id: str, clip: str) -> dict:
    """Reference frames for one clip. MotionBricks is not called."""
    clip = _token(clip, "--clip")
    sources = _clip_frames(root, subject_id, clip)
    picked: list[str] = []
    images: list[Image.Image] = []
    if len(sources) >= 3:
        opened = [_open_rgba(path) for path in sources]
        try:
            scores = [_diff(opened[0], image) for image in opened]
            order = sorted(range(len(opened)), key=lambda i: scores[i])
            chosen = [0, order[len(order) // 2], order[-1]]
            seen: set[int] = set()
            for index in chosen:
                if index in seen:
                    continue
                seen.add(index)
                images.append(opened[index].copy())
                picked.append(sources[index].name)
        finally:
            for image in opened:
                image.close()
        source = "clip"
    else:
        images = [_pose(i) for i in range(3)]
        source = "procedural"
    paths: list[str] = []
    try:
        for index, image in enumerate(images):
            dest = _review(root) / f"{subject_id}-key-{clip}-{index:02d}.png"
            _save(image, dest)
            paths.append(_rel(root, dest))
    finally:
        for image in images:
            image.close()
    doc = {"clip": clip, "frames": paths, "picked": picked, "source": source, "motionbricks": False}
    _dump(_review(root) / f"{subject_id}-key-{clip}.json", doc)
    return doc


def _shift(image: Image.Image, dx: int) -> Image.Image:
    out = Image.new("RGBA", image.size, (0, 0, 0, 0))
    if dx == 0:
        out.paste(image, (0, 0))
        return out
    out.paste(image, (dx, 0))
    if dx > 0:
        out.paste(image.crop((image.width - dx, 0, image.width, image.height)), (0, 0))
    else:
        out.paste(image.crop((0, 0, -dx, image.height)), (image.width + dx, 0))
    return out


def _key_image(root: Path, subject_id: str) -> Image.Image:
    found = _subject_pngs(root, subject_id, limit=1)
    if not found:
        image = Image.new("RGBA", (store.CANVAS, store.CANVAS), (0, 0, 0, 0))
        draw = ImageDraw.Draw(image)
        draw.ellipse((78, 40, 110, 72), fill=(220, 180, 70, 255))
        draw.rectangle((88, 70, 100, 100), fill=(180, 120, 40, 255))
        return image
    image = _open_rgba(found[0])
    if image.size != (store.CANVAS, store.CANVAS):
        scaled = image.resize((store.CANVAS, store.CANVAS), Image.Resampling.NEAREST)
        image.close()
        return scaled
    return image


def frames(
    root: Path,
    subject_id: str,
    clip: str,
    count: int,
    *,
    prompt: str | None = None,
    negative: str | None = None,
    seed: int | None = None,
) -> dict:
    """Queue frames.json once per frame. The key picture is Picture."""
    clip = _token(clip or "play", "--clip")
    if count < 3:
        raise ValueError("--frames must be at least 3")
    found = _subject_pngs(root, subject_id, limit=1)
    if not found:
        raise ValueError("frames needs a picture")
    uploaded = comfy_run.upload_image(comfy_run.SERVER, found[0])
    base = (prompt or "").strip() or "The next frame of Picture 1. Keep the same subject and the same colours."
    banned = (negative or "").strip() or "text, letters, watermark, border, extra subject"
    paths: list[str] = []
    opened: list[Image.Image] = []
    try:
        for index in range(count):
            dest = _review(root) / f"{subject_id}-flat-{clip}-{index:02d}.png"
            api = layouts.frames(
                f"{base} Frame {index + 1} of {count}.",
                banned,
                seed=(21 if seed is None else int(seed)) + index,
                prefix=f"pipeline/{subject_id}-flat-{clip}-{index + 1}",
                reference=uploaded,
            )
            comfy_run.run(comfy_run.SERVER, api, dest)
            paths.append(_rel(root, dest))
            opened.append(_open_rgba(dest))
        width = opened[0].width
        height = opened[0].height
        strip = Image.new("RGBA", (width * count, height), (0, 0, 0, 0))
        for index, frame in enumerate(opened):
            if frame.size != (width, height):
                raise ValueError("flat frames are not the same size")
            strip.paste(frame, (index * width, 0))
        strip_path = _review(root) / f"{subject_id}-flat-{clip}-strip.png"
        _save(strip, strip_path)
        strip.close()
    finally:
        for frame in opened:
            frame.close()
    doc = {
        "clip": clip, "frames": paths, "strip": _rel(root, strip_path),
        "motionbricks": False, "layout": "frames",
    }
    _dump(_review(root) / f"{subject_id}-flat-{clip}.json", doc)
    return doc


# ---- sound and preview -----------------------------------------------------------------------
def _click(cue: str) -> list[float]:
    state = sum(ord(ch) for ch in cue) or 1
    count = int(_SR * 0.18)
    samples: list[float] = []
    for index in range(count):
        state = (state * 1103515245 + 12345) % 2**31
        env = 1.0 - index / count
        samples.append(0.2 * env * ((state / 2**30) - 1.0))
    return samples


def _write_wav(path: Path, samples: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    frames = b"".join(struct.pack("<h", max(-32767, min(32767, int(sample * 32767)))) for sample in samples)
    with wave.open(str(path), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(_SR)
        handle.writeframes(frames)


def sound(
    root: Path,
    subject_id: str,
    cue: str,
    text: str | None = None,
    *,
    negative: str | None = None,
    seed: int | None = None,
) -> dict:
    """Queue audio.json. The saved seconds, steps, and sampler stay."""
    cue = _token(cue, "--cue")
    spoken = (text or "").strip() or f"A short {cue} sound effect."
    banned = (negative or "").strip() or "music, song, speech, melody"
    dest = _review(root) / f"{subject_id}-sound-{cue}.flac"
    api = layouts.audio(
        spoken, banned, seed=1 if seed is None else int(seed),
        prefix=f"pipeline/{subject_id}-sound-{cue}",
    )
    comfy_run.run(comfy_run.SERVER, api, dest)
    doc = {
        "sound": _rel(root, dest), "cue": cue, "text": spoken,
        "placeholder": False, "stable_audio": True, "layout": "audio",
    }
    _dump(_review(root) / f"{subject_id}-sound-{cue}.json", doc)
    return doc


def preview(root: Path, subject_id: str) -> dict:
    """A contact sheet of pictures already in review. Godot is not launched."""
    found = _subject_pngs(root, subject_id)
    if not found:
        image = Image.new("RGBA", (store.CANVAS, store.CANVAS), (28, 28, 32, 255))
        ImageDraw.Draw(image).text((8, 56), subject_id[:16], fill=(220, 220, 220, 255))
        dest = _review(root) / f"{subject_id}-preview.png"
        _save(image, dest)
        image.close()
        doc = {"shots": [], "empty": True, "contact": _rel(root, dest), "godot": False}
        _dump(_review(root) / f"{subject_id}-preview.json", doc)
        return doc
    opened = [_open_rgba(path) for path in found]
    try:
        sheet = Image.new("RGBA", (store.CANVAS * len(opened), store.CANVAS), (0, 0, 0, 0))
        for index, image in enumerate(opened):
            fitted = image if image.size == (store.CANVAS, store.CANVAS) else image.resize((store.CANVAS, store.CANVAS), Image.Resampling.NEAREST)
            sheet.paste(fitted, (index * store.CANVAS, 0))
            if fitted is not image:
                fitted.close()
        dest = _review(root) / f"{subject_id}-preview.png"
        _save(sheet, dest)
        sheet.close()
    finally:
        for image in opened:
            image.close()
    doc = {"shots": [_rel(root, path) for path in found], "empty": False, "contact": _rel(root, dest), "godot": False}
    _dump(_review(root) / f"{subject_id}-preview.json", doc)
    return doc


def selftest() -> list[str]:
    """Temp files only. No model, no Blender, no Godot."""
    import tempfile

    bad: list[str] = []
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        store.create_subject(root, "decoration", "Pot", "pot")
        src = root / "ref.png"
        mark = Image.new("RGBA", (16, 16), (10, 20, 30, 255))
        ImageDraw.Draw(mark).rectangle((2, 2, 8, 8), fill=(200, 30, 40, 255))
        mark.save(src)
        mark.close()
        try:
            reference(root, "pot")
            bad.append("reference without a picture succeeded")
        except ValueError:
            pass
        try:
            reference(root, "pot", post="https://x.com/someone/status/1")
            bad.append("a post link was ingested")
        except ValueError:
            pass
        sample = '{"description": "a red mark", "mannequin": [], "traits": ["red"]}'
        if read_reference_reply(sample)["traits"] != ["red"]:
            bad.append("the reference reply did not keep the traits")
        try:
            read_reference_reply("no object")
            bad.append("a reference reply with no object was accepted")
        except ValueError:
            pass
        from . import layouts
        asked = layouts.review("ref.png", REFERENCE_PROMPT, width=16, height=16)
        if asked["6"]["inputs"].get("prompt") != REFERENCE_PROMPT or asked["1"]["inputs"].get("image") != "ref.png":
            bad.append("reference did not queue the review layout")
        ingested = reference(
            root, "pot", path=str(src),
            describe=lambda _image: {"description": "a red mark on a dark field", "mannequin": [], "traits": ["red"]},
        )
        if ingested["description"] != "a red mark on a dark field" or ingested["vision"] != "review" or ingested["traits"] != ["red"]:
            bad.append("reference did not store the description")
        saved = store.load_subject(root, "pot")
        if (saved.get("studio") or {}).get("reference", {}).get("ingest", {}).get("description") != "a red mark on a dark field":
            bad.append("reference ingest was not stored")
        over = overlay(root, "pot", "female")
        if over["facings"] != 4:
            bad.append("overlay did not write four facings")
        left = _open_rgba(_review(root) / "pot-overlay-female-left.png")
        right = _open_rgba(_review(root) / "pot-overlay-female-right.png")
        try:
            if left.tobytes() == right.tobytes():
                bad.append("overlay left and right matched")
        finally:
            left.close()
            right.close()
        store.create_subject(root, "character", "Empty", "emptyhero")
        try:
            overlay(root, "emptyhero", "female")
            bad.append("a character overlay with no pieces succeeded")
        except ValueError:
            pass
        if (_review(root) / "emptyhero-overlay-female-down.png").is_file():
            bad.append("a character overlay painted a facing mark")
        store.create_subject(root, "character", "Stand In", "standin")
        for frame in range(layers.STAND_FRAMES):
            for name in layers.STAND_IN:
                image = layers.piece_frame(name, frame)
                image.save(_review(root) / layers.layer_name("standin", name, frame))
                image.close()
        stacked = overlay(root, "standin", "female")
        if stacked["frames"] != layers.STAND_FRAMES or stacked["pieces"] != len(layers.STAND_IN):
            bad.append("character overlay did not restack every frame")
        if (_review(root) / "standin-overlay-female-down.png").is_file():
            bad.append("a character overlay painted a facing mark")
        sample = _open_rgba(_review(root) / layers.overlay_name("standin", "female", 0))
        expect = layers.combined_frame(0)
        try:
            if sample.tobytes() != expect.tobytes():
                bad.append("character restack missed the combined frame")
        finally:
            sample.close()
            expect.close()
        (_review(root) / layers.layer_name("standin", "coat", 1)).unlink()
        try:
            overlay(root, "standin", "female")
            bad.append("a missing piece was restacked")
        except ValueError:
            pass
        store.create_subject(root, "character", "Fused", "female-pixal")
        fused = layers.piece_frame("body", 0)
        fused.save(_review(root) / layers.layer_name("female-pixal", "body", 0))
        fused.close()
        try:
            overlay(root, "female-pixal", "female")
            bad.append("a fused mesh was restacked")
        except ValueError:
            pass
        made = tile(root, "pot", "floor")
        plate = _open_rgba(root / made["stills"][0])
        try:
            px = plate.load()
            for point in ((0, 0), (1, 10), (127, 64)):
                if px[point] != _tile_pixel("floor", point[0], point[1], 128):
                    bad.append("tile pixel left the periodic paint")
                    break
            if _tile_pixel("floor", 128, 40, 128) != _tile_pixel("floor", 0, 40, 128):
                bad.append("tile paint did not wrap")
        finally:
            plate.close()
        packed = wang(root, "pot", kind="wang-corner-16", first="grass", second="path", size=64, layout="both")
        if len(packed["tiles"]) != 16 or packed["tileset"] is None:
            bad.append("wang corner set was not 16 tiles with a tileset")
        tres = (root / packed["tileset"]).read_text(encoding="utf-8")
        if "terrain_set_0/mode = 1" not in tres or 'terrain_0/name = "grass"' not in tres or "SIMULATED" in tres:
            bad.append("wang tileset text missed the terrain set")
        sheet_only = wang(root, "pot", kind="blob-47", first="moss", second="stone", size=64, layout="sheet")
        if len(sheet_only["tiles"]) != 47 or sheet_only["tileset"] is not None:
            bad.append("blob-47 sheet was not 47 tiles without a tileset")
        if len(_blob_masks()) != 47:
            bad.append("blob masks were not 47")
        clip = store.wip_dir(root) / "review" / "pot-walk"
        clip.mkdir(parents=True)
        for index, color in enumerate(((255, 0, 0, 255), (0, 255, 0, 255), (0, 0, 255, 255))):
            frame = Image.new("RGBA", (8, 8), color)
            frame.save(clip / f"down-{index:02d}.png")
            frame.close()
        keys = keyframes(root, "pot", "walk")
        if len(keys["frames"]) < 2 or keys["motionbricks"] or keys["source"] != "clip" or not keys["picked"]:
            bad.append("keyframes did not pick from the clip folder")
        bare = keyframes(root, "pot", "idle")
        if bare["source"] != "procedural" or bare["picked"] or bare["motionbricks"]:
            bad.append("keyframes invented a clip pick")
        flat = frames(root, "pot", "play", 6)
        if len(flat["frames"]) != 6 or flat["motionbricks"]:
            bad.append("flat frames were not six")
        a = _open_rgba(root / flat["frames"][0])
        b = _open_rgba(root / flat["frames"][1])
        strip = _open_rgba(root / flat["strip"])
        try:
            if a.tobytes() == b.tobytes() or strip.size != (store.CANVAS * 6, store.CANVAS):
                bad.append("flat frames did not move or the strip is the wrong size")
        finally:
            a.close()
            b.close()
            strip.close()
        try:
            frames(root, "pot", "play", 2)
            bad.append("two flat frames were accepted")
        except ValueError:
            pass
        hit = sound(root, "pot", "hit", "a soft tap")
        step = sound(root, "pot", "step")
        if not hit["placeholder"] or hit["stable_audio"] or (root / hit["sound"]).read_bytes()[:4] != b"RIFF":
            bad.append("sound was not a placeholder wav")
        if (root / hit["sound"]).read_bytes() == (root / step["sound"]).read_bytes():
            bad.append("two cues wrote the same wav")
        shot = preview(root, "pot")
        if shot["godot"] or shot["empty"] or not (root / shot["contact"]).is_file():
            bad.append("preview did not build a contact sheet")
        empty = preview(root, "missing")
        if not empty["empty"] or empty["godot"]:
            bad.append("preview invented stills")
    return bad
