"""Review a locked still and edit that still until it passes or the turn limit hits.

Each edit is one turn. The starting image is turn 0 and costs no generation.
The turn loads that still as Picture 1, and the prompt is only the correction.
Qwen Image 2.1 edits through that reference: the VAE encodes the still into
the positive conditioning, and the sampler latent is a blank canvas of that
still's size. The negative encode stays picture-free. A repeated miss edits
the new still. It does not redraw from the bible, and it does not lower guidance. The seed changes every turn. At the
limit, the report keeps every in-between image.
A mesh checklist stays a rebuild. When a source still is passed, OpenCV has to
match it inside the tight band, and a sentence that already missed is not sent
again. An axis that source already misses on the subject's gates is not copied.
This module does not call Ollama or Comfy.
"""
from __future__ import annotations

import json
import shutil
import tempfile
from pathlib import Path

from PIL import Image

from media.pipeline import grade, proportion, vision_review

DEFAULT_TURNS = 4


def _edit_prompt(adds: list[str]) -> str:
    lines = [str(line).strip() for line in adds if str(line).strip()]
    if not lines:
        raise ValueError("tune edit needs a correction")
    return (
        "Edit Picture 1. It is the still to change. "
        "Change only what this says. "
        "Keep the pose, the camera, the framing, and the background. "
        + " ".join(lines)
    )


def _comma(text: str, bit: str) -> str:
    if bit in text:
        return text
    base = text.rstrip(", ").strip()
    if not base:
        return bit
    return base + ", " + bit


def _encoders(workflow: dict) -> list[tuple[str, dict]]:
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


def _edit_node(workflow: dict, name: str) -> str:
    loads = [
        nid for nid, node in workflow.items()
        if isinstance(node, dict) and node.get("class_type") == "LoadImage"
    ]
    edit_id = "8" if "8" in loads else (loads[0] if loads else "8")
    workflow[edit_id] = {"class_type": "LoadImage", "inputs": {"image": name}}
    for nid in loads:
        if nid != edit_id:
            del workflow[nid]
    return edit_id


def prepare_attempt(
    workflow: dict, adds: list[str], negatives: list[str], *, turn: int, edit_image: str,
) -> tuple[dict, dict]:
    """Copy the still workflow so this turn edits `edit_image` and the prompt is only the correction."""
    name = str(edit_image).strip()
    if not name:
        raise ValueError("tune edits the still, so the picture is required")
    out = json.loads(json.dumps(workflow))
    rows = _encoders(out)
    if not rows:
        raise ValueError("workflow has no TextEncodeQwenImage21 prompt")
    ids = {nid for nid, _node in rows}
    positive_id = _sampler_link(out, "positive")
    if positive_id not in ids:
        if len(rows) != 1:
            raise ValueError("workflow has more than one TextEncodeQwenImage21")
        positive_id = rows[0][0]
    negative_id = _sampler_link(out, "negative")
    if negative_id not in ids or negative_id == positive_id:
        negative_id = None
    edit_id = _edit_node(out, name)
    positive = out[positive_id].setdefault("inputs", {})
    if not isinstance(positive.get("vae"), list) or not positive["vae"]:
        raise ValueError("the edit encoder needs a VAE")
    for key in [key for key in positive if str(key).startswith("images.")]:
        del positive[key]
    positive["images.image_1"] = [edit_id, 0]
    positive["resolution"] = 0
    positive["prompt"] = _edit_prompt(adds)
    negative_text = str(positive.get("negative_prompt") or "")
    for bit in negatives:
        if str(bit).strip():
            negative_text = _comma(negative_text, str(bit).strip())
    positive["negative_prompt"] = negative_text
    if negative_id is not None:
        avoided = out[negative_id].setdefault("inputs", {})
        for key in [key for key in avoided if str(key).startswith("images.")]:
            del avoided[key]
        avoided_text = str(avoided.get("prompt") or avoided.get("negative_prompt") or negative_text)
        for bit in negatives:
            if str(bit).strip():
                avoided_text = _comma(avoided_text, str(bit).strip())
        avoided["prompt"] = avoided_text
        avoided["negative_prompt"] = avoided_text
    out, seed = _bump_seed(out, turn)
    _mark_prefix(out, turn)
    return out, {"seed": seed, "edit_image": name}


