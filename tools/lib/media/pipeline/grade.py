"""Shape compare of one clay render against one game sprite.

OpenCV reads the keyed alpha. It flags narrow shoulders, a head that is large
for those shoulders, thin thighs, a wider gap between the legs, and a side
view whose upper body leans toward the nose. A miss is a report. This module
does not write a mesh and does not call a vision model.

#FF0000 is the source frame. #00FF00 is the clay render. #FFFF00 is a pixel
where those borders land together. Hair, cloth, boots, and weapons are ignored
by the old score parser. The mask measure compares the opaque pixels as they are.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

from . import proportion, turnaround, vision_review
from .factory import _fit

AXES = ("stance", "silhouette", "proportion", "parts", "facing")
# A 2 is only partly there. Those two axes are the body-file trigger on a score reply.
WEAK = 2
# A shape ask must not use the long review cap. That cap is what emptied the reply.
GRADE_PREDICT = 192

# Clay / sprite. Below this, the clay is narrow of the sprite.
SHOULDER_MIN = 0.85
THIGH_MIN = 0.85
# Clay head/shoulder minus the sprite's. Above this, the head is large for the shoulders.
HEAD_OVER = 0.10
# The regen loop. A ratio inside the grade flags and outside this band is still a miss.
# 0.85 only catches a narrow clay. This band also catches a clay that is a little wide.
MATCH_MIN = 0.95
MATCH_MAX = 1.05
HEAD_MATCH = 0.05
# Extra gap, as a fraction of the sprite's own height. Both figures must show two legs.
GAP_OVER = 0.015
# Extra forward lean, as a fraction of each figure's own height. Front and back are zero.
LEAN_OVER = 0.015

_SHOULDER = (0.20, 0.34)
_THIGH = (0.60, 0.74)
_GAP = (0.55, 0.75)
_UPPER = (0.18, 0.40)
_HIP = (0.48, 0.62)
_AXIS = (0.22, 0.70)
# Image x of the nose. Yaw 90 (left) points the nose to image-left.
_NOSE = {
    "left": -1,
    "up_left": -1,
    "down_left": -1,
    "right": 1,
    "up_right": 1,
    "down_right": 1,
    "down": 0,
    "up": 0,
}

ASK = """Compare the clay figure to the sprite. Reply with one JSON object and nothing else.
{"scores":{"stance":0,"silhouette":0,"proportion":0,"parts":0,"facing":0},"notes":"one sentence"}
Each score is an integer from 0 to 4.
#FF0000 is the sprite edge. #00FF00 is the clay edge. #FFFF00 is where both edges land.
The border follows the opaque pixels. It is not a rectangle.
Ignore hair, cloth, coats, boots, and weapons.
"""


def _score(value: object, name: str) -> int:
    if isinstance(value, bool) or not isinstance(value, int):
        raise ValueError(f"{name} score is not an integer")
    if value < 0 or value > 4:
        raise ValueError(f"{name} score {value} is outside 0 to 4")
    return value


def parse_grade(text: str) -> dict:
    """Fail closed when an axis is missing or out of range."""
    raw = vision_review._json_in(text, "scores")
    if not raw:
        raise ValueError("grade reply had no scores")
    doc = json.loads(raw)
    scores_in = doc.get("scores")
    if not isinstance(scores_in, dict):
        raise ValueError("grade scores are not an object")
    scores = {name: _score(scores_in.get(name), name) for name in AXES}
    notes = doc.get("notes") or ""
    if not isinstance(notes, str):
        raise ValueError("grade notes are not text")
    notes = " ".join(notes.split())[:400]
    if notes.lower() == "one sentence":
        raise ValueError("grade reply copied the example")
    weak = [name for name in ("proportion", "silhouette") if scores[name] <= WEAK]
    return {
        "scores": scores,
        "notes": notes,
        "total": sum(scores.values()),
        "rebuild": bool(weak),
        "weak": weak,
    }


def grade_image(
    image: Path,
    *,
    host: str = vision_review.HOST,
    model: str = vision_review.MODEL,
    timeout: float = 480,
) -> dict:
    """Score parser kept for a short parts ask. `pipeline grade` does not call it."""
    if not image.is_file():
        raise ValueError(f"no image {image}")
    reply = vision_review._ask(host, model, image, ASK, timeout, "scores", GRADE_PREDICT)
    parsed = parse_grade(reply)
    parsed["image"] = str(image)
    parsed["model"] = model
    return parsed


def facing_of(name: str) -> str:
    """Facing named in a sprite file. The longest name wins, so down_left is not down."""
    stem = Path(name).stem.lower().replace("-", "_")
    for facing in sorted(turnaround.FACINGS, key=len, reverse=True):
        if re.search(rf"(?:^|_){re.escape(facing)}(?:_|$)", stem):
            return facing
    raise ValueError(f"no facing in {name}")


def _alpha(im: Image.Image) -> np.ndarray:
    mask = np.asarray(im.convert("RGBA"))[:, :, 3] >= 128
    if not mask.any():
        raise ValueError("shape plate is empty")
    if float(mask.mean()) > 0.95:
        raise ValueError("shape plate has no keyed edge")
    return mask


def _bounds(mask: np.ndarray) -> tuple[int, int, int]:
    rows = np.flatnonzero(mask.any(axis=1))
    if rows.size == 0:
        raise ValueError("shape plate is empty")
    top = int(rows[0])
    bottom = int(rows[-1])
    return top, bottom, bottom - top + 1


def _band(top: int, height: int, start: float, stop: float, limit: int) -> tuple[int, int]:
    y0 = top + int(height * start)
    y1 = max(y0 + 1, top + int(height * stop))
    return y0, min(y1, limit)


def _median(values: list[int]) -> int:
    if not values:
        raise ValueError("shape band is empty")
    return proportion._median(values)


def _figure(mask: np.ndarray, nose: int) -> dict:
    height_px, width_px = mask.shape
    raw = bytearray(np.ascontiguousarray(mask.astype(np.uint8)).tobytes())
    spans, runs = proportion._row_stats(raw, width_px, height_px)
    top, _bottom, height = _bounds(mask)
    head_px, _head_end, _flared = proportion._head_width(spans, top, height)
    y0, y1 = _band(top, height, *_SHOULDER, len(spans))
    shoulder = _median([spans[y] for y in range(y0, y1) if spans[y]])
    y0, y1 = _band(top, height, *_THIGH, len(runs))
    thigh = _median([max(runs[y]) for y in range(y0, y1) if runs[y]])
    gap, split, measured = _gap(mask, top, height)
    upper = _centroid(mask, top, height, *_UPPER)
    hip = _centroid(mask, top, height, *_HIP)
    forward = (hip - upper) / height * (-nose)
    return {
        "head": int(head_px),
        "shoulder": int(shoulder),
        "thigh": int(thigh),
        "gap": int(gap),
        "split": bool(split),
        "measured": bool(measured),
        "height": int(height),
        "forward": float(forward),
        "axis": _axis(mask, top, height, nose),
        "top": int(top),
    }


def _gap(mask: np.ndarray, top: int, height: int) -> tuple[int, bool, bool]:
    """Median inner gap, whether two runs are the usual row, and whether any two-run row was measured."""
    _h, width = mask.shape
    y0, y1 = _band(top, height, *_GAP, mask.shape[0])
    gaps: list[int] = []
    filled = 0
    for y in range(y0, y1):
        row = mask[y]
        if not row.any():
            continue
        filled += 1
        cuts = np.diff(row.astype(np.int8))
        starts = list(np.flatnonzero(cuts == 1) + 1)
        ends = list(np.flatnonzero(cuts == -1))
        if row[0]:
            starts = [0, *starts]
        if row[-1]:
            ends = [*ends, width - 1]
        if len(starts) == 2 and len(ends) == 2:
            gaps.append(int(starts[1] - ends[0] - 1))
    if not gaps or filled == 0:
        return 0, False, False
    return _median(gaps), len(gaps) * 2 >= filled, True


def _centroid(mask: np.ndarray, top: int, height: int, start: float, stop: float) -> float:
    y0, y1 = _band(top, height, start, stop, mask.shape[0])
    weight = mask[y0:y1].sum(axis=0).astype(np.float64)
    total = float(weight.sum())
    if total <= 0:
        raise ValueError("shape centroid band is empty")
    return float((weight * np.arange(mask.shape[1])).sum() / total)


def _axis(mask: np.ndarray, top: int, height: int, nose: int) -> float:
    """Forward lean of a line fit through the torso. The direction is flipped so it points downward."""
    if nose == 0:
        return 0.0
    y0, y1 = _band(top, height, *_AXIS, mask.shape[0])
    ys, xs = np.nonzero(mask[y0:y1])
    if xs.size < 20:
        return 0.0
    pts = np.column_stack((xs.astype(np.float32), (ys + y0).astype(np.float32)))
    vx, vy, _x0, _y0 = cv2.fitLine(pts, cv2.DIST_L2, 0, 0.01, 0.01).reshape(-1)
    if vy < 0:
        vx = -float(vx)
        vy = -float(vy)
    else:
        vx = float(vx)
        vy = float(vy)
    if vy < 1e-6:
        return 0.0
    return (vx / vy) * (-nose)


def _need_px(value: int, name: str) -> int:
    if value <= 0:
        raise ValueError(f"{name} measure is empty")
    return value


def measure_masks(sprite: np.ndarray, clay: np.ndarray, facing: str) -> dict:
    """Compare two keyed masks that already share a canvas. The clay is the render."""
    if sprite.shape != clay.shape:
        raise ValueError(f"shape masks differ {sprite.shape} and {clay.shape}")
    if facing not in _NOSE:
        raise ValueError(f"unknown facing {facing}")
    nose = _NOSE[facing]
    left = _figure(sprite, nose)
    right = _figure(clay, nose)
    shoulder_ratio = _need_px(right["shoulder"], "clay shoulder") / _need_px(left["shoulder"], "sprite shoulder")
    thigh_ratio = _need_px(right["thigh"], "clay thigh") / _need_px(left["thigh"], "sprite thigh")
    head_delta = (
        _need_px(right["head"], "clay head") / right["shoulder"]
        - _need_px(left["head"], "sprite head") / left["shoulder"]
    )
    gap_extra = 0.0
    if left["measured"] and right["measured"]:
        gap_extra = (right["gap"] - left["gap"]) / left["height"]
    lean_extra = 0.0
    axis_extra = 0.0
    if nose:
        lean_extra = right["forward"] - left["forward"]
        axis_extra = right["axis"] - left["axis"]
    flags: list[str] = []
    if shoulder_ratio < SHOULDER_MIN:
        flags.append("shoulders")
    if head_delta > HEAD_OVER:
        flags.append("head")
    if thigh_ratio < THIGH_MIN:
        flags.append("thighs")
    if left["split"] and right["split"] and gap_extra > GAP_OVER:
        flags.append("gap")
    if lean_extra > LEAN_OVER:
        flags.append("lean")
    y1 = min(clay.shape[0], right["top"] + int(right["height"] * 0.28))
    block = clay[right["top"]:y1]
    total = int(block.sum())
    outside = 0.0 if total == 0 else float(np.logical_and(block, ~sprite[right["top"]:y1]).sum()) / total
    return {
        "facing": facing,
        "sprite": {key: left[key] for key in ("head", "shoulder", "thigh", "gap", "split", "height", "forward", "axis")},
        "clay": {key: right[key] for key in ("head", "shoulder", "thigh", "gap", "split", "height", "forward", "axis")},
        "shoulder_ratio": round(shoulder_ratio, 4),
        "thigh_ratio": round(thigh_ratio, 4),
        "head_delta": round(head_delta, 4),
        "head_outside": round(outside, 4),
        "gap_extra": round(gap_extra, 4),
        "lean_extra": round(lean_extra, 4),
        "axis_extra": round(axis_extra, 4),
        "flags": flags,
        "rebuild": False,
    }


def measure_pair(sprite: Image.Image, clay: Image.Image, facing: str) -> dict:
    """Fit the sprite onto the render canvas, then measure both keyed edges."""
    turnaround.yaw_for(facing)
    fitted = _fit(sprite.convert("RGBA"), clay.size)
    return measure_masks(_alpha(fitted), _alpha(clay), facing)


def _foreground(im: Image.Image) -> np.ndarray:
    """Keyed alpha, or the body against a flat border when the plate is opaque."""
    rgba = im.convert("RGBA")
    alpha = np.asarray(rgba)[:, :, 3]
    if float((alpha < 128).mean()) > 0.02:
        return _alpha(rgba)
    mask, width, height = proportion._mask(rgba)
    arr = np.asarray(mask, dtype=np.uint8).reshape(height, width).astype(bool)
    if not arr.any():
        raise ValueError("shape plate is empty")
    if float(arr.mean()) > 0.95:
        raise ValueError("shape plate has no keyed edge")
    return arr


def corner_key(im: Image.Image) -> np.ndarray:
    """Figure pixels. The corner color is empty. A clear corner keys from alpha.

    A brightness cutoff is not used. A dark figure on a gray plate stays.
    """
    rgba = np.asarray(im.convert("RGBA"))
    if rgba.ndim != 3 or rgba.shape[2] != 4 or rgba.size == 0:
        raise ValueError("corner key needs an image")
    corner = rgba[0, 0]
    if int(corner[3]) < 128:
        return rgba[:, :, 3] >= 128
    return np.any(rgba[:, :, :3] != corner[:3], axis=2)


def _align(sprite: np.ndarray, clay: np.ndarray, height: int = 200) -> tuple[np.ndarray, np.ndarray]:
    """Put both figures on one height so a larger plate is not a wider body."""

    def norm(mask: np.ndarray) -> np.ndarray:
        top, _bottom, tall = _bounds(mask)
        cols = np.flatnonzero(mask.any(axis=0))
        if cols.size == 0 or tall <= 0:
            raise ValueError("shape plate is empty")
        left = int(cols[0])
        right = int(cols[-1]) + 1
        crop = mask[top:top + tall, left:right]
        wide = max(1, int(round(crop.shape[1] * height / tall)))
        scaled = cv2.resize(crop.astype(np.uint8), (wide, height), interpolation=cv2.INTER_NEAREST)
        return scaled.astype(bool)

    left = norm(sprite)
    right = norm(clay)
    canvas_w = max(left.shape[1], right.shape[1])

    def place(mask: np.ndarray) -> np.ndarray:
        out = np.zeros((height, canvas_w), dtype=bool)
        x = (canvas_w - mask.shape[1]) // 2
        out[:, x:x + mask.shape[1]] = mask
        return out

    return place(left), place(right)


_SOURCE_AXIS = {
    "head_narrow": "head",
    "head_wide": "head",
    "thigh_thin": "thighs",
    "thigh_thick": "thighs",
}


def match_skip(failed: list[str]) -> list[str]:
    """Axes a source plate already misses. The tune loop must not copy those."""
    skip: list[str] = []
    for item in failed:
        axis = _SOURCE_AXIS.get(str(item))
        if axis and axis not in skip:
            skip.append(axis)
    return skip


def match_of(measured: dict, *, skip: list[str] | None = None) -> dict:
    """Tighter than the grade flags. The grade list is left as it was."""
    ignored = set(skip or ())
    shoulder = float(measured["shoulder_ratio"])
    thigh = float(measured["thigh_ratio"])
    head = float(measured["head_delta"])
    misses: list[str] = []
    if "shoulders" not in ignored and (shoulder < MATCH_MIN or shoulder > MATCH_MAX):
        misses.append("shoulders")
    if "head" not in ignored and abs(head) > HEAD_MATCH:
        misses.append("head")
    if "thighs" not in ignored and (thigh < MATCH_MIN or thigh > MATCH_MAX):
        misses.append("thighs")
    out = dict(measured)
    out["misses"] = misses
    out["skipped"] = [name for name in ("shoulders", "head", "thighs") if name in ignored]
    out["match"] = not misses
    return out


def match_lines(measured: dict) -> list[str]:
    """One new sentence per miss. The number is this measure, so the next miss reads differently."""
    judged = measured if "misses" in measured else match_of(measured)
    shoulder = float(judged["shoulder_ratio"])
    thigh = float(judged["thigh_ratio"])
    head = float(judged["head_delta"])
    lines: list[str] = []
    if "shoulders" in judged["misses"]:
        if shoulder < MATCH_MIN:
            lines.append(
                f"The shoulders are {shoulder:.2f} of the source. Widen the shoulders until they match the source."
            )
        else:
            lines.append(
                f"The shoulders are {shoulder:.2f} of the source. Narrow the shoulders until they match the source."
            )
    if "head" in judged["misses"]:
        if head > 0:
            lines.append(
                f"The head is {head:.2f} larger against the shoulders than the source. Shrink the head until it matches the source."
            )
        else:
            lines.append(
                f"The head is {abs(head):.2f} smaller against the shoulders than the source. Enlarge the head until it matches the source."
            )
    if "thighs" in judged["misses"]:
        if thigh < MATCH_MIN:
            lines.append(
                f"The thighs are {thigh:.2f} of the source. Widen each thigh until it matches the source."
            )
        else:
            lines.append(
                f"The thighs are {thigh:.2f} of the source. Narrow each thigh until it matches the source."
            )
    return lines


def match_step(measured: dict, spent: list[str], *, skip: list[str] | None = None) -> dict:
    """Pass, ask for a new sentence, or stop when that sentence already missed."""
    judged = match_of(measured, skip=skip)
    if judged["match"]:
        return {"action": "pass", "adds": [], "misses": [], "skipped": list(judged["skipped"])}
    fresh = [line for line in match_lines(judged) if line not in spent]
    if not fresh:
        return {"action": "rework", "adds": [], "misses": list(judged["misses"]), "skipped": list(judged["skipped"])}
    return {"action": "prompt", "adds": fresh, "misses": list(judged["misses"]), "skipped": list(judged["skipped"])}


def match_files(ref: Path, render: Path, facing: str | None = None) -> dict:
    """Align two plates, then apply the tight band. A magenta still and a keyed still both count."""
    if not ref.is_file():
        raise ValueError(f"no image {ref}")
    if not render.is_file():
        raise ValueError(f"no image {render}")
    chosen = facing or facing_of(ref.name)
    with Image.open(ref) as src, Image.open(render) as plate:
        left = _foreground(src)
        right = _foreground(plate)
    left, right = _align(left, right)
    doc = measure_masks(left, right, chosen)
    doc["ref"] = str(ref)
    doc["render"] = str(render)
    return match_of(doc)


def measure_files(ref: Path, render: Path, facing: str | None = None) -> dict:
    if not ref.is_file():
        raise ValueError(f"no image {ref}")
    if not render.is_file():
        raise ValueError(f"no image {render}")
    chosen = facing or facing_of(ref.name)
    with Image.open(ref) as src, Image.open(render) as plate:
        doc = measure_pair(src, plate, chosen)
    doc["ref"] = str(ref)
    doc["render"] = str(render)
    return doc


def _stick(
    *,
    head: int,
    shoulder: int,
    thigh: int,
    gap: int,
    shift: int = 0,
    width: int = 120,
    height: int = 200,
) -> np.ndarray:
    mask = np.zeros((height, width), dtype=bool)
    cx = width // 2

    def band(start: float, stop: float) -> tuple[int, int]:
        y0 = int(height * start)
        return y0, max(y0 + 1, int(height * stop))

    def fill(y0: int, y1: int, wide: int, dx: int = 0) -> None:
        x0 = cx - wide // 2 + dx
        x1 = x0 + wide
        if x0 < 0 or x1 > width:
            raise ValueError("stick clipped")
        mask[y0:y1, x0:x1] = True

    fill(*band(0.00, 0.16), head)
    fill(*band(0.16, 0.20), max(4, head // 3))
    fill(*band(0.20, 0.36), shoulder, shift)
    fill(*band(0.36, 0.55), max(8, shoulder - 6))
    y0, y1 = band(0.55, 1.0)
    total = thigh * 2 + gap
    left = cx - total // 2
    if left < 0 or left + total > width:
        raise ValueError("legs clipped")
    mask[y0:y1, left:left + thigh] = True
    mask[y0:y1, left + thigh + gap:left + total] = True
    return mask


def _plate(mask: np.ndarray) -> Image.Image:
    arr = np.zeros((mask.shape[0], mask.shape[1], 4), np.uint8)
    arr[mask] = (255, 255, 255, 255)
    return Image.fromarray(arr, "RGBA")


def _expect(bad: list[str], flags: list[str], want: list[str], label: str) -> None:
    if flags != want:
        bad.append(f"{label} flags {flags}")


def selftest() -> list[str]:
    bad: list[str] = []
    for hex_color in ("#FF0000", "#00FF00", "#FFFF00"):
        if hex_color not in ASK:
            bad.append(f"grade prompt dropped {hex_color}")
    if GRADE_PREDICT > 256:
        bad.append("grade predict cap is the long review cap")
    if set(_NOSE) != set(turnaround.YAW):
        bad.append("nose map does not match facings")
    sample = (
        'notes {"scores":{"stance":4,"silhouette":3,"proportion":3,"parts":2,"facing":4},'
        '"notes":"The head is close."} trailing'
    )
    try:
        doc = parse_grade(sample)
    except ValueError as exc:
        bad.append(f"grade parse {exc}")
        return bad
    if doc["total"] != 16 or doc["rebuild"] or doc["scores"]["parts"] != 2:
        bad.append(f"grade totals {doc}")
    weak = (
        '{"scores":{"stance":4,"silhouette":2,"proportion":1,"parts":4,"facing":4},"notes":""}'
    )
    try:
        marked = parse_grade(weak)
    except ValueError as exc:
        bad.append(f"weak grade {exc}")
        return bad
    if not marked["rebuild"] or marked["weak"] != ["proportion", "silhouette"]:
        bad.append(f"weak axes {marked['weak']}")
    for broken in (
        '{"scores":{"stance":4,"silhouette":3,"proportion":3,"parts":4}}',
        '{"scores":{"stance":5,"silhouette":3,"proportion":3,"parts":4,"facing":4}}',
        '{"scores":{"stance":true,"silhouette":3,"proportion":3,"parts":4,"facing":4}}',
        '{"scores":{"stance":0,"silhouette":0,"proportion":0,"parts":0,"facing":0},"notes":"one sentence"}',
        "no json here",
    ):
        try:
            parse_grade(broken)
        except ValueError:
            continue
        bad.append(f"accepted a bad grade {broken[:40]}")
    try:
        if facing_of("idle_down_left.png") != "down_left" or facing_of("idle_down.png") != "down":
            bad.append("facing parse collapsed a diagonal")
        try:
            facing_of("yaw-180.png")
        except ValueError:
            pass
        else:
            bad.append("yaw file was read as a facing")
        same = _stick(head=18, shoulder=48, thigh=12, gap=8)
        _expect(bad, measure_masks(same, same, "down")["flags"], [], "match")
        _expect(bad, measure_masks(same, same, "left")["flags"], [], "side match")
        narrow = _stick(head=12, shoulder=32, thigh=12, gap=8)
        _expect(bad, measure_masks(same, narrow, "down")["flags"], ["shoulders"], "shoulders")
        big_head = _stick(head=28, shoulder=48, thigh=12, gap=8)
        _expect(bad, measure_masks(same, big_head, "down")["flags"], ["head"], "head")
        thin = _stick(head=18, shoulder=48, thigh=8, gap=8)
        _expect(bad, measure_masks(same, thin, "down")["flags"], ["thighs"], "thighs")
        wide = _stick(head=18, shoulder=48, thigh=12, gap=16)
        _expect(bad, measure_masks(same, wide, "down")["flags"], ["gap"], "gap")
        closer = _stick(head=18, shoulder=48, thigh=12, gap=4)
        _expect(bad, measure_masks(same, closer, "down")["flags"], [], "closer legs")
        leaned = _stick(head=18, shoulder=48, thigh=12, gap=8, shift=-8)
        _expect(bad, measure_masks(same, leaned, "left")["flags"], ["lean"], "lean")
        _expect(bad, measure_masks(same, leaned, "down")["flags"], [], "front shift")
        if not (SHOULDER_MIN < MATCH_MIN < 1 < MATCH_MAX < (2 - SHOULDER_MIN)):
            bad.append("the match band is not tighter than the grade flags")
        if HEAD_MATCH >= HEAD_OVER:
            bad.append("the head match is not tighter than the grade")
        close = _stick(head=18, shoulder=43, thigh=12, gap=8)
        close_doc = measure_masks(same, close, "down")
        _expect(bad, close_doc["flags"], [], "close shoulders grade")
        close_match = match_of(close_doc)
        if close_match["misses"] != ["shoulders"] or close_match["match"]:
            bad.append(f"a shoulder ratio inside 0.85 still matched ({close_match['misses']})")
        wide_shoulders = _stick(head=18, shoulder=52, thigh=12, gap=8)
        wide_doc = measure_masks(same, wide_shoulders, "down")
        _expect(bad, wide_doc["flags"], [], "wide shoulders grade")
        if match_of(wide_doc)["misses"] != ["shoulders"]:
            bad.append(f"shoulders over the source matched ({match_of(wide_doc)['misses']})")
        near_thigh = _stick(head=18, shoulder=48, thigh=11, gap=8)
        thigh_doc = measure_masks(same, near_thigh, "down")
        _expect(bad, thigh_doc["flags"], [], "close thighs grade")
        if match_of(thigh_doc)["misses"] != ["thighs"]:
            bad.append(f"thighs inside 0.85 still matched ({match_of(thigh_doc)['misses']})")
        if match_skip(["thigh_thin", "calf_thick", "head_narrow"]) != ["thighs", "head"]:
            bad.append("a source miss was copied onto the wrong axis")
        if match_skip(["no_ears", "calf_thick"]):
            bad.append("an ear or calf miss was treated as a silhouette copy")
        held = match_of(thigh_doc, skip=["thighs"])
        if held["misses"] or not held["match"] or held["flags"]:
            bad.append(f"a source that misses thighs was still copied ({held['misses']})")
        if match_step(thigh_doc, [], skip=["thighs"])["action"] != "pass":
            bad.append("a skipped thigh still asked for a tweak")
        near_head = _stick(head=22, shoulder=48, thigh=12, gap=8)
        head_doc = measure_masks(same, near_head, "down")
        _expect(bad, head_doc["flags"], [], "close head grade")
        if match_of(head_doc)["misses"] != ["head"]:
            bad.append(f"a head inside 0.10 still matched ({match_of(head_doc)['misses']})")
        if match_of(measure_masks(same, same, "down"))["match"] is not True:
            bad.append("an exact pair missed the tight band")
        for line in match_lines(close_doc):
            if "ribcage" in line.lower():
                bad.append("a match sentence asked for a wider ribcage")
        asked = match_step(close_doc, [])
        if asked["action"] != "prompt" or not asked["adds"]:
            bad.append("a close miss did not ask for a tweak")
        if match_step(close_doc, asked["adds"])["action"] != "rework":
            bad.append("a failed match sentence was repeated")
        doubled = cv2.resize(
            same.astype(np.uint8),
            (same.shape[1] * 2, same.shape[0] * 2),
            interpolation=cv2.INTER_NEAREST,
        ).astype(bool)
        grown_left, grown_right = _align(same, doubled)
        if not match_of(measure_masks(grown_left, grown_right, "down"))["match"]:
            bad.append("a larger copy of the same figure missed")
        magenta = Image.new("RGBA", (same.shape[1], same.shape[0]), (199, 30, 191, 255))
        paint = magenta.load()
        ys, xs = np.nonzero(same)
        for y, x in zip(ys.tolist(), xs.tolist()):
            paint[int(x), int(y)] = (235, 200, 180, 255)
        if not np.array_equal(_foreground(_plate(same)), same):
            bad.append("a keyed plate lost its mask")
        if not np.array_equal(_foreground(magenta), same):
            bad.append("a magenta plate lost its figure")
        solid = Image.new("RGBA", (32, 32), (255, 255, 255, 255))
        blank = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        for plate, label in ((solid, "solid"), (blank, "blank")):
            try:
                measure_pair(plate, plate, "down")
            except ValueError:
                continue
            bad.append(f"{label} plate was measured")
    except (ValueError, ZeroDivisionError) as exc:
        bad.append(f"shape measure {exc}")
    gray = Image.new("RGBA", (8, 8), (58, 58, 58, 255))
    gray.putpixel((3, 4), (30, 20, 20, 255))
    keyed = corner_key(gray)
    if not bool(keyed[4, 3]):
        bad.append("a dark figure pixel was keyed away")
    if bool(keyed[0, 0]):
        bad.append("the corner color stayed in the figure")
    bright = np.asarray(gray.convert("L")) > 120
    if bool(bright[4, 3]):
        bad.append("the gray plate was not a brightness miss")
    magenta_plate = Image.new("RGBA", (4, 4), (255, 0, 255, 255))
    magenta_plate.putpixel((1, 1), (20, 20, 20, 255))
    magenta_key = corner_key(magenta_plate)
    if not bool(magenta_key[1, 1]) or bool(magenta_key[0, 0]):
        bad.append("a magenta corner did not key the plate")
    clear = Image.new("RGBA", (4, 4), (0, 0, 0, 0))
    clear.putpixel((2, 2), (10, 10, 10, 255))
    alpha_key = corner_key(clear)
    if not bool(alpha_key[2, 2]) or bool(alpha_key[0, 0]):
        bad.append("a clear corner did not key from alpha")
    return bad
