"""Pass/fail review of one pipeline image with Qwen3-VL inside ComfyUI.

The ask is the saved review layout. The picture is uploaded and the layout
reads it. A second review of the same CLIP weight stays loaded. This module
does not call Ollama, does not start Comfy, and does not call the game.

The role checklist stays. When the caller also passes the prompt that was sent,
each positive sentence must be visible and each comma-separated negative tag
must be absent. Those clauses are whatever that prompt said. The ask puts the
prepared picture on the review layout. A still with two Qwen encoders is read from
the sampler's positive encode. This module does
not add a body part the prompt did not name. qwen3-vl:8b drops ids on a long
list, so every ask is one check. A feet check sends the feet and a thigh
check sends the thighs. The full frame stays on disk. An OpenCV line or
edge filter is saved on the subject and reused. A miss is restated for the
tune loop. A restatement is not a new check.

    python tools/media.py pipeline review --image path.png --role mannequin-front
    python tools/media.py pipeline review --cycle data/pipeline/wip/review/cycle.json
"""
from __future__ import annotations

import base64
import hashlib
import json
import re
import tempfile
from pathlib import Path

from . import comfy_run, layouts

import cv2
import numpy as np
from PIL import Image

CHECKS = Path("data/pipeline/prompts/vision-checks.json")
MODEL = "qwen3-vl:8b"
HOST = "http://127.0.0.1:11434"
# qwen3-vl:8b drops ids once the checklist is long. One check is one reply.
BATCH = 1
# Context 131072 spills this model off the 16 GB GPU. Context 8192 left about 8 GB free.
# 65536 uses part of that room. The reply cap covers the think trace and every check id.
REVIEW_CTX = 65536
REVIEW_PREDICT = 16384
_SENTENCE = re.compile(r"(?<=[.!?])\s+")
_SKIP = ("required and clearly visible:", "do not include ")
# Production notes in a generation prompt. They are not something the picture shows.
_NOTE = ("later piece", "later pieces", "later customization", "may stay", "may be present")


def load_checks(root: Path) -> dict:
    path = root / CHECKS
    doc = json.loads(path.read_text(encoding="utf-8"))
    if doc.get("schema") != "wdb.pipeline.vision-checks/1":
        raise ValueError(f"schema must be wdb.pipeline.vision-checks/1 ({path})")
    if not isinstance(doc.get("roles"), dict) or not doc["roles"]:
        raise ValueError("roles must be a non-empty object")
    return doc


def role_spec(doc: dict, role: str) -> dict:
    spec = doc["roles"].get(role)
    if not isinstance(spec, dict):
        known = ", ".join(sorted(doc["roles"]))
        raise ValueError(f"unknown role {role!r}. Known roles: {known}")
    checks = spec.get("checks")
    if not isinstance(checks, list) or not checks:
        raise ValueError(f"role {role} has no checks")
    ids = [row.get("id") for row in checks]
    if any(not isinstance(i, str) or not i for i in ids) or len(ids) != len(set(ids)):
        raise ValueError(f"role {role} check ids must be unique strings")
    return spec


def extras_for_role(doc: dict, role: str, extra_ids: list[str] | None) -> list[str] | None:
    """Keep optional checks this role offers. A check that belongs to another view is skipped.

    An id that is not optional on any role is kept, so spec_for still rejects a typo.
    """
    if not extra_ids:
        return extra_ids
    optional = doc.get("optional") or {}
    if not isinstance(optional, dict):
        return list(extra_ids)
    offered_rows = optional.get(role) or []
    offered = {
        row.get("id") for row in offered_rows
        if isinstance(row, dict) and isinstance(row.get("id"), str)
    }
    known: set[str] = set()
    for rows in optional.values():
        if not isinstance(rows, list):
            continue
        for row in rows:
            if isinstance(row, dict) and isinstance(row.get("id"), str):
                known.add(row["id"])
    kept: list[str] = []
    for cid in extra_ids:
        if cid in offered or cid not in known:
            kept.append(cid)
    return kept


def spec_for(doc: dict, role: str, extra_ids: list[str] | None = None) -> dict:
    """Copy a role and append the optional checks this asset asked for. Unknown ids fail."""
    spec = role_spec(doc, role)
    if not extra_ids:
        return spec
    optional = doc.get("optional") or {}
    rows = optional.get(role) if isinstance(optional, dict) else None
    if not isinstance(rows, list):
        raise ValueError(f"role {role} has no optional checks")
    pool: dict[str, dict] = {}
    for row in rows:
        if not isinstance(row, dict) or not isinstance(row.get("id"), str) or not row["id"]:
            raise ValueError(f"role {role} optional check needs an id")
        pool[row["id"]] = row
    seen = {row["id"] for row in spec["checks"]}
    added = []
    for cid in extra_ids:
        if cid in seen:
            raise ValueError(f"check {cid} is already on {role}")
        row = pool.get(cid)
        if row is None:
            raise ValueError(f"role {role} has no optional check {cid}")
        added.append(row)
        seen.add(cid)
    out = dict(spec)
    out["checks"] = list(spec["checks"]) + added
    return out


def prompt_for(spec: dict) -> str:
    checks = spec["checks"]
    # One check stays a short ask. A long list is what the reply drifts on.
    if len(checks) == 1:
        row = checks[0]
        return "\n".join([
            "Review this one image.",
            "Reply with one JSON object and no markdown.",
            '{"verdict":"pass"|"fail","checks":[{"id":"...","pass":true|false,"reason":"..."}]}',
            "Answer this one check. If you are unsure, set pass to false.",
            f"- {row['id']}: Fail if: {row['fail_if']}",
            "/no_think",
        ])
    lines = [
        "Review this one image for a game art pipeline.",
        "Reply with one JSON object and no markdown.",
        'Schema: {"verdict":"pass"|"fail","checks":[{"id":"...","pass":true|false,"reason":"..."}]}',
        "Include every check id exactly once. Do not stop before the last id.",
        'Set verdict to "fail" if any check has pass false.',
        "If you are unsure, set pass to false and say what you cannot see.",
        "Judge only the checks listed below.",
        "Checks:",
    ]
    for row in checks:
        lines.append(f"- {row['id']}: Fail if: {row['fail_if']}")
    # qwen3-vl-thinking recites about/allow until num_predict is gone and content stays empty.
    # Those notes stay on the role. The fail_if lines are the ask. /no_think leaves the JSON in content.
    lines.append("/no_think")
    return "\n".join(line for line in lines if line)