def run_tune(
    root: Path,
    image: Path,
    role: str,
    workflow: dict,
    dest: Path,
    review,
    generate,
    *,
    turns: int = DEFAULT_TURNS,
    first_review: dict | None = None,
    source: Path | None = None,
    facing: str | None = None,
    gates: dict | None = None,
    measure_view: str | None = None,
    publish=None,
) -> dict:
    """Drive review and an edit of the current still until pass, hold, rebuild, rework, error, or the turn limit."""
    if turns < 1:
        raise ValueError("turns must be at least 1")
    if not image.is_file():
        raise ValueError(f"no image {image}")
    if source is not None:
        source = Path(source)
        if not source.is_file():
            raise ValueError(f"no image {source}")
        if not facing:
            facing = grade.facing_of(source.name)
    skipped = _source_skip(source, gates, measure_view)
    doc = vision_review.load_checks(root)
    spec = vision_review.role_spec(doc, role)
    dest.mkdir(parents=True, exist_ok=True)
    current = dest / "turn-0.png"
    shutil.copy2(image, current)
    report: dict = {
        "schema": "wdb.pipeline.tune/1",
        "role": role,
        "status": "error",
        "turns": 0,
        "limit": turns,
        "image": "turn-0.png",
        "steps": [],
    }
    if skipped:
        report["source_skip"] = skipped
    spent_match: list[str] = []
    made = 0
    while True:
        reviewed = first_review if first_review is not None and not report["steps"] else review(current)
        first_review = None
        failed = reviewed.get("failed")
        if not isinstance(failed, list):
            raise ValueError("review has no failed list")
        step = _step(len(report["steps"]), current.name, reviewed)
        report["steps"].append(step)
        report["image"] = current.name
        replace = None
        if gates is not None and isinstance(reviewed.get("proportion"), dict):
            replace = proportion.bound_map(reviewed["proportion"], gates)
        plan = vision_review.correction_plan(
            doc, spec, failed, clauses=reviewed.get("clauses"), replace=replace,
        )
        if source is not None:
            judged = grade.match_files(source, current, facing)
            decision = grade.match_step(judged, spent_match, skip=skipped)
            step["match"] = decision["misses"]
            if skipped:
                step["match_skipped"] = list(skipped)
            for name in decision["misses"]:
                token = "match_" + name
                if token not in step["failed"]:
                    step["failed"].append(token)
            if decision["misses"]:
                step["verdict"] = "fail"
            if decision["action"] == "rework" and plan["action"] == "pass":
                step["action"] = "rework"
                step["note"] = "That prompt already missed this measure. Do not repeat it."
                report["status"] = "rework"
                report["turns"] = made
                break
            open_gate = bool(gates) and bool(proportion.gate_names(gates) & {str(item) for item in failed})
            if open_gate:
                step["match_held"] = True
            if decision["action"] == "prompt" and plan["action"] in ("pass", "prompt") and not open_gate:
                if plan["action"] == "pass":
                    plan = {"action": "prompt", "adds": [], "negatives": [], "failed": list(failed)}
                for line in decision["adds"]:
                    if line not in plan["adds"]:
                        plan["adds"].append(line)
                    if line not in spent_match:
                        spent_match.append(line)
        step["action"] = plan["action"]
        if plan["action"] == "pass":
            report["status"] = "pass"
            report["turns"] = made
            break
        if plan["action"] != "prompt":
            step["note"] = _stop_note(plan)
            report["status"] = plan["action"]
            report["turns"] = made
            break
        if made >= turns:
            step["action"] = "limit"
            step["note"] = "Turn limit. No further edit."
            report["status"] = "limit"
            report["turns"] = made
            break
        image_name = current.name
        if publish is not None:
            image_name = publish(current)
            if not isinstance(image_name, str) or not image_name.strip():
                raise ValueError("edit picture was not published")
            image_name = image_name.strip()
        made += 1
        target = dest / f"turn-{made}.png"
        try:
            patched, note = prepare_attempt(
                workflow, list(plan["adds"]), list(plan["negatives"]),
                turn=made, edit_image=image_name,
            )
            step["note"] = _attempt_note(note)
            current = generate(patched, made, target)
        except ValueError as exc:
            step["action"] = "error"
            step["note"] = str(exc)
            report["status"] = "error"
            report["turns"] = made - 1
            break
        if not isinstance(current, Path):
            current = Path(current)
        if current.resolve() != target.resolve():
            shutil.copy2(current, target)
        current = target
    _write_report(dest, report)
    return report


