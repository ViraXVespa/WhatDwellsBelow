"""Generate and tune the female T-pose routes, then score them.

Held aside from pipeline check. This is the comparison run, not a selftest.
Five still graphs, each as four separate views and as one four-cell sheet.
The tune edits toward the listed measures and the view checklist. It does not
repaint the clothed bible, and it does not write the proportion reference.

Sheet grid, matching smooth.sheet_box: top-left front, top-right back,
bottom-left left, bottom-right right.
"""
from __future__ import annotations

import json
import shutil
import sys
import traceback
import urllib.request
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib"))

from media.pipeline import comfy_run, layouts, proportion, smooth, still_models, store, tune, vision_review  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "data" / "pipeline" / "wip" / "gen" / "bible-route"
STATE_PATH = OUT / "state.json"
LOG_PATH = OUT / "run.log"
REF_PATH = ROOT / "data" / "pipeline" / "wip" / "gen" / "female-proportion-ref.json"
SERVER = comfy_run.SERVER
MODELS = ("qwen-int8", "qwen-bf16", "klein", "zimage", "krea")
SLOTS = ("front", "left", "right", "back")
GEN_ORDER = ("front", "left", "right", "back", "combined")
MAX_EDITS = 4
FIELDS = {"head": "head_ratio", "thigh": "thigh_ratio", "calf": "calf_ratio"}
CELL_LABEL = {
    "front": "the top-left front cell",
    "back": "the top-right back cell",
    "left": "the bottom-left left-side cell",
    "right": "the bottom-right right-side cell",
}
LAYOUT_LINE = (
    "Keep the four equal cells. Top-left stays the front. Top-right stays the back. "
    "Bottom-left stays the left side. Bottom-right stays the right side. "
    "Do not move a figure into another cell."
)
POSE_IDS = {"one_figure", "tpose_arms", "tpose_side_arms", "tpose_legs", "tpose_feet", "no_face"}
OPTIONS = {
    "A": ("front-solo", "back-solo", "left-solo", "right-solo", "combined-solo-group-edit"),
    "B": ("front-solo-group-edit", "back-solo-group-edit", "left-solo-group-edit", "right-solo-group-edit", "combined-solo"),
    "C": ("front-combined", "back-combined", "left-combined", "right-combined", "combined-reg-group-edit"),
    "D": ("front-combined-group-edit", "back-combined-group-edit", "left-combined-group-edit", "right-combined-group-edit", "combined-reg"),
}
PACK_NAMES = (
    "front-solo", "back-solo", "left-solo", "right-solo",
    "front-combined", "back-combined", "left-combined", "right-combined",
    "combined-solo", "combined-reg",
)


def emit(message: str) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    with LOG_PATH.open("a", encoding="utf-8") as handle:
        handle.write(message.rstrip() + "\n")
    print(message, flush=True)


def load_state() -> dict:
    if not STATE_PATH.is_file():
        return {"gens": {}, "packs": {}, "jobs": {}}
    return json.loads(STATE_PATH.read_text(encoding="utf-8"))


def save_state(state: dict) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    STATE_PATH.write_text(json.dumps(state, indent=2) + "\n", encoding="utf-8")


def subject_spec() -> dict:
    doc = store.load_subject(ROOT, "female")
    record = dict(store.asset_record(doc))
    record["id"] = doc["id"]
    return record


def square(path: Path) -> Image.Image:
    image = Image.open(path).convert("RGB")
    if image.size != (smooth.SHEET_SIZE, smooth.SHEET_SIZE):
        image = image.resize((smooth.SHEET_SIZE, smooth.SHEET_SIZE), Image.Resampling.LANCZOS)
    return image


def crop_slot(sheet: Path, slot: str, dest: Path) -> Path:
    box = smooth.sheet_box(slot)
    image = square(sheet)
    dest.parent.mkdir(parents=True, exist_ok=True)
    image.crop(box).save(dest)
    image.close()
    return dest


def paste_slot(sheet: Path, slot: str, cell: Path) -> None:
    base = square(sheet)
    piece = Image.open(cell).convert("RGB")
    box = smooth.sheet_box(slot)
    piece = piece.resize((box[2] - box[0], box[3] - box[1]), Image.Resampling.LANCZOS)
    base.paste(piece, (box[0], box[1]))
    base.save(sheet)
    base.close()
    piece.close()