def _kept(text: str) -> bool:
    lowered = text.lower()
    if not any(ch.isalpha() for ch in text):
        return False
    if any(note in lowered for note in _NOTE):
        return False
    return not any(lowered.startswith(prefix) for prefix in _SKIP)


def _sentences(prompt: str) -> list[str]:
    text = " ".join(prompt.split())
    if not text:
        return []
    return [part.strip() for part in _SENTENCE.split(text) if _kept(part.strip())]


def _tags(negative: str) -> list[str]:
    out = []
    for part in negative.split(","):
        part = " ".join(part.split())
        if _kept(part):
            out.append(part)
    return out


def _clause_id(kind: str, text: str) -> str:
    norm = " ".join(text.lower().split())
    digest = hashlib.sha256(norm.encode("utf-8")).hexdigest()[:8]
    return ("p-" if kind == "present" else "n-") + digest


def clauses_from(prompt: str, negative: str) -> list[dict]:
    """Positive sentences must show. Negative tags must not. Repeats collapse."""
    rows: list[dict] = []
    seen: set[str] = set()
    for kind, texts in (("present", _sentences(prompt)), ("absent", _tags(negative))):
        for text in texts:
            cid = _clause_id(kind, text)
            if cid in seen:
                continue
            seen.add(cid)
            rows.append({"id": cid, "kind": kind, "text": text})
    return rows


def batches_of(rows: list, size: int) -> list[list]:
    if size < 1:
        raise ValueError("batch size must be at least 1")
    if not rows:
        return []
    return [rows[i:i + size] for i in range(0, len(rows), size)]


def clause_checks(rows: list[dict]) -> list[dict]:
    out = []
    for row in rows:
        text = row["text"]
        if row["kind"] == "present":
            fail_if = f"This is missing or not clearly visible: {text}"
        elif row["kind"] == "absent":
            fail_if = f"This is visible: {text}"
        else:
            raise ValueError(f"clause kind must be present or absent, not {row['kind']!r}")
        out.append({"id": row["id"], "fail_if": fail_if})
    return out


def _text_encoders(workflow: dict) -> list[tuple[str, dict]]:
    rows = []
    for nid, node in workflow.items():
        if isinstance(node, dict) and node.get("class_type") == "TextEncodeQwenImage21":
            rows.append((str(nid), node))
    return rows


def _sampler_link(workflow: dict, kind: str) -> str | None:
    for node in workflow.values():
        if not isinstance(node, dict) or node.get("class_type") != "KSampler":
            continue
        link = (node.get("inputs") or {}).get(kind)
        if isinstance(link, list) and link:
            return str(link[0])
    return None


def prompts_from(workflow: dict) -> tuple[str, str]:
    """The prompt and negative the sampler's positive encode sent.

    A second encode that holds only the avoid-text is not a second prompt.
    Two encoders and no sampler link is an error. No encoder means none.
    """
    rows = _text_encoders(workflow)
    if not rows:
        return "", ""
    positive = _sampler_link(workflow, "positive")
    chosen = None
    if positive is not None:
        for nid, node in rows:
            if nid == positive:
                chosen = node
                break
    if chosen is None and len(rows) == 1:
        chosen = rows[0][1]
    elif chosen is None:
        raise ValueError("workflow has more than one TextEncodeQwenImage21")
    inputs = chosen.get("inputs") or {}
    return str(inputs.get("prompt") or ""), str(inputs.get("negative_prompt") or "")


def _emphasize(row: dict) -> tuple[str, str]:
    if not isinstance(row, dict):
        raise ValueError("prompt clause must be an object")
    text = row.get("text")
    if not isinstance(text, str) or not text.strip():
        raise ValueError("prompt clause needs text")
    text = " ".join(text.split())
    kind = row.get("kind")
    if kind == "present":
        return (f"Required and clearly visible: {text}", "")
    if kind == "absent":
        return (f"Do not include {text.rstrip('.')}.", text)
    raise ValueError(f"clause kind must be present or absent, not {kind!r}")


def _merge_parts(parts: list[dict]) -> dict:
    checks: list[dict] = []
    failed: list[str] = []
    seen: set[str] = set()
    for part in parts:
        checks.extend(part.get("checks") or [])
        for cid in part.get("failed") or []:
            if cid not in seen:
                failed.append(cid)
                seen.add(cid)
    return {"verdict": "fail" if failed else "pass", "checks": checks, "failed": failed}


def assemble(role_parsed: dict, clauses: list[dict], parts: list[dict]) -> dict:
    """Join the role batches and the prompt batches. A shared id is an error."""
    role_ids = [row["id"] for row in role_parsed.get("checks") or []]
    overlap = [row["id"] for row in clauses if row["id"] in role_ids]
    if overlap:
        raise ValueError(f"prompt clause ids collide with role checks: {overlap}")
    merged = _merge_parts([role_parsed, *parts])
    merged["clauses"] = {row["id"]: {"kind": row["kind"], "text": row["text"]} for row in clauses}
    return merged