def _source_skip(source: Path | None, gates: dict | None, view: str | None) -> list[str]:
    """Axes the source plate fails. An unmeasurable plate is an error, not a free pass."""
    if source is None or gates is None:
        return []
    if not view:
        raise ValueError("a gated source needs a view")
    measured = proportion.measure_image(source, gates, view=view)
    reason = str(measured.get("reason") or "")
    failed = [str(item) for item in measured.get("failed") or []]
    if reason in ("no silhouette", "no ribcage to measure") or "unmeasured" in failed:
        raise ValueError(f"source still cannot be measured ({reason or 'unmeasured'})")
    return grade.match_skip(failed)


def _step(turn: int, image: str, reviewed: dict) -> dict:
    reasons = {}
    for row in reviewed.get("checks") or []:
        if isinstance(row, dict) and row.get("pass") is False:
            reasons[str(row.get("id", ""))] = str(row.get("reason") or "")
    failed = [str(item) for item in reviewed.get("failed") or []]
    verdict = "pass" if not failed else "fail"
    return {"turn": turn, "image": image, "verdict": verdict, "failed": failed, "reasons": reasons, "action": "", "note": ""}


def _stop_note(plan: dict) -> str:
    if plan["action"] == "rebuild":
        return "Rebuild the mesh from a checklist-passing still. Do not present this render."
    if plan["action"] == "hold":
        missing = ", ".join(plan.get("unfixed") or [])
        return f"No automatic fix for {missing}."
    return ""


def _attempt_note(note: dict) -> str:
    bits = [f"Edited {note.get('edit_image')}."]
    if note.get("seed") is not None:
        bits.append(f"Seed {note['seed']}.")
    return " ".join(bits)


def _bump_seed(workflow: dict, turn: int) -> tuple[dict, int]:
    seed = None
    for node in workflow.values():
        if not isinstance(node, dict) or node.get("class_type") != "KSampler":
            continue
        inputs = node.setdefault("inputs", {})
        inputs["seed"] = int(inputs.get("seed", 0)) + turn
        if seed is None:
            seed = inputs["seed"]
    if seed is None:
        raise ValueError("workflow has no KSampler seed")
    return workflow, seed


def _mark_prefix(workflow: dict, turn: int) -> None:
    for node in workflow.values():
        if not isinstance(node, dict) or node.get("class_type") != "SaveImage":
            continue
        inputs = node.setdefault("inputs", {})
        prefix = str(inputs.get("filename_prefix") or "pipeline/tune")
        inputs["filename_prefix"] = f"{prefix}-t{turn}"