def composite(slots: dict[str, Path], dest: Path) -> Path:
    canvas = Image.new("RGB", (smooth.SHEET_SIZE, smooth.SHEET_SIZE), (255, 0, 255))
    for slot, path in slots.items():
        cell = Image.open(path).convert("RGB")
        cell = cell.resize((smooth.SHEET_CELL, smooth.SHEET_CELL), Image.Resampling.LANCZOS)
        x, y, _x1, _y1 = smooth.sheet_box(slot)
        canvas.paste(cell, (x, y))
        cell.close()
    dest.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(dest)
    return dest


def fatal(exc: BaseException) -> bool:
    text = str(exc).lower()
    return "not answering" in text or "connection refused" in text or "urlopen error" in text


def queue_busy() -> str:
    try:
        with urllib.request.urlopen(SERVER.rstrip("/") + "/queue", timeout=30) as resp:
            body = json.loads(resp.read())
    except Exception as exc:
        return f"queue check failed: {exc}"
    running = body.get("queue_running") or []
    pending = body.get("queue_pending") or []
    if running or pending:
        return f"Comfy queue is not empty running={len(running)} pending={len(pending)}"
    return ""


def ref_bytes() -> bytes | None:
    if REF_PATH.is_file():
        return REF_PATH.read_bytes()
    return None


def restore_ref(snapshot: bytes | None) -> None:
    if snapshot is None:
        if REF_PATH.is_file():
            REF_PATH.unlink()
        return
    if not REF_PATH.is_file() or REF_PATH.read_bytes() != snapshot:
        REF_PATH.parent.mkdir(parents=True, exist_ok=True)
        REF_PATH.write_bytes(snapshot)


def slot_of(name: str) -> str | None:
    if name.startswith("combined"):
        return None
    return name.split("-", 1)[0]


def prepare_bible(spec: dict) -> dict[str, str]:
    folder = OUT / "bible"
    folder.mkdir(parents=True, exist_ok=True)
    names: dict[str, str] = {}
    for slot in SLOTS:
        raw = folder / f"{slot}.png"
        smooth.bible_cell(ROOT, slot, raw)
        keyed = folder / f"{slot}-keyed.png"
        smooth.reference_plate(raw, keyed)
        names[slot] = comfy_run.upload_image(SERVER, keyed)
        emit(f"bible {slot} uploaded {names[slot]}")
    return names


def solo_text(spec: dict, slot: str, refs: list[str]) -> tuple[str, str, int]:
    graph = smooth.workflow_for(slot, spec, reference=refs or None)
    prompt = str(graph["4"]["inputs"]["prompt"])
    negative = str(graph["4"]["inputs"]["negative_prompt"])
    seed = int(graph["5"]["inputs"]["seed"])
    return prompt, negative, seed


def solo_refs(model: str, slot: str, cells: dict[str, str], partners: dict[str, str]) -> list[str]:
    # Z-Image wires one control image. A second reference is ignored by that graph.
    if model == "zimage":
        return [cells[slot]]
    names = [cells[slot]]
    partner = {"back": "front", "right": "left"}.get(slot)
    if partner and partner in partners and still_models.CAPS[model] >= 2:
        names.append(partners[partner])
    return names


def sheet_refs(model: str, cells: dict[str, str]) -> list[str]:
    # A Z-Image control drawing of the clothed sheet copies the clothes and the 3x3.
    if model == "zimage":
        return []
    count = min(still_models.CAPS[model], len(smooth.SHEET_REFERENCES))
    return [cells[slot] for slot in smooth.SHEET_REFERENCES[:count]]