def kept_checks(text: str, expected: list[str]) -> dict[str, dict]:
    """Valid asked checks from one reply. /no_think is ignored. Any other extra id fails."""
    raw = text.strip()
    if raw.startswith("```"):
        raw = raw.strip("`")
        if raw.lower().startswith("json"):
            raw = raw[4:]
        raw = raw.strip()
    try:
        doc = json.loads(raw)
    except json.JSONDecodeError as exc:
        raise ValueError(f"review was not JSON: {exc}") from exc
    if not isinstance(doc, dict):
        raise ValueError("review JSON must be an object")
    rows = doc.get("checks")
    if not isinstance(rows, list):
        raise ValueError("review checks must be a list")
    by_id: dict[str, dict] = {}
    allowed = set(expected)
    for row in rows:
        if not isinstance(row, dict) or not isinstance(row.get("id"), str):
            raise ValueError("each check needs a string id")
        # /no_think is the reply-budget mark on the ask. The model echoes it as a check id.
        if row["id"] == "/no_think":
            continue
        if row["id"] in by_id:
            raise ValueError(f"duplicate check {row['id']}")
        if not isinstance(row.get("pass"), bool):
            raise ValueError(f"check {row['id']} pass must be true or false")
        reason = row.get("reason", "")
        if not isinstance(reason, str):
            raise ValueError(f"check {row['id']} reason must be a string")
        by_id[row["id"]] = {"id": row["id"], "pass": row["pass"], "reason": reason.strip()}
    extra = [cid for cid in by_id if cid not in allowed]
    if extra:
        missing = [cid for cid in expected if cid not in by_id]
        raise ValueError(f"check ids missing={missing} extra={extra}")
    return by_id


def parse_review(text: str, expected: list[str]) -> dict:
    """Turn a model reply into a verdict. A missing or extra check fails closed."""
    by_id = kept_checks(text, expected)
    missing = [cid for cid in expected if cid not in by_id]
    if missing:
        raise ValueError(f"check ids missing={missing} extra=[]")
    ordered = [by_id[cid] for cid in expected]
    failed = [row["id"] for row in ordered if not row["pass"]]
    return {"verdict": "fail" if failed else "pass", "checks": ordered, "failed": failed}


def _json_in(text: str, key: str = "checks") -> str:
    """Return the last JSON object that carries key. Trailing words stay out. A fragment returns empty."""
    decoder = json.JSONDecoder()
    start = len(text)
    while True:
        found = text.rfind("{", 0, start)
        if found < 0:
            return ""
        try:
            obj, end = decoder.raw_decode(text[found:])
        except json.JSONDecodeError:
            start = found
            continue
        value = obj.get(key) if isinstance(obj, dict) else None
        if isinstance(value, (list, dict)):
            return text[found:found + end].strip()
        start = found


def reply_text(content: str | None, thinking: str | None, key: str = "checks") -> str:
    """The review JSON from a reply. Content wins. A think trace is used when content has none."""
    picked = _json_in(content or "", key)
    if picked:
        return picked
    return _json_in(thinking or "", key)


def review_payload(image: Path, text: str, *, model: str = MODEL, predict: int | None = None) -> dict:
    """Ollama chat body. The picture is the PNG bytes, not a path and not a caption."""
    data = image.read_bytes()
    if not data:
        raise ValueError(f"no image data in {image}")
    return {
        "model": model,
        "stream": False,
        "format": "json",
        "messages": [{
            "role": "user",
            "content": text,
            "images": [base64.b64encode(data).decode("ascii")],
        }],
        "think": False,
        "options": {
            "temperature": 0,
            "num_ctx": REVIEW_CTX,
            "num_predict": REVIEW_PREDICT if predict is None else predict,
        },
    }


def _history_text(node_out: object) -> str:
    """Text a SaveText node wrote into the prompt history."""
    if not isinstance(node_out, dict):
        return ""
    text = node_out.get("text")
    if isinstance(text, str):
        return text
    if isinstance(text, list) and text and isinstance(text[0], str):
        return text[0]
    return ""


def _ask(
    host: str,
    model: str,
    image: Path,
    text: str,
    timeout: float,
    key: str = "checks",
    predict: int | None = None,
) -> str:
    """Queue the review layout. `host`, `model`, and `predict` stay for callers."""
    del host, model, predict
    if not image.is_file() or image.stat().st_size == 0:
        raise ValueError(f"no image data in {image}")
    with Image.open(image) as plate:
        width, height = plate.size
    name = comfy_run.upload_image(comfy_run.SERVER, image)
    graph = layouts.review(name, text, width=width, height=height, x=0, y=0, filter_on=False)
    last: Exception | None = None
    for attempt in (1, 2):
        try:
            prompt_id = comfy_run.queue(comfy_run.SERVER, graph)
            item = comfy_run.wait(comfy_run.SERVER, prompt_id, timeout)
        except ValueError as exc:
            last = exc
            print(f"review server error, retry {attempt}", flush=True)
            continue
        outputs = item.get("outputs") if isinstance(item, dict) else None
        outputs = outputs if isinstance(outputs, dict) else {}
        recovered = reply_text(_history_text(outputs.get("7")), _history_text(outputs.get("8")), key)
        if recovered:
            return recovered
        last = ValueError("review returned no review text")
        print(f"review reply empty, retry {attempt}", flush=True)
    raise ValueError("review returned no review text") from last


def _halves(ids: list[str]) -> tuple[list[str], list[str]]:
    """Split one ask that came back empty. A single id is not split."""
    mid = len(ids) // 2
    return ids[:mid], ids[mid:]


