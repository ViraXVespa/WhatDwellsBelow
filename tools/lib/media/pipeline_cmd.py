#!/usr/bin/env python3
"""WIP and export store for the art and content pipeline.

    python tools/media.py pipeline status
    python tools/media.py pipeline check
    python tools/media.py pipeline list
    python tools/media.py pipeline coverage
    python tools/media.py pipeline new --type character --name "Town Guard"
    python tools/media.py pipeline show ID
    python tools/media.py pipeline link ID --rel wears --to OTHER
    python tools/media.py pipeline mark ID --reason locked-front
    python tools/media.py pipeline export ID [--area body] [--bypass-hard]
    python tools/media.py pipeline clear ID --hard|--soft [--reason REASON] [--all]
    python tools/media.py pipeline lock
    python tools/media.py pipeline step ID STEP --finish|--reopen
    python tools/media.py pipeline review-latest ID
    python tools/media.py pipeline cancel JOB
    python tools/media.py pipeline prompts
    python tools/media.py pipeline review --image path.png --role mannequin-front
    python tools/media.py pipeline review --cycle data/pipeline/wip/review/cycle.json
    python tools/media.py pipeline correct --from review.json --role mannequin-front --workflow still.json --out still-retry.json
    python tools/media.py pipeline tune --image path.png --role mannequin-side --workflow still.json --turns 4
    python tools/media.py pipeline frame --image still.png --out still-framed.png
    python tools/media.py pipeline mesh --glb coarse.glb
    python tools/media.py pipeline proportion --image still.png
    python tools/media.py pipeline body
    python tools/media.py pipeline smooth
    python tools/media.py pipeline edit ID --text "TEXT"

WIP under data/pipeline/wip stays off Git. Export under data/pipeline/export is the game contract.
Before a local model call, ask Comfy what weight is loaded. Stop a loaded weight only when this call needs a different file, and leave it loaded when the call ends. Review queues the saved review layout and writes pass/fail JSON under data/pipeline/wip/review.
`tune` repeats that review and edits the current still on the local Comfy until the checklist passes or --turns is hit. Picture 1 is that still. The prompt is only the correction.
A source still (`--ref`) also has to match on the OpenCV band, tighter than the 0.85 grade flags, and a sentence that already missed is not sent again.
At the limit it writes report.md with each in-between image. A fail is not a handoff.
`mesh` reads a coarse glb. An empty height band fails. A pass only means shape may run.
`proportion ID` measures a still or a glb against the measures that subject lists. A missing list fails. A vision pass does not override it.
`body ID --mesh` builds a mesh. The default is Hunyuan3D 2.1 from the front plate. `hunyuan-mv`, `hunyuan-mv-turbo`, and `pixal` queue that four-view layout once. The 32-grid path is not used. A connected mesh that misses the subject's measures is not kept. `rig` probes the rigger and does not launch it. `i2v` writes a seed and a prompt and does not make the clip.
`smooth ID` tunes four T-pose stills from that subject's shape. The female front and left stills use the locked bible cell. The back and the right put that cell first and the partner still second, Picture 1 is the view to draw. A later picture matches the body and does not set the camera. The back prompt hides the chest, because a visible chest turns that view into a front. Each reference is keyed off magenta onto black. It then builds the body from the front if they pass. Idle is a later animation.
`edit ID --text` draws that change on one whole-body T-pose still, then the chosen refiner builds a new glb from that still and a copy of the kept mesh. `--refiner hi3d` is the default. `--refiner direct3d` is Direct3D-V3 stage 1536. The source file stays. A failed mesh is not a handoff.
`still ID --step STEP` generates from that step's recipe. `variant`, `icon`, `pixel`, `sheet`, and `compare` finish a plate without a new model. `compare` traces the keyed pixel edge on the overlay only: source frame #FF0000, render #00FF00, and #FFFF00 where both edges land. The side-by-side is unmarked. `grade ID --ref SPRITE --render CLAY` measures the keyed alpha with OpenCV: shoulders, head against those shoulders, thighs, the gap between the legs, and a side lean toward the nose. A miss is a report. It does not write a mesh and it does not call a vision model. `reference` copies a local picture and queues `review.json` for the description. `overlay` restacks a character's piece sheets and paints four facing marks for anything else. `tile` paints a seamless tile. `wang` packs a sheet and a preview, and a Godot TileSet when the layout asks. `keyframes` and `frames` write pixel frames. MotionBricks is not called. `sound` writes a placeholder wav and does not call Stable Audio. `preview` writes a contact sheet and does not launch Godot. `--dry-run` writes a plate and does not call Comfy.
`digits ID` adds the thumb, fingers, and toe lobes that subject lists onto its T-pose body mesh. It does not rebuild the body. A missing digits spec fails.
A fit failure retries one smaller octree. A fragmented mesh stops. The limit writes a progress report. A fail is not a handoff.
"""
from __future__ import annotations

import contextvars
import json
import os
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))  # tools/lib
import boot  # noqa: E402,F401

import agent_log
from media.pipeline import animate, body, comfy_run, digits, dress, edit, factory, flows, grade, layers, layouts, mesh_check, plates, proportion, resident, rig, smooth, stage, still_models, store, tune, turnaround, vision_review

_PROMPTS = Path("data/pipeline/prompts/defaults.json")


def _fingerprint(root: Path) -> list[tuple[str, int, int]]:
    base = store.pipeline_root(root)
    if not base.is_dir():
        return []
    rows = []
    for path in sorted(base.rglob("*")):
        if path.is_file():
            stat = path.stat()
            rows.append((path.relative_to(base).as_posix(), stat.st_size, stat.st_mtime_ns))
    return rows


_CLI_HELD: contextvars.ContextVar[str] = contextvars.ContextVar("wdb_pipeline_cli_lock", default="")
_ADJUST = ("prompt", "negative", "seed", "strength", "steps", "width", "height")


def _machine(**kv: object) -> dict:
    """Full documents belong on --json only. The text RESULT line stays a short row of scalars."""
    if agent_log._REAL_STDOUT is None:
        return {}
    return kv


def _emit(status: str, summary: str | None = None, **kv: object) -> int:
    if agent_log._REAL_STDOUT is not None:
        for key, value in (("stills", []), ("glbs", []), ("clips", []), ("sounds", []), ("review", None), ("step", None)):
            kv.setdefault(key, value)
    return agent_log.emit_result(status, summary, **kv)


def _echo_adjust(args: object) -> None:
    parts = []
    for name in _ADJUST:
        value = getattr(args, name, None)
        if value in (None, ""):
            continue
        text = str(value).replace(" ", "_") if name in ("prompt", "negative") else str(value)
        parts.append(f"{name}={text}")
    if parts:
        print("adjusted " + " ".join(parts), flush=True)


class _model:
    """Hold the shared model slot for the outermost CLI command. A studio job sets WDB_PIPELINE_LOCK_HELD and already holds it."""

    def __init__(self, root: Path, cmd: str, subject_id: str | None, family: str | None = None) -> None:
        self.root = root
        self.holder = ""
        if os.environ.get("WDB_PIPELINE_LOCK_HELD") == "1" or _CLI_HELD.get():
            return
        family = store.MODEL_FAMILY.get(cmd) if family is None else family
        if not family:
            return
        self.holder = f"cli:{cmd}:{subject_id or 'run'}"
        store.acquire_lock(root, family, self.holder)
        _CLI_HELD.set(self.holder)

    def __enter__(self) -> str:
        return self.holder

    def __exit__(self, *exc: object) -> bool:
        if not self.holder:
            return False
        store.release_lock(self.root, self.holder)
        if _CLI_HELD.get() == self.holder:
            _CLI_HELD.set("")
        return False


def _print_subject(doc: dict) -> None:
    for line in layers.summary_lines(doc):
        print(line)
    print(json.dumps(doc, indent=2))


def _status(root: Path) -> int:
    wip = store.list_subjects(root)
    export_path = store.export_dir(root) / "index.json"
    exported = 0
    if export_path.is_file():
        exported = len(json.loads(export_path.read_text(encoding="utf-8")).get("subjects") or [])
    prompts = root / _PROMPTS
    print(f"schema {store.SCHEMA}")
    print(f"export {store.EXPORT_SCHEMA}")
    print(f"wip {len(wip)}")
    print(f"exported {exported}")
    print(f"prompts {'yes' if prompts.is_file() else 'missing'} { _PROMPTS.as_posix()}")
    return _emit(
        "INFO", wip=len(wip), exported=exported,
        **_machine(schema=store.SCHEMA, export=store.EXPORT_SCHEMA, prompts=prompts.is_file()),
    )


def _list(root: Path) -> int:
    rows = store.list_subjects(root)
    for row in rows:
        print(f"{row['id']} {row['type']} {row['name']}")
    return _emit("INFO", subjects=len(rows), **_machine(items=rows))


def _show(root: Path, subject_id: str) -> int:
    doc = store.load_subject(root, subject_id)
    _print_subject(doc)
    return _emit("INFO", id=subject_id, **_machine(subject=doc))


def _prompts(root: Path) -> int:
    path = root / _PROMPTS
    doc = json.loads(path.read_text(encoding="utf-8"))
    steps = doc.get("steps") or {}
    print(f"global {len(doc.get('global') or '')} chars")
    print(f"types {len(doc.get('types') or {})}")
    print(f"steps {len(steps)}")
    return _emit("INFO", steps=len(steps))