def generate_all(state: dict, spec: dict, cells: dict[str, str]) -> None:
    for model in MODELS:
        emit(f"PHASE gen {model}")
        raw_dir = OUT / model / "raw"
        raw_dir.mkdir(parents=True, exist_ok=True)
        partners: dict[str, str] = {}
        for slot in GEN_ORDER:
            key = f"{model}/{slot}"
            row = state["gens"].get(key) or {}
            dest = raw_dir / f"{slot}.png"
            if row.get("status") == "ok" and dest.is_file():
                if slot in ("front", "left"):
                    keyed = raw_dir / f"{slot}-keyed.png"
                    if not keyed.is_file():
                        smooth.reference_plate(dest, keyed)
                    partners[slot] = comfy_run.upload_image(SERVER, keyed)
                continue
            if int(row.get("attempts") or 0) >= 2:
                emit(f"FAIL {key} skipped after {row.get('attempts')} attempts")
                continue
            try:
                if slot == "combined":
                    refs = sheet_refs(model, cells)
                    prompt = smooth.sheet_prompt(spec, len(refs))
                    negative = smooth.sheet_negative(spec)
                    seed = 61
                else:
                    refs = solo_refs(model, slot, cells, partners)
                    prompt, negative, seed = solo_text(spec, slot, refs)
                prefix = f"pipeline/bible-route-{model}-{slot}"
                graph = still_models.graph_for(model, prompt, negative, prefix, refs or None, seed=seed)
                emit(f"start {key} refs={len(refs)} seed={seed}")
                comfy_run.run(SERVER, graph, dest, timeout=1800)
                with Image.open(dest) as image:
                    size = list(image.size)
                state["gens"][key] = {
                    "status": "ok", "path": dest.relative_to(ROOT).as_posix(),
                    "size": size, "refs": len(refs), "attempts": int(row.get("attempts") or 0) + 1,
                }
                emit(f"gen saved {key} {size[0]}x{size[1]}")
                if slot in ("front", "left"):
                    keyed = raw_dir / f"{slot}-keyed.png"
                    smooth.reference_plate(dest, keyed)
                    partners[slot] = comfy_run.upload_image(SERVER, keyed)
            except Exception as exc:
                state["gens"][key] = {
                    "status": "error", "attempts": int(row.get("attempts") or 0) + 1,
                    "error": str(exc)[:500],
                }
                emit(f"FAIL {key} {exc}")
                save_state(state)
                if fatal(exc):
                    raise
                continue
            save_state(state)
        comfy_run.free(SERVER)
        emit(f"gen freed {model}")


def pack_model(model: str) -> bool:
    raw = OUT / model / "raw"
    pack = OUT / model / "pack"
    needed = [raw / f"{slot}.png" for slot in (*SLOTS, "combined")]
    if any(not path.is_file() for path in needed):
        emit(f"FAIL pack {model} missing a raw still")
        return False
    pack.mkdir(parents=True, exist_ok=True)
    solos: dict[str, Path] = {}
    for slot in SLOTS:
        dest = pack / f"{slot}-solo.png"
        shutil.copy2(raw / f"{slot}.png", dest)
        solos[slot] = dest
    reg = pack / "combined-reg.png"
    sheet = square(raw / "combined.png")
    sheet.save(reg)
    sheet.close()
    for slot in SLOTS:
        crop_slot(reg, slot, pack / f"{slot}-combined.png")
    composite(solos, pack / "combined-solo.png")
    return True


def pack_all(state: dict) -> None:
    emit("PHASE pack")
    for model in MODELS:
        if state["packs"].get(model) == "ok" and (OUT / model / "pack" / "combined-solo.png").is_file():
            continue
        state["packs"][model] = "ok" if pack_model(model) else "error"
        save_state(state)


def job_id(model: str, name: str) -> str:
    return f"{model}/{name}"


def ensure_jobs(state: dict, spec: dict) -> None:
    roles = {row["slot"]: row["role"] for row in smooth.views_for(spec)}
    for model in MODELS:
        if state["packs"].get(model) != "ok":
            continue
        pack = OUT / model / "pack"
        for name in PACK_NAMES:
            key = job_id(model, name)
            if key in state["jobs"]:
                continue
            slot = slot_of(name)
            state["jobs"][key] = {
                "model": model,
                "name": name,
                "kind": "sheet" if slot is None else "cell",
                "slot": slot,
                "role": None if slot is None else roles[slot],
                "path": (pack / f"{name}.png").relative_to(ROOT).as_posix(),
                "edits": 0,
                "status": "open",
                "pair_spent": False,
                "vision_failed": [],
                "notes": [],
            }
    save_state(state)