def _review_spec(host: str, model: str, image: Path, spec: dict, timeout: float, label: str) -> dict:
    expected = [row["id"] for row in spec["checks"]]
    by_row = {row["id"]: row for row in spec["checks"]}
    found: dict[str, dict] = {}
    queue: list[list[str]] = [list(expected)]
    last_error: Exception | None = None
    asks = 0
    # A short reply can name one check and stop. An empty reply is split in half.
    while queue and asks < len(expected) * 2 + 2:
        pending = [cid for cid in queue.pop(0) if cid not in found]
        if not pending:
            continue
        asks += 1
        try:
            text = _ask(host, model, image, prompt_for({"checks": [by_row[cid] for cid in pending]}), timeout)
            got = kept_checks(text, pending)
        except ValueError as exc:
            last_error = exc
            if len(pending) > 1 and "no review text" in str(exc):
                left, right = _halves(pending)
                print(f"{label} split {','.join(left)} | {','.join(right)}", flush=True)
                queue.insert(0, right)
                queue.insert(0, left)
                continue
            print(f"{label} reply unusable: {exc}", flush=True)
            break
        added = [cid for cid in pending if cid in got]
        if not added:
            if len(pending) > 1:
                left, right = _halves(pending)
                print(f"{label} split {','.join(left)} | {','.join(right)}", flush=True)
                queue.insert(0, right)
                queue.insert(0, left)
                continue
            last_error = ValueError(f"check ids missing={pending} extra=[]")
            print(f"{label} reply missed {','.join(pending)}", flush=True)
            break
        for cid in added:
            found[cid] = got[cid]
        rest = [cid for cid in pending if cid not in found]
        if rest:
            print(f"{label} still open: {','.join(rest)}", flush=True)
            queue.insert(0, rest)
    missing = [cid for cid in expected if cid not in found]
    if missing:
        raise ValueError(f"{label} reply unusable (check ids missing={missing} extra=[])") from last_error
    ordered = [found[cid] for cid in expected]
    failed = [row["id"] for row in ordered if not row["pass"]]
    return {"verdict": "fail" if failed else "pass", "checks": ordered, "failed": failed}


# Height bands of the figure, matching the thigh and calf measures.
_BANDS = {
    "feet": (0.88, 1.0),
    "thighs": (0.62, 0.70),
}
_NAMED = {"feet": "feet", "tpose_feet": "feet", "tpose_legs": "thighs"}


def region_of(check: dict) -> str | None:
    """The body region this one check names. Other checks use the full frame."""
    named = check.get("region")
    if isinstance(named, str) and named.strip():
        return named.strip()
    return _NAMED.get(str(check.get("id") or ""))


def crop_region(image: Image.Image, region: str) -> Image.Image:
    """Crop to the named band of the figure. The caller keeps the full frame."""
    band = _BANDS.get(region)
    if band is None:
        raise ValueError(f"unknown region {region}")
    from . import proportion

    mask, width, height = proportion._mask(image.convert("RGBA"))
    occupied = [y for y in range(height) if any(mask[y * width:(y + 1) * width])]
    if len(occupied) < 16:
        raise ValueError(f"{region} crop has no figure")
    top, bottom = occupied[0], occupied[-1]
    span = bottom - top + 1
    y0 = top + int(span * band[0])
    y1 = max(y0 + 1, min(height, top + int(span * band[1])))
    xs = [
        x
        for y in range(y0, y1)
        for x in range(width)
        if mask[y * width + x]
    ]
    if not xs:
        raise ValueError(f"{region} crop is empty")
    pad = 2
    x0 = max(0, min(xs) - pad)
    x1 = min(width, max(xs) + pad + 1)
    return image.crop((x0, y0, x1, y1))


def normalize_filter(setup: dict) -> dict:
    """The stored OpenCV setup. Unknown operations fail."""
    if not isinstance(setup, dict):
        raise ValueError("review filter must be an object")
    op = str(setup.get("op") or "")
    if op == "edge":
        low = int(setup.get("low", 50))
        high = int(setup.get("high", 150))
        if low < 0 or high < low:
            raise ValueError("edge filter high is below low")
        return {"op": "edge", "low": low, "high": high}
    if op == "line":
        threshold = int(setup.get("threshold", 20))
        min_length = int(setup.get("min_length", 10))
        if threshold < 1 or min_length < 1:
            raise ValueError("line filter parameters must be positive")
        return {"op": "line", "threshold": threshold, "min_length": min_length}
    raise ValueError(f"unknown filter {op}")


def filter_from_subject(doc: dict) -> dict | None:
    """The filter saved on this subject. An empty review means no filter."""
    review = doc.get("review")
    if not isinstance(review, dict):
        return None
    setup = review.get("filter")
    if setup in (None, {}):
        return None
    return normalize_filter(setup)


def write_filter(doc: dict, setup: dict | None) -> dict:
    """Store the filter on the subject. None clears it. The game export does not copy review."""
    review = doc.get("review")
    if not isinstance(review, dict):
        review = {}
        doc["review"] = review
    if setup is None:
        review.pop("filter", None)
    else:
        review["filter"] = normalize_filter(setup)
    return doc


def apply_filter(image: Image.Image, setup: dict) -> Image.Image:
    """Outline a feature. Edge is Canny. Line draws the Hough lines of that edge."""
    clean = normalize_filter(setup)
    gray = cv2.cvtColor(np.asarray(image.convert("RGB")), cv2.COLOR_RGB2GRAY)
    if clean["op"] == "edge":
        edges = cv2.Canny(gray, clean["low"], clean["high"])
        return Image.fromarray(edges).convert("RGBA")
    edges = cv2.Canny(gray, 50, 150)
    found = cv2.HoughLinesP(
        edges, 1, np.pi / 180, clean["threshold"],
        minLineLength=clean["min_length"], maxLineGap=2,
    )
    canvas = np.zeros_like(gray)
    if found is not None:
        for row in np.asarray(found).reshape(-1, 4):
            x0, y0, x1, y1 = (int(value) for value in row)
            cv2.line(canvas, (x0, y0), (x1, y1), 255, 1)
    return Image.fromarray(canvas).convert("RGBA")