def _check(real: Path) -> int:
    before = _fingerprint(real)
    with tempfile.TemporaryDirectory(prefix="wdb-pipeline-") as tmp:
        repo = Path(tmp)
        (repo / "assets" / "sprites" / "player" / "hero").mkdir(parents=True)
        (repo / "assets" / "sprites" / "npcs").mkdir(parents=True)
        data = repo / "scripts" / "data"
        data.mkdir(parents=True)
        (data / "talk_lines.gd").write_text(
            'const LINES: Dictionary = {\n\t"vendor": [\n\t],\n}\nconst ONCE: Dictionary = {\n\t"receptionist": "x",\n}\n',
            encoding="utf-8",
        )
        (data / "catalog.gd").write_text(
            'const ARTS: Array = [\n\t{"id": "cinder_ember", "set": "cinder"},\n]\n',
            encoding="utf-8",
        )
        hero = store.create_subject(repo, "character", "Hero")
        vendor = store.create_subject(repo, "npc", "Vendor")
        store.mark_hard(repo, hero["id"], "front")
        blocked = False
        try:
            store.export_subject(repo, hero["id"])
        except ValueError as exc:
            blocked = "hard-dirty" in str(exc)
        if not blocked:
            print("error: hard-dirty export was allowed")
            return _emit("FAIL", summary="hard-dirty export was allowed")
        linked = store.link_subjects(repo, hero["id"], "talks", vendor["id"])
        if not any(link["id"] == vendor["id"] for link in linked["links"]):
            print("error: link was not stored")
            return _emit("FAIL", summary="link was not stored")
        copied = store.create_subject(repo, "character", "Hero Two", template=hero["id"])
        if copied["template_of"] != hero["id"] or copied["dirty"]["hard"]:
            print("error: template copy kept the lock or lost its source")
            return _emit("FAIL", summary="template copy")
        exported = store.export_subject(repo, vendor["id"])
        if exported["schema"] != store.EXPORT_SCHEMA or exported["canvas"] != store.CANVAS:
            print("error: export contract")
            return _emit("FAIL", summary="export contract")
        store.validate(store.load_subject(repo, hero["id"]))
        cov = store.coverage(repo)
        missing = {slot["id"] for slot in cov["missing"]}
        if cov["schema"] != "wdb.pipeline.coverage/1" or cov["slots"] != 4 or missing != {"hero", "receptionist", "cinder_ember"}:
            print(f"error: coverage slots={cov['slots']} missing={sorted(missing)}")
            return _emit("FAIL", summary="coverage")
        boss = store.create_subject(repo, "boss", "Gate")
        if boss["draw_scale"] != 4:
            print("error: boss draw_scale")
            return _emit("FAIL", summary="draw_scale")
        problems = (
            vision_review.selftest()
            + tune.selftest()
            + plates.selftest()
            + mesh_check.selftest()
            + body.selftest()
            + smooth.selftest()
            + still_models.selftest()
            + proportion.selftest()
            + digits.selftest()
            + dress.selftest()
            + edit.selftest()
            + turnaround.selftest()
            + grade.selftest()
            + stage.selftest()
            + animate.selftest()
            + layers.selftest()
            + rig.selftest()
            + flows.selftest()
            + comfy_run.selftest()
            + layouts.selftest()
            + resident.selftest()
        )
        hero_doc = store.load_subject(repo, hero["id"])
        hero_doc["sections"]["body"]["data"] = {
            "label": "hero",
            "shape": "A broad chest.",
            "measures": [{"id": "aspect", "view": "any", "max": 1.5}],
        }
        store.save_subject(repo, hero_doc)
        recorded = store.asset_record(store.load_subject(repo, hero["id"]))
        if recorded["measures"][0]["id"] != "aspect":
            print("error: asset record dropped its measures")
            return _emit("FAIL", summary="asset record")
        blank = store.create_subject(repo, "enemy", "Blank")
        try:
            store.asset_record(blank)
            print("error: a subject with no measures was accepted")
            return _emit("FAIL", summary="missing measures")
        except ValueError:
            pass
        doc = vision_review.load_checks(real)
        library = doc.get("fix_library") or {}
        for role, spec in doc["roles"].items():
            vision_review.role_spec(doc, role)
            for row in spec["checks"]:
                if row["id"] not in library:
                    problems.append(f"{role} check {row['id']} has no fix")
        optional = doc.get("optional") or {}
        if not isinstance(optional, dict):
            problems.append("optional checks must be an object")
        else:
            for role, rows in optional.items():
                if role not in doc["roles"]:
                    problems.append(f"optional role {role} is unknown")
                if not isinstance(rows, list):
                    problems.append(f"optional {role} checks must be a list")
                    continue
                for row in rows:
                    cid = row.get("id") if isinstance(row, dict) else None
                    if cid not in library:
                        problems.append(f"{role} optional check {cid} has no fix")
        if problems:
            print("error: vision review " + "; ".join(problems))
            return _emit("FAIL", summary="vision review")
        foe = store.load_subject(repo, blank["id"])
        foe["sections"]["stats"]["data"] = {"hp": 4, "label": "pack", "tags": ["a"], "block": {"a": 1}}
        foe["sections"]["behavior"]["data"] = {
            "sounds": [{"cue": "hit", "describe": "thud"}],
            "rules": [{"when": "always", "use": "a"}],
        }
        foe["sections"]["description"]["data"] = {"sounds": "nope", "rules": "nope"}
        foe["sections"]["animation"]["data"] = {"frames": {"idle": {"count": 8}}, "sheets": ["idle.png"]}
        store.save_subject(repo, foe, propagate=False)
        packed = store.export_subject(repo, blank["id"])
        if packed["stats"].get("hp") != 4 or "tags" in packed["stats"] or "block" in packed["stats"]:
            print(f"error: stats contract {packed['stats']}")
            return _emit("FAIL", summary="stats contract")
        if packed["audio"] != [{"cue": "hit", "describe": "thud", "section": "behavior"}]:
            print(f"error: audio contract {packed['audio']}")
            return _emit("FAIL", summary="audio contract")
        if packed["rules"] != [{"when": "always", "use": "a"}] or packed["dialog"] != []:
            print("error: rules or dialog contract")
            return _emit("FAIL", summary="rules contract")
        if packed["frames"] != {"idle": {"count": 8}} or packed["sheets"] != ["idle.png"]:
            print("error: frames contract")
            return _emit("FAIL", summary="frames contract")
        talk = store.load_subject(repo, vendor["id"])
        talk["sections"]["dialog"]["data"] = {"lines": ["hello"], "nope": "x"}
        store.save_subject(repo, talk, propagate=False)
        if store.export_subject(repo, vendor["id"])["dialog"] != ["hello"]:
            print("error: dialog contract")
            return _emit("FAIL", summary="dialog contract")
        gear = store.create_subject(repo, "equipment", "Hat")
        hat = store.load_subject(repo, gear["id"])
        hat["sections"]["offsets"]["data"] = {"offsets": [{"slot": "head", "x": 1}], "paperdoll": "nope"}
        store.save_subject(repo, hat, propagate=False)
        if store.export_subject(repo, gear["id"])["paperdoll"] != [{"slot": "head", "x": 1}]:
            print("error: paperdoll contract")
            return _emit("FAIL", summary="paperdoll contract")
        store.mark_hard(repo, blank["id"], "front")
        still_blocked = False
        try:
            store.export_subject(repo, blank["id"])
        except ValueError as exc:
            still_blocked = "hard-dirty" in str(exc)
        if not still_blocked:
            print("error: bypass was not required")
            return _emit("FAIL", summary="bypass required")
        sent = store.export_subject(repo, blank["id"], bypass_hard=True)
        if sent.get("bypassed") != ["front"] or "front" not in store.load_subject(repo, blank["id"])["dirty"]["hard"]:
            print("error: bypass did not keep the hard flag")
            return _emit("FAIL", summary="bypass")
        if store.clear_flag(repo, blank["id"], kind="hard", reason="front")["dirty"]["hard"]:
            print("error: hard flag stayed")
            return _emit("FAIL", summary="clear hard")
        store.clear_flag(repo, vendor["id"], kind="soft", all_soft=True)
        if store.load_subject(repo, vendor["id"])["dirty"]["soft"]:
            print("error: soft flags stayed")
            return _emit("FAIL", summary="clear soft")
        store.acquire_lock(repo, "hunyuan", "cli:body:pack")
        try:
            store.acquire_lock(repo, "qwen", "cli:smooth:pack")
            print("error: a second model family took the lock")
            return _emit("FAIL", summary="model lock")
        except ValueError:
            pass
        store.release_lock(repo, "cli:body:pack")
        if store.read_lock(repo) is not None:
            print("error: model lock stayed")
            return _emit("FAIL", summary="model lock release")
        from media.studio.backend import ApiError, Backend
        try:
            Backend(repo).set_step(blank["id"], "export", {"action": "finish"})
            print("error: export step finish was allowed")
            return _emit("FAIL", summary="export step")
        except ApiError as exc:
            if exc.status != 400:
                print(f"error: export step finish status {exc.status}")
                return _emit("FAIL", summary="export step")
        if Backend(repo).reviews(store.load_subject(repo, blank["id"])):
            print("error: blank subject listed a review")
            return _emit("FAIL", summary="review-latest")
        store.request_cancel(repo, "job-1")
        comfy_run.stop_comfyui("http://127.0.0.1:9")
        made = factory.selftest()
        if made:
            print("error: factory " + "; ".join(made))
            return _emit("FAIL", summary="factory")
    after = _fingerprint(real)
    if before != after:
        print("error: check wrote the real pipeline store")
        return _emit("FAIL", summary="real store changed")
    print("check passed on a temp store")
    return _emit("PASS", summary="temp store")


def _new(root: Path, args: object, dry: bool) -> int:
    if dry:
        subject_id = args.id or store.slug(args.name)
        print(f"would create {args.type} {subject_id} {args.name}")
        return _emit("INFO", summary="dry-run", id=subject_id)
    doc = store.create_subject(root, args.type, args.name, args.id, args.template)
    print(f"created {doc['type']} {doc['id']}")
    return _emit("PASS", summary="created", id=doc["id"], type=doc["type"])


def _link(root: Path, args: object, dry: bool) -> int:
    if dry:
        print(f"would link {args.id} {args.rel} -> {args.to}")
        return _emit("INFO", summary="dry-run", id=args.id)
    doc = store.link_subjects(root, args.id, args.rel, args.to)
    print(f"linked {doc['id']} {args.rel} {args.to}")
    return _emit("PASS", summary="linked", id=doc["id"])


def _mark(root: Path, args: object, dry: bool) -> int:
    if dry:
        print(f"would mark {args.id} hard {args.reason}")
        return _emit("INFO", summary="dry-run", id=args.id)
    doc = store.mark_hard(root, args.id, args.reason)
    print(f"hard {doc['id']} {args.reason}")
    return _emit("PASS", summary="marked", id=doc["id"])


def _export(root: Path, args: object, dry: bool) -> int:
    areas = agent_log.split_list(args.area) or None
    if dry:
        print(f"would export {args.id} areas={areas or 'all'}")
        return _emit("INFO", summary="dry-run", id=args.id)
    doc = store.export_subject(root, args.id, areas, bypass_hard=bool(args.bypass_hard))
    path = store.export_dir(root) / doc["type"] / f"{doc['id']}.json"
    bypassed = doc.get("bypassed") or []
    print(f"exported {doc['type']} {doc['id']} areas={len(doc['areas'])}")
    if bypassed:
        print("bypassed " + ", ".join(bypassed))
    return _emit(
        "PASS", summary="exported", id=doc["id"],
        **_machine(path=path.as_posix(), sections=doc["areas"], bypassed=bypassed),
    )


def _coverage(root: Path, dry: bool) -> int:
    if dry:
        print("would scan live sprite slots and write data/pipeline/wip/coverage.json")
        return _emit("INFO", summary="dry-run")
    doc = store.coverage(root)
    print(f"slots {doc['slots']} open {doc['open']}")
    for slot in doc["missing"][:12]:
        print(f"open {slot['type']} {slot['id']}")
    extra = len(doc["missing"]) - 12
    if extra > 0:
        print(f"... {extra} more open slots")
    return _emit("INFO", slots=doc["slots"], open=doc["open"], **_machine(coverage=doc))