def negatives_for(spec: dict) -> dict[str, str]:
    found = {}
    for slot in SLOTS:
        graph = smooth.workflow_for(slot, spec)
        found[slot] = str(graph["4"]["inputs"]["negative_prompt"])
    found["sheet"] = smooth.sheet_negative(spec)
    return found


def scrub(slot: str | None, lines: list[str]) -> list[str]:
    if slot != "back":
        return lines
    kept = []
    for line in lines:
        if "A female chest with breasts" in line and "hidden" not in line:
            continue
        kept.append(line)
    return kept


def locate(kind: str, slot: str | None, line: str) -> str:
    if kind != "sheet" or slot is None:
        return line
    return f"In {CELL_LABEL[slot]}: {line}"


def proportion_lines(measured: dict, gates: dict) -> list[str]:
    reason = str(measured.get("reason") or "")
    failed = [str(item) for item in measured.get("failed") or []]
    if reason in ("no silhouette", "no ribcage to measure") or "unmeasured" in failed:
        return ["Draw one full-body mannequin here, in the pose this cell is named for."]
    return [str(line) for line in proportion.bound_map(measured, gates).values() if str(line).strip()]


def clip_front(path: Path, measured: dict, gates: dict, view: str | None, sheet: Path | None, slot: str) -> dict:
    if view != "front" or list(measured.get("failed") or []) != ["no_ears"]:
        return measured
    with Image.open(path) as plate:
        clipped, removed = proportion.clip_ear_lobes(plate)
    if not removed:
        return measured
    clipped.convert("RGB").save(path)
    if sheet is not None:
        paste_slot(sheet, slot, path)
    emit(f"clipped ears {path.name} {removed}px")
    return proportion.measure_image(path, gates, view="front")


def cell_paths(job: dict, folder: Path) -> dict[str, Path]:
    image = ROOT / job["path"]
    if job["kind"] == "cell":
        return {str(job["slot"]): image}
    found = {}
    for slot in SLOTS:
        found[slot] = crop_slot(image, slot, folder / f"{slot}.png")
    return found


def review_cells(job: dict, gates: dict, roles: dict[str, str], checks: dict, extras: list[str]) -> tuple[list[str], list[str], list[str]]:
    """Return edit lines, negatives, and vision fail ids. Proportion misses skip vision on that cell."""
    folder = OUT / job["model"] / "tune" / job["name"] / "cells"
    if folder.exists():
        shutil.rmtree(folder)
    folder.mkdir(parents=True, exist_ok=True)
    paths = cell_paths(job, folder)
    sheet = ROOT / job["path"] if job["kind"] == "sheet" else None
    adds: list[str] = []
    negatives: list[str] = []
    vision_failed: list[str] = []
    side: dict[str, dict] = {}
    for slot, path in paths.items():
        role = roles[slot]
        view = proportion.still_view(role)
        measured = proportion.measure_image(path, gates, view=view)
        measured = clip_front(path, measured, gates, view, sheet, slot)
        if slot in ("left", "right"):
            side[slot] = measured
        if not measured.get("ok"):
            for line in scrub(slot, proportion_lines(measured, gates)):
                adds.append(locate(job["kind"], slot, line))
            continue
        try:
            reviewed = vision_review.review_image(ROOT, path, role, extra=extras or None)
        except Exception as exc:
            if fatal(exc):
                raise
            emit(f"FAIL vision {job['model']}/{job['name']} {slot} {exc}")
            job.setdefault("notes", []).append(f"vision {slot}: {exc}")
            job["vision_errors"] = int(job.get("vision_errors") or 0) + 1
            continue
        failed = [str(item) for item in reviewed.get("failed") or []]
        if slot == "back":
            failed = [item for item in failed if item != "breasts"]
        if not failed:
            continue
        plan = vision_review.correction_plan(checks, vision_review.role_spec(checks, role), failed)
        if plan["action"] == "hold":
            job["status"] = "hold"
            job.setdefault("notes", []).append("no fix for " + ",".join(plan.get("unfixed") or []))
            return [], [], failed
        if plan["action"] != "prompt":
            job["status"] = str(plan["action"])
            return [], [], failed
        for line in scrub(slot, [str(item) for item in plan["adds"]]):
            adds.append(locate(job["kind"], slot, line))
        negatives.extend(str(item) for item in plan["negatives"] if str(item).strip())
        vision_failed.extend(failed)
    job["side"] = {slot: {key: side[slot].get(key) for key in ("ok", "head_ratio", "thigh_ratio", "calf_ratio")} for slot in side}
    job["vision_failed"] = vision_failed
    if job["kind"] == "sheet" and adds:
        adds.insert(0, LAYOUT_LINE)
    return adds, negatives, vision_failed


