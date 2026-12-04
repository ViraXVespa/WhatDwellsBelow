"""Build the mannequin body with Hunyuan3D surface net, not the 32-grid structure.

The locked front plate is the view for hunyuan-body.json. A chosen four-view
layout is one queue in run_once and does not use these stages. If the one-front
setting does not fit on the card, one smaller octree is tried. A fragmented mesh stops.
A fail stays in the report. An existing kept body file is not replaced.
"""
from __future__ import annotations

import json
import tempfile
from pathlib import Path

from media.pipeline import comfy_run, layouts, mesh_check, proportion

CKPT = "hunyuan_3d_v2.1.safetensors"
# Single front plate, blueprint settings. The second row is only for a fit failure.
# Four-view conditioning was tried once and came back as fragments. It is not a stage.
STAGES = (
    {"latent": 4096, "octree": 256, "steps": 30, "cfg": 5.0, "threshold": 0.6},
    {"latent": 3072, "octree": 128, "steps": 30, "cfg": 5.0, "threshold": 0.6},
)


def output_glb(root: Path, subject_id: str) -> Path:
    """Where a passing mesh is written. The kept file stays until a later step picks the new one."""
    if not subject_id:
        raise ValueError("subject id is required")
    gen = root / "data" / "pipeline" / "wip" / "gen"
    kept = gen / f"{subject_id}-hunyuan-body.glb"
    if not kept.is_file():
        return kept
    nxt = gen / f"{subject_id}-hunyuan-body-next.glb"
    if nxt.is_file():
        raise ValueError(f"{nxt.name} is already on disk. Leave it until it wins.")
    return nxt


def _fits_failure(message: str) -> bool:
    text = message.lower()
    needles = ("out of memory", "outofmemory", "failed to allocate", "not enough memory", "cuda oom")
    return any(needle in text for needle in needles)


def build_workflow(
    names: dict[str, str],
    *,
    seed: int,
    latent: int,
    octree: int,
    steps: int,
    cfg: float,
    threshold: float,
    prefix: str,
) -> dict:
    """API graph for one front plate. The graph is the saved Hunyuan layout."""
    if "front" not in names:
        raise ValueError("body views missing front")
    return layouts.hunyuan_body(
        names["front"],
        seed=seed,
        prefix=prefix,
        latent=latent,
        octree=octree,
        steps=steps,
        cfg=cfg,
        threshold=threshold,
    )