def _record(root: Path, args: object) -> dict:
    """Load the subject's measure record. A missing id or a missing list is an error."""
    subject_id = getattr(args, "id", None)
    if not subject_id:
        agent_log.fail("id is required")
    doc = store.load_subject(root, subject_id)
    record = dict(store.asset_record(doc))
    record["id"] = doc["id"]
    return record


def _load_workflow(root: Path, raw: str | None) -> dict | None:
    """Load a still workflow. None when the caller did not pass one."""
    if not raw:
        return None
    src = Path(raw)
    if not src.is_file():
        src = root / raw
    if not src.is_file():
        agent_log.fail(f"no workflow {raw}")
    return json.loads(src.read_text(encoding="utf-8"))


def _extras(root: Path, args: object) -> list[str]:
    """Optional vision checks from the subject. No id means no extra checks, and not the female list."""
    subject_id = getattr(args, "id", None)
    if not subject_id:
        return []
    record = store.asset_record(store.load_subject(root, subject_id))
    checks = record.get("checks") or []
    if not isinstance(checks, list) or any(not isinstance(item, str) or not item for item in checks):
        raise ValueError(f"{subject_id} checks must be a list of ids")
    return list(checks)


def _review(root: Path, args: object, dry: bool) -> int:
    _echo_adjust(args)
    with _model(root, "review", getattr(args, "id", None)):
        return _review_run(root, args, dry)


def _review_filter(root: Path, args: object, *, dry: bool) -> dict | None:
    """Flags replace the saved filter. No flags reuse the subject's saved filter."""
    op = getattr(args, "filter", None)
    names = ("filter_low", "filter_high", "line_threshold", "min_length")
    extras = any(getattr(args, name, None) is not None for name in names)
    if op is None and extras:
        raise ValueError("filter parameters need --filter edge or --filter line")
    subject_id = getattr(args, "id", None)
    if op == "none":
        if subject_id and not dry:
            doc = store.load_subject(root, subject_id)
            vision_review.write_filter(doc, None)
            store.save_subject(root, doc, propagate=False)
        return None
    if op:
        setup = vision_review.normalize_filter({
            "op": op,
            "low": args.filter_low if args.filter_low is not None else 50,
            "high": args.filter_high if args.filter_high is not None else 150,
            "threshold": args.line_threshold if args.line_threshold is not None else 20,
            "min_length": args.min_length if args.min_length is not None else 10,
        })
        if subject_id and not dry:
            doc = store.load_subject(root, subject_id)
            vision_review.write_filter(doc, setup)
            store.save_subject(root, doc, propagate=False)
        return setup
    if subject_id:
        return vision_review.filter_from_subject(store.load_subject(root, subject_id))
    return None


def _review_run(root: Path, args: object, dry: bool) -> int:
    jobs = _review_jobs(root, args)
    extra = _extras(root, args)
    workflow = _load_workflow(root, getattr(args, "workflow", None))
    sent, banned = vision_review.prompts_from(workflow) if workflow is not None else ("", "")
    if dry:
        for image, role in jobs:
            print(f"would review {image} as {role}")
        if sent or banned:
            count = len(vision_review.clauses_from(sent, banned))
            print(f"would check {count} prompt clauses in batches of {vision_review.BATCH}")
        return _emit("INFO", summary="dry-run", images=len(jobs))
    out_dir = root / "data" / "pipeline" / "wip" / "review"
    out_dir.mkdir(parents=True, exist_ok=True)
    setup = _review_filter(root, args, dry=dry)
    failed = 0
    for image, role in jobs:
        doc = vision_review.review_image(
            root, image, role, extra=extra or None, prompt=sent, negative=banned, setup=setup,
        )
        dest = out_dir / f"{image.stem}-{role}.json"
        dest.write_text(json.dumps(doc, indent=2) + "\n", encoding="utf-8")
        print(f"{image.name} {role} {doc['verdict'].upper()}")
        for row in doc["checks"]:
            mark = "PASS" if row["pass"] else "FAIL"
            reason = f" {row['reason']}" if row["reason"] else ""
            print(f"  {row['id']} {mark}{reason}")
        if doc["verdict"] != "pass":
            failed += 1
    status = "FAIL" if failed else "PASS"
    return _emit(status, summary=f"{failed} failed of {len(jobs)}", failed=failed, images=len(jobs))


def _review_jobs(root: Path, args: object) -> list[tuple[Path, str]]:
    if args.cycle:
        path = Path(args.cycle)
        if not path.is_file():
            path = root / args.cycle
        if not path.is_file():
            agent_log.fail(f"no cycle file {args.cycle}")
        doc = json.loads(path.read_text(encoding="utf-8"))
        rows = doc.get("images") if isinstance(doc, dict) else None
        if not isinstance(rows, list) or not rows:
            agent_log.fail("cycle file needs an images list")
        jobs = []
        for row in rows:
            if not isinstance(row, dict) or not row.get("image") or not row.get("role"):
                agent_log.fail("each cycle image needs image and role")
            image = Path(row["image"])
            if not image.is_file():
                image = root / row["image"]
            jobs.append((image, row["role"]))
        return jobs
    images = args.image or []
    if not images:
        agent_log.fail("--image or --cycle is required")
    role = _need(args.role, "--role")
    jobs = []
    for raw in images:
        image = Path(raw)
        if not image.is_file():
            image = root / raw
        jobs.append((image, role))
    return jobs


def _correct(root: Path, args: object, dry: bool) -> int:
    _echo_adjust(args)
    with _model(root, "correct", getattr(args, "id", None)):
        return _correct_run(root, args, dry)


def _correct_run(root: Path, args: object, dry: bool) -> int:
    role = _need(args.role, "--role")
    extra = _extras(root, args)
    doc = vision_review.load_checks(root)
    spec = vision_review.spec_for(doc, role, extra or None)
    if args.review_from:
        path = Path(args.review_from)
        if not path.is_file():
            path = root / args.review_from
        review = json.loads(path.read_text(encoding="utf-8"))
        if review.get("role") not in (None, role):
            agent_log.fail(f"review role is {review.get('role')}, not {role}")
    else:
        image = _need((args.image or [None])[0], "--image")
        image_path = Path(image)
        if not image_path.is_file():
            image_path = root / image
        if dry:
            print(f"would review {image_path} as {role} and correct")
            return _emit("INFO", summary="dry-run")
        sent_doc = _load_workflow(root, args.workflow)
        sent, banned = vision_review.prompts_from(sent_doc) if sent_doc is not None else ("", "")
        review = vision_review.review_image(
            root, image_path, role, extra=extra or None, prompt=sent, negative=banned,
            setup=_review_filter(root, args, dry=False),
        )
    failed = review.get("failed")
    if not isinstance(failed, list):
        agent_log.fail("review has no failed list")
    plan = vision_review.correction_plan(doc, spec, failed, clauses=review.get("clauses"))
    print(f"{role} {plan['action'].upper()} failed={','.join(failed) or 'none'}")
    if plan["action"] in ("pass", "hold", "rebuild"):
        if plan["action"] == "hold":
            print("no automatic fix for " + ", ".join(plan.get("unfixed", [])))
        if plan["action"] == "rebuild":
            print("rebuild the mesh from a checklist-passing still. Do not present this render.")
        status = "PASS" if plan["action"] == "pass" else "FAIL"
        return _emit(status, summary=plan["action"], action=plan["action"])
    workflow_path = _need(args.workflow, "--workflow")
    src = Path(workflow_path)
    if not src.is_file():
        src = root / workflow_path
    workflow = json.loads(src.read_text(encoding="utf-8"))
    if dry:
        print(f"would patch {src}")
        return _emit("INFO", summary="dry-run")
    patched = vision_review.patch_workflow(workflow, plan["adds"], plan["negatives"])
    dest = Path(args.out) if args.out else src.with_name(src.stem + "-retry.json")
    if not dest.is_absolute():
        dest = root / dest
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(json.dumps(patched, indent=2) + "\n", encoding="utf-8")
    print(f"patched {dest}")
    return _emit("FAIL", summary="prompt retry", action="prompt", out=str(dest))


def _tune(root: Path, args: object, dry: bool) -> int:
    _echo_adjust(args)
    with _model(root, "tune", getattr(args, "id", None)):
        return _tune_run(root, args, dry)