def nudge_text(source: dict, target: dict, gates: dict) -> str:
    """Move source toward target when the same side view drifted past a delta."""
    if not source.get("ok") or not target.get("ok"):
        return ""
    reference = {}
    for key, limit in (gates.get("deltas") or {}).items():
        field = FIELDS.get(str(key))
        if not field:
            continue
        left = float(source.get(field) or 0)
        right = float(target.get(field) or 0)
        if abs(left - right) > float(limit):
            reference[field] = right
    if not reference:
        return ""
    fake = dict(source)
    fake["failed"] = ["proportion_mismatch"]
    fake["reference"] = reference
    return str(proportion.bound_map(fake, gates).get("proportion_mismatch") or "")


def apply_nudges(state: dict, gates: dict) -> None:
    """The right view is the mirror of the left. Nudge the right once, then stop chasing it."""
    pairs = (("left-solo", "right-solo"), ("left-combined", "right-combined"))
    for model in MODELS:
        for left_name, right_name in pairs:
            left = state["jobs"].get(job_id(model, left_name))
            right = state["jobs"].get(job_id(model, right_name))
            if not left or not right:
                continue
            if left.get("status") != "open" or right.get("status") != "open":
                continue
            if left.get("pair_spent") or right.get("pair_spent"):
                continue
            text = nudge_text((right.get("side") or {}).get("right") or {}, (left.get("side") or {}).get("left") or {}, gates)
            if not text:
                continue
            right.setdefault("nudge", []).append(text)
            left["pair_spent"] = True
            right["pair_spent"] = True
        sheet_names = [name for name in ("combined-solo", "combined-reg") if job_id(model, name) in state["jobs"]]
        for name in sheet_names:
            job = state["jobs"][job_id(model, name)]
            if job.get("status") != "open" or job.get("pair_spent"):
                continue
            side = job.get("side") or {}
            text = nudge_text(side.get("right") or {}, side.get("left") or {}, gates)
            if not text:
                continue
            job.setdefault("nudge", []).append(locate("sheet", "right", text))
            job["pair_spent"] = True


def edit_job(job: dict, adds: list[str], negatives: list[str], spec_neg: dict[str, str]) -> None:
    folder = OUT / job["model"] / "tune" / job["name"]
    folder.mkdir(parents=True, exist_ok=True)
    current = ROOT / job["path"]
    turn = int(job["edits"]) + 1
    if not (folder / "turn-0.png").is_file():
        shutil.copy2(current, folder / "turn-0.png")
    negative = spec_neg["sheet"] if job["kind"] == "sheet" else spec_neg[str(job["slot"])]
    seed = 80 + (sum(ord(ch) for ch in job["name"]) % 400) + turn
    workflow = layouts.qwen_edit(
        "Edit Picture 1.", negative, seed=seed,
        prefix=f"pipeline/bible-route-edit-{job['model']}-{job['name']}",
        reference="placeholder.png",
    )
    published = comfy_run.upload_image(SERVER, current)
    patched, _note = tune.prepare_attempt(workflow, adds, negatives, turn=turn, edit_image=published)
    dest = folder / f"turn-{turn}.png"
    emit(f"edit start {job['model']}/{job['name']} turn {turn}")
    comfy_run.run(SERVER, patched, dest, timeout=1800)
    job["path"] = dest.relative_to(ROOT).as_posix()
    job["edits"] = turn
    job["nudge"] = []
    report = folder / "report.json"
    report.write_text(json.dumps({
        "status": job["status"], "edits": turn, "image": dest.name,
        "vision_failed": job.get("vision_failed") or [], "notes": job.get("notes") or [],
    }, indent=2) + "\n", encoding="utf-8")


