"""Measure a silhouette against the measures that one asset lists.

The tool does not assume a head, a thigh, or a calf. A character lists those.
A building lists different ones. The numbers live on the asset. A missing list
is an error. A pass is not a look approval.
"""
from __future__ import annotations

import json
import struct
import tempfile
from pathlib import Path

from PIL import Image

from media.pipeline import mesh_check

BG_DISTANCE = 28
STILL_ROLES = frozenset({"mannequin-smooth", "mannequin-tpose-side", "mannequin-tpose-back"})


def still_view(role: str) -> str | None:
    """The silhouette a tuned still is measured as. A back plate is not a front plate."""
    if role not in STILL_ROLES:
        return None
    if role == "mannequin-tpose-side":
        return "side"
    if role == "mannequin-tpose-back":
        return "back"
    return "front"
# One entry per measure. high/low are the fail ids the tune loop already words.
# A new subject picks from this list. A new kind of measure is one entry here.
_RATIO = {
    "head": {"field": "head_ratio", "high": "head_wide", "low": "head_narrow", "views": ("front", "side")},
    "thigh": {"field": "thigh_ratio", "high": "thigh_thick", "low": "thigh_thin", "views": ("front", "side")},
    "calf": {"field": "calf_ratio", "high": "calf_thick", "low": None, "views": ("front", "side")},
    "aspect": {"field": "aspect_ratio", "high": "aspect_wide", "low": "aspect_tall", "views": ("front", "side", "any")},
}
_FLAG = {
    "ears": {"fail": "no_ears", "views": ("front",)},
}
_FIELDS = (
    "ok", "view", "head_ratio", "thigh_ratio", "calf_ratio", "aspect_ratio",
    "head_px", "chest_px", "thigh_px", "calf_px", "failed", "reason",
)


def gates_for(spec: dict) -> dict:
    """Read one asset's measure list. An unknown measure or a missing bound is an error."""
    raw = spec.get("measures")
    if not isinstance(raw, list) or not raw:
        raise ValueError("body data needs measures")
    measures = []
    seen: set[tuple[str, str]] = set()
    for index, row in enumerate(raw):
        if not isinstance(row, dict) or not isinstance(row.get("id"), str) or not row["id"]:
            raise ValueError(f"measures[{index}] needs an id")
        mid = row["id"]
        ratio = _RATIO.get(mid)
        flag = _FLAG.get(mid)
        if ratio is None and flag is None:
            known = ", ".join(sorted([*_RATIO, *_FLAG]))
            raise ValueError(f"unknown measure {mid}. Known measures: {known}")
        kind = ratio or flag
        view = row.get("view")
        if not isinstance(view, str) or view not in kind["views"]:
            raise ValueError(f"measure {mid} does not apply to view {view!r}")
        if (mid, view) in seen:
            raise ValueError(f"measure {mid} is listed twice for {view}")
        seen.add((mid, view))
        item: dict = {"id": mid, "view": view, "kind": "ratio" if ratio else "flag"}
        if ratio:
            if "min" not in row and "max" not in row:
                raise ValueError(f"measure {mid} needs min or max")
            if "min" in row:
                if not ratio["low"]:
                    raise ValueError(f"measure {mid} has no lower bound")
                item["min"] = float(row["min"])
            if "max" in row:
                item["max"] = float(row["max"])
            item["field"] = ratio["field"]
            item["high"] = ratio["high"]
            item["low"] = ratio["low"]
        else:
            if "min" in row or "max" in row:
                raise ValueError(f"measure {mid} takes no bounds")
            item["fail"] = flag["fail"]
        measures.append(item)
    deltas_raw = spec.get("deltas") or {}
    if not isinstance(deltas_raw, dict):
        raise ValueError("deltas must be an object")
    asked = {item["id"] for item in measures}
    deltas = {}
    for key, value in deltas_raw.items():
        if key not in _RATIO:
            raise ValueError(f"delta {key} is not a ratio measure")
        if key not in asked:
            raise ValueError(f"delta {key} has no measure")
        deltas[key] = float(value)
    return {"measures": measures, "deltas": deltas}


def gate_names(gates: dict) -> set[str]:
    """Fail tokens this asset listed. A match sentence does not replace one of these."""
    names: set[str] = set()
    for item in gates.get("measures") or []:
        if not isinstance(item, dict):
            continue
        for key in ("high", "low", "fail"):
            token = item.get(key)
            if token:
                names.add(str(token))
    return names


_BOUND = {
    "head": ("The head is {value:.2f} of the chest.", "Make the head a little larger", "Make the head a little smaller"),
    "thigh": ("The thighs are {value:.2f} of the chest.", "Make the thighs a little wider", "Make the thighs a little slimmer"),
    "calf": ("The calves are {value:.2f} of the chest.", "Make the calves a little wider", "Make the calves a little slimmer"),
}


def bound_map(measure: dict, gates: dict) -> dict[str, str]:
    """One small correction per open ratio. The number is this still, so the next miss reads differently."""
    failed = {str(item) for item in measure.get("failed") or []}
    view = str(measure.get("view") or "")
    out: dict[str, str] = {}
    for item in gates.get("measures") or []:
        if not isinstance(item, dict) or item.get("kind") != "ratio":
            continue
        if view and item.get("view") not in (view, "any"):
            continue
        field = str(item.get("field") or "")
        if field not in measure:
            continue
        value = float(measure[field])
        low = item.get("low")
        high = item.get("high")
        if low and str(low) in failed and "min" in item:
            out[str(low)] = _bound_sentence(str(item["id"]), value, "at least", float(item["min"]), wider=True)
        elif high and str(high) in failed and "max" in item:
            out[str(high)] = _bound_sentence(str(item["id"]), value, "at most", float(item["max"]), wider=False)
    return out


def _bound_sentence(measure_id: str, value: float, word: str, bound: float, *, wider: bool) -> str:
    lead, grow, shrink = _BOUND.get(
        measure_id,
        (f"The {measure_id} is {{value:.2f}}.", f"Make the {measure_id} a little larger", f"Make the {measure_id} a little smaller"),
    )
    move = grow if wider else shrink
    return f"{lead.format(value=value)} That width must be {word} {bound:.2f}. {move} and leave the other widths alone."