def _write_report(dest: Path, report: dict) -> None:
    lines = [
        "# mannequin body",
        "",
        f"status: {report['status']}",
        f"turns: {report['turns']}/{report['limit']}",
        "",
        "This is a progress record. A failed mesh is not for approval.",
        "",
    ]
    for step in report["steps"]:
        lines.append(f"## turn {step['turn']}")
        lines.append("")
        lines.append(
            f"latent {step['latent']} octree {step['octree']} steps {step['steps']} "
            f"threshold {step['threshold']}"
        )
        if step.get("prompt_id"):
            lines.append(f"prompt: {step['prompt_id']}")
        if step.get("error"):
            lines.append(f"error: {step['error']}")
        if step.get("mesh"):
            lines.append(
                f"mesh: {step['mesh']} verts={step.get('verts')} span={step.get('span')} "
                f"share={step.get('share')} empty={step.get('empty') or 'none'}"
            )
        if step.get("proportion"):
            lines.append(f"proportion: {step['proportion']}")
        lines.append(f"action: {step['action']}")
        lines.append("")
    dest.mkdir(parents=True, exist_ok=True)
    (dest / "report.md").write_text("\n".join(lines), encoding="utf-8")
    (dest / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")


def run_body(
    root: Path,
    views: dict[str, Path],
    dest: Path,
    *,
    subject_id: str,
    gates: dict,
    server: str,
    turns: int,
    seed: int = 3,
    timeout: float = 2400,
) -> dict:
    """Upload the front plate and try the stages. Stop when the mesh connects or the limit hits."""
    if not subject_id:
        raise ValueError("subject id is required")
    limit = max(1, min(turns, len(STAGES)))
    uploaded = {"front": comfy_run.upload_image(server, views["front"])}
    steps: list[dict] = []
    status = "fail"
    kept: Path | None = None
    for index, stage in enumerate(STAGES[:limit]):
        step = {"turn": index, "action": "stop", **stage}
        workflow = build_workflow(
            uploaded,
            seed=seed + index,
            prefix=f"pipeline/{subject_id}-hunyuan-body-t{index}",
            **stage,
        )
        print(f"turn {index} latent={stage['latent']} octree={stage['octree']}", flush=True)
        try:
            prompt_id = comfy_run.queue(server, workflow)
            step["prompt_id"] = prompt_id
            print(f"turn {index} prompt {prompt_id}", flush=True)
            item = comfy_run.wait(server, prompt_id, timeout)
            glb = dest / f"turn-{index}.glb"
            comfy_run.save_3d(server, item, glb)
            measured = mesh_check.check_glb(glb)
            step["mesh"] = str(glb)
            step["verts"] = measured["verts"]
            step["span"] = measured["span"]
            step["empty"] = measured["empty"]
            step["share"] = measured.get("share")
            if measured["ok"]:
                sized = proportion.check_glb(glb, gates)
                step["proportion"] = sized["reason"]
                if sized["ok"]:
                    final = dest / "body.glb"
                    final.write_bytes(glb.read_bytes())
                    gen = output_glb(root, subject_id)
                    gen.parent.mkdir(parents=True, exist_ok=True)
                    gen.write_bytes(glb.read_bytes())
                    step["action"] = "kept"
                    status = "pass"
                    kept = gen
                    steps.append(step)
                    break
                step["action"] = "stop"
                step["error"] = sized["reason"]
            else:
                step["action"] = "stop"
                step["error"] = measured["reason"]
        except ValueError as exc:
            step["error"] = str(exc)
            if _fits_failure(step["error"]) and index + 1 < limit:
                step["action"] = "smaller"
            else:
                step["action"] = "stop"
        steps.append(step)
        if step["action"] == "stop":
            break
    report = {"status": status, "turns": len(steps), "limit": limit, "steps": steps, "glb": str(kept) if kept else ""}
    _write_report(dest, report)
    return report


def run_once(
    root: Path,
    workflow: dict,
    dest: Path,
    *,
    subject_id: str,
    layout: str,
    gates: dict,
    server: str,
    timeout: float = 2400,
) -> dict:
    """Queue one mesh layout. This does not loop stages and does not replace the Hunyuan body file."""
    if not subject_id:
        raise ValueError("subject id is required")
    if not layout or layout == "hunyuan-body":
        raise ValueError("the one-front body keeps its own stages")
    prompt_id = comfy_run.queue(server, workflow)
    print(f"prompt {prompt_id}", flush=True)
    item = comfy_run.wait(server, prompt_id, timeout)
    mesh_path = dest / "mesh.glb"
    comfy_run.save_3d(server, item, mesh_path)
    measured = mesh_check.check_glb(mesh_path)
    step = {
        "turn": 0, "action": "stop", "prompt_id": prompt_id, "layout": layout,
        "mesh": str(mesh_path), "verts": measured["verts"], "span": measured["span"],
        "empty": measured["empty"], "share": measured.get("share"),
        "latent": 0, "octree": 0, "steps": 0, "threshold": 0,
    }
    status = "fail"
    kept = ""
    if measured["ok"]:
        sized = proportion.check_glb(mesh_path, gates)
        step["proportion"] = sized["reason"]
        if sized["ok"]:
            gen = root / "data" / "pipeline" / "wip" / "gen" / f"{subject_id}-{layout}.glb"
            gen.parent.mkdir(parents=True, exist_ok=True)
            gen.write_bytes(mesh_path.read_bytes())
            step["action"] = "kept"
            status = "pass"
            kept = str(gen)
        else:
            step["error"] = sized["reason"]
    else:
        step["error"] = measured["reason"]
    report = {"status": status, "turns": 1, "limit": 1, "steps": [step], "glb": kept, "layout": layout}
    _write_report(dest, report)
    return report


def selftest() -> list[str]:
    """The graph is the surface-net blueprint, and the retry is a smaller octree."""
    bad: list[str] = []
    graph = build_workflow({"front": "front.png"}, seed=3, prefix="pipeline/body", **STAGES[0])
    blob = json.dumps(graph)
    if "VaeDecodeStructureTrellis2" in blob or "Hunyuan3Dv2ConditioningMultiView" in blob:
        bad.append("body graph is not the single-view blueprint")
    if graph["70"]["inputs"]["algorithm"] != "surface net":
        bad.append("body graph is not surface net")
    if graph["60"]["inputs"]["octree_resolution"] != STAGES[0]["octree"]:
        bad.append("body graph dropped the blueprint octree")
    loads = [node for node in graph.values() if node["class_type"] == "LoadImage"]
    if len(loads) != 1:
        bad.append(f"body graph has {len(loads)} views")
    if STAGES[1]["octree"] >= STAGES[0]["octree"] or STAGES[1]["latent"] >= STAGES[0]["latent"]:
        bad.append("the fit retry is not smaller")
    if not _fits_failure("CUDA out of memory. failed to allocate"):
        bad.append("an out-of-memory error was missed")
    if _fits_failure("node Hunyuan missing"):
        bad.append("a missing node was treated as a fit failure")
    try:
        build_workflow({}, seed=1, prefix="x", **STAGES[0])
        bad.append("a graph with no front plate was accepted")
    except ValueError:
        pass
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        first = output_glb(root, "female")
        if first.name != "female-hunyuan-body.glb":
            bad.append("a missing body did not use the kept name")
        first.parent.mkdir(parents=True)
        first.write_bytes(b"kept")
        nxt = output_glb(root, "female")
        if nxt.name != "female-hunyuan-body-next.glb" or nxt == first:
            bad.append("a kept body would have been replaced")
        nxt.write_bytes(b"next")
        try:
            output_glb(root, "female")
            bad.append("a second candidate was allowed to replace the first")
        except ValueError:
            pass
    return bad