def tune_all(state: dict, spec: dict) -> None:
    emit("PHASE tune")
    gates = proportion.gates_for(spec)
    roles = {row["slot"]: row["role"] for row in smooth.views_for(spec)}
    checks = vision_review.load_checks(ROOT)
    extras = list(spec.get("checks") or [])
    spec_neg = negatives_for(spec)
    guard = 0
    while True:
        guard += 1
        if guard > MAX_EDITS + 2:
            emit("FAIL tune stopped after too many rounds")
            break
        open_jobs = [job for job in state["jobs"].values() if job.get("status") == "open"]
        if not open_jobs:
            break
        emit(f"tune round {guard} open={len(open_jobs)}")
        planned: list[tuple[dict, list[str], list[str]]] = []
        for job in open_jobs:
            if int(job.get("vision_errors") or 0) >= 2:
                job["status"] = "error"
                emit(f"FAIL tune {job['model']}/{job['name']} vision failed twice")
                continue
            try:
                adds, negatives, _failed = review_cells(job, gates, roles, checks, extras)
            except Exception as exc:
                emit(f"FAIL tune {job['model']}/{job['name']} {exc}")
                save_state(state)
                if fatal(exc):
                    raise
                job["status"] = "error"
                job.setdefault("notes", []).append(str(exc)[:300])
                continue
            if job.get("status") != "open":
                continue
            job["planned_adds"] = adds
            job["planned_negatives"] = negatives
        apply_nudges(state, gates)
        for job in open_jobs:
            if job.get("status") != "open":
                continue
            adds = list(job.get("planned_adds") or [])
            negatives = list(job.get("planned_negatives") or [])
            nudge = [str(line) for line in job.get("nudge") or [] if str(line).strip()]
            if nudge and job["kind"] == "sheet" and LAYOUT_LINE not in adds:
                adds.insert(0, LAYOUT_LINE)
            adds.extend(nudge)
            if not adds:
                job["status"] = "pass"
                emit(f"tune pass {job['model']}/{job['name']} edits={job['edits']}")
                continue
            if int(job["edits"]) >= MAX_EDITS:
                job["status"] = "limit"
                emit(f"tune limit {job['model']}/{job['name']}")
                continue
            planned.append((job, adds, negatives))
        save_state(state)
        if not planned:
            break
        for job, adds, negatives in planned:
            if job.get("status") != "open":
                continue
            try:
                edit_job(job, adds, negatives, spec_neg)
            except Exception as exc:
                emit(f"FAIL edit {job['model']}/{job['name']} {exc}")
                save_state(state)
                if fatal(exc):
                    raise
                job["status"] = "error"
                job.setdefault("notes", []).append(str(exc)[:300])
        save_state(state)
    save_state(state)


def build_finals(state: dict) -> None:
    emit("PHASE final")
    for model in MODELS:
        if state["packs"].get(model) != "ok":
            continue
        final = OUT / model / "final"
        final.mkdir(parents=True, exist_ok=True)
        ready = True
        for name in PACK_NAMES:
            job = state["jobs"].get(job_id(model, name))
            if not job or not (ROOT / job["path"]).is_file():
                ready = False
                break
            shutil.copy2(ROOT / job["path"], final / f"{name}.png")
        if not ready:
            emit(f"FAIL final {model} missing a tuned still")
            continue
        for slot in SLOTS:
            crop_slot(final / "combined-solo.png", slot, final / f"{slot}-solo-group-edit.png")
            crop_slot(final / "combined-reg.png", slot, final / f"{slot}-combined-group-edit.png")
        composite({slot: final / f"{slot}-solo.png" for slot in SLOTS}, final / "combined-solo-group-edit.png")
        composite(
            {slot: final / f"{slot}-combined.png" for slot in SLOTS},
            final / "combined-reg-group-edit.png",
        )
        emit(f"final {model}")


def _ratios(path: Path, gates: dict, view: str) -> dict:
    if not path.is_file():
        return {"ok": False, "failed": ["missing"], "head_ratio": 0, "thigh_ratio": 0, "calf_ratio": 0}
    return proportion.measure_image(path, gates, view=view)