def view_for(image: Image.Image, check: dict, setup: dict | None) -> tuple[Image.Image, Image.Image]:
    """Return the unfiltered crop and the image the review sends.

    No filter setup sends the crop alone. A region check does not send the full frame.
    """
    region = region_of(check)
    crop = crop_region(image, region) if region else image.copy()
    if not setup:
        return crop, crop
    return crop, apply_filter(crop, setup)


def kept_view(root: Path, source: Path, check: dict, setup: dict | None) -> Path:
    """Write the crop, and the filtered image when a setup is set. The source file stays."""
    from . import store

    before = source.read_bytes()
    folder = store.wip_dir(root) / "review" / "views"
    folder.mkdir(parents=True, exist_ok=True)
    image = Image.open(source)
    try:
        crop, sent = view_for(image, check, setup)
    finally:
        image.close()
    check_id = str(check.get("id") or "check")
    safe = "".join(ch if ch.isalnum() or ch in "-_" else "-" for ch in check_id)[:40] or "check"
    crop_path = folder / f"{source.stem}-{safe}.png"
    crop.save(crop_path)
    sent_path = crop_path
    if setup:
        sent_path = folder / f"{source.stem}-{safe}-{normalize_filter(setup)['op']}.png"
        sent.save(sent_path)
    if source.read_bytes() != before:
        raise ValueError("the full frame was changed")
    return sent_path


def review_image(
    root: Path,
    image: Path,
    role: str,
    *,
    extra: list[str] | None = None,
    prompt: str | None = None,
    negative: str | None = None,
    setup: dict | None = None,
    host: str = HOST,
    model: str = MODEL,
    timeout: float = 480,
) -> dict:
    if not image.is_file():
        raise ValueError(f"no image {image}")
    if setup is not None:
        setup = normalize_filter(setup)
    doc = load_checks(root)
    spec = spec_for(doc, role, extras_for_role(doc, role, extra))
    role_parts = []
    sent_paths: list[str] = []
    groups = batches_of(spec["checks"], BATCH)
    for index, group in enumerate(groups, start=1):
        if len(group) != 1:
            raise ValueError("a review sends one check")
        label = "review" if len(groups) == 1 else f"check batch {index}/{len(groups)}"
        if len(groups) > 1:
            print(label, flush=True)
        sent_path = kept_view(root, image, group[0], setup)
        sent_paths.append(str(sent_path))
        role_parts.append(_review_spec(
            host, model, sent_path, {"checks": group}, timeout, label,
        ))
    clauses = clauses_from(prompt or "", negative or "") if (prompt or negative) else []
    prompt_parts = []
    prompt_groups = batches_of(clauses, BATCH)
    for index, group in enumerate(prompt_groups, start=1):
        if len(group) != 1:
            raise ValueError("a review sends one check")
        label = f"prompt batch {index}/{len(prompt_groups)}"
        print(label, flush=True)
        batch_spec = {"checks": clause_checks(group)}
        sent_path = kept_view(root, image, batch_spec["checks"][0], setup)
        sent_paths.append(str(sent_path))
        prompt_parts.append(_review_spec(host, model, sent_path, batch_spec, timeout, label))
    parsed = assemble(_merge_parts(role_parts), clauses, prompt_parts)
    parsed["image"] = str(image)
    parsed["sent"] = sent_paths
    parsed["role"] = role
    parsed["model"] = model
    if setup is not None:
        parsed["filter"] = setup
    return parsed


def correction_plan(
    doc: dict,
    spec: dict,
    failed: list[str],
    clauses: dict | None = None,
    replace: dict | None = None,
) -> dict:
    """Decide how a failed locked-image review is fixed. No fix means hold, not a user handoff."""
    library = doc.get("fix_library") or {}
    flow = spec.get("flow")
    if flow not in ("prompt", "rebuild"):
        raise ValueError(f"role flow must be prompt or rebuild, not {flow!r}")
    if not failed:
        return {"action": "pass", "adds": [], "negatives": [], "failed": []}
    if flow == "rebuild":
        return {"action": "rebuild", "adds": [], "negatives": [], "failed": list(failed)}
    known = clauses or {}
    swapped = replace or {}
    missing = [cid for cid in failed if cid not in library and cid not in known and cid not in swapped]
    if missing:
        return {"action": "hold", "adds": [], "negatives": [], "failed": list(failed), "unfixed": missing}
    adds = []
    negatives = []
    for cid in failed:
        if cid in swapped:
            add, neg = str(swapped[cid]), ""
        elif cid in known:
            add, neg = _emphasize(known[cid])
        else:
            fix = library[cid]
            add = fix.get("add") or ""
            neg = fix.get("negative") or ""
        if add and add not in adds:
            adds.append(add)
        if neg and neg not in negatives:
            negatives.append(neg)
    return {"action": "prompt", "adds": adds, "negatives": negatives, "failed": list(failed)}


def _append_once(text: str, line: str, *, comma: bool) -> str:
    if line in text:
        return text
    if comma:
        return (text.rstrip(", ") + ", " + line).lstrip(", ")
    return (text.rstrip() + " " + line).strip()


def patch_workflow(workflow: dict, adds: list[str], negatives: list[str]) -> dict:
    """Append still-prompt fixes once. The avoid-text encode does not gain a required line."""
    out = json.loads(json.dumps(workflow))
    rows = _text_encoders(out)
    if not rows:
        raise ValueError("workflow has no TextEncodeQwenImage21 prompt")
    positive_id = _sampler_link(out, "positive")
    negative_id = _sampler_link(out, "negative")
    encoder_ids = {nid for nid, _node in rows}
    if positive_id not in encoder_ids:
        if len(rows) != 1:
            raise ValueError("workflow has more than one TextEncodeQwenImage21")
        positive_id = rows[0][0]
    if negative_id not in encoder_ids:
        negative_id = None
    for nid, node in rows:
        if nid not in (positive_id, negative_id):
            continue
        inputs = node.setdefault("inputs", {})
        prompt = str(inputs.get("prompt", ""))
        negative = str(inputs.get("negative_prompt", ""))
        if nid == positive_id:
            for line in adds:
                prompt = _append_once(prompt, line, comma=False)
        for bit in negatives:
            negative = _append_once(negative, bit, comma=True)
            if nid == negative_id and nid != positive_id:
                prompt = _append_once(prompt, bit, comma=True)
        inputs["prompt"] = prompt
        inputs["negative_prompt"] = negative
    return out