def _write_report(dest: Path, report: dict) -> None:
    (dest / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    status = report["status"]
    lines = []
    if status == "limit":
        lines.append("# Tune stopped at the turn limit")
        lines.append("")
        lines.append(f"Role `{report['role']}` used {report['turns']} of {report['limit']} edits and the checklist still fails.")
        lines.append("The images below are the in-between steps. They are not for approval.")
    elif status == "pass":
        lines.append("# Tune passed")
        lines.append("")
        lines.append(f"Role `{report['role']}` passed on turn {report['steps'][-1]['turn']}.")
    else:
        lines.append(f"# Tune stopped: {status}")
        lines.append("")
        lines.append(f"Role `{report['role']}`. The checklist did not pass.")
    lines.append("")
    for step in report["steps"]:
        lines.append(f"## Turn {step['turn']}")
        lines.append("")
        lines.append(f"![]({step['image']})")
        lines.append("")
        failed = ", ".join(step["failed"]) or "none"
        lines.append(f"{step['verdict'].upper()} failed={failed}")
        for cid, reason in (step.get("reasons") or {}).items():
            if reason:
                lines.append(f"- {cid}: {reason}")
        action = step.get("action") or ""
        note = step.get("note") or ""
        if action or note:
            lines.append(f"Action: {action}. {note}".rstrip())
        if "match" in step:
            missed = ", ".join(step["match"]) or "clear"
            lines.append(f"Match: {missed}")
        if step.get("match_skipped"):
            names = ", ".join(step["match_skipped"])
            lines.append(f"Source plate misses {names}. Those axes were not copied.")
        if step.get("match_held"):
            lines.append("A proportion gate is still open. The source match was not added.")
        lines.append("")
    (dest / "report.md").write_text("\n".join(lines), encoding="utf-8")


def _checks(flow: str) -> dict:
    return {
        "schema": "wdb.pipeline.vision-checks/1",
        "roles": {
            "side": {
                "flow": flow,
                "checks": [{"id": "no_nose", "fail_if": "A nose sticks out."}],
            }
        },
        "fix_library": {
            "no_nose": {"add": "No nose. The nose is a later piece.", "negative": "nose"},
            "thigh_thin": {"add": "Make each thigh almost half as wide as the chest.", "negative": "stick legs"},
            "thigh_thick": {
                "add": "Narrow each thigh so it is much slimmer than the chest.",
                "negative": "heavy thighs",
            },
        },
    }


def _fake_review(failed: list[str]) -> dict:
    return {
        "verdict": "fail" if failed else "pass",
        "failed": list(failed),
        "checks": [{"id": "no_nose", "pass": not failed, "reason": "nose" if failed else ""}],
    }


def selftest() -> list[str]:
    """Turn limit, escalation, and the report. Does not call Ollama or Comfy."""
    bad: list[str] = []
    workflow = {
        "4": {"class_type": "TextEncodeQwenImage21", "inputs": {
            "clip": ["1", 0], "vae": ["3", 0],
            "prompt": "Body.", "negative_prompt": "blur",
            "images.image_1": ["8", 0], "images.image_2": ["9", 0],
        }},
        "5": {"class_type": "KSampler", "inputs": {"seed": 11, "cfg": 2.5}},
        "7": {"class_type": "SaveImage", "inputs": {"filename_prefix": "pipeline/side"}},
        "8": {"class_type": "LoadImage", "inputs": {"image": "female-bible-left.png"}},
        "9": {"class_type": "LoadImage", "inputs": {"image": "female-mannequin-bare.png"}},
    }
    sentence = "No nose. The nose is a later piece."
    first, first_note = prepare_attempt(workflow, [sentence], ["nose"], turn=1, edit_image="turn-0.png")
    if first["5"]["inputs"]["seed"] != 12 or workflow["5"]["inputs"]["seed"] != 11:
        bad.append("seed did not advance from a copy")
    if first["8"]["inputs"]["image"] != "turn-0.png" or first["4"]["inputs"]["images.image_1"] != ["8", 0]:
        bad.append("the edit did not load the still")
    if "images.image_2" in first["4"]["inputs"] or "9" in first:
        bad.append("the edit kept a second picture")
    if "Body." in first["4"]["inputs"]["prompt"] or first["4"]["inputs"]["prompt"].count(sentence) != 1:
        bad.append("the edit redrew from the old prompt")
    if "nose" not in first["4"]["inputs"]["negative_prompt"]:
        bad.append("the edit dropped the negative")
    if first["5"]["inputs"]["cfg"] != 2.5 or first["4"]["inputs"].get("resolution") != 0:
        bad.append("the edit changed guidance or the still size")
    if first_note.get("edit_image") != "turn-0.png":
        bad.append("the edit note hid the still")
    if not str(first["7"]["inputs"]["filename_prefix"]).endswith("-t1"):
        bad.append("save prefix did not gain the turn")
    second, _second_note = prepare_attempt(workflow, [sentence], ["nose"], turn=2, edit_image="turn-1.png")
    if second["8"]["inputs"]["image"] != "turn-1.png" or second["5"]["inputs"]["cfg"] != 2.5:
        bad.append("a repeated miss redrew instead of editing the new still")
    bare = json.loads(json.dumps(workflow))
    del bare["4"]["inputs"]["vae"]
    try:
        prepare_attempt(bare, [sentence], ["nose"], turn=1, edit_image="turn-0.png")
    except ValueError as exc:
        if "needs a VAE" not in str(exc):
            bad.append(f"a missing VAE raised the wrong error ({exc})")
    else:
        bad.append("an edit without a VAE was allowed")
    if not str(second["7"]["inputs"]["filename_prefix"]).endswith("-t2"):
        bad.append("save prefix stacked turns")
    qwen = {
        "4": {"class_type": "TextEncodeQwenImage21", "inputs": {
            "clip": ["1", 0], "vae": ["3", 0], "prompt": "Redraw the bible.",
            "negative_prompt": "blur", "resolution": 1024,
            "images.image_1": ["8", 0],
        }},
        "5": {"class_type": "KSampler", "inputs": {
            "seed": 21, "cfg": 1.5, "denoise": 1.0,
            "positive": ["4", 0], "negative": ["9", 0], "latent_image": ["4", 2],
        }},
        "8": {"class_type": "LoadImage", "inputs": {"image": "female-bible-front-keyed.png"}},
        "9": {"class_type": "TextEncodeQwenImage21", "inputs": {
            "clip": ["1", 0], "prompt": "blur", "negative_prompt": "blur", "resolution": 1024,
        }},
    }
    edited, _edited_note = prepare_attempt(
        qwen, ["Make the head a little larger."], ["ears"], turn=1, edit_image="turn-0.png",
    )
    if (
        edited["8"]["inputs"]["image"] != "turn-0.png"
        or edited["4"]["inputs"]["images.image_1"] != ["8", 0]
        or edited["4"]["inputs"]["resolution"] != 0
        or "Redraw" in edited["4"]["inputs"]["prompt"]
        or "Make the head a little larger." not in edited["4"]["inputs"]["prompt"]
        or edited["5"]["inputs"]["denoise"] != 1.0
        or edited["5"]["inputs"]["cfg"] != 1.5
        or edited["4"]["inputs"].get("vae") != ["3", 0]
        or edited["5"]["inputs"]["latent_image"] != ["4", 2]
        or edited["5"]["inputs"]["negative"] != ["9", 0]
        or "vae" in edited["9"]["inputs"]
        or "images.image_1" in edited["9"]["inputs"]
        or "ears" not in edited["9"]["inputs"]["prompt"]
        or "bible" in edited["8"]["inputs"]["image"]
    ):
        bad.append("the Qwen edit graph redrew the bible")
    with tempfile.TemporaryDirectory(prefix="wdb-tune-") as tmp:
        root = Path(tmp)
        checks = root / "data" / "pipeline" / "prompts"
        checks.mkdir(parents=True)
        (checks / "vision-checks.json").write_text(json.dumps(_checks("prompt")), encoding="utf-8")
        image = root / "start.png"
        image.write_bytes(b"start")
        made = {"n": 0}
        edited_names: list[str] = []

        def generate(patched: dict, turn: int, dest: Path) -> Path:
            made["n"] += 1
            edited_names.append(str(patched["8"]["inputs"]["image"]))
            dest.write_bytes(f"turn{turn}".encode("ascii"))
            return dest

        seen = {"n": 0}

        def always_fail(path: Path) -> dict:
            seen["n"] += 1
            return _fake_review(["no_nose"])

        limited = run_tune(root, image, "side", workflow, root / "limit", always_fail, generate, turns=2)
        text = (root / "limit" / "report.md").read_text(encoding="utf-8")
        if limited["status"] != "limit" or limited["turns"] != 2 or made["n"] != 2:
            bad.append("the turn limit did not stop after two edits")
        if edited_names != ["turn-0.png", "turn-1.png"]:
            bad.append(f"tune redrew instead of editing the still ({edited_names})")
        if any(name not in text for name in ("turn-0.png", "turn-1.png", "turn-2.png", "turn limit")):
            bad.append("the limit report dropped an in-between image")
        for name in ("turn-0.png", "turn-1.png", "turn-2.png"):
            if not (root / "limit" / name).is_file():
                bad.append(f"missing {name}")
        made["n"] = 0
        reviews = [_fake_review(["no_nose"]), _fake_review([])]

        def then_pass(path: Path) -> dict:
            return reviews.pop(0)

        passed = run_tune(root, image, "side", workflow, root / "pass", then_pass, generate, turns=4)
        passed_text = (root / "pass" / "report.md").read_text(encoding="utf-8")
        if passed["status"] != "pass" or passed["turns"] != 1 or "turn limit" in passed_text:
            bad.append("a later pass was treated as the turn limit")
        seen["n"] = 0
        skipped = run_tune(
            root, image, "side", workflow, root / "skip", always_fail, generate,
            turns=1, first_review=_fake_review(["no_nose"]),
        )
        if seen["n"] != 1 or skipped["turns"] != 1:
            bad.append("a saved first review was sent to the model again")
        (checks / "vision-checks.json").write_text(json.dumps(_checks("rebuild")), encoding="utf-8")
        made["n"] = 0
        rebuilt = run_tune(root, image, "side", workflow, root / "mesh", always_fail, generate, turns=4)
        if rebuilt["status"] != "rebuild" or made["n"] != 0:
            bad.append("a mesh fail was regenerated")
        wide = grade._stick(head=18, shoulder=48, thigh=12, gap=8)
        narrow = grade._stick(head=18, shoulder=43, thigh=12, gap=8)
        source_png = root / "source.png"
        start_png = root / "narrow.png"
        grade._plate(wide).save(source_png)
        grade._plate(narrow).save(start_png)
        prompts: list[str] = []

        def review_ok(_path: Path) -> dict:
            return _fake_review([])

        def keep_narrow(patched: dict, turn: int, dest: Path) -> Path:
            prompts.append(patched["4"]["inputs"]["prompt"])
            grade._plate(narrow).save(dest)
            return dest

        reworked = run_tune(
            root, start_png, "side", workflow, root / "match", review_ok, keep_narrow,
            turns=4, source=source_png, facing="down",
        )
        report_text = (root / "match" / "report.md").read_text(encoding="utf-8")
        if reworked["status"] != "rework" or reworked["turns"] != 1:
            bad.append(f"a repeated match sentence was sent again ({reworked['status']} {reworked['turns']})")
        if len(prompts) != 1 or prompts[0] == workflow["4"]["inputs"]["prompt"]:
            bad.append("the match miss did not change the prompt")
        if any("ribcage" in text.lower() for text in prompts):
            bad.append("the match sentence asked for a wider ribcage")
        if "Do not repeat it." not in report_text:
            bad.append("the rework report hid the repeated sentence")

        def copy_source(_patched: dict, turn: int, dest: Path) -> Path:
            grade._plate(wide).save(dest)
            return dest

        passed_match = run_tune(
            root, start_png, "side", workflow, root / "match-pass", review_ok, copy_source,
            turns=4, source=source_png, facing="down",
        )
        if passed_match["status"] != "pass" or passed_match["turns"] != 1:
            bad.append("a source match did not pass on the next still")

        def refuse(_patched: dict, turn: int, dest: Path) -> Path:
            raise ValueError("an exact match was regenerated")

        exact = run_tune(
            root, source_png, "side", workflow, root / "match-exact", review_ok, refuse,
            turns=4, source=source_png, facing="down",
        )
        if exact["status"] != "pass" or exact["turns"] != 0:
            bad.append("an exact source match was regenerated")

        def paint(mask: bytearray, path: Path) -> None:
            plate = Image.new("RGB", (220, 320), (199, 30, 191))
            pix = plate.load()
            for index, on in enumerate(mask):
                if on:
                    pix[index % 220, index // 220] = (235, 200, 180)
            plate.save(path)

        thin_png = root / "thin-source.png"
        thick_png = root / "thick-start.png"
        paint(proportion._figure(220, 320, head=40, chest=36, thigh=14, calf=10, side=False), thin_png)
        paint(proportion._figure(220, 320, head=40, chest=36, thigh=22, calf=10, side=False), thick_png)
        thin_gates = proportion.gates_for({
            "measures": [
                {"id": "head", "view": "front", "min": 0.5, "max": 2.0},
                {"id": "thigh", "view": "front", "min": 0.44, "max": 0.9},
                {"id": "calf", "view": "front", "max": 0.9},
            ],
        })
        open_gates = proportion.gates_for({
            "measures": [
                {"id": "head", "view": "front", "min": 0.5, "max": 2.0},
                {"id": "thigh", "view": "front", "max": 0.9},
                {"id": "calf", "view": "front", "max": 0.9},
            ],
        })

        def refuse_thigh(_patched: dict, turn: int, dest: Path) -> Path:
            raise ValueError("a skipped thigh was regenerated")

        kept = run_tune(
            root, thick_png, "side", workflow, root / "skip-thigh", review_ok, refuse_thigh,
            turns=4, source=thin_png, facing="down", gates=thin_gates, measure_view="front",
        )
        kept_text = (root / "skip-thigh" / "report.md").read_text(encoding="utf-8")
        if kept["status"] != "pass" or kept["turns"] != 0 or kept.get("source_skip") != ["thighs"]:
            bad.append(f"a thin source plate was copied onto the thighs ({kept['status']} {kept.get('source_skip')})")
        if "Those axes were not copied." not in kept_text:
            bad.append("the report hid a source plate that misses its own gate")
        thigh_prompts: list[str] = []

        def keep_thick(patched: dict, turn: int, dest: Path) -> Path:
            thigh_prompts.append(patched["4"]["inputs"]["prompt"])
            shutil.copy2(thick_png, dest)
            return dest

        copied = run_tune(
            root, thick_png, "side", workflow, root / "copy-thigh", review_ok, keep_thick,
            turns=4, source=thin_png, facing="down", gates=open_gates, measure_view="front",
        )
        if copied["status"] != "rework" or not thigh_prompts or "Narrow each thigh" not in thigh_prompts[0]:
            bad.append("a passing source plate stopped being a thigh target")
        blank = root / "blank-source.png"
        Image.new("RGB", (32, 32), (199, 30, 191)).save(blank)
        try:
            run_tune(
                root, thick_png, "side", workflow, root / "blank-source", review_ok, refuse_thigh,
                turns=1, source=blank, facing="down", gates=thin_gates, measure_view="front",
            )
            bad.append("an empty source plate was copied")
        except ValueError as exc:
            if "cannot be measured" not in str(exc):
                bad.append(f"an empty source plate failed for the wrong reason ({exc})")
        try:
            run_tune(
                root, thick_png, "side", workflow, root / "no-view", review_ok, refuse_thigh,
                turns=1, source=thin_png, facing="down", gates=thin_gates,
            )
            bad.append("a gated source ran without a view")
        except ValueError as exc:
            if "needs a view" not in str(exc):
                bad.append(f"a missing view failed for the wrong reason ({exc})")
        (checks / "vision-checks.json").write_text(json.dumps(_checks("prompt")), encoding="utf-8")
        held_prompts: list[str] = []

        def fail_thigh(_path: Path) -> dict:
            return _fake_review(["thigh_thin"])

        def record_prompt(patched: dict, turn: int, dest: Path) -> Path:
            held_prompts.append(patched["4"]["inputs"]["prompt"])
            shutil.copy2(thin_png, dest)
            return dest

        held_match = run_tune(
            root, thin_png, "side", workflow, root / "hold-match", fail_thigh, record_prompt,
            turns=1, source=thick_png, facing="down", gates=thin_gates, measure_view="front",
        )
        held_text = (root / "hold-match" / "report.md").read_text(encoding="utf-8")
        if not held_prompts or "until it matches the source" in held_prompts[0]:
            bad.append("an open proportion gate still copied the source plate")
        if "almost half as wide as the chest" not in held_prompts[0]:
            bad.append("an open proportion gate dropped its own correction")
        if "The source match was not added." not in held_text or held_match["turns"] != 1:
            bad.append("the held match was not recorded")
        small_prompts: list[str] = []
        small_negatives: list[str] = []

        def just_over(_path: Path) -> dict:
            doc = _fake_review(["thigh_thick"])
            doc["proportion"] = {"view": "front", "failed": ["thigh_thick"], "thigh_ratio": 0.51}
            return doc

        def record_small(patched: dict, turn: int, dest: Path) -> Path:
            small_prompts.append(patched["4"]["inputs"]["prompt"])
            small_negatives.append(patched["4"]["inputs"]["negative_prompt"])
            shutil.copy2(thick_png, dest)
            return dest

        window = proportion.gates_for({
            "measures": [{"id": "thigh", "view": "front", "min": 0.44, "max": 0.50}],
        })
        small = run_tune(
            root, thick_png, "side", workflow, root / "small-slim", just_over, record_small,
            turns=1, source=thin_png, facing="down", gates=window, measure_view="front",
        )
        if (
            not small_prompts
            or "0.51" not in small_prompts[0]
            or "a little slimmer" not in small_prompts[0]
            or "much slimmer" in small_prompts[0]
            or any("heavy thighs" in text for text in small_negatives)
        ):
            bad.append(f"a thigh just over the maximum reused the old slim ({small_prompts})")
        if small["turns"] != 1:
            bad.append("a small slim did not generate")
    return bad