def _tune_run(root: Path, args: object, dry: bool) -> int:
    image = _need((args.image or [None])[0], "--image")
    step = getattr(args, "step", None)
    recipe = None
    if args.id and step:
        try:
            recipe = factory.load_recipe(root, store.load_subject(root, args.id)["type"], step)
        except ValueError:
            recipe = None
    role = _need(args.role or (recipe or {}).get("role"), "--role")
    workflow_path = args.workflow
    if not workflow_path and recipe is None:
        _need(None, "--workflow")
    turns = args.turns if args.turns is not None else tune.DEFAULT_TURNS
    if turns < 1:
        agent_log.fail("--turns must be at least 1")
    image_path = Path(image)
    if not image_path.is_file():
        image_path = root / image
    src = None
    if workflow_path:
        src = Path(workflow_path)
        if not src.is_file():
            src = root / workflow_path
    if dry:
        origin = workflow_path or f"recipe {step}"
        print(f"would tune {image_path} as {role} for {turns} turns from {origin}")
        if getattr(args, "ref", None):
            print(f"would match {args.ref} inside {grade.MATCH_MIN} to {grade.MATCH_MAX}")
        if src is not None and src.is_file():
            sent, banned = vision_review.prompts_from(json.loads(src.read_text(encoding="utf-8")))
            count = len(vision_review.clauses_from(sent, banned))
            print(f"would check {count} prompt clauses in batches of {vision_review.BATCH}")
        return _emit("INFO", summary="dry-run", turns=turns, step=step)
    if workflow_path:
        if src is None or not src.is_file():
            agent_log.fail(f"no workflow {workflow_path}")
        workflow = json.loads(src.read_text(encoding="utf-8"))
    else:
        doc = store.load_subject(root, _need(args.id, "id"))
        reference = None
        if args.id == "female" and isinstance(recipe, dict) and recipe.get("prompt_from") == "tpose":
            gen = root / "data" / "pipeline" / "wip" / "gen"
            cell = gen / "female-bible-front.png"
            smooth.bible_cell(root, "front", cell)
            reference = _keyed_upload(
                args.server or comfy_run.SERVER, cell, gen / "female-bible-front-keyed.png",
            )
        workflow = factory.graph_for(
            root, doc, recipe, step=step or "body",
            seed=args.seed if args.seed is not None else 21,
            prompt=args.prompt, negative=args.negative, steps=args.steps,
            reference=reference,
        )
    extra = _extras(root, args)
    forced = proportion.still_view(role)
    gates = proportion.gates_for(_record(root, args)) if forced is not None else None
    holder = {"workflow": workflow}
    first = None
    if args.review_from:
        path = Path(args.review_from)
        if not path.is_file():
            path = root / args.review_from
        first = json.loads(path.read_text(encoding="utf-8"))
        if first.get("role") not in (None, role):
            agent_log.fail(f"review role is {first.get('role')}, not {role}")
    dest = root / "data" / "pipeline" / "wip" / "review" / f"{image_path.stem}-tune"
    server = args.server or comfy_run.SERVER

    def review(path: Path) -> dict:
        print(f"review {path.name}", flush=True)
        measured = None
        if gates is not None:
            measured = proportion.with_reference(
                root, args.id, proportion.measure_image(path, gates, view=forced), gates["deltas"],
                gates=gates,
            )
            if forced == "front" and list(measured.get("failed") or []) == ["no_ears"]:
                from PIL import Image

                with Image.open(path) as plate:
                    clipped, removed = proportion.clip_ear_lobes(plate)
                if removed:
                    clipped.convert("RGB").save(path)
                    measured = proportion.with_reference(
                        root, args.id, proportion.measure_image(path, gates, view=forced), gates["deltas"],
                        gates=gates,
                    )
                    print(f"clipped ear lobes {removed}px", flush=True)
            print(
                f"proportion {measured['reason']}",
                flush=True,
            )
            early = proportion.proportion_review(measured)
            if early is not None:
                print("proportion miss. Skip the vision pass.", flush=True)
                return early
        sent, banned = vision_review.prompts_from(holder["workflow"])
        doc = vision_review.review_image(
            root, path, role, extra=extra or None, prompt=sent, negative=banned,
            setup=_review_filter(root, args, dry=False),
        )
        if gates is not None:
            doc = proportion.merge_review(doc, measured)
        return doc

    def publish(path: Path) -> str:
        return comfy_run.upload_image(server, path)

    def generate(patched: dict, turn: int, target: Path) -> Path:
        family = comfy_run.weights_of(patched)
        print(f"comfy_loaded {resident.comfy_loaded(server)}", flush=True)
        print(f"graph_unet {family}", flush=True)
        print(f"edit turn {turn}", flush=True)
        holder["workflow"] = patched
        return comfy_run.run(server, patched, target)

    source = None
    raw_ref = getattr(args, "ref", None)
    if raw_ref:
        source = Path(raw_ref)
        if not source.is_file():
            source = root / raw_ref
        if not source.is_file():
            agent_log.fail(f"no source still {raw_ref}")
    facing = getattr(args, "match_facing", None)
    if source is not None and not facing:
        facing = grade.facing_of(source.name)
    try:
        report = tune.run_tune(
            root, image_path, role, workflow, dest, review, generate,
            turns=turns, first_review=first, source=source, facing=facing,
            gates=gates, measure_view=forced, publish=publish,
        )
    except ValueError as exc:
        agent_log.fail(str(exc))
    print(f"{role} {report['status'].upper()} turns={report['turns']}/{report['limit']}")
    if report.get("source_skip"):
        print("source plate misses " + ", ".join(report["source_skip"]) + ". Those axes were not copied.")
    for step in report["steps"]:
        failed = ",".join(step["failed"]) or "none"
        print(f"  turn {step['turn']} {step['verdict'].upper()} failed={failed} action={step['action']}")
    report_path = dest / "report.md"
    if report["status"] == "pass":
        print(f"passed {dest / report['image']}")
        return _emit("PASS", summary="tune passed", role=role, turns=report["turns"], image=str(dest / report["image"]))
    print(f"progress report {report_path}")
    return _emit("FAIL", summary=report["status"], role=role, turns=report["turns"], report=str(report_path))


def _frame(root: Path, args: object, dry: bool) -> int:
    image = _need((args.image or [None])[0], "--image")
    out = _need(args.out, "--out")
    src = Path(image)
    if not src.is_file():
        src = root / image
    dest = Path(out)
    if not dest.is_absolute():
        dest = root / dest
    if dry:
        print(f"would frame {src} -> {dest}")
        return _emit("INFO", summary="dry-run")
    info = plates.frame_file(src, dest)
    print(f"framed {dest} height={info['height']} canvas={info['canvas']}")
    return _emit("PASS", summary="framed", height=info["height"], out=str(dest))


def _mesh(root: Path, args: object, dry: bool) -> int:
    raw = _need(args.glb, "--glb")
    path = Path(raw)
    if not path.is_file():
        path = root / raw
    if dry:
        print(f"would measure {path}")
        return _emit("INFO", summary="dry-run")
    report = mesh_check.check_glb(path)
    print(
        f"verts={report['verts']} span={report['span']} "
        f"empty={report['empty'] or 'none'} bands={report['bands']}"
    )
    if report["ok"]:
        print("mesh is one piece. This is not a look approval.")
        return _emit("PASS", summary="connected", verts=report["verts"], span=report["span"])
    print(f"coarse mesh failed: {report['reason']}. Do not present it.")
    return _emit("FAIL", summary=report["reason"], verts=report["verts"], span=report["span"])


def _proportion(root: Path, args: object, dry: bool) -> int:
    """Print the measures this subject listed. Exit fail when the still or the mesh misses them."""
    record = _record(root, args)
    gates = proportion.gates_for(record)
    image = (args.image or [None])[0]
    if not image and not args.glb:
        agent_log.fail("proportion needs --image or --glb")
    if dry:
        target = image or args.glb
        print(f"would measure {target} for {args.id}")
        return _emit("INFO", summary="dry-run")
    if args.glb:
        path = Path(args.glb)
        if not path.is_file():
            path = root / args.glb
        sized = proportion.check_glb(path, gates)
        print(sized["reason"])
        if sized["ok"]:
            return _emit("PASS", summary="in band", glb=str(path))
        print("proportion failed. Do not present it.")
        return _emit("FAIL", summary=sized["reason"], glb=str(path))
    path = Path(image)
    if not path.is_file():
        path = root / image
    forced = proportion.still_view(args.role) if args.role else None
    measured = proportion.measure_image(path, gates, view=forced)
    print(f"head={measured['head_ratio']} thigh={measured['thigh_ratio']} calf={measured['calf_ratio']} {measured['reason']}")
    if measured["ok"]:
        return _emit("PASS", summary="in band", image=str(path))
    print("proportion failed. Do not present it.")
    return _emit("FAIL", summary=measured["reason"], image=str(path))


def _digits(root: Path, args: object, dry: bool) -> int:
    """Add the subject's digits to its kept body mesh. The source glb stays."""
    record = _record(root, args)
    spec = digits.require_spec(record.get("digits"))
    src = root / "data" / "pipeline" / "wip" / "gen" / f"{args.id}-hunyuan-body.glb"
    if args.glb:
        src = Path(args.glb)
        if not src.is_file():
            src = root / args.glb
    if not src.is_file():
        agent_log.fail(f"{args.id} has no body mesh")
    dest = root / "data" / "pipeline" / "wip" / "gen" / f"{args.id}-hunyuan-body-digits.glb"
    if dry:
        print(f"would add digits to {src.name} -> {dest.name} fingers={spec['fingers']} toes={spec['toes']}")
        return _emit("INFO", summary="dry-run", id=args.id)
    points, faces = mesh_check.load_primitive(src)
    new_points, new_faces, report = digits.apply(points, faces, spec)
    digits.write_glb(dest, new_points, new_faces)
    mesh = mesh_check.check_glb(dest)
    gates = proportion.gates_for(record)
    measured = proportion.check_glb(dest, gates)
    print(
        f"hands {report['hands']} feet {report['feet']} verts {report['verts']} "
        f"mesh {mesh['reason'] or 'ok'} proportion {measured['reason']}"
    )
    if not mesh["ok"] or not measured["ok"]:
        print("digits failed the body gates. Do not present the mesh.")
        return _emit("FAIL", summary="digits missed the body gates", id=args.id)
    return _emit("PASS", summary="digits added", id=args.id, glb=str(dest))


def _plate_file(root: Path, raw: object) -> Path | None:
    if not raw:
        return None
    path = Path(str(raw))
    if not path.is_file():
        path = root / str(raw)
    return path if path.is_file() else None


def _approved_front(root: Path, subject_id: str) -> str | None:
    """An approved front still on this subject. Empty when none is tagged front."""
    from media.studio.backend import Backend

    doc = store.load_subject(root, subject_id)
    for row in Backend(root).stills(doc):
        if row.get("kind") == "still" and row.get("state") == "approved" and row.get("view") == "front":
            return str(row.get("path") or "")
    return None


def _body_views(root: Path, args: object, spec: dict) -> dict[str, Path]:
    """Pictures this mesh layout needs. A one-front layout ignores the other plates."""
    record = _record(root, args)
    plates_map = record.get("plates") if isinstance(record.get("plates"), dict) else {}
    views: dict[str, Path] = {}
    for slot in spec["views"]:
        raw = getattr(args, slot, None) or plates_map.get(slot)
        if not raw and slot == "front" and spec["views"] == ("front",):
            raw = _approved_front(root, args.id)
        path = _plate_file(root, raw)
        if path is None:
            agent_log.fail(f"{args.id} has no {slot} plate")
        views[slot] = path
    return views


def _body(root: Path, args: object, dry: bool) -> int:
    _echo_adjust(args)
    try:
        spec = layouts.mesh_spec(getattr(args, "mesh", None))
    except ValueError as exc:
        agent_log.fail(str(exc))
    views = _body_views(root, args, spec)
    named = ", ".join(f"{slot}={path.name}" for slot, path in views.items())
    if dry:
        print(f"would queue {spec['layout']}.json from {named}")
        return _emit("INFO", summary="dry-run", id=args.id, layout=spec["layout"])
    with _model(root, "body", getattr(args, "id", None), family=spec["family"]):
        return _body_run(root, args, False, spec, views)