def selftest() -> list[str]:
    """Parser and checklist contract. Does not call Ollama."""
    bad: list[str] = []
    expected = ["no_brows", "feet"]
    try:
        ok = parse_review(
            '{"verdict":"pass","checks":[{"id":"no_brows","pass":true,"reason":"bare"},{"id":"feet","pass":true,"reason":"feet"}]}',
            expected,
        )
        if ok["verdict"] != "pass" or ok["failed"]:
            bad.append("a clean reply did not pass")
        echoed = parse_review(
            '{"verdict":"pass","checks":[{"id":"no_brows","pass":true,"reason":"bare"},{"id":"feet","pass":true,"reason":"feet"},{"id":"/no_think","pass":true,"reason":""}]}',
            expected,
        )
        if echoed["verdict"] != "pass" or any(row["id"] == "/no_think" for row in echoed["checks"]):
            bad.append("a /no_think echo was treated as a check")
        partial = kept_checks(
            '{"verdict":"pass","checks":[{"id":"no_brows","pass":true,"reason":"bare"},{"id":"/no_think","pass":true,"reason":""}]}',
            expected,
        )
        if list(partial) != ["no_brows"]:
            bad.append("a short reply did not keep the checks it answered")
        if _json_in('notes {"verdict":"pass","checks":[]} trailing') != '{"verdict":"pass","checks":[]}':
            bad.append("a reply left its JSON in the think trace")
        traced = reply_text("looking", 'notes {"verdict":"pass","checks":[]} trailing')
        if traced != '{"verdict":"pass","checks":[]}':
            bad.append("a think-trace review was dropped because content was not empty")
    except ValueError as exc:
        bad.append(f"clean reply raised {exc}")
    try:
        flagged = parse_review(
            '{"verdict":"pass","checks":[{"id":"no_brows","pass":false,"reason":"brows are drawn"},{"id":"feet","pass":false,"reason":"feet are blocks"}]}',
            expected,
        )
        if flagged["verdict"] != "fail" or flagged["failed"] != ["no_brows", "feet"]:
            bad.append("a failed check was trusted when the model said pass")
    except ValueError as exc:
        bad.append(f"failed check raised {exc}")
    try:
        parse_review('{"verdict":"pass","checks":[{"id":"no_brows","pass":true,"reason":""}]}', expected)
        bad.append("a missing check was accepted")
    except ValueError:
        pass
    try:
        parse_review("not json", expected)
        bad.append("non-JSON was accepted")
    except ValueError:
        pass
    sample = {
        "fix_library": {
            "no_brows": {"add": "No eyebrows.", "negative": "eyebrows"},
            "feet": {"add": "Distinct feet.", "negative": "block feet"},
        }
    }
    prompt_role = {"flow": "prompt"}
    plan = correction_plan(sample, prompt_role, ["no_brows"])
    if plan["action"] != "prompt" or plan["adds"] != ["No eyebrows."]:
        bad.append("a brow fail did not become a prompt fix")
    hold = correction_plan(sample, prompt_role, ["no_nose"])
    if hold["action"] != "hold":
        bad.append("a check with no fix was not held")
    rebuild = correction_plan(sample, {"flow": "rebuild"}, ["feet"])
    if rebuild["action"] != "rebuild":
        bad.append("a mesh fail was not a rebuild")
    patched = patch_workflow(
        {"4": {"class_type": "TextEncodeQwenImage21", "inputs": {"prompt": "Body.", "negative_prompt": "blur"}}},
        ["No eyebrows."],
        ["eyebrows"],
    )
    again = patch_workflow(patched, ["No eyebrows."], ["eyebrows"])
    text = again["4"]["inputs"]["prompt"]
    if text.count("No eyebrows.") != 1 or "eyebrows" not in again["4"]["inputs"]["negative_prompt"]:
        bad.append("prompt fix was dropped or repeated")
    sample_doc = {
        "roles": {"sample": {"flow": "prompt", "checks": [{"id": "feet", "fail_if": "blocks"}]}},
        "optional": {"sample": [{"id": "mark", "fail_if": "missing mark"}]},
    }
    added = spec_for(sample_doc, "sample", ["mark"])
    if [row["id"] for row in added["checks"]] != ["feet", "mark"]:
        bad.append("an optional check was not added")
    plain = spec_for(sample_doc, "sample", None)
    if [row["id"] for row in plain["checks"]] != ["feet"]:
        bad.append("a role gained a check it was not given")
    try:
        spec_for(sample_doc, "sample", ["nope"])
        bad.append("an unknown optional check was accepted")
    except ValueError:
        pass
    gate = "A stone gatehouse with a tall door."
    roof = "The roof is a single slope."
    sent = f"{gate} {roof} Required and clearly visible: {gate}"
    banned = "glass curtain wall, neon sign, Do not include neon sign"
    rows = clauses_from(sent, banned)
    texts = [(row["kind"], row["text"]) for row in rows]
    expect = [
        ("present", gate),
        ("present", roof),
        ("absent", "glass curtain wall"),
        ("absent", "neon sign"),
    ]
    if texts != expect:
        bad.append(f"prompt clauses drifted: {texts}")
    if any(word in row["text"].lower() for row in rows for word in ("head", "thigh", "female", "hourglass")):
        bad.append("a building prompt grew a body check")
    if len(batches_of(rows, 2)) != 2 or [len(group) for group in batches_of(rows, BATCH)] != [1, 1, 1, 1]:
        bad.append("clauses did not batch")
    if [row["id"] for row in clauses_from(sent, banned)] != [row["id"] for row in rows]:
        bad.append("clause ids changed between calls")
    if len(clauses_from(f"{gate} {gate}", "")) != 1:
        bad.append("a repeated sentence was checked twice")
    if clauses_from("", ""):
        bad.append("an empty prompt grew a check")
    noted = clauses_from(
        "The head has no ears. Ears are a later piece. Eyes may stay as simple marks.",
        "",
    )
    if [row["text"] for row in noted] != ["The head has no ears."]:
        bad.append(f"a process note became a visible check: {[row['text'] for row in noted]}")
    bare = clauses_from("one claim without a stop", "pixel art")
    if [row["kind"] for row in bare] != ["present", "absent"]:
        bad.append("a prompt without a period was dropped")
    try:
        batches_of(rows, 0)
        bad.append("a zero batch size was accepted")
    except ValueError:
        pass
    graph = {"4": {"class_type": "TextEncodeQwenImage21", "inputs": {"prompt": sent, "negative_prompt": banned}}}
    if prompts_from(graph) != (sent, banned):
        bad.append("the sent prompt was not read")
    if prompts_from({"1": {"class_type": "KSampler", "inputs": {}}}) != ("", ""):
        bad.append("a mesh graph invented a prompt")
    try:
        prompts_from({
            "4": {"class_type": "TextEncodeQwenImage21", "inputs": {"prompt": "A.", "negative_prompt": ""}},
            "5": {"class_type": "TextEncodeQwenImage21", "inputs": {"prompt": "B.", "negative_prompt": ""}},
        })
        bad.append("two prompts were accepted")
    except ValueError:
        pass
    paired = {
        "4": {"class_type": "TextEncodeQwenImage21", "inputs": {"prompt": "The figure.", "negative_prompt": "blur"}},
        "5": {"class_type": "KSampler", "inputs": {"positive": ["4", 0], "negative": ["9", 0]}},
        "9": {"class_type": "TextEncodeQwenImage21", "inputs": {"prompt": "blur", "negative_prompt": "blur"}},
    }
    if prompts_from(paired) != ("The figure.", "blur"):
        bad.append("the avoid-text encode was read as the prompt")
    patched = patch_workflow(paired, ["Required and clearly visible: arms out."], ["ears"])
    if "arms out" not in patched["4"]["inputs"]["prompt"] or "arms out" in patched["9"]["inputs"]["prompt"]:
        bad.append("a required line landed on the avoid-text encode")
    if "ears" not in patched["9"]["inputs"]["prompt"] or "ears" not in patched["4"]["inputs"]["negative_prompt"]:
        bad.append("a new ban missed the avoid-text encode")
    with tempfile.TemporaryDirectory(prefix="wdb-vl-") as tmp:
        picture = Path(tmp) / "dot.png"
        Image.new("RGB", (2, 2), (10, 20, 30)).save(picture)
        asked = layouts.review(picture.name, "What color is this?", width=2, height=2)
        if asked["1"]["inputs"].get("image") != picture.name or asked["6"]["inputs"].get("prompt") != "What color is this?":
            bad.append("the review layout did not take the picture")
        if asked["4"]["inputs"].get("switch") is not False or asked["2"]["inputs"].get("width") != 2:
            bad.append("the review layout changed the prepared frame")
        empty = Path(tmp) / "empty.png"
        empty.write_bytes(b"")
        try:
            review_payload(empty, "x")
            bad.append("an empty image was sent")
        except ValueError:
            pass
    clause_plan = correction_plan(
        {"fix_library": {}}, {"flow": "prompt"}, [rows[0]["id"]],
        clauses={rows[0]["id"]: {"kind": "present", "text": gate}},
    )
    if clause_plan["action"] != "prompt" or clause_plan["adds"] != [f"Required and clearly visible: {gate}"]:
        bad.append("a missing prompt clause was not sent back")
    if correction_plan({"fix_library": {}}, {"flow": "prompt"}, ["no_nose"])["action"] != "hold":
        bad.append("a role check with no fix was not held")
    absent = correction_plan(
        {"fix_library": {}}, {"flow": "prompt"}, [rows[2]["id"]],
        clauses={rows[2]["id"]: rows[2]},
    )
    if absent["action"] != "prompt" or "glass curtain wall" not in absent["negatives"]:
        bad.append("a visible negative was not banned again")
    if not absent["adds"] or not absent["adds"][0].lower().startswith("do not include "):
        bad.append("a visible negative was not restated")
    role_ok = {"verdict": "pass", "failed": [], "checks": [{"id": "feet", "pass": True, "reason": ""}]}
    part = {
        "verdict": "fail",
        "failed": [rows[0]["id"]],
        "checks": [{"id": rows[0]["id"], "pass": False, "reason": "no door"}],
    }
    merged = assemble(role_ok, rows[:1], [part])
    if merged["verdict"] != "fail" or merged["failed"] != [rows[0]["id"]]:
        bad.append("a prompt miss did not fail the review")
    if rows[0]["id"] not in merged.get("clauses", {}):
        bad.append("the review dropped the clause map")
    try:
        assemble(
            {"checks": [{"id": rows[0]["id"], "pass": True}], "failed": []},
            rows[:1],
            [],
        )
        bad.append("a colliding clause id was accepted")
    except ValueError:
        pass
    wide = batches_of([{"id": f"c{i}"} for i in range(5)], BATCH)
    if [len(group) for group in wide] != [1, 1, 1, 1, 1]:
        bad.append("a long checklist was not split")
    asked = prompt_for({
        "about": "Eyes may stay. Eyebrows, the nose, the mouth, and the ears are later pieces.",
        "allow": "Eyes may be present. Do not fail those.",
        "checks": [{"id": "feet", "fail_if": "blocks"}],
    })
    if not asked.rstrip().endswith("/no_think"):
        bad.append("the review ask can spend its budget before the JSON")
    if "later pieces" in asked or "Do not fail those" in asked:
        bad.append("the review ask recites the role note until the reply budget is gone")
    if "- feet:" not in asked:
        bad.append("the review ask dropped the check")
    if "every check id" in asked or "last id" in asked:
        bad.append("a one-check ask still recites the long list")
    paired = prompt_for({"checks": [
        {"id": "feet", "fail_if": "blocks"},
        {"id": "hands", "fail_if": "mittens"},
    ]})
    if "every check id" not in paired or "- hands:" not in paired:
        bad.append("a multi-check ask dropped the list rule")
    if REVIEW_CTX != 65536 or REVIEW_PREDICT != 16384:
        bad.append("the vision context spills the 16 GB GPU")
    if BATCH != 1:
        bad.append("a review sent more than one check")
    plate = Image.new("RGBA", (40, 100), (255, 0, 255, 255))
    paint = plate.load()
    for y in range(10, 90):
        color = (220, 170, 150, 255)
        if 10 <= y <= 20:
            color = (220, 40, 40, 255)
        elif 59 <= y <= 65:
            color = (20, 180, 40, 255)
        elif 80 <= y <= 89:
            color = (20, 40, 220, 255)
        for x in range(12, 28):
            paint[x, y] = color
    feet_crop, feet_sent = view_for(plate, {"id": "feet"}, None)
    thigh_crop, thigh_sent = view_for(plate, {"id": "tpose_legs", "region": "thighs"}, None)
    if feet_sent.size == plate.size or thigh_sent.size == plate.size:
        bad.append("a region check sent the full frame")
    if feet_sent.tobytes() != feet_crop.tobytes() or thigh_sent.tobytes() != thigh_crop.tobytes():
        bad.append("a check with no filter did not send the crop")
    feet_colors = {px[:3] for px in feet_sent.getdata()}
    thigh_colors = {px[:3] for px in thigh_sent.getdata()}
    if (20, 40, 220) not in feet_colors or (220, 40, 40) in feet_colors:
        bad.append("a foot check did not send the feet")
    if (20, 180, 40) not in thigh_colors or (20, 40, 220) in thigh_colors:
        bad.append("a thigh check did not send the thighs")
    if region_of({"id": "one_figure"}) is not None:
        bad.append("a full-frame check was cropped")
    faint = Image.new("RGB", (32, 32), (0, 0, 0))
    faint_px = faint.load()
    for y in range(32):
        for x in range(16, 32):
            faint_px[x, y] = (40, 40, 40)
    soft = apply_filter(faint, {"op": "edge", "low": 10, "high": 20})
    hard = apply_filter(faint, {"op": "edge", "low": 80, "high": 160})
    if soft.tobytes() == hard.tobytes():
        bad.append("an edge parameter did not change the filtered image")
    ruled = Image.new("RGB", (64, 32), (0, 0, 0))
    for x in range(4, 52):
        ruled.putpixel((x, 16), (255, 255, 255))
    short_line = apply_filter(ruled, {"op": "line", "threshold": 10, "min_length": 5})
    long_line = apply_filter(ruled, {"op": "line", "threshold": 10, "min_length": 80})
    if short_line.tobytes() == long_line.tobytes():
        bad.append("a line parameter did not change the filtered image")
    try:
        normalize_filter({"op": "blur"})
        bad.append("an unknown filter was accepted")
    except ValueError:
        pass
    from . import store
    with tempfile.TemporaryDirectory(prefix="wdb-filter-") as tmp:
        repo = Path(tmp)
        source = repo / "plate.png"
        plate.save(source)
        original = source.read_bytes()
        sent_path = kept_view(repo, source, {"id": "feet"}, None)
        if source.read_bytes() != original:
            bad.append("the full frame was replaced by the crop")
        if Path(sent_path).stat().st_size == 0 or Image.open(sent_path).size == plate.size:
            bad.append("the kept view was not the feet crop")
        made = store.create_subject(repo, "item", "Lamp")
        write_filter(made, {"op": "edge", "low": 30, "high": 90})
        store.save_subject(repo, made, propagate=False)
        loaded = filter_from_subject(store.load_subject(repo, made["id"]))
        if loaded != {"op": "edge", "low": 30, "high": 90}:
            bad.append("the saved filter did not reload")
        again = apply_filter(faint, loaded)
        if again.tobytes() != apply_filter(faint, {"op": "edge", "low": 30, "high": 90}).tobytes():
            bad.append("the reloaded filter was not the one that was saved")
        changed = store.load_subject(repo, made["id"])
        write_filter(changed, {"op": "edge", "low": 15, "high": 40})
        store.save_subject(repo, changed, propagate=False)
        if filter_from_subject(store.load_subject(repo, made["id"]))["low"] != 15:
            bad.append("a new filter parameter did not replace the saved one")
        exported = store.export_subject(repo, made["id"])
        if "filter" in exported or exported.get("review"):
            bad.append("the review filter was exported")
        from media import pipeline_cmd
        class _Flags:
            filter = None
            filter_low = None
            filter_high = None
            line_threshold = None
            min_length = None
            id = made["id"]
        reused = pipeline_cmd._review_filter(repo, _Flags(), dry=False)
        if reused != {"op": "edge", "low": 15, "high": 40}:
            bad.append("a review without flags did not reuse the saved filter")
    left, right = _halves(["a", "b", "c", "d"])
    if left != ["a", "b"] or right != ["c", "d"]:
        bad.append("an empty review batch was not split")
    return bad