def _median(values: list[int]) -> int:
    ordered = sorted(values)
    return ordered[len(ordered) // 2]


def _mask(im: Image.Image) -> tuple[bytearray, int, int]:
    """Foreground is distance from the border color. A clear border also drops alpha under 128."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    pix = rgba.load()
    border_clear = False
    for x in range(0, w, max(1, w // 32)):
        if pix[x, 0][3] < 128 or pix[x, h - 1][3] < 128:
            border_clear = True
            break
    if not border_clear:
        for y in range(0, h, max(1, h // 32)):
            if pix[0, y][3] < 128 or pix[w - 1, y][3] < 128:
                border_clear = True
                break
    samples = [pix[x, 0][:3] for x in range(w)]
    samples.extend(pix[x, h - 1][:3] for x in range(w))
    samples.extend(pix[0, y][:3] for y in range(h))
    samples.extend(pix[w - 1, y][:3] for y in range(h))
    bg = tuple(_median([sample[channel] for sample in samples]) for channel in range(3))
    limit = BG_DISTANCE * BG_DISTANCE
    mask = bytearray(w * h)
    for y in range(h):
        row = y * w
        for x in range(w):
            if border_clear and pix[x, y][3] < 128:
                continue
            red, green, blue = pix[x, y][:3]
            dist = (red - bg[0]) ** 2 + (green - bg[1]) ** 2 + (blue - bg[2]) ** 2
            if dist > limit:
                mask[row + x] = 1
    return _largest(mask, w, h), w, h


def _largest(mask: bytearray, w: int, h: int) -> bytearray:
    """Keep the largest 8-connected mass so a speck cannot set the bbox."""
    seen = bytearray(w * h)
    best: list[int] = []
    for start in range(w * h):
        if seen[start] or not mask[start]:
            continue
        stack = [start]
        seen[start] = 1
        comp: list[int] = []
        while stack:
            cur = stack.pop()
            comp.append(cur)
            cy, cx = divmod(cur, w)
            for ny in range(cy - 1, cy + 2):
                if ny < 0 or ny >= h:
                    continue
                for nx in range(cx - 1, cx + 2):
                    if nx < 0 or nx >= w:
                        continue
                    nxt = ny * w + nx
                    if not seen[nxt] and mask[nxt]:
                        seen[nxt] = 1
                        stack.append(nxt)
        if len(comp) > len(best):
            best = comp
    out = bytearray(w * h)
    for index in best:
        out[index] = 1
    return out


def _row_stats(mask: bytearray, w: int, h: int) -> tuple[list[int], list[list[int]]]:
    """Span and solid runs per row. A one or two pixel hole is closed."""
    spans = [0] * h
    runs: list[list[int]] = [[] for _ in range(h)]
    for y in range(h):
        row = bytearray(mask[y * w:(y + 1) * w])
        index = 0
        while index < w:
            if row[index]:
                index += 1
                continue
            end = index
            while end < w and not row[end]:
                end += 1
            if index > 0 and end < w and end - index <= 2:
                for fill in range(index, end):
                    row[fill] = 1
            index = end
        first = -1
        last = -1
        run = 0
        widths: list[int] = []
        for x in range(w):
            if row[x]:
                if first < 0:
                    first = x
                last = x
                run += 1
            elif run:
                widths.append(run)
                run = 0
        if run:
            widths.append(run)
        if first >= 0:
            spans[y] = last - first + 1
        runs[y] = widths
    return spans, runs


def _head_width(spans: list[int], top: int, height: int) -> tuple[int, int, bool]:
    """Widest row above the neck. A shoulder that widens in steps must not count as the head."""
    seen = 0
    neck_y = None
    neck_w = 10**9
    shrinking = False
    limit = min(len(spans), top + int(height * 0.45))
    ready = top + max(3, int(height * 0.05))
    for y in range(top, limit):
        width = spans[y]
        if not shrinking:
            if width >= seen:
                seen = width
                continue
            if seen >= 8 and y >= ready and width <= seen * 0.85:
                shrinking = True
                neck_y = y
                neck_w = width
            continue
        if 0 < width < neck_w:
            neck_w = width
            neck_y = y
        if width > seen and width > neck_w * 1.5:
            break
    if neck_y is None:
        band = [spans[y] for y in range(top, min(limit, top + int(height * 0.28)))]
        return (max(band) if band else 0), top + int(height * 0.28), False
    band = [spans[y] for y in range(top, neck_y)]
    return (max(band) if band else 0), neck_y, True


def _widest(row: list[int]) -> int:
    return max(row) if row else 0


def _chest_width(spans: list[int], runs: list[list[int]], top: int, bottom: int, head_end: int) -> int:
    """Torso width just under the outstretched arms. The arm span is not the chest."""
    height = bottom - top + 1
    arm_lo = head_end
    arm_hi = min(bottom, top + int(height * 0.75))
    if arm_hi <= arm_lo:
        arm_lo = top
    arm_y = max(range(arm_lo, arm_hi), key=lambda y: _widest(runs[y]))
    arm = _widest(runs[arm_y])
    under = arm_y
    floor = min(bottom, top + int(height * 0.62))
    while under < floor and arm and _widest(runs[under]) > arm * 0.42:
        under += 1
    if arm and _widest(runs[min(under, bottom)]) > arm * 0.42:
        under = min(bottom, top + int(height * 0.40))
    end = min(bottom + 1, under + max(3, int(height * 0.08)))
    widths = [max(runs[y]) for y in range(under, end) if runs[y]]
    return _median(widths) if widths else 0


def _ear_lobes(spans: list[int], top: int, neck_y: int) -> bool:
    """True when the lower head widens again. A smooth oval has one width peak."""
    span = neck_y - top
    if span < 16:
        return False
    cut = top + int(span * 0.55)
    upper = [spans[y] for y in range(top, cut) if spans[y] > 0]
    lower = [spans[y] for y in range(cut, neck_y) if spans[y] > 0]
    if not upper or not lower:
        return False
    skull = max(upper)
    if skull < 8:
        return False
    bulge = max(3, int(skull * 0.025))
    if max(lower) >= skull + bulge:
        return True
    valley = skull
    rebound = 0
    for width in lower:
        if width < valley:
            valley = width
        rebound = max(rebound, width - valley)
    tuck = skull - valley
    return tuck >= max(2, int(skull * 0.012)) and rebound >= bulge


def clip_ear_lobes(im: Image.Image) -> tuple[Image.Image, int]:
    """Cut lower-head lobes back to the skull curve. A smooth head is unchanged."""
    rgba = im.convert("RGBA")
    mask, w, h = _mask(rgba)
    spans, _runs = _row_stats(mask, w, h)
    occupied = [y for y in range(h) if spans[y]]
    if len(occupied) < 16:
        return rgba, 0
    top = occupied[0]
    _head, neck_y, _flared = _head_width(spans, top, occupied[-1] - top + 1)
    if not _ear_lobes(spans, top, neck_y):
        return rgba, 0
    cut = top + int((neck_y - top) * 0.55)
    upper = [y for y in range(top, cut) if spans[y] > 0]
    if not upper:
        return rgba, 0
    skull = max(spans[y] for y in upper)
    skull_y = max(y for y in upper if spans[y] == skull)

    def edges(y: int) -> tuple[int, int]:
        row = y * w
        xs = [x for x in range(w) if mask[row + x]]
        return xs[0], xs[-1]

    allow_left, allow_right = edges(skull_y)
    pix = rgba.load()
    background = pix[0, 0]
    changed = 0
    for y in range(skull_y + 1, neck_y):
        row = y * w
        xs = [x for x in range(w) if mask[row + x]]
        if not xs:
            continue
        left, right = xs[0], xs[-1]
        if left > allow_left:
            allow_left = left
        if right < allow_right:
            allow_right = right
        for x in xs:
            if x < allow_left or x > allow_right:
                pix[x, y] = background
                mask[row + x] = 0
                changed += 1
    return rgba, changed


def slim_calves(im: Image.Image, factor: float = 0.72) -> tuple[Image.Image, int]:
    """Narrow the front calf columns. Thighs and feet stay. A side view is unchanged."""
    if not 0.4 <= factor <= 1:
        raise ValueError("calf factor must sit between 0.4 and 1")
    rgba = im.convert("RGBA")
    mask, w, h = _mask(rgba)
    spans, runs = _row_stats(mask, w, h)
    occupied = [y for y in range(h) if spans[y]]
    if len(occupied) < 16:
        return rgba, 0
    top, bottom = occupied[0], occupied[-1]
    height = bottom - top + 1
    _thigh, split = _limb(runs, top, height, 0.62, 0.70)
    if not split:
        return rgba, 0
    pix = rgba.load()
    background = pix[0, 0]
    changed = 0
    y_lo = top + int(height * 0.72)
    y_hi = top + int(height * 0.93)
    for y in range(y_lo, min(y_hi, h)):
        if not runs[y]:
            continue
        along = (y - y_lo) / max(1, y_hi - y_lo)
        if along < 0.25:
            scale = 1 - (1 - factor) * (along / 0.25)
        elif along > 0.75:
            scale = 1 - (1 - factor) * ((1 - along) / 0.25)
        else:
            scale = factor
        row = y * w
        xs = [x for x in range(w) if mask[row + x]]
        if len(xs) < 4:
            continue
        gaps = [(xs[i + 1] - xs[i], i) for i in range(len(xs) - 1)]
        _gap, cut = max(gaps)
        legs = [xs[: cut + 1], xs[cut + 1 :]]
        painted: set[int] = set()
        for leg in legs:
            if len(leg) < 2:
                continue
            center = (leg[0] + leg[-1]) / 2
            half = (leg[-1] - leg[0]) / 2 * scale
            x0 = max(0, int(round(center - half)))
            x1 = min(w - 1, int(round(center + half)))
            for x in range(x0, x1 + 1):
                src = int(round(center + (x - center) / scale))
                src = min(leg[-1], max(leg[0], src))
                pix[x, y] = pix[src, y]
                mask[row + x] = 1
                painted.add(x)
        for x in xs:
            if x not in painted:
                pix[x, y] = background
                mask[row + x] = 0
                changed += 1
    return rgba, changed


def _two_legs(xs: list[int]) -> tuple[tuple[int, int], tuple[int, int]] | None:
    """The two widest foreground masses on one row, when a real gap splits them."""
    if len(xs) < 4:
        return None
    gaps = [(xs[index + 1] - xs[index], index) for index in range(len(xs) - 1)]
    gap, cut = max(gaps)
    if gap < 3:
        return None
    legs = [xs[: cut + 1], xs[cut + 1 :]]
    spans: list[tuple[int, int]] = []
    for leg in legs:
        if len(leg) < 2:
            return None
        spans.append((leg[0], leg[-1]))
    return spans[0], spans[1]


def _scale_leg_row(pix, mask: bytearray, w: int, y: int, scale: float, background: tuple) -> None:
    """Scale each leg about its own center. A gap of four pixels is the stop."""
    row = y * w
    xs = [x for x in range(w) if mask[row + x]]
    spans = _two_legs(xs)
    if spans is None:
        return
    colors = {x: pix[x, y] for x in xs}
    centers = []
    halves = []
    for leg in spans:
        centers.append((leg[0] + leg[-1]) / 2)
        halves.append((leg[-1] - leg[0]) / 2)
    room = (centers[1] - centers[0]) - 4
    base = halves[0] + halves[1]
    if base > 0 and room > 0 and base * scale > room:
        scale = room / base
    if abs(scale - 1) < 0.01:
        return
    painted: set[int] = set()
    for center, half, leg in zip(centers, halves, spans):
        grown = half * scale
        x0 = max(0, int(round(center - grown)))
        x1 = min(w - 1, int(round(center + grown)))
        for x in range(x0, x1 + 1):
            src = int(round(center + (x - center) / scale))
            src = min(leg[1], max(leg[0], src))
            pix[x, y] = colors[src]
            mask[row + x] = 1
            painted.add(x)
    for x in xs:
        if x not in painted:
            pix[x, y] = background
            mask[row + x] = 0


def fit_front_thighs(im: Image.Image, target: float) -> tuple[Image.Image, float]:
    """Scale each front thigh toward target times the chest. Head, chest, and calf stay.

    A side view is unchanged. The scale stops before the two legs meet. The
    returned image is a copy. This is not a look approval.
    """
    if not 0.2 <= target <= 1.2:
        raise ValueError("thigh target is out of range")
    rgba = im.convert("RGBA")
    mask, w, h = _mask(rgba)
    spans, runs = _row_stats(mask, w, h)
    occupied = [y for y in range(h) if spans[y]]
    if len(occupied) < 16:
        return rgba, 1.0
    top, bottom = occupied[0], occupied[-1]
    height = bottom - top + 1
    _thigh, split = _limb(runs, top, height, 0.62, 0.70)
    if not split:
        return rgba, 1.0
    sil = _silhouette(mask, w, h, "front")
    if sil is None or not sil["measurable"] or sil["view"] != "front" or sil["thigh_px"] < 2:
        return rgba, 1.0
    if abs(sil["thigh_ratio"] - target) <= 0.005:
        return rgba, 1.0
    scale = (target * sil["chest_px"]) / sil["thigh_px"]
    scale = min(1.6, max(0.7, scale))
    full0 = top + int(height * 0.62)
    full1 = top + int(height * 0.70)
    y_lo = top + int(height * 0.56)
    y_hi = min(h, top + int(height * 0.76))
    pix = rgba.load()
    background = pix[0, 0]
    for y in range(y_lo, y_hi):
        if y < full0:
            span = max(1, full0 - y_lo)
            along = (y - y_lo) / span
            row_scale = 1 + (scale - 1) * along
        elif y >= full1:
            span = max(1, y_hi - full1)
            along = (y_hi - y) / span
            row_scale = 1 + (scale - 1) * along
        else:
            row_scale = scale
        _scale_leg_row(pix, mask, w, y, row_scale, background)
    return rgba, scale


def _torso_band(runs: list[list[int]], neck_y: int, top: int, height: int) -> int:
    """Chest depth when the arms are not outstretched in this view."""
    y1 = top + int(height * 0.48)
    if y1 <= neck_y:
        y1 = neck_y + max(3, int(height * 0.08))
    widths = [_widest(runs[y]) for y in range(neck_y, min(y1, len(runs))) if runs[y]]
    if not widths:
        return 0
    peak = max(widths)
    solid = [width for width in widths if width >= peak * 0.6]
    return _median(solid or widths)


def _limb(runs: list[list[int]], top: int, height: int, start: float, stop: float) -> tuple[int, bool]:
    """Median width of the thicker leg in a height band, and whether the legs are two masses."""
    widths: list[int] = []
    split = 0
    y0 = top + int(height * start)
    y1 = max(y0 + 1, top + int(height * stop))
    for y in range(y0, min(y1, len(runs))):
        row = sorted(runs[y], reverse=True)
        if not row:
            continue
        if len(row) >= 2 and row[1] >= row[0] * 0.45:
            split += 1
        widths.append(row[0])
    if not widths:
        return 0, False
    return _median(widths), split * 2 >= len(widths)


def _requested(gates: dict, view: str) -> list[dict]:
    return [item for item in gates["measures"] if item["view"] in (view, "any")]


def _blank_ratios() -> dict:
    return {
        "head_ratio": 0.0,
        "thigh_ratio": 0.0,
        "calf_ratio": 0.0,
        "aspect_ratio": 0.0,
        "head_px": 0,
        "chest_px": 0,
        "thigh_px": 0,
        "calf_px": 0,
    }


def _closed(gates: dict, view: str, reason: str) -> dict:
    """Fail the measures this asset asked for. Do not invent a body part it did not list."""
    failed: list[str] = []
    for item in _requested(gates, view):
        if item["kind"] != "ratio" or not item.get("high"):
            continue
        if item["high"] not in failed:
            failed.append(item["high"])
    if not failed:
        for item in _requested(gates, view):
            fail = item.get("fail") or item.get("high")
            if fail and fail not in failed:
                failed.append(fail)
    if not failed:
        failed = ["unmeasured"]
    return {"ok": False, "view": view, "failed": failed, "reason": reason, **_blank_ratios()}


def _apply(readings: dict, gates: dict) -> dict:
    kind = str(readings["view"])
    failed: list[str] = []
    for item in _requested(gates, kind):
        if item["kind"] == "flag":
            if item["id"] == "ears" and readings["ears"]:
                failed.append(item["fail"])
            continue
        if item["id"] != "aspect" and not readings["measurable"]:
            failed.append(item["high"])
            continue
        value = float(readings[item["field"]])
        if "max" in item and value > item["max"]:
            failed.append(item["high"])
        elif item.get("low") and "min" in item and value < item["min"]:
            failed.append(item["low"])
    asked = {item["id"] for item in _requested(gates, kind)}
    if "aspect" in asked and "head" not in asked:
        reason = f"{kind} aspect {readings['aspect_ratio']:.2f}"
    else:
        reason = (
            f"{kind} head {readings['head_ratio']:.2f} "
            f"thigh {readings['thigh_ratio']:.2f} calf {readings['calf_ratio']:.2f}"
        )
    if failed:
        reason += " fail " + ",".join(failed)
    return {
        "ok": not failed,
        "view": kind,
        "failed": failed,
        "reason": reason,
        "head_ratio": readings["head_ratio"],
        "thigh_ratio": readings["thigh_ratio"],
        "calf_ratio": readings["calf_ratio"],
        "aspect_ratio": readings["aspect_ratio"],
        "head_px": readings["head_px"],
        "chest_px": readings["chest_px"],
        "thigh_px": readings["thigh_px"],
        "calf_px": readings["calf_px"],
    }


def _silhouette(mask: bytearray, w: int, h: int, view: str | None) -> dict | None:
    spans, runs = _row_stats(mask, w, h)
    occupied = [y for y in range(h) if spans[y]]
    if len(occupied) < 16:
        return None
    top, bottom = occupied[0], occupied[-1]
    height = bottom - top + 1
    head_px, head_end, flared = _head_width(spans, top, height)
    arm_hi = min(bottom, top + int(height * 0.55))
    arm = 0
    if arm_hi > head_end:
        arm = max(_widest(runs[y]) for y in range(head_end, arm_hi))
    if flared and arm > head_px * 1.4:
        chest_px = _chest_width(spans, runs, top, bottom, head_end)
    else:
        chest_px = _torso_band(runs, head_end, top, height)
    thigh_px, split = _limb(runs, top, height, 0.62, 0.70)
    calf_px, _calf_split = _limb(runs, top, height, 0.80, 0.88)
    # An explicit back stays back. Front bands and the ear flag are not applied to it.
    kind = view if view in ("front", "side", "back") else ("front" if split else "side")
    width = max(spans[top:bottom + 1])
    measurable = chest_px >= 4 and head_px >= 4
    return {
        "view": kind,
        "head_ratio": round(head_px / chest_px, 3) if measurable else 0.0,
        "thigh_ratio": round(thigh_px / chest_px, 3) if measurable else 0.0,
        "calf_ratio": round(calf_px / chest_px, 3) if measurable else 0.0,
        "aspect_ratio": round(width / height, 3) if height else 0.0,
        "head_px": head_px,
        "chest_px": chest_px,
        "thigh_px": thigh_px,
        "calf_px": calf_px,
        "ears": bool(measurable and kind == "front" and _ear_lobes(spans, top, head_end)),
        "measurable": measurable,
    }


def measure_mask(mask: bytearray, w: int, h: int, gates: dict, *, view: str | None = None) -> dict:
    """Judge one silhouette by the measures this asset listed. view forces front, side, or back."""
    readings = _silhouette(mask, w, h, view)
    if readings is None:
        kind = view if view in ("front", "side") else "front"
        return _closed(gates, kind, "no silhouette")
    body = [
        item for item in _requested(gates, readings["view"])
        if item["kind"] == "ratio" and item["id"] != "aspect"
    ]
    if body and not readings["measurable"]:
        return _closed(gates, readings["view"], "no ribcage to measure")
    return _apply(readings, gates)


def measure_image(path: Path, gates: dict, *, view: str | None = None) -> dict:
    """Measure a still. A missing file is an error. A blank plate fails the measures it was given."""
    if not path.is_file():
        raise ValueError(f"no image {path}")
    with Image.open(path) as im:
        mask, w, h = _mask(im)
    return measure_mask(mask, w, h, gates, view=view)


def mismatches(left: dict, right: dict, deltas: dict) -> bool:
    """True when two views of the same class drifted on a measure this asset compares."""
    if left.get("view") != right.get("view"):
        return False
    for key, limit in deltas.items():
        field = _RATIO[key]["field"]
        if abs(float(left.get(field, 0)) - float(right.get(field, 0))) > float(limit):
            return True
    return False


def with_reference(root: Path, subject_id: str, measure: dict, deltas: dict) -> dict:
    """Fail a passing still that drifts from the first passing still of that asset and view."""
    path = root / "data" / "pipeline" / "wip" / "gen" / f"{subject_id}-proportion-ref.json"
    blob: dict = {}
    if path.is_file():
        blob = json.loads(path.read_text(encoding="utf-8"))
    kind = str(measure.get("view") or "front")
    ref = blob.get(kind)
    failed = list(measure.get("failed") or [])
    if measure.get("ok") and isinstance(ref, dict) and ref.get("ok") and mismatches(measure, ref, deltas):
        failed.append("proportion_mismatch")
    elif measure.get("ok") and not (isinstance(ref, dict) and ref.get("ok")):
        blob[kind] = {key: measure[key] for key in ("ok", "view", "head_ratio", "thigh_ratio", "calf_ratio")}
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(blob, indent=2) + "\n", encoding="utf-8")
    out = dict(measure)
    out["failed"] = failed
    out["ok"] = not failed
    if failed and "proportion_mismatch" in failed:
        out["reason"] = str(measure.get("reason") or kind) + " fail " + ",".join(failed)
    return out


def proportion_review(measure: dict) -> dict | None:
    """A failing measure is the whole review. A pass returns None so the vision pass still runs."""
    if measure.get("ok"):
        return None
    return merge_review(
        {"verdict": "fail", "failed": [], "checks": [], "clauses": {}},
        measure,
    )


def merge_review(doc: dict, measure: dict) -> dict:
    """Add measurement fails to a vision review. An empty fail list leaves the vision verdict."""
    failed = [str(item) for item in doc.get("failed") or []]
    checks = list(doc.get("checks") or [])
    for cid in measure.get("failed") or []:
        if cid not in failed:
            failed.append(cid)
        checks.append({"id": cid, "pass": False, "reason": measure.get("reason", "")})
    out = dict(doc)
    out["failed"] = failed
    out["checks"] = checks
    out["verdict"] = "fail" if failed else out.get("verdict", "pass")
    out["proportion"] = {key: measure[key] for key in _FIELDS if key in measure}
    return out


def _raster(points: list[tuple[float, float, float]], faces: list[tuple[int, int, int]], horizontal: int, size: int = 180) -> bytearray:
    """Fill the mesh silhouette. horizontal 0 is X (front). horizontal 2 is Z (side)."""
    if not points:
        return bytearray(size * size)
    xs = [point[horizontal] for point in points]
    ys = [point[1] for point in points]
    min_x, max_x = min(xs), max(xs)
    min_y, max_y = min(ys), max(ys)
    span = max(max_x - min_x, max_y - min_y, 1e-6)
    pad = 8
    scale = (size - 2 * pad) / span

    def project(index: int) -> tuple[float, float]:
        point = points[index]
        px = pad + (point[horizontal] - min_x) * scale
        py = pad + (max_y - point[1]) * scale
        return px, py

    mask = bytearray(size * size)

    def edge(a: tuple[float, float], b: tuple[float, float], y: float, hits: list[float]) -> None:
        y0, y1 = a[1], b[1]
        if y0 == y1 or y < min(y0, y1) or y > max(y0, y1):
            return
        hits.append(a[0] + (y - y0) / (y1 - y0) * (b[0] - a[0]))

    for tri in faces:
        proj = [project(tri[0]), project(tri[1]), project(tri[2])]
        y0 = max(0, int(min(p[1] for p in proj)))
        y1 = min(size - 1, int(max(p[1] for p in proj)))
        for y in range(y0, y1 + 1):
            hits: list[float] = []
            edge(proj[0], proj[1], y + 0.5, hits)
            edge(proj[1], proj[2], y + 0.5, hits)
            edge(proj[2], proj[0], y + 0.5, hits)
            if len(hits) < 2:
                continue
            x0 = max(0, int(min(hits)))
            x1 = min(size - 1, int(max(hits)))
            row = y * size
            for x in range(x0, x1 + 1):
                mask[row + x] = 1
    return mask


def _skip(view: str) -> dict:
    return {"ok": True, "view": view, "failed": [], "reason": f"{view} not requested", **_blank_ratios()}


def _scale_thigh_x(points: list[tuple[float, float, float]], factor: float) -> list[tuple[float, float, float]]:
    """Scale each front thigh about its own center. Y and Z stay. A merged pair is unchanged."""
    if abs(factor - 1) < 0.01 or len(points) < 16:
        return points
    ys = [point[1] for point in points]
    y0, y1 = min(ys), max(ys)
    height = y1 - y0
    if height <= 1e-6:
        return points
    xs = [point[0] for point in points]
    mid = (min(xs) + max(xs)) / 2
    left: list[float] = []
    right: list[float] = []
    for point in points:
        along = (y1 - point[1]) / height
        if 0.62 <= along <= 0.70:
            (left if point[0] < mid else right).append(point[0])
    if len(left) < 4 or len(right) < 4:
        return points
    left_c = sorted(left)[len(left) // 2]
    right_c = sorted(right)[len(right) // 2]
    scaled: list[tuple[float, float, float]] = []
    for point in points:
        along = (y1 - point[1]) / height
        if along < 0.56 or along > 0.76:
            scaled.append(point)
            continue
        if along < 0.62:
            blend = (along - 0.56) / 0.06
        elif along > 0.70:
            blend = (0.76 - along) / 0.06
        else:
            blend = 1.0
        row = 1 + (factor - 1) * blend
        center = left_c if point[0] < mid else right_c
        scaled.append((center + (point[0] - center) * row, point[1], point[2]))
    return scaled


def fit_mesh_front_thigh(src: Path, dest: Path, gates: dict, target: float) -> dict:
    """Scale the front thigh band toward target times the chest. The source glb stays.

    Other attributes stay. A pass is not a look approval.
    """
    if not 0.2 <= target <= 1.2:
        raise ValueError("thigh target is out of range")
    if not src.is_file():
        raise ValueError(f"no mesh {src}")
    if src.resolve() == dest.resolve():
        raise ValueError("thigh fit would overwrite its source")
    points, faces = mesh_check.load_primitive(src)
    if not faces:
        raise ValueError(f"{src.name} has no triangles")
    current = points
    best = points
    best_gap = 10.0
    for _turn in range(6):
        front = measure_mask(_raster(current, faces, 0), 180, 180, gates, view="front")
        ratio = float(front.get("thigh_ratio") or 0)
        gap = abs(ratio - target)
        if gap < best_gap:
            best_gap = gap
            best = current
        if gap <= 0.01 or ratio <= 0.05:
            break
        factor = min(1.25, max(0.75, target / ratio))
        nxt = _scale_thigh_x(current, factor)
        if nxt is current:
            break
        current = nxt
    mesh_check.rewrite_positions(src, dest, best)
    return check_glb(dest, gates)


def check_glb(path: Path, gates: dict) -> dict:
    """Project a GLB and judge the views this asset listed. A fragment is the mesh check's job."""
    points, faces = mesh_check.load_primitive(path)
    wants = {
        "front": any(item["view"] in ("front", "any") for item in gates["measures"]),
        "side": any(item["view"] in ("side", "any") for item in gates["measures"]),
    }
    if not faces:
        front = _closed(gates, "front", "mesh has no triangles") if wants["front"] else _skip("front")
        side = _closed(gates, "side", "mesh has no triangles") if wants["side"] else _skip("side")
    else:
        front = measure_mask(_raster(points, faces, 0), 180, 180, gates, view="front") if wants["front"] else _skip("front")
        side = measure_mask(_raster(points, faces, 2), 180, 180, gates, view="side") if wants["side"] else _skip("side")
    failed: list[str] = []
    if wants["front"]:
        failed.extend(f"front {cid}" for cid in front["failed"])
    if wants["side"]:
        failed.extend(f"side {cid}" for cid in side["failed"])
    reason = f"front {front['reason']}; side {side['reason']}"
    return {"ok": not failed, "reason": reason, "failed": failed, "front": front, "side": side}


def _stamp(mask: bytearray, w: int, x0: int, x1: int, y0: int, y1: int) -> None:
    for y in range(y0, y1):
        row = y * w
        for x in range(x0, x1):
            mask[row + x] = 1


def _figure(w: int, h: int, *, head: int, chest: int, thigh: int, calf: int, side: bool) -> bytearray:
    """A flat T-pose silhouette. side keeps one leg mass and still reaches both ways with the arms."""
    mask = bytearray(w * h)
    cx = w // 2
    gap = 10
    _stamp(mask, w, cx - head // 2, cx + head // 2, 16, 74)
    _stamp(mask, w, cx - 8, cx + 8, 66, 96)
    _stamp(mask, w, 8, w - 8, 84, 100)
    _stamp(mask, w, cx - chest // 2, cx + chest // 2, 92, 158)
    if side:
        _stamp(mask, w, cx - max(chest, thigh) // 2, cx + max(chest, thigh) // 2, 150, 176)
        _stamp(mask, w, cx - thigh // 2, cx + thigh // 2, 168, 236)
        _stamp(mask, w, cx - calf // 2, cx + calf // 2, 228, 286)
        _stamp(mask, w, cx - 12, cx + 12, 278, 300)
    else:
        _stamp(mask, w, cx - gap - thigh, cx + gap + thigh, 150, 176)
        _stamp(mask, w, cx - gap - thigh, cx - gap, 168, 236)
        _stamp(mask, w, cx + gap, cx + gap + thigh, 168, 236)
        _stamp(mask, w, cx - gap - calf, cx - gap, 228, 286)
        _stamp(mask, w, cx + gap, cx + gap + calf, 228, 286)
        _stamp(mask, w, cx - gap - 12, cx - gap, 278, 300)
        _stamp(mask, w, cx + gap, cx + gap + 12, 278, 300)
    return mask


def _box(origin: int, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float):
    verts = [
        (x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
        (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1),
    ]
    quads = ((0, 1, 2, 3), (4, 6, 5, 7), (0, 4, 5, 1), (3, 2, 6, 7), (0, 3, 7, 4), (1, 5, 6, 2))
    faces = []
    for a, b, c, d in quads:
        faces.append((origin + a, origin + b, origin + c))
        faces.append((origin + a, origin + c, origin + d))
    return [(x, y, z) for x, y, z in verts], faces


def _write_glb(path: Path, points: list[tuple[float, float, float]], faces: list[tuple[int, int, int]]) -> None:
    pos = b"".join(struct.pack("<fff", *point) for point in points)
    indices = [index for tri in faces for index in tri]
    idx = b"".join(struct.pack("<I", index) for index in indices)
    blob = pos + idx
    doc = {
        "asset": {"version": "2.0"},
        "buffers": [{"byteLength": len(blob)}],
        "bufferViews": [
            {"buffer": 0, "byteOffset": 0, "byteLength": len(pos)},
            {"buffer": 0, "byteOffset": len(pos), "byteLength": len(idx)},
        ],
        "accessors": [
            {"bufferView": 0, "componentType": 5126, "count": len(points), "type": "VEC3"},
            {"bufferView": 1, "componentType": 5125, "count": len(indices), "type": "SCALAR"},
        ],
        "meshes": [{"primitives": [{"attributes": {"POSITION": 0}, "indices": 1}]}],
    }
    raw = json.dumps(doc, separators=(",", ":")).encode("utf-8")
    raw += b" " * ((4 - len(raw) % 4) % 4)
    chunks = b"".join((
        struct.pack("<I4s", len(raw), b"JSON"),
        raw,
        struct.pack("<I4s", len(blob), b"BIN\x00"),
        blob,
    ))
    path.write_bytes(b"glTF" + struct.pack("<II", 2, 12 + len(chunks)) + chunks)


def _mannequin_glb(path: Path, *, head_half: float) -> None:
    """Boxes in a T-pose. head_half is half the head width on X."""
    parts = [
        _box(0, -head_half, head_half, 1.55, 1.95, -0.18, 0.18),
        _box(8, -0.18, 0.18, 1.05, 1.48, -0.14, 0.14),
        _box(16, -1.0, 1.0, 1.40, 1.52, -0.04, 0.04),
        _box(24, -0.24, -0.12, 0.45, 1.02, -0.08, 0.08),
        _box(32, 0.12, 0.24, 0.45, 1.02, -0.08, 0.08),
        _box(40, -0.20, -0.12, 0.05, 0.42, -0.06, 0.06),
        _box(48, 0.12, 0.20, 0.05, 0.42, -0.06, 0.06),
    ]
    points: list[tuple[float, float, float]] = []
    faces: list[tuple[int, int, int]] = []
    for verts, tris in parts:
        points.extend(verts)
        faces.extend(tris)
    _write_glb(path, points, faces)


def _female_spec() -> dict:
    """Synthetic stand-in for the female mannequin's measure list. Not a production default."""
    return {
        "measures": [
            {"id": "head", "view": "front", "min": 0.75, "max": 1.20},
            {"id": "thigh", "view": "front", "max": 0.50},
            {"id": "calf", "view": "front", "max": 0.32},
            {"id": "ears", "view": "front"},
            {"id": "head", "view": "side", "min": 0.90, "max": 1.90},
            {"id": "thigh", "view": "side", "max": 0.95},
            {"id": "calf", "view": "side", "max": 0.72},
        ],
        "deltas": {"head": 0.15, "thigh": 0.12, "calf": 0.10},
    }


def _stacked_box(
    points: list[tuple[float, float, float]],
    faces: list[tuple[int, int, int]],
    x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, steps: int,
) -> None:
    """A box with vertices along its height, so a thigh band has something to scale."""
    rings: list[int] = []
    for step in range(steps + 1):
        y = y0 + (y1 - y0) * step / steps
        rings.append(len(points))
        points.extend(((x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)))
    for ring in range(steps):
        start = rings[ring]
        nxt = rings[ring + 1]
        for corner in range(4):
            other = (corner + 1) % 4
            faces.append((start + corner, nxt + corner, nxt + other))
            faces.append((start + corner, nxt + other, start + other))


def selftest() -> list[str]:
    """A listed measure is judged. A measure the asset did not list is not."""
    bad: list[str] = []
    try:
        gates_for({})
        bad.append("a subject with no measures was accepted")
    except ValueError:
        pass
    try:
        gates_for({"measures": [{"id": "roof", "view": "front", "max": 1}]})
        bad.append("an unknown measure was accepted")
    except ValueError:
        pass
    gates = gates_for(_female_spec())
    slim = measure_mask(_figure(220, 320, head=40, chest=36, thigh=14, calf=10, side=False), 220, 320, gates)
    if not slim["ok"] or slim["view"] != "front":
        bad.append(f"a slim front failed ({slim['reason']})")
    if proportion_review(slim) is not None:
        bad.append("a passing measure skipped the vision pass")
    thin_spec = _female_spec()
    thin_spec["measures"][1] = {"id": "thigh", "view": "front", "min": 0.44, "max": 0.50}
    thin = measure_mask(_figure(220, 320, head=40, chest=36, thigh=14, calf=10, side=False), 220, 320, gates_for(thin_spec))
    if "thigh_thin" not in thin["failed"]:
        bad.append(f"a thin thigh passed a minimum ({thin['reason']})")
    thick_line = bound_map(
        {"view": "front", "failed": ["thigh_thick"], "thigh_ratio": 0.51},
        gates_for({"measures": [{"id": "thigh", "view": "front", "min": 0.44, "max": 0.50}]}),
    ).get("thigh_thick", "")
    if "0.51" not in thick_line or "0.50" not in thick_line or "a little slimmer" not in thick_line:
        bad.append(f"a thigh just over the maximum was not a small slim ({thick_line})")
    if "ribcage" in thick_line.lower() or "much slimmer" in thick_line:
        bad.append("a small slim used the old thigh sentence")
    narrow_line = bound_map(
        {"view": "front", "failed": ["head_narrow"], "head_ratio": 0.62},
        gates_for({"measures": [{"id": "head", "view": "front", "min": 0.73, "max": 1.2}]}),
    ).get("head_narrow", "")
    if "0.62" not in narrow_line or "0.73" not in narrow_line or "leave the other widths alone" not in narrow_line:
        bad.append(f"a narrow head was not a small enlarge ({narrow_line})")
    early = proportion_review(thin)
    if early is None or "thigh_thin" not in early["failed"]:
        bad.append("a thin thigh did not become the review")
    if "no_ears" in slim["failed"]:
        bad.append(f"a smooth head was called ears ({slim['reason']})")
    eared = bytearray(_figure(220, 320, head=40, chest=36, thigh=14, calf=10, side=False))
    cx = 110
    for y in range(50, 64):
        row = y * 220
        for x in range(cx - 26, cx - 16):
            eared[row + x] = 1
        for x in range(cx + 16, cx + 26):
            eared[row + x] = 1
    heard = measure_mask(eared, 220, 320, gates)
    if "no_ears" not in heard["failed"]:
        bad.append(f"ear lobes passed ({heard['reason']})")
    quiet_spec = _female_spec()
    quiet_spec["measures"] = [row for row in quiet_spec["measures"] if row["id"] != "ears"]
    quiet = measure_mask(eared, 220, 320, gates_for(quiet_spec))
    if "no_ears" in quiet["failed"]:
        bad.append("ears were judged for an asset that did not list them")
    plate = Image.new("RGB", (220, 320), (199, 30, 191))
    paint = plate.load()
    for index, on in enumerate(eared):
        if on:
            paint[index % 220, index // 220] = (235, 200, 180)
    clipped, removed = clip_ear_lobes(plate)
    if removed < 8:
        bad.append("ear lobes were not clipped")
    with tempfile.TemporaryDirectory() as tmp:
        clipped_path = Path(tmp) / "clipped.png"
        clipped.convert("RGB").save(clipped_path)
        fixed = measure_image(clipped_path, gates, view="front")
        if "no_ears" in fixed["failed"] or not fixed["ok"]:
            bad.append(f"a clipped head still failed ({fixed['reason']})")
    smooth_plate = Image.new("RGB", (220, 320), (199, 30, 191))
    smooth_paint = smooth_plate.load()
    smooth_mask = _figure(220, 320, head=40, chest=36, thigh=14, calf=10, side=False)
    for index, on in enumerate(smooth_mask):
        if on:
            smooth_paint[index % 220, index // 220] = (235, 200, 180)
    _unchanged, smooth_removed = clip_ear_lobes(smooth_plate)
    if smooth_removed:
        bad.append("a smooth head was clipped")
    with tempfile.TemporaryDirectory() as tmp:
        calf_path = Path(tmp) / "calf.png"
        smooth_plate.save(calf_path)
        before_calf = measure_image(calf_path, gates, view="front")
        narrowed, cut = slim_calves(smooth_plate, 0.7)
        if cut < 1:
            bad.append("front calves were not narrowed")
        narrow_path = Path(tmp) / "narrow.png"
        narrowed.convert("RGB").save(narrow_path)
        after_calf = measure_image(narrow_path, gates, view="front")
        if after_calf["calf_ratio"] >= before_calf["calf_ratio"]:
            bad.append(f"narrowed calves did not shrink ({after_calf['reason']})")
    thigh_gates = gates_for({"measures": [
        {"id": "head", "view": "front", "min": 0.73, "max": 1.2},
        {"id": "thigh", "view": "front", "min": 0.44, "max": 0.50},
        {"id": "calf", "view": "front", "max": 0.32},
    ]})
    thin_plate = Image.new("RGB", (220, 320), (199, 30, 191))
    thin_paint = thin_plate.load()
    thin_mask = _figure(220, 320, head=40, chest=36, thigh=12, calf=8, side=False)
    for index, on in enumerate(thin_mask):
        if on:
            thin_paint[index % 220, index // 220] = (235, 200, 180)
    with tempfile.TemporaryDirectory() as tmp:
        before_path = Path(tmp) / "thin.png"
        thin_plate.save(before_path)
        before = measure_image(before_path, thigh_gates, view="front")
        if "thigh_thin" not in before["failed"]:
            bad.append(f"the fit fixture was not thin ({before['reason']})")
        widened, used = fit_front_thighs(thin_plate, 0.47)
        if used <= 1:
            bad.append("a thin thigh was not widened")
        after_path = Path(tmp) / "wide.png"
        widened.convert("RGB").save(after_path)
        after = measure_image(after_path, thigh_gates, view="front")
        if "thigh_thin" in after["failed"] or "thigh_thick" in after["failed"]:
            bad.append(f"a fitted thigh missed its band ({after['reason']})")
        if abs(after["head_ratio"] - before["head_ratio"]) > 0.02:
            bad.append(f"a thigh fit moved the head ({before['reason']} -> {after['reason']})")
        if after["calf_ratio"] > before["calf_ratio"] + 0.02:
            bad.append(f"a thigh fit widened the calf ({after['reason']})")
        _same, same = fit_front_thighs(widened, after["thigh_ratio"])
        if same != 1:
            bad.append(f"a thigh already at the target was scaled ({same})")
    side_plate = Image.new("RGB", (220, 320), (199, 30, 191))
    side_paint = side_plate.load()
    side_mask = _figure(220, 320, head=40, chest=36, thigh=12, calf=8, side=True)
    for index, on in enumerate(side_mask):
        if on:
            side_paint[index % 220, index // 220] = (235, 200, 180)
    _side, side_scale = fit_front_thighs(side_plate, 0.47)
    if side_scale != 1:
        bad.append("a side view was widened")
    giant = measure_mask(_figure(220, 320, head=90, chest=36, thigh=14, calf=10, side=False), 220, 320, gates)
    if giant["ok"] or "head_wide" not in giant["failed"]:
        bad.append(f"a giant head passed ({giant['reason']})")
    aspect_only = gates_for({"measures": [{"id": "aspect", "view": "any", "max": 3}]})
    giant_aspect = measure_mask(_figure(220, 320, head=90, chest=36, thigh=14, calf=10, side=False), 220, 320, aspect_only)
    if "head_wide" in giant_aspect["failed"] or not giant_aspect["ok"]:
        bad.append(f"a head measure ran for an aspect-only asset ({giant_aspect['reason']})")
    tight_aspect = gates_for({"measures": [{"id": "aspect", "view": "any", "max": 0.2}]})
    wide_aspect = measure_mask(_figure(220, 320, head=40, chest=36, thigh=14, calf=10, side=False), 220, 320, tight_aspect)
    if "aspect_wide" not in wide_aspect["failed"] or "thigh_thick" in wide_aspect["failed"]:
        bad.append(f"aspect did not fail on its own ({wide_aspect['reason']})")
    meaty = measure_mask(_figure(220, 320, head=40, chest=36, thigh=22, calf=10, side=False), 220, 320, gates)
    if "thigh_thick" not in meaty["failed"]:
        bad.append(f"a thick thigh passed ({meaty['reason']})")
    thick_calf = measure_mask(_figure(220, 320, head=40, chest=36, thigh=14, calf=16, side=False), 220, 320, gates)
    if "calf_thick" not in thick_calf["failed"]:
        bad.append(f"a thick calf passed ({thick_calf['reason']})")
    loose_spec = _female_spec()
    for row in loose_spec["measures"]:
        if row["id"] == "calf" and row["view"] == "front":
            row["max"] = 0.9
    loose_calf = measure_mask(
        _figure(220, 320, head=40, chest=36, thigh=14, calf=16, side=False), 220, 320, gates_for(loose_spec),
    )
    if "calf_thick" in loose_calf["failed"]:
        bad.append("a looser calf bound still used the female number")
    side = measure_mask(_figure(220, 320, head=40, chest=32, thigh=24, calf=18, side=True), 220, 320, gates, view="side")
    if not side["ok"] or side["view"] != "side":
        bad.append(f"a slim side failed ({side['reason']})")
    if "no_ears" in side["failed"]:
        bad.append("a side view was failed for front ears")
    back = measure_mask(eared, 220, 320, gates, view="back")
    if back["view"] != "back" or back["failed"]:
        bad.append(f"a back view used front measures ({back['reason']})")
    if still_view("mannequin-tpose-back") != "back" or still_view("mannequin-tpose-side") != "side":
        bad.append("a still role was measured as the wrong view")
    if still_view("mannequin-smooth") != "front" or still_view("mannequin-front") is not None:
        bad.append("a front still role lost its view")
    wide_side = measure_mask(_figure(220, 320, head=70, chest=32, thigh=24, calf=18, side=True), 220, 320, gates, view="side")
    if "head_wide" not in wide_side["failed"]:
        bad.append(f"a wide side head passed ({wide_side['reason']})")
    drifted = dict(slim)
    drifted["head_ratio"] = round(slim["head_ratio"] + gates["deltas"]["head"] + 0.02, 3)
    if not mismatches(slim, drifted, gates["deltas"]):
        bad.append("a drifted head matched its pair")
    if mismatches(slim, side, gates["deltas"]):
        bad.append("a front was compared to a side")
    merged = merge_review({"verdict": "pass", "failed": [], "checks": []}, giant)
    if merged["verdict"] != "fail" or "head_wide" not in merged["failed"]:
        bad.append("a vision pass hid a giant head")
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        first = with_reference(root, "fixture", slim, gates["deltas"])
        if not first["ok"]:
            bad.append("the first passing still was rejected")
        second = with_reference(root, "fixture", drifted, gates["deltas"])
        if "proportion_mismatch" not in second["failed"]:
            bad.append("a later still was allowed to drift")
        plate = root / "plate.png"
        paint = Image.new("RGB", (220, 320), (199, 30, 191))
        pix = paint.load()
        mask = _figure(220, 320, head=40, chest=36, thigh=14, calf=10, side=False)
        for y in range(320):
            for x in range(220):
                if mask[y * 220 + x]:
                    pix[x, y] = (235, 200, 180)
        paint.save(plate)
        loaded = measure_image(plate, gates, view="front")
        if not loaded["ok"]:
            bad.append(f"a magenta plate failed ({loaded['reason']})")
        soft = Image.new("RGBA", (220, 320), (255, 0, 255, 160))
        soft_pix = soft.load()
        for y in range(320):
            for x in range(220):
                if mask[y * 220 + x]:
                    soft_pix[x, y] = (235, 200, 180, 255)
        soft_path = root / "soft.png"
        soft.save(soft_path)
        soft_measured = measure_image(soft_path, gates, view="front")
        if not soft_measured["ok"]:
            bad.append(f"a soft magenta margin failed ({soft_measured['reason']})")
        glb = root / "body.glb"
        _mannequin_glb(glb, head_half=0.20)
        sized = check_glb(glb, gates)
        if not sized["ok"]:
            bad.append(f"a slim glb failed ({sized['reason']})")
        _mannequin_glb(glb, head_half=0.42)
        huge = check_glb(glb, gates)
        if huge["ok"] or not any("head_wide" in item for item in huge["failed"]):
            bad.append(f"a giant-head glb passed ({huge['reason']})")
        band_points: list[tuple[float, float, float]] = []
        band_faces: list[tuple[int, int, int]] = []
        _stacked_box(band_points, band_faces, -0.20, 0.20, 1.55, 1.95, -0.16, 0.16, 4)
        _stacked_box(band_points, band_faces, -0.18, 0.18, 1.05, 1.50, -0.12, 0.12, 4)
        _stacked_box(band_points, band_faces, -1.0, 1.0, 1.36, 1.48, -0.03, 0.03, 2)
        _stacked_box(band_points, band_faces, -0.30, -0.14, 0.45, 1.02, -0.08, 0.08, 8)
        _stacked_box(band_points, band_faces, 0.14, 0.30, 0.45, 1.02, -0.08, 0.08, 8)
        _stacked_box(band_points, band_faces, -0.22, -0.12, 0.05, 0.42, -0.06, 0.06, 4)
        _stacked_box(band_points, band_faces, 0.12, 0.22, 0.05, 0.42, -0.06, 0.06, 4)
        band_path = root / "band.glb"
        _write_glb(band_path, band_points, band_faces)
        thick_points = _scale_thigh_x(band_points, 1.45)
        if thick_points is band_points:
            bad.append("a mesh thigh band did not widen")
        else:
            thick_path = root / "thick.glb"
            mesh_check.rewrite_positions(band_path, thick_path, thick_points)
            before_mesh = check_glb(thick_path, gates)
            if not any("thigh_thick" in item for item in before_mesh["failed"]):
                bad.append(f"a widened mesh thigh was not thick ({before_mesh['reason']})")
            fitted_path = root / "fitted.glb"
            before_src = mesh_check.load_positions(thick_path)
            after_mesh = fit_mesh_front_thigh(thick_path, fitted_path, gates, 0.47)
            if any("thigh" in item for item in after_mesh["failed"]):
                bad.append(f"a fitted mesh thigh missed ({after_mesh['reason']})")
            if abs(after_mesh["front"]["head_ratio"] - before_mesh["front"]["head_ratio"]) > 0.02:
                bad.append(f"a mesh thigh fit moved the head ({after_mesh['reason']})")
            if mesh_check.load_positions(thick_path) != before_src:
                bad.append("a mesh thigh fit rewrote its source")
    return bad