def _body_run(root: Path, args: object, dry: bool, spec: dict | None = None, views: dict[str, Path] | None = None) -> int:
    if spec is None:
        spec = layouts.mesh_spec(getattr(args, "mesh", None))
    if views is None:
        views = _body_views(root, args, spec)
    record = _record(root, args)
    gates = proportion.gates_for(record)
    named = ", ".join(f"{slot}={path.name}" for slot, path in views.items())
    server = args.server or comfy_run.SERVER
    if spec["layout"] == "hunyuan-body":
        dest = root / "data" / "pipeline" / "wip" / "review" / f"{args.id}-hunyuan-body"
        turns = args.turns if args.turns is not None else len(body.STAGES)
        if dry:
            print(f"would queue hunyuan-body.json from {named} turns={turns}")
            return _emit("INFO", summary="dry-run")
        report = body.run_body(
            root, {"front": views["front"]}, dest, subject_id=args.id, gates=gates, server=server, turns=turns,
        )
        print(f"body {report['status'].upper()} turns={report['turns']}/{report['limit']}")
        for step in report["steps"]:
            detail = step.get("error") or step.get("mesh") or ""
            print(f"  turn {step['turn']} octree={step['octree']} action={step['action']} {detail}")
        if report["status"] == "pass":
            print(f"connected {report['glb']}. This is not a look approval.")
            return _emit("PASS", summary="connected", glb=report["glb"], turns=report["turns"])
        print(f"progress report {dest / 'report.md'}. Do not present the mesh.")
        return _emit("FAIL", summary="body", turns=report["turns"], report=str(dest / "report.md"))
    dest = root / "data" / "pipeline" / "wip" / "review" / f"{args.id}-{spec['layout']}"
    if dry:
        print(f"would queue {spec['layout']}.json from {named}")
        return _emit("INFO", summary="dry-run", layout=spec["layout"])
    uploaded = {slot: comfy_run.upload_image(server, path) for slot, path in views.items()}
    workflow = layouts.mesh_graph(
        spec["id"], uploaded, seed=3, prefix=f"pipeline/{args.id}-{spec['layout']}",
    )
    report = body.run_once(
        root, workflow, dest, subject_id=args.id, layout=spec["layout"], gates=gates, server=server,
    )
    print(f"body {report['status'].upper()} layout={spec['layout']}")
    detail = report["steps"][0].get("error") or report["steps"][0].get("mesh") or ""
    print(f"  {detail}")
    if report["status"] == "pass":
        print(f"connected {report['glb']}. This is not a look approval.")
        return _emit("PASS", summary="connected", glb=report["glb"], layout=spec["layout"])
    print(f"progress report {dest / 'report.md'}. Do not present the mesh.")
    return _emit("FAIL", summary="body", layout=spec["layout"], report=str(dest / "report.md"))


def _keyed_upload(server: str, source: Path, dest: Path) -> str:
    """Key magenta to black, then upload. The Comfy name is the keyed file."""
    smooth.reference_plate(source, dest)
    return comfy_run.upload_image(server, dest)


def _female_references(root: Path, server: str, slot: str, framed: dict[str, Path]) -> list[str]:
    """Front and left are the bible cell. Back and right put that cell first, then the partner."""
    gen = root / "data" / "pipeline" / "wip" / "gen"
    cell = gen / f"female-bible-{slot}.png"
    smooth.bible_cell(root, slot, cell)
    names = [_keyed_upload(server, cell, gen / f"female-bible-{slot}-keyed.png")]
    partner = {"back": "front", "right": "left"}.get(slot)
    if partner is None:
        return names
    plate = framed.get(partner)
    if plate is None:
        raise ValueError(f"{slot} needs the {partner} still first")
    partner_name = _keyed_upload(server, plate, gen / f"female-partner-{slot}-keyed.png")
    return [names[0], partner_name]


def _smooth(root: Path, args: object, dry: bool) -> int:
    _echo_adjust(args)
    with _model(root, "smooth", getattr(args, "id", None)):
        return _smooth_run(root, args, dry)


def _smooth_run(root: Path, args: object, dry: bool) -> int:
    """Generate four T-pose stills for one subject, tune each, then build a body from the front."""
    try:
        record = smooth.shape_for(
            _record(root, args), getattr(args, "prompt", None), getattr(args, "negative", None),
        )
    except ValueError as exc:
        agent_log.fail(str(exc))
    gen = root / "data" / "pipeline" / "wip" / "gen"
    if dry:
        print(f"would tune four T-pose stills for {args.id}, then build a body from the front")
        return _emit("INFO", summary="dry-run")
    server = args.server or comfy_run.SERVER
    still_turns = args.turns if args.turns is not None else tune.DEFAULT_TURNS
    framed: dict[str, Path] = {}
    for view in smooth.views_for(record):
        slot = view["slot"]
        start = gen / f"{args.id}-mannequin-tpose-{slot}-src.png"
        workflow_path = gen / f"{args.id}-mannequin-tpose-{slot}.json"
        ref_name = None
        if args.id == "female":
            try:
                ref_name = _female_references(root, server, slot, framed)
            except ValueError as exc:
                print(f"error: {exc}")
                return _emit("FAIL", summary="missing bible")
        workflow = smooth.workflow_for(slot, record, reference=ref_name)
        workflow_path.write_text(json.dumps(workflow, indent=2) + "\n", encoding="utf-8")
        print(f"generate {slot} first", flush=True)
        comfy_run.run(server, workflow, start)
        args.role = view["role"]
        args.image = [str(start)]
        args.workflow = str(workflow_path)
        args.turns = still_turns
        args.review_from = None
        args.ref = None
        args.match_facing = None
        plate = str(view.get("plate") or "")
        if plate:
            plate_path = Path(plate)
            if not plate_path.is_file():
                plate_path = root / plate
            if not plate_path.is_file():
                print(f"error: missing {slot} source {plate}")
                return _emit("FAIL", summary=f"missing {slot}")
            args.ref = str(plate_path)
            args.match_facing = smooth.match_facing(slot)
        code = _tune_run(root, args, False)
        if code != 0:
            return code
        dest = root / "data" / "pipeline" / "wip" / "review" / f"{start.stem}-tune"
        report = json.loads((dest / "report.json").read_text(encoding="utf-8"))
        if report.get("status") != "pass":
            print(f"error: {slot} tune exited clean with status {report.get('status')}")
            return _emit("FAIL", summary="tune status")
        passed = dest / str(report.get("image") or "")
        plate = gen / f"{args.id}-mannequin-tpose-{slot}-framed.png"
        plates.frame_file(passed, plate)
        print(f"framed {plate}")
        framed[slot] = plate
    args.front = str(framed["front"])
    args.left = str(framed["left"])
    args.back = str(framed["back"])
    args.right = str(framed["right"])
    args.turns = len(body.STAGES)
    return _body_run(root, args, False)


def _edit(root: Path, args: object, dry: bool) -> int:
    refiner = edit.parse_refiner(getattr(args, "refiner", None))
    if refiner == "direct3d" and getattr(args, "passes", None) not in (None, "", "1536"):
        print("Direct3D-V3 on this machine is stage 1536 only. --passes is not used.")
    _echo_adjust(args)
    family = "direct3d" if refiner == "direct3d" else "edit"
    with _model(root, family, getattr(args, "id", None)):
        return _edit_run(root, args, dry, refiner)


def _edit_run(root: Path, args: object, dry: bool, refiner: str = "hi3d") -> int:
    """Draw one text change on a whole-body still, then refine a copy of the kept mesh."""
    record = _record(root, args)
    text = _need(getattr(args, "text", None), "--text")
    spoken = edit.prompt_for(record, text)
    source = edit.kept_source(root, args.id)
    if args.glb:
        source = Path(args.glb)
        if not source.is_file():
            source = root / args.glb
    if not source.is_file():
        agent_log.fail(f"{args.id} has no body mesh")
    dest = edit.edit_dest(root, args.id)
    if source.resolve() == dest.resolve():
        agent_log.fail("edit output is the source mesh")
    passes = edit.parse_passes(getattr(args, "passes", None))
    reference = None
    if args.image:
        reference = Path(args.image[0])
        if not reference.is_file():
            reference = root / args.image[0]
        if not reference.is_file():
            print(f"error: missing reference {args.image[0]}")
            return _emit("FAIL", summary="missing reference")
    if dry:
        ref = f" reference={reference.name}" if reference else ""
        if refiner == "direct3d":
            step = "Direct3D-V3 stage 1536"
        else:
            step = "Hi3D " + ",".join(passes)
        print(
            f"would edit {args.id}: Qwen still, then {step} "
            f"on a copy of {source.name} -> {dest.name}{ref}"
        )
        return _emit("INFO", summary="dry-run", id=args.id, refiner=refiner)
    server = args.server or comfy_run.SERVER
    gen = root / "data" / "pipeline" / "wip" / "gen"
    gen.mkdir(parents=True, exist_ok=True)
    start = gen / f"{args.id}-edit-still.png"
    workflow_path = gen / f"{args.id}-edit-still.json"
    ref_name = None
    if reference is not None:
        ref_name = _keyed_upload(server, reference, gen / f"{args.id}-edit-ref.png")
    workflow = edit.build_still(
        spoken["prompt"],
        spoken["negative"],
        seed=spoken["seed"],
        prefix=f"pipeline/{args.id}-edit-still",
        reference=ref_name,
    )
    workflow_path.write_text(json.dumps(workflow, indent=2) + "\n", encoding="utf-8")
    print("generate edit still", flush=True)
    comfy_run.run(server, workflow, start)
    still_turns = args.turns if args.turns is not None else tune.DEFAULT_TURNS
    args.role = spoken["role"]
    args.image = [str(start)]
    args.workflow = str(workflow_path)
    args.turns = still_turns
    args.review_from = None
    code = _tune_run(root, args, False)
    if code != 0:
        print("edit still missed the checklist. Do not refine.")
        return code
    tuned = root / "data" / "pipeline" / "wip" / "review" / f"{start.stem}-tune"
    report = json.loads((tuned / "report.json").read_text(encoding="utf-8"))
    if report.get("status") != "pass":
        print("edit still missed the checklist. Do not refine.")
        return _emit("FAIL", summary="tune status")
    passed = tuned / str(report.get("image") or "")
    plate = gen / f"{args.id}-edit-still-framed.png"
    plates.frame_file(passed, plate)
    print(f"framed {plate}")
    gates = proportion.gates_for(record)
    review = root / "data" / "pipeline" / "wip" / "review" / f"{args.id}-edit"
    mesh_report = edit.run_refine(
        source,
        plate,
        dest,
        review,
        subject_id=args.id,
        gates=gates,
        server=server,
        passes=passes,
        refiner=refiner,
    )
    print(f"edit {mesh_report['status'].upper()}")
    for step in mesh_report["steps"]:
        detail = step.get("error") or step.get("mesh") or ""
        print(f"  passes={','.join(step['passes'])} action={step['action']} {detail}")
    if mesh_report["status"] == "pass":
        print(f"gates pass {mesh_report['glb']}. This is not a look approval.")
        return _emit("PASS", summary="gates pass", glb=mesh_report["glb"])
    print(f"progress report {review / 'report.md'}. Do not present the mesh.")
    return _emit("FAIL", summary="edit", report=str(review / "report.md"))