def score_option(model: str, letter: str, names: tuple[str, ...], gates: dict, state: dict) -> dict:
    final = OUT / model / "final"
    views = {"front": names[0], "back": names[1], "left": names[2], "right": names[3]}
    measures = {
        "front": _ratios(final / f"{views['front']}.png", gates, "front"),
        "back": _ratios(final / f"{views['back']}.png", gates, "back"),
        "left": _ratios(final / f"{views['left']}.png", gates, "side"),
        "right": _ratios(final / f"{views['right']}.png", gates, "side"),
    }
    front_as_front = measures["front"]
    back_as_front = _ratios(final / f"{views['back']}.png", gates, "front")
    misses = 0
    pose = 0
    edits = 0
    distance = 0.0
    counted: set[str] = set()
    for slot, measured in measures.items():
        failed = [str(item) for item in measured.get("failed") or []]
        if slot != "back":
            misses += len(failed)
        for item in gates["measures"]:
            if item.get("kind") != "ratio" or item.get("view") != measured.get("view"):
                continue
            value = float(measured.get(item["field"]) or 0)
            low = float(item["min"]) if "min" in item else None
            high = float(item["max"]) if "max" in item else None
            if low is not None and value < low:
                distance += low - value
            if high is not None and value > high:
                distance += value - high
        name = views[slot]
        key = job_id(model, name)
        if name.endswith("-group-edit"):
            parent = "combined-solo" if "solo-group-edit" in name else "combined-reg"
            key = job_id(model, parent)
        if key in counted:
            continue
        counted.add(key)
        job = state["jobs"].get(key) or {}
        vision = [str(item) for item in job.get("vision_failed") or []]
        if job.get("status") == "pass":
            pose += sum(1 for item in vision if item in POSE_IDS)
        else:
            pose += 5
        edits += int(job.get("edits") or 0)
    spread = 0.0
    width = 0.0
    for field in FIELDS.values():
        spread += abs(float(measures["left"].get(field) or 0) - float(measures["right"].get(field) or 0))
        width += abs(float(front_as_front.get(field) or 0) - float(back_as_front.get(field) or 0))
    return {
        "model": model, "option": letter, "misses": misses, "pose": pose,
        "spread": round(spread, 3), "width": round(width, 3),
        "distance": round(distance, 3), "edits": edits,
        "ratios": {
            slot: {key: measures[slot].get(key) for key in ("ok", "head_ratio", "thigh_ratio", "calf_ratio", "failed")}
            for slot in measures
        },
    }