def _clear(root: Path, args: object, dry: bool) -> int:
    if bool(args.hard) == bool(args.soft):
        agent_log.fail("clear needs one of --hard or --soft")
    kind = "hard" if args.hard else "soft"
    if dry:
        print(f"would clear {kind} on {args.id}")
        return _emit("INFO", summary="dry-run", id=args.id)
    doc = store.clear_flag(
        root, args.id, kind=kind, reason=args.reason or "", all_soft=bool(args.clear_all),
    )
    print(f"cleared {kind} on {doc['id']}")
    return _emit("PASS", summary="cleared", id=doc["id"], **_machine(subject=doc))


def _cancel(root: Path, args: object, dry: bool) -> int:
    if dry:
        print(f"would cancel {args.id}")
        return _emit("INFO", summary="dry-run", id=args.id)
    path = store.request_cancel(root, args.id)
    comfy_run.stop_comfyui(comfy_run.SERVER)
    print(f"cancel requested {path.relative_to(root).as_posix()}")
    return _emit("PASS", summary="cancel requested", id=args.id)


def _lock(root: Path) -> int:
    doc = store.read_lock(root)
    if doc is None:
        print("free")
        return _emit("INFO", summary="free", **_machine(lock=None))
    print(f"{doc['family']} {doc['holder']} {doc['since']}")
    return _emit("INFO", summary="held", **_machine(family=doc["family"], holder=doc["holder"], since=doc["since"]))


def _step(root: Path, args: object, dry: bool) -> int:
    if bool(args.finish) == bool(args.reopen):
        agent_log.fail("step needs one of --finish or --reopen")
    action = "finish" if args.finish else "reopen"
    if dry:
        print(f"would {action} {args.id} {args.step_name}")
        return _emit("INFO", summary="dry-run", id=args.id, step=args.step_name)
    from media.studio.backend import ApiError, Backend
    try:
        out = Backend(root).set_step(args.id, args.step_name, {"action": action})
    except ApiError as exc:
        print(f"error: {exc.message}", file=sys.stderr)
        return _emit("FAIL", summary=exc.message)
    print(f"{action} {args.id} {args.step_name}")
    return _emit("PASS", summary=action, id=args.id, step=args.step_name, **_machine(steps=out.get("steps")))


def _review_latest(root: Path, subject_id: str) -> int:
    from media.studio.backend import Backend
    doc = store.load_subject(root, subject_id)
    rows = []
    for row in Backend(root).reviews(doc):
        rows.append({
            "path": row.get("path"),
            "image": row.get("image"),
            "role": row.get("role"),
            "verdict": row.get("verdict"),
            "checks": row.get("checks"),
        })
        print(f"{row.get('verdict')} {row.get('role')} {row.get('path')}")
    return _emit("INFO", id=subject_id, **_machine(reviews=rows))


def _rel(root: Path, path: Path) -> str:
    try:
        return path.relative_to(root).as_posix()
    except ValueError:
        return path.as_posix()


def _picture(root: Path, raw: str | None, flag: str) -> Path:
    raw = _need(raw, flag)
    path = Path(raw)
    if not path.is_file():
        path = root / raw
    if not path.is_file():
        agent_log.fail(f"no picture {raw}")
    return path


def _still(root: Path, args: object, dry: bool) -> int:
    _echo_adjust(args)
    _need(args.id, "id")
    step = _need(args.step, "--step")
    doc = store.load_subject(root, args.id)
    if factory.foe_still(doc, step):
        plan = factory.foe_plan(root, args.id)
        creature = plan["sprite"].name if plan["sprite"] is not None else "none"
        print(f"creature={creature} style={','.join(plan['cells'])}")
    with _model(root, "still", args.id):
        paths = factory.make_still(
            root, args.id, step, count=args.count or 1, dry=dry, seed=args.seed,
            prompt=args.prompt, negative=args.negative, steps=args.steps, server=args.server,
        )
    rels = [_rel(root, path) for path in paths]
    print(f"{'would write' if dry else 'wrote'} {rels[0]}")
    return _emit("INFO" if dry else "PASS", summary="dry-run" if dry else "still", id=args.id, step=step, still=rels[0], **_machine(stills=rels))


def _variant(root: Path, args: object, dry: bool) -> int:
    _echo_adjust(args)
    _need(args.id, "id")
    text = _need(args.text, "--text")
    source = _picture(root, (args.image or [None])[0] or args.review_from, "--image")
    step = args.step or "traits"
    with _model(root, "variant", args.id):
        path = factory.make_variant(root, args.id, source, text, step=step, dry=dry, seed=args.seed if args.seed is not None else 21)
    rel = _rel(root, path)
    print(f"{'would write' if dry else 'wrote'} {rel}")
    return _emit("INFO" if dry else "PASS", summary="dry-run" if dry else "variant", id=args.id, step=step, still=rel, **_machine(stills=[rel]))


def _icon(root: Path, args: object, dry: bool) -> int:
    _echo_adjust(args)
    _need(args.id, "id")
    step = args.step or "portrait"
    image = None
    if args.image:
        image = _picture(root, args.image[0], "--image")
    with _model(root, "icon", args.id):
        path = factory.make_icon(root, args.id, step=step, dry=dry, image=image)
    rel = _rel(root, path)
    print(f"{'would write' if dry else 'wrote'} {rel}")
    return _emit("INFO" if dry else "PASS", summary="dry-run" if dry else "icon", id=args.id, step=step, still=rel, **_machine(stills=[rel]))


def _pixel(root: Path, args: object, dry: bool) -> int:
    _need(args.id, "id")
    image = _picture(root, (args.image or [None])[0], "--image")
    if dry:
        print(f"would pixel {image}")
        return _emit("INFO", summary="dry-run", id=args.id, step=args.step)
    path = factory.make_pixel(root, args.id, image, size=args.size or store.CANVAS)
    rel = _rel(root, path)
    print(f"wrote {rel}")
    return _emit("PASS", summary="pixel", id=args.id, step=args.step, still=rel, **_machine(stills=[rel]))


def _sheet(root: Path, args: object, dry: bool) -> int:
    _need(args.id, "id")
    images = [_picture(root, raw, "--image") for raw in (args.image or [])]
    if not images:
        images = factory.pixel_frames(root, args.id)
    if not images:
        agent_log.fail("--image is required")
    clip = args.clip or "idle"
    if dry:
        print(f"would pack {len(images)} frames as {clip}")
        return _emit("INFO", summary="dry-run", id=args.id, step=args.step)
    path, spec = factory.make_sheet(root, args.id, images, clip=clip)
    rel = _rel(root, path)
    print(f"wrote {rel} frames={spec['count']}")
    return _emit("PASS", summary="sheet", id=args.id, step=args.step, still=rel, **_machine(sheets=[rel], frames={clip: spec}))


def _compare(root: Path, args: object, dry: bool) -> int:
    _need(args.id, "id")
    ref = _picture(root, args.ref, "--ref")
    render = _picture(root, args.render, "--render")
    out = Path(args.out) if args.out else store.wip_dir(root) / "gen" / f"{args.id}-compare.png"
    if dry:
        print(f"would overlay {ref} on {render}")
        return _emit("INFO", summary="dry-run", id=args.id, step=args.step)
    overlay, side = factory.make_compare(root, args.id, ref, render, out)
    over_rel, side_rel = _rel(root, overlay), _rel(root, side)
    print(f"wrote {over_rel}")
    print(f"wrote {side_rel}")
    return _emit("PASS", summary="compare", id=args.id, step=args.step, still=over_rel, side=side_rel, **_machine(stills=[over_rel, side_rel]))


def _grade(root: Path, args: object, dry: bool) -> int:
    if list(getattr(args, "image", None) or []):
        raise ValueError("shape grade reads --ref and --render")
    ref = _picture(root, getattr(args, "ref", None), "--ref")
    render = _picture(root, getattr(args, "render", None), "--render")
    facing = grade.facing_of(ref.name)
    if dry:
        print(f"would measure {ref.name} against {render.name} facing={facing}")
        return _emit("INFO", summary="dry-run", facing=facing)
    doc = grade.measure_files(ref, render, facing)
    out_dir = root / "data" / "pipeline" / "wip" / "review"
    out_dir.mkdir(parents=True, exist_ok=True)
    dest = out_dir / f"{ref.stem}-shape.json"
    dest.write_text(json.dumps(doc, indent=2) + "\n", encoding="utf-8")
    sprite = doc["sprite"]
    clay = doc["clay"]
    names = ",".join(doc["flags"]) if doc["flags"] else "clear"
    print(
        f"{ref.name} facing={doc['facing']} "
        f"shoulders={doc['shoulder_ratio']:.3f} ({clay['shoulder']}/{sprite['shoulder']}) "
        f"thighs={doc['thigh_ratio']:.3f} ({clay['thigh']}/{sprite['thigh']}) "
        f"head={clay['head']}/{sprite['head']} share={doc['head_delta']:+.3f} "
        f"outside={doc['head_outside']:.3f} "
        f"gap={clay['gap']}/{sprite['gap']} extra={doc['gap_extra']:+.3f} "
        f"lean={doc['lean_extra']:+.3f} axis={doc['axis_extra']:+.3f} "
        f"flags={names}"
    )
    status = "FAIL" if doc["flags"] else "PASS"
    return _emit(
        status,
        summary="shape-miss" if doc["flags"] else "shape-ok",
        facing=facing,
        flags=len(doc["flags"]),
        hit=names,
        shoulders=f"{doc['shoulder_ratio']:.3f}",
        thighs=f"{doc['thigh_ratio']:.3f}",
        head=f"{doc['head_delta']:+.3f}",
        gap=f"{doc['gap_extra']:+.3f}",
        lean=f"{doc['lean_extra']:+.3f}",
    )


def _animate(root: Path, args: object, dry: bool) -> int:
    """Render a clip from the posed blend. The blend is not saved."""
    subject = _need(getattr(args, "id", None), "id")
    clip = _need(getattr(args, "clip", None), "--clip")
    dirs = args.dirs if getattr(args, "dirs", None) is not None else 8
    frames = args.frames if getattr(args, "frames", None) is not None else (8 if clip == "walk" else 1)
    piece = getattr(args, "piece", None) or None
    if dry:
        extra = f" piece={piece}" if piece else ""
        print(f"would animate {subject} clip={clip} dirs={dirs} frames={frames}{extra}")
        return _emit("INFO", summary="dry-run", id=subject, clip=clip)
    report = animate.render_clip(root, subject, clip=clip, dirs=int(dirs), frames=int(frames), piece=piece)
    print(
        f"animate {report['stance']} clip={report['clip']} "
        f"dirs={report['dirs']} frames={report['frames']} source={report['source']}"
    )
    return _emit(
        "PASS",
        summary="walk-draft" if clip == "walk" else "clip",
        id=subject,
        clip=clip,
        dirs=report["dirs"],
        frames=report["frames"],
        stance=report["stance"],
    )


def _clip_token(value: object, default: str) -> str:
    text = " ".join(str(value or "").split()) or default
    if any(mark in text for mark in ("/", "\\", "..")):
        agent_log.fail(f"bad name {text}")
    return text


def _i2v_image(root: Path, args: object, subject: str) -> Path:
    raw = getattr(args, "image", None)
    if raw:
        image = _plate_file(root, raw)
        if image is None:
            agent_log.fail(f"no picture {raw}")
        return image
    image = _plate_file(root, _approved_front(root, subject))
    if image is None:
        agent_log.fail(f"{subject} needs a picture or an approved front")
    return image


def _i2v_gender(doc: dict) -> str:
    """Female only when this character says so. Callers skip this for a foe."""
    details = ((doc.get("sections") or {}).get("details") or {}).get("data") or {}
    if not isinstance(details, dict):
        details = {}
    body_type = str(details.get("body_type") or "")
    if body_type.strip().lower() == "female" or str(doc.get("id") or "").lower() == "female":
        return "female"
    return "male"


def _foe_seed(image: Path, dest: Path, facing: str, action: str) -> tuple[Path, Path]:
    """Scale the creature still and write its own prompt. No character outfit lines."""
    from PIL import Image

    from media import i2v_seeds

    with Image.open(image) as raw:
        plate = i2v_seeds.pad_chroma(i2v_seeds.scale_nn(raw, i2v_seeds.SCALE), i2v_seeds.PAD_FRAC)
    seed_path = dest / f"seed_i2v_{facing}_x{i2v_seeds.SCALE}.png"
    prompt_path = dest / f"prompt_{facing}.txt"
    plate.save(seed_path)
    prompt_path.write_text(factory.foe_clip_prompt(action, facing), encoding="utf-8")
    return seed_path, prompt_path


def _i2v(root: Path, args: object, dry: bool) -> int:
    """Write a video seed and its prompt. This does not make the clip."""
    subject = _need(getattr(args, "id", None), "id")
    facing = _clip_token(getattr(args, "facing", None), "down")
    action = _clip_token(getattr(args, "clip", None), "walk")
    dest = root / "data" / "pipeline" / "wip" / "gen" / f"{subject}-i2v"
    if dry:
        print(f"would write {dest.relative_to(root).as_posix()}/")
        print("the clip was not made")
        return _emit("INFO", summary="dry-run", id=subject)
    image = _i2v_image(root, args, subject)
    doc = store.load_subject(root, subject)
    dest.mkdir(parents=True, exist_ok=True)
    if doc.get("type") in factory.FOE_TYPES:
        seed_path, prompt_path = _foe_seed(image, dest, facing, action)
    else:
        from media import i2v_seeds

        made = i2v_seeds.export_cell(
            image, dest, i2v_seeds.SCALE, facing, action, gender=_i2v_gender(doc),
        )
        seed_path = Path(str(made["path"]))
        prompt_path = dest / f"prompt_{facing}.txt"
    print(f"seed {seed_path.relative_to(root).as_posix()}")
    print(f"prompt {prompt_path.relative_to(root).as_posix()}")
    print("the clip was not made")
    return _emit("INFO", summary="not-run", id=subject, seed=seed_path.relative_to(root).as_posix())


def _rig(root: Path, args: object, dry: bool) -> int:
    """Report the riggers. A ready checkout is still not launched."""
    subject = getattr(args, "id", None)
    raw = getattr(args, "glb", None)
    if dry:
        print("would probe the riggers")
        print("riggers were not launched")
        return _emit("INFO", summary="dry-run", id=subject)
    if raw:
        mesh = _plate_file(root, raw)
        if mesh is None:
            agent_log.fail(f"no mesh {raw}")
        print(f"mesh {mesh.name}")
    with _model(root, "rig", subject):
        doc = rig.probe()
    print(doc["reason"])
    if doc.get("status") != "ready":
        return _emit("FAIL", summary="rigger-blocked", id=subject)
    print("riggers were not launched")
    return _emit("INFO", summary="not-run", id=subject)


def _reference(root: Path, args: object, dry: bool) -> int:
    """Copy a stored or given picture and queue the review layout."""
    subject = _need(getattr(args, "id", None), "id")
    if dry:
        print(f"would queue review.json for {subject}")
        return _emit("INFO", summary="dry-run", id=subject, vision="review")
    doc = flows.reference(root, subject, path=args.path, url=args.url, post=args.post)
    print(doc["description"])
    return _emit("PASS", summary="reference", id=subject, vision="review", **_machine(stills=[doc["image"]], review=doc))


def _overlay(root: Path, args: object, dry: bool) -> int:
    subject = _need(getattr(args, "id", None), "id")
    body = _need(getattr(args, "body", None), "--body")
    if dry:
        print(f"would queue restack.json for {subject} body={body}")
        return _emit("INFO", summary="dry-run", id=subject, body=body, layout="restack")
    with _model(root, "overlay", subject):
        doc = flows.overlay(root, subject, body)
    print(f"overlay body={doc['body']} frames={doc['frames']} pieces={doc['pieces']} layout={doc['layout']}")
    return _emit(
        "PASS",
        summary="overlay",
        id=subject,
        body=doc["body"],
        facings=doc["facings"],
        frames=doc["frames"],
        pieces=doc["pieces"],
        layout=doc["layout"],
        **_machine(stills=doc["stills"]),
    )


def _tile(root: Path, args: object, dry: bool) -> int:
    subject = _need(getattr(args, "id", None), "id")
    kind = _need(getattr(args, "kind", None), "--kind")
    _echo_adjust(args)
    if dry:
        print(f"would queue tile.json for {subject} kind={kind}")
        return _emit("INFO", summary="dry-run", id=subject, kind=kind, layout="tile")
    with _model(root, "tile", subject):
        doc = flows.tile(
            root, subject, kind,
            prompt=getattr(args, "prompt", None), negative=getattr(args, "negative", None),
            seed=getattr(args, "seed", None), width=getattr(args, "width", None), height=getattr(args, "height", None),
        )
    print(f"tile kind={doc['kind']} size={doc['size']} layout={doc['layout']}")
    return _emit("PASS", summary="tile", id=subject, kind=doc["kind"], layout=doc["layout"], **_machine(stills=doc["stills"]))


def _wang(root: Path, args: object, dry: bool) -> int:
    subject = _need(getattr(args, "id", None), "id")
    kind = _need(getattr(args, "kind", None), "--kind")
    first = _need(getattr(args, "review_from", None), "--from")
    second = _need(getattr(args, "to", None), "--to")
    size = args.size if getattr(args, "size", None) is not None else 128
    layout = getattr(args, "layout", None) or "sheet"
    if dry:
        print(f"would pack {kind} for {subject} from={first} to={second}")
        return _emit("INFO", summary="dry-run", id=subject, kind=kind)
    doc = flows.wang(root, subject, kind=kind, first=first, second=second, size=int(size), layout=layout)
    print(f"wang kind={doc['kind']} tiles={len(doc['tiles'])} layout={doc['layout']}")
    print("Qwen was not called")
    return _emit(
        "PASS", summary="wang", id=subject, kind=doc["kind"], tiles=len(doc["tiles"]), layout=doc["layout"],
        **_machine(stills=[doc["sheet"], doc["preview"]], review=doc),
    )


def _keyframes(root: Path, args: object, dry: bool) -> int:
    subject = _need(getattr(args, "id", None), "id")
    clip = _need(getattr(args, "clip", None), "--clip")
    if dry:
        print(f"would pick keyframes for {subject} clip={clip}")
        print("MotionBricks was not called")
        return _emit("INFO", summary="dry-run", id=subject, clip=clip)
    doc = flows.keyframes(root, subject, clip)
    print(f"keyframes source={doc['source']} frames={len(doc['frames'])} picked={len(doc['picked'])}")
    print("MotionBricks was not called")
    return _emit(
        "PASS", summary="keyframes", id=subject, clip=clip, frames=len(doc["frames"]), picked=len(doc["picked"]), motionbricks="false",
        **_machine(stills=doc["frames"], review=doc),
    )


def _frames(root: Path, args: object, dry: bool) -> int:
    subject = _need(getattr(args, "id", None), "id")
    clip = getattr(args, "clip", None) or "play"
    count = args.frames if getattr(args, "frames", None) is not None else 6
    _echo_adjust(args)
    if dry:
        print(f"would queue frames.json {count} times for {subject} clip={clip}")
        print("MotionBricks was not called")
        return _emit("INFO", summary="dry-run", id=subject, clip=clip, layout="frames")
    with _model(root, "frames", subject):
        doc = flows.frames(
            root, subject, clip, int(count),
            prompt=getattr(args, "prompt", None), negative=getattr(args, "negative", None),
            seed=getattr(args, "seed", None),
        )
    print(f"frames clip={doc['clip']} frames={len(doc['frames'])} layout={doc['layout']}")
    print("MotionBricks was not called")
    return _emit(
        "PASS", summary="frames", id=subject, clip=doc["clip"], frames=len(doc["frames"]), motionbricks="false",
        layout=doc["layout"],
        **_machine(stills=doc["frames"] + [doc["strip"]], review=doc),
    )


def _sound(root: Path, args: object, dry: bool) -> int:
    subject = _need(getattr(args, "id", None), "id")
    cue = _need(getattr(args, "cue", None), "--cue")
    _echo_adjust(args)
    if dry:
        print(f"would queue audio.json for {subject} cue={cue}")
        return _emit("INFO", summary="dry-run", id=subject, cue=cue, layout="audio")
    spoken = getattr(args, "text", None) or getattr(args, "prompt", None)
    with _model(root, "sound", subject):
        doc = flows.sound(
            root, subject, cue, spoken,
            negative=getattr(args, "negative", None), seed=getattr(args, "seed", None),
        )
    print(f"sound cue={doc['cue']} layout={doc['layout']}")
    return _emit(
        "PASS", summary="sound", id=subject, cue=doc["cue"], placeholder="false", layout=doc["layout"],
        **_machine(sounds=[doc["sound"]], review=doc),
    )


def _preview(root: Path, args: object, dry: bool) -> int:
    subject = _need(getattr(args, "id", None), "id")
    if dry:
        print(f"would build a contact sheet for {subject}")
        print("Godot was not launched")
        return _emit("INFO", summary="dry-run", id=subject)
    doc = flows.preview(root, subject)
    print(f"preview shots={len(doc['shots'])} empty={doc['empty']}")
    print("Godot was not launched")
    return _emit(
        "PASS", summary="preview", id=subject, shots=len(doc["shots"]), empty="true" if doc["empty"] else "false",
        **_machine(stills=[doc["contact"]], review=doc),
    )