def score_all(state: dict, spec: dict) -> dict | None:
    emit("PHASE score")
    gates = proportion.gates_for(spec)
    rows = []
    for model in MODELS:
        if not (OUT / model / "final" / "front-solo.png").is_file():
            continue
        for letter, names in OPTIONS.items():
            rows.append(score_option(model, letter, names, gates, state))
    if not rows:
        emit("FAIL score found no finals")
        return None
    rows.sort(key=lambda row: (row["misses"], row["pose"], row["spread"], row["width"], row["distance"], row["edits"]))
    winner = rows[0]
    state["scores"] = rows
    state["winner"] = {"model": winner["model"], "option": winner["option"]}
    save_state(state)
    lines = [
        "# Bible route score",
        "",
        "Lower is closer. misses are gate fails on front and both sides. pose counts checklist pose fails, or 5 when that still never passed. spread is left against right. width is front against back, both measured with the front bands.",
        "",
        "| model | option | misses | pose | spread | width | distance | edits |",
        "|---|---|---:|---:|---:|---:|---:|---:|",
    ]
    for row in rows:
        lines.append(
            f"| {row['model']} | {row['option']} | {row['misses']} | {row['pose']} | {row['spread']} | {row['width']} | {row['distance']} | {row['edits']} |"
        )
    lines.append("")
    lines.append(f"Provisional winner: {winner['model']} option {winner['option']}.")
    lines.append("Z-Image solo uses the bible cell only. Its sheet is text-only, because a control drawing of the clothed sheet copies the clothes.")
    lines.append("Krea's sheet takes the front, left, and back cells. The right cell is the mirror sentence.")
    (OUT / "score.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    emit(f"DONE winner {winner['model']} option {winner['option']} misses={winner['misses']} pose={winner['pose']} spread={winner['spread']}")
    return winner


def cpu_check(spec: dict) -> list[str]:
    bad: list[str] = []
    doc = vision_review.load_checks(ROOT)
    kept = vision_review.extras_for_role(doc, "mannequin-tpose-back", ["breasts", "hourglass"])
    if kept != ["hourglass"]:
        bad.append(f"back extras kept {kept}")
    try:
        vision_review.spec_for(doc, "mannequin-tpose-back", ["not-a-check"])
        bad.append("an unknown check was accepted")
    except ValueError:
        pass
    prompt = smooth.sheet_prompt(spec, 4)
    back = prompt.split("Top-right cell", 1)[1].split("Bottom-left cell", 1)[0]
    front = prompt.split("Top-left cell", 1)[1].split("Top-right cell", 1)[0]
    if "A female chest with breasts." in back:
        bad.append("the back cell asks for breasts")
    if "breasts are hidden" not in back:
        bad.append("the back cell does not hide the chest")
    if "A female chest with breasts." not in front:
        bad.append("the front cell dropped the chest")
    if "Picture 4 is the clothed right side." not in prompt:
        bad.append("four pictures were not named")
    if "Picture 1" in smooth.sheet_prompt(spec, 0):
        bad.append("a text-only sheet named a picture")
    shared = prompt.split("All four cells are the same body.", 1)[-1]
    if "A female chest with breasts." in shared:
        bad.append("the shared shape still asks for breasts")
    negative = smooth.sheet_negative(spec)
    if "missing breasts" in negative or "flat chest" in negative:
        bad.append("the sheet negative still demands a visible chest")
    boxes = {
        "front": (0, 0, 512, 512),
        "back": (512, 0, 1024, 512),
        "left": (0, 512, 512, 1024),
        "right": (512, 512, 1024, 1024),
    }
    for slot, expect in boxes.items():
        if smooth.sheet_box(slot) != expect:
            bad.append(f"{slot} box is {smooth.sheet_box(slot)}")
    folder = OUT / "cpu-check"
    if folder.exists():
        shutil.rmtree(folder)
    folder.mkdir(parents=True)
    colors = {"front": (255, 0, 0), "back": (0, 255, 0), "left": (0, 0, 255), "right": (255, 255, 0)}
    slots = {}
    for slot, color in colors.items():
        path = folder / f"{slot}.png"
        Image.new("RGB", (64, 64), color).save(path)
        slots[slot] = path
    sheet = composite(slots, folder / "sheet.png")
    for slot, color in colors.items():
        crop_slot(sheet, slot, folder / f"crop-{slot}.png")
        with Image.open(folder / f"crop-{slot}.png") as image:
            if image.getpixel((image.size[0] // 2, image.size[1] // 2)) != color:
                bad.append(f"{slot} crop missed its color")
    return bad


def run() -> int:
    snapshot = ref_bytes()
    spec = subject_spec()
    problems = cpu_check(spec)
    if problems:
        for line in problems:
            emit(f"FAIL check {line}")
        return 1
    emit("check ok")
    busy = queue_busy()
    if busy:
        emit(f"FAIL {busy}")
        return 1
    comfy_run.bind(ROOT)
    state = load_state()
    try:
        if not state.get("gens"):
            cells = prepare_bible(spec)
            state["cells"] = cells
            save_state(state)
        else:
            cells = state.get("cells") or prepare_bible(spec)
            state["cells"] = cells
        generate_all(state, spec, cells)
        pack_all(state)
        ensure_jobs(state, spec)
        tune_all(state, spec)
        build_finals(state)
        score_all(state, spec)
    finally:
        restore_ref(snapshot)
    return 0


def main() -> int:
    if len(sys.argv) > 1 and sys.argv[1] == "check":
        spec = subject_spec()
        problems = cpu_check(spec)
        if problems:
            for line in problems:
                print(line)
            return 1
        print("ok")
        return 0
    try:
        return run()
    except Exception:
        emit("FAIL route crashed")
        emit(traceback.format_exc())
        return 1


if __name__ == "__main__":
    sys.exit(main())