def _need(value: str | None, flag: str) -> str:
    if not value:
        agent_log.fail(f"{flag} is required")
    return value


def main(argv: list[str] | None = None) -> int:
    ap = agent_log.std_parser(
        "WIP and export store for the art and content pipeline.",
        writes=True,
        verbose=True,
    )
    ap.add_argument("cmd", help="status, check, list, coverage, prompts, new, show, link, mark, clear, export, lock, step, review-latest, cancel, review, correct, tune, frame, mesh, proportion, body, digits, smooth, edit, still, variant, icon, pixel, sheet, compare, grade, animate, rig, i2v, reference, overlay, tile, wang, keyframes, frames, flatanim, sound, or preview.")
    ap.add_argument(
        "id", nargs="?", default=None,
        help="Subject id, or the job id for cancel. Required for show, link, mark, clear, export, step, review-latest, proportion, body, digits, smooth, and edit. "
        "Tune, review, and correct use it for that subject's extra checks and measures.",
    )
    ap.add_argument("step_name", nargs="?", default=None, help="Step id for step.")
    ap.add_argument("--type", choices=store.TYPES, help="Subject type for new.")
    ap.add_argument("--name", help="Display name for new. The id is the slug unless --id is set.")
    ap.add_argument("--template", default=None, help="For new: copy this subject id. Same type only.")
    ap.add_argument("--rel", default=None, help="Relation name for link, for example wears or talks.")
    ap.add_argument("--to", default=None, help="Other subject id for link, or the to-material for wang.")
    ap.add_argument("--reason", default=None, help="Hard-dirty reason for mark, or the flag to clear.")
    ap.add_argument("--hard", action="store_true", help="Clear a hard flag.")
    ap.add_argument("--soft", action="store_true", help="Clear a soft flag.")
    ap.add_argument("--all", dest="clear_all", action="store_true", help="With clear --soft, drop every soft flag.")
    ap.add_argument("--bypass-hard", action="store_true", help="Export while hard flags stay on the subject.")
    ap.add_argument("--finish", action="store_true", help="Mark a step Done.")
    ap.add_argument("--reopen", action="store_true", help="Open a Done step again.")
    ap.add_argument("--prompt", default=None, help="Adjusted prompt for a generation step.")
    ap.add_argument("--negative", default=None, help="Adjusted negative prompt.")
    ap.add_argument("--seed", type=int, default=None)
    ap.add_argument("--strength", type=float, default=None)
    ap.add_argument("--steps", type=int, default=None)
    ap.add_argument("--width", type=int, default=None)
    ap.add_argument("--height", type=int, default=None)
    ap.add_argument("--area", action="append", default=[], help="Section id to export. Repeat for several. Default: every section.")
    ap.add_argument("--image", action="append", default=[], help="Image to review. Repeat to review several with the same --role.")
    ap.add_argument("--role", default=None, help="Vision checklist role, for example mannequin-front.")
    ap.add_argument(
        "--filter", default=None, choices=["edge", "line", "none"],
        help="OpenCV review filter. Saved on the subject as review.filter. none clears it. Omit it to reuse the saved filter.",
    )
    ap.add_argument("--filter-low", type=int, default=None, help="Canny low threshold for --filter edge.")
    ap.add_argument("--filter-high", type=int, default=None, help="Canny high threshold for --filter edge.")
    ap.add_argument("--line-threshold", type=int, default=None, help="Hough threshold for --filter line.")
    ap.add_argument("--min-length", type=int, default=None, help="Minimum line length for --filter line.")
    ap.add_argument("--cycle", default=None, help="JSON file with an images list of {image, role}.")
    ap.add_argument(
        "--workflow", default=None,
        help="Still workflow. Tune and correct patch it. Review and tune also check its prompt and negative, one check at a time.",
    )
    ap.add_argument("--out", default=None, help="Patched workflow path for correct.")
    ap.add_argument("--from", dest="review_from", default=None, help="Existing review JSON for correct, or the from-material for wang.")
    ap.add_argument("--turns", type=int, default=None, help="Generation limit for tune. Default 4. The limit writes a progress report.")
    ap.add_argument("--server", default=None, help="Local ComfyUI for tune. Default http://127.0.0.1:8188.")
    ap.add_argument("--glb", default=None, help="Coarse glb for mesh. An empty height band fails.")
    ap.add_argument("--front", default=None, help="Framed front plate for body. Default: the locked mannequin front.")
    ap.add_argument("--left", default=None, help="Framed left plate for body.")
    ap.add_argument("--back", default=None, help="Framed back plate for body.")
    ap.add_argument("--right", default=None, help="Framed right plate for body.")
    ap.add_argument(
        "--mesh", default=None, choices=["hunyuan", "hunyuan-mv", "hunyuan-mv-turbo", "pixal"],
        help="Body layout. Default hunyuan, one front picture. The other three need front, left, back, and right.",
    )
    ap.add_argument("--facing", default=None, help="Facing for i2v. Default down.")
    ap.add_argument("--text", default=None, help="Change to draw on the whole subject. Edit requires it.")
    ap.add_argument("--passes", default=None, help="Hi3D resolutions, comma-separated. Default 512,1024,1536.")
    ap.add_argument(
        "--refiner", default=None, choices=["hi3d", "direct3d"],
        help="Mesh refiner after the still. Default hi3d. direct3d is Direct3D-V3 stage 1536.",
    )
    ap.add_argument("--step", default=None, help="Section id for still, variant, icon, pixel, sheet, compare, and tune.")
    ap.add_argument("--count", type=int, default=None, help="How many stills. Default 1.")
    ap.add_argument("--clip", default=None, help="Clip name for sheet or animate.")
    ap.add_argument("--dirs", type=int, default=None, help="Facing count for animate. 1, 4, or 8. Default 8.")
    ap.add_argument("--frames", type=int, default=None, help="Frames in an animate clip. A walk defaults to 8.")
    ap.add_argument("--piece", default=None, help="Mesh name to capture alone. Other meshes are hidden. The blend is not saved.")
    ap.add_argument("--ref", default=None, help="Reference picture for compare, the sprite for grade, or the source still for tune.")
    ap.add_argument("--render", default=None, help="Render to overlay for compare, or the clay plate for grade.")
    ap.add_argument("--size", type=int, default=None, help="Ship frame size for pixel (only 128), or a Wang tile size (64, 128, or 256).")
    ap.add_argument("--kind", default=None, help="Tile kind (floor, wall, path, roof) or Wang kind.")
    ap.add_argument("--layout", default=None, help="Wang output: sheet, terrain, or both.")
    ap.add_argument("--cue", default=None, help="Sound cue name.")
    ap.add_argument("--path", default=None, help="Local reference picture for reference.")
    ap.add_argument("--url", default=None, help="http(s) picture for reference. A post link is not a picture.")
    ap.add_argument("--post", default=None, help="Post link. Reference does not download it.")
    ap.add_argument("--body", default=None, help="Body for overlay: female or male.")
    args = ap.parse_args(argv)
    root = agent_log.resolve_root(args)
    comfy_run.bind(root)
    dry = bool(args.dry_run)
    try:
        if args.cmd == "status":
            return _status(root)
        if args.cmd == "check":
            return _check(root)
        if args.cmd == "list":
            return _list(root)
        if args.cmd == "coverage":
            return _coverage(root, dry)
        if args.cmd == "prompts":
            return _prompts(root)
        if args.cmd == "new":
            args.type = _need(args.type, "--type")
            args.name = _need(args.name, "--name")
            return _new(root, args, dry)
        if args.cmd == "show":
            return _show(root, _need(args.id, "id"))
        if args.cmd == "link":
            _need(args.id, "id")
            _need(args.rel, "--rel")
            _need(args.to, "--to")
            return _link(root, args, dry)
        if args.cmd == "mark":
            _need(args.id, "id")
            _need(args.reason, "--reason")
            return _mark(root, args, dry)
        if args.cmd == "clear":
            _need(args.id, "id")
            return _clear(root, args, dry)
        if args.cmd == "export":
            _need(args.id, "id")
            return _export(root, args, dry)
        if args.cmd == "lock":
            return _lock(root)
        if args.cmd == "step":
            _need(args.id, "id")
            _need(args.step_name, "STEP")
            return _step(root, args, dry)
        if args.cmd == "review-latest":
            _need(args.id, "id")
            return _review_latest(root, args.id)
        if args.cmd == "cancel":
            _need(args.id, "id")
            return _cancel(root, args, dry)
        if args.cmd == "review":
            return _review(root, args, dry)
        if args.cmd == "correct":
            return _correct(root, args, dry)
        if args.cmd == "tune":
            return _tune(root, args, dry)
        if args.cmd == "frame":
            return _frame(root, args, dry)
        if args.cmd == "mesh":
            return _mesh(root, args, dry)
        if args.cmd == "proportion":
            return _proportion(root, args, dry)
        if args.cmd == "body":
            return _body(root, args, dry)
        if args.cmd == "digits":
            _need(args.id, "id")
            return _digits(root, args, dry)
        if args.cmd == "smooth":
            return _smooth(root, args, dry)
        if args.cmd == "edit":
            return _edit(root, args, dry)
        if args.cmd == "still":
            return _still(root, args, dry)
        if args.cmd == "variant":
            return _variant(root, args, dry)
        if args.cmd == "icon":
            return _icon(root, args, dry)
        if args.cmd == "pixel":
            return _pixel(root, args, dry)
        if args.cmd == "sheet":
            return _sheet(root, args, dry)
        if args.cmd == "compare":
            return _compare(root, args, dry)
        if args.cmd == "grade":
            return _grade(root, args, dry)
        if args.cmd == "animate":
            return _animate(root, args, dry)
        if args.cmd == "rig":
            return _rig(root, args, dry)
        if args.cmd == "i2v":
            return _i2v(root, args, dry)
        if args.cmd == "reference":
            return _reference(root, args, dry)
        if args.cmd == "overlay":
            return _overlay(root, args, dry)
        if args.cmd == "tile":
            return _tile(root, args, dry)
        if args.cmd == "wang":
            return _wang(root, args, dry)
        if args.cmd == "keyframes":
            return _keyframes(root, args, dry)
        if args.cmd in ("frames", "flatanim"):
            return _frames(root, args, dry)
        if args.cmd == "sound":
            return _sound(root, args, dry)
        if args.cmd == "preview":
            return _preview(root, args, dry)
    except ValueError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return _emit("FAIL", summary=str(exc))
    agent_log.fail(f"unknown command {args.cmd}")
    return 2


if __name__ == "__main__":
    raise SystemExit(agent_log.guarded(main))
