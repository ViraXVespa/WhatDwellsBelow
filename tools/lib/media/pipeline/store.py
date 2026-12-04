"""WIP and export store for the art and content pipeline.

WIP lives under data/pipeline/wip and is gitignored. Export under
data/pipeline/export is the game contract and is what gets committed.
"""
from __future__ import annotations

import json
import re
from datetime import datetime, timezone
from pathlib import Path

SCHEMA = "wdb.pipeline/1"
EXPORT_SCHEMA = "wdb.export/1"
INDEX_SCHEMA = "wdb.pipeline.index/1"
EXPORT_INDEX_SCHEMA = "wdb.export.index/1"
CANVAS = 128
# Picture steps generate at this square, then integer-downscale to CANVAS.
# Image-to-3d and image-to-video keep the size those steps need.
PICTURE = 256

# One family at a time. The studio and the CLI share data/pipeline/wip/_studio/lock.json.
MODEL_FAMILY = {
    "review": "qwen3-vl",
    "correct": "qwen3-vl",
    "tune": "qwen3-vl",
    "reference": "qwen3-vl",
    "smooth": "qwen",
    "generate": "qwen",
    "body": "hunyuan",
    "hunyuan-mv": "hunyuan-mv",
    "pixal": "pixal",
    "rig": "rig",
    "edit": "hi3d",
    "direct3d": "direct3d",
    "generate": "qwen",
    "still": "qwen",
    "variant": "qwen",
    "icon": "qwen",
    "tile": "qwen",
    "frames": "qwen",
    "flatanim": "qwen",
    "sound": "stable-audio",
    "overlay": "restack",
}

TYPES = (
    "character", "customization", "npc", "enemy", "sub-boss", "boss", "equipment", "item",
    "projectile", "decoration", "resource", "ui", "biome", "building", "vfx",
)

# (section id, skeleton). A skeleton section navigates and stays empty on purpose; none are marked now.
SECTIONS: dict[str, tuple[tuple[str, bool], ...]] = {
    "character": (
        ("details", False), ("body", False), ("model", False), ("portrait", False),
        ("traits", False), ("defaults", False), ("equipment", False), ("animation", False),
    ),
    "customization": (
        ("details", False), ("place", False),
    ),
    "npc": (
        ("details", False), ("body", False), ("portrait", False), ("dialog", False), ("animation", False),
    ),
    "enemy": (
        ("details", False), ("description", False), ("model", False), ("portrait", False),
        ("behavior", False), ("stats", False), ("animation", False), ("items", False),
        ("alternates", False), ("diversity", False), ("named", False),
    ),
    "sub-boss": (
        ("details", False), ("description", False), ("model", False), ("portrait", False),
        ("behavior", False), ("stats", False), ("animation", False), ("items", False),
    ),
    "boss": (
        ("details", False), ("description", False), ("model", False), ("portrait", False),
        ("behavior", False), ("stats", False), ("animation", False), ("items", False),
    ),
    "equipment": (
        ("details", False), ("skin", False), ("skills", False), ("offsets", False), ("stats", False), ("hooks", False),
    ),
    "item": (("details", False), ("art", False), ("stats", False)),
    "projectile": (("details", False), ("art", False), ("motion", False)),
    "decoration": (("details", False), ("art", False)),
    "resource": (("details", False), ("art", False), ("recipes", False)),
    "ui": (("details", False), ("art", False)),
    "biome": (
        ("details", False), ("overview", False), ("features", False), ("art", False), ("layout", False), ("rooms", False),
    ),
    "building": (
        ("details", False), ("art", False), ("dimensions", False), ("interior", False),
    ),
    "vfx": (("details", False), ("art", False), ("attach", False)),
}

_ID = re.compile(r"^[a-z0-9][a-z0-9_-]{0,63}$")
_DRAW = {"sub-boss": 2, "boss": 4}


def pipeline_root(repo: Path) -> Path:
    return repo / "data" / "pipeline"


def wip_dir(repo: Path) -> Path:
    return pipeline_root(repo) / "wip"


def export_dir(repo: Path) -> Path:
    return pipeline_root(repo) / "export"


def _now() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat()


def slug(name: str) -> str:
    text = re.sub(r"[^a-z0-9]+", "-", name.strip().lower()).strip("-")
    if not text:
        raise ValueError("name must contain a letter or number")
    return text[:64]


def _read(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def _write(path: Path, doc: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(doc, indent=2) + "\n", encoding="utf-8")


def _index_path(repo: Path) -> Path:
    return wip_dir(repo) / "index.json"


def _export_index_path(repo: Path) -> Path:
    return export_dir(repo) / "index.json"


def load_index(repo: Path) -> dict:
    path = _index_path(repo)
    if not path.is_file():
        return {"schema": INDEX_SCHEMA, "subjects": []}
    doc = _read(path)
    if doc.get("schema") != INDEX_SCHEMA or not isinstance(doc.get("subjects"), list):
        raise ValueError(f"invalid WIP index: {path}")
    return doc


def _subject_path(repo: Path, type_name: str, subject_id: str) -> Path:
    return wip_dir(repo) / type_name / f"{subject_id}.json"


def _find(repo: Path, subject_id: str) -> Path | None:
    for row in load_index(repo)["subjects"]:
        if row["id"] == subject_id:
            path = _subject_path(repo, row["type"], subject_id)
            if path.is_file():
                return path
    return None


def _blank_sections(type_name: str) -> dict:
    return {
        name: {"skeleton": skeleton, "data": {}}
        for name, skeleton in SECTIONS[type_name]
    }


def _blank(type_name: str, subject_id: str, name: str, template_of: str | None) -> dict:
    return {
        "schema": SCHEMA,
        "id": subject_id,
        "type": type_name,
        "name": name,
        "body_type": None,
        "template_of": template_of,
        "draw_scale": _DRAW.get(type_name, 1),
        "prompts": {"detail": "", "steps": {}},
        "links": [],
        "dirty": {"hard": [], "soft": []},
        "sections": _blank_sections(type_name),
        "assets": {},
        "review": {},
        "exported_at": None,
        "updated": _now(),
    }


def _require_parent(doc: dict) -> None:
    """A piece that names a placement and leaves the parent blank is an error. A blank new subject is not placed yet."""
    if doc.get("type") == "customization":
        data = ((doc.get("sections") or {}).get("place") or {}).get("data") or {}
    elif doc.get("type") == "equipment":
        details = ((doc.get("sections") or {}).get("details") or {}).get("data") or {}
        data = details.get("place") if isinstance(details, dict) else {}
    else:
        return
    if not isinstance(data, dict) or not data:
        return
    parent = data.get("parent")
    if not isinstance(parent, str) or not parent.strip():
        raise ValueError(f"{doc.get('id')} is missing a parent")


def validate(doc: dict) -> None:
    if not isinstance(doc, dict):
        raise ValueError("subject must be an object")
    if doc.get("schema") != SCHEMA:
        raise ValueError(f"schema must be {SCHEMA}")
    if doc.get("type") not in TYPES:
        raise ValueError(f"unknown type {doc.get('type')!r}")
    if doc.get("id") == "female-hoops":
        raise ValueError("hoops stay on the ears subject")
    _require_parent(doc)
    if not isinstance(doc.get("name"), str) or not doc["name"].strip():
        raise ValueError("name is required")
    if not isinstance(doc.get("id"), str) or not _ID.fullmatch(doc["id"]):
        raise ValueError(f"id must match {_ID.pattern}")
    dirty = doc.get("dirty")
    if not isinstance(dirty, dict) or not isinstance(dirty.get("hard"), list) or not isinstance(dirty.get("soft"), list):
        raise ValueError("dirty.hard and dirty.soft must be lists")
    links = doc.get("links")
    if not isinstance(links, list):
        raise ValueError("links must be a list")
    for link in links:
        if not isinstance(link, dict) or not link.get("rel") or not link.get("id"):
            raise ValueError("each link needs rel and id")
    sections = doc.get("sections")
    if not isinstance(sections, dict):
        raise ValueError("sections must be an object")
    expected = {name for name, _ in SECTIONS[doc["type"]]}
    missing = expected - set(sections)
    if missing:
        raise ValueError("missing sections: " + ", ".join(sorted(missing)))


def load_subject(repo: Path, subject_id: str) -> dict:
    path = _find(repo, subject_id)
    if path is None:
        raise ValueError(f"no subject {subject_id}")
    doc = _read(path)
    validate(doc)
    return doc


def asset_record(doc: dict) -> dict:
    """The section that lists this asset's measures. Any subject type can carry that list."""
    sections = doc.get("sections") if isinstance(doc.get("sections"), dict) else {}
    preferred = ("body", "model", "dimensions", "art", "details")
    names = [name for name in preferred if name in sections]
    names.extend(name for name in sections if name not in names)
    found = None
    for name in names:
        section = sections.get(name)
        if not isinstance(section, dict):
            continue
        data = section.get("data")
        if isinstance(data, dict) and data.get("measures"):
            found = data
            break
    subject_id = doc.get("id", "subject")
    if not isinstance(found, dict):
        raise ValueError(f"{subject_id} has no measures")
    measures = found.get("measures")
    if not isinstance(measures, list) or not measures:
        raise ValueError(f"{subject_id} has no measures")
    return found


def list_subjects(repo: Path) -> list[dict]:
    return list(load_index(repo)["subjects"])


def _upsert_index(repo: Path, doc: dict) -> None:
    index = load_index(repo)
    row = {"id": doc["id"], "type": doc["type"], "name": doc["name"], "updated": doc["updated"]}
    rows = [r for r in index["subjects"] if r["id"] != doc["id"]]
    rows.append(row)
    rows.sort(key=lambda r: r["id"])
    index["subjects"] = rows
    _write(_index_path(repo), index)


def _soft(doc: dict, reason: str, source: str) -> bool:
    flag = {"reason": reason, "source": source, "at": _now()}
    for old in doc["dirty"]["soft"]:
        if old.get("reason") == reason and old.get("source") == source:
            return False
    doc["dirty"]["soft"].append(flag)
    return True


def save_subject(repo: Path, doc: dict, *, propagate: bool = True) -> dict:
    validate(doc)
    doc["name"] = doc["name"].strip()
    doc["updated"] = _now()
    _write(_subject_path(repo, doc["type"], doc["id"]), doc)
    _upsert_index(repo, doc)
    if propagate:
        for link in doc["links"]:
            other_path = _find(repo, link["id"])
            if other_path is None:
                continue
            other = _read(other_path)
            reverse = {"rel": link["rel"], "id": doc["id"]}
            if reverse not in other["links"]:
                other["links"].append(reverse)
            _soft(other, f"linked {doc['id']} changed", doc["id"])
            save_subject(repo, other, propagate=False)
    return doc


def create_subject(repo: Path, type_name: str, name: str, subject_id: str | None = None, template: str | None = None) -> dict:
    if type_name not in TYPES:
        raise ValueError(f"unknown type {type_name!r}")
    if not name or not name.strip():
        raise ValueError("name is required")
    subject_id = subject_id or slug(name)
    if _find(repo, subject_id) is not None:
        raise ValueError(f"subject {subject_id} already exists")
    if template:
        base = load_subject(repo, template)
        if base["type"] != type_name:
            raise ValueError(f"template {template} is a {base['type']}, not a {type_name}")
        doc = json.loads(json.dumps(base))
        doc["id"] = subject_id
        doc["name"] = name.strip()
        doc["template_of"] = template
        doc["exported_at"] = None
        doc["dirty"] = {"hard": [], "soft": []}
        doc["review"] = {}
    else:
        doc = _blank(type_name, subject_id, name.strip(), None)
    return save_subject(repo, doc, propagate=False)


def link_subjects(repo: Path, subject_id: str, rel: str, other_id: str) -> dict:
    if not rel.strip():
        raise ValueError("rel is required")
    doc = load_subject(repo, subject_id)
    if _find(repo, other_id) is None:
        raise ValueError(f"no subject {other_id}")
    link = {"rel": rel.strip(), "id": other_id}
    if link not in doc["links"]:
        doc["links"].append(link)
    return save_subject(repo, doc)


def mark_hard(repo: Path, subject_id: str, reason: str) -> dict:
    doc = load_subject(repo, subject_id)
    if reason not in doc["dirty"]["hard"]:
        doc["dirty"]["hard"].append(reason)
    return save_subject(repo, doc, propagate=False)


def clear_flag(repo: Path, subject_id: str, *, kind: str, reason: str = "", all_soft: bool = False) -> dict:
    """Drop one hard or soft flag. An empty hard reason clears every hard flag. Soft with no reason, or all_soft, clears every soft flag."""
    if kind not in ("hard", "soft"):
        raise ValueError("kind is hard or soft")
    doc = load_subject(repo, subject_id)
    if kind == "hard":
        if reason:
            doc["dirty"]["hard"] = [row for row in doc["dirty"]["hard"] if row != reason]
        else:
            doc["dirty"]["hard"] = []
    elif all_soft or not reason:
        doc["dirty"]["soft"] = []
    else:
        doc["dirty"]["soft"] = [row for row in doc["dirty"]["soft"] if row.get("reason") != reason]
    return save_subject(repo, doc, propagate=False)


def _section_data(doc: dict, name: str, chosen: list[str]) -> dict:
    if name not in chosen:
        return {}
    raw = (doc.get("sections") or {}).get(name) or {}
    data = raw.get("data") if isinstance(raw, dict) else None
    return data if isinstance(data, dict) else {}


def _pack_contract(doc: dict, exported: dict, chosen: list[str]) -> None:
    """Copy packed section fields into the game contract. A value of the wrong type stays out, so a dummy string cannot replace a list."""
    stats = {}
    for key, value in _section_data(doc, "stats", chosen).items():
        if isinstance(value, (str, int, float)):
            stats[key] = value
    if stats:
        exported["stats"] = stats
    lines = _section_data(doc, "dialog", chosen).get("lines")
    if isinstance(lines, list) and all(isinstance(item, (str, dict)) for item in lines):
        exported["dialog"] = lines
    audio: list[dict] = []
    rules: list[dict] = []
    for name in chosen:
        data = _section_data(doc, name, chosen)
        sounds = data.get("sounds")
        if isinstance(sounds, list) and all(isinstance(item, dict) for item in sounds):
            for item in sounds:
                row = dict(item)
                row.setdefault("section", name)
                audio.append(row)
        found = data.get("rules")
        if isinstance(found, list) and all(isinstance(item, dict) for item in found):
            rules.extend(found)
    if audio:
        exported["audio"] = audio
    if rules:
        exported["rules"] = rules
    paper: list[dict] = []
    dolls = _section_data(doc, "equipment", chosen).get("paperdoll")
    if isinstance(dolls, list) and all(isinstance(item, dict) for item in dolls):
        paper.extend(dolls)
    offs = _section_data(doc, "offsets", chosen).get("offsets")
    if isinstance(offs, list) and all(isinstance(item, dict) for item in offs):
        paper.extend(offs)
    if paper:
        exported["paperdoll"] = paper
    frames = _section_data(doc, "animation", chosen).get("frames")
    sheets = _section_data(doc, "animation", chosen).get("sheets")
    if not isinstance(frames, dict):
        frames = next((
            _section_data(doc, name, chosen).get("frames")
            for name in chosen
            if isinstance(_section_data(doc, name, chosen).get("frames"), dict)
        ), None)
    if not (isinstance(sheets, list) and all(isinstance(item, (str, dict)) for item in sheets)):
        sheets = next((
            _section_data(doc, name, chosen).get("sheets")
            for name in chosen
            if isinstance(_section_data(doc, name, chosen).get("sheets"), list)
            and all(isinstance(item, (str, dict)) for item in _section_data(doc, name, chosen).get("sheets"))
        ), None)
    if isinstance(frames, dict):
        exported["frames"] = frames
    if isinstance(sheets, list):
        exported["sheets"] = sheets


def export_subject(repo: Path, subject_id: str, areas: list[str] | None = None, *, bypass_hard: bool = False) -> dict:
    doc = load_subject(repo, subject_id)
    hard = list(doc["dirty"]["hard"])
    if hard and not bypass_hard:
        raise ValueError("hard-dirty, resolve or bypass before export: " + ", ".join(hard))
    known = set(doc["sections"])
    chosen = list(areas) if areas else sorted(known)
    unknown = [name for name in chosen if name not in known]
    if unknown:
        raise ValueError("unknown area(s): " + ", ".join(unknown))
    stamp = _now()
    exported = {
        "schema": EXPORT_SCHEMA,
        "id": doc["id"],
        "type": doc["type"],
        "name": doc["name"],
        "canvas": CANVAS,
        "draw_scale": doc.get("draw_scale", 1),
        "areas": chosen,
        "sections": {name: doc["sections"][name] for name in chosen},
        "frames": {},
        "sheets": [],
        "paperdoll": [],
        "rules": [],
        "dialog": [],
        "audio": [],
        "stats": {},
        "exported_at": stamp,
    }
    _pack_contract(doc, exported, chosen)
    if hard and bypass_hard:
        exported["bypassed"] = hard
    path = export_dir(repo) / doc["type"] / f"{doc['id']}.json"
    _write(path, exported)
    index_path = _export_index_path(repo)
    index = _read(index_path) if index_path.is_file() else {"schema": EXPORT_INDEX_SCHEMA, "subjects": []}
    if index.get("schema") != EXPORT_INDEX_SCHEMA:
        raise ValueError(f"invalid export index: {index_path}")
    row = {"id": doc["id"], "type": doc["type"], "name": doc["name"], "exported_at": stamp}
    index["subjects"] = [r for r in index["subjects"] if r["id"] != doc["id"]]
    index["subjects"].append(row)
    index["subjects"].sort(key=lambda r: r["id"])
    _write(index_path, index)
    doc["exported_at"] = stamp
    save_subject(repo, doc, propagate=False)
    return exported


def _slot_dirs(folder: Path, type_name: str) -> list[dict]:
    if not folder.is_dir():
        return []
    rows = []
    for child in sorted(p for p in folder.iterdir() if p.is_dir()):
        rows.append({"id": child.name, "type": type_name, "source": child.as_posix()})
    return rows


def _slot_pngs(folder: Path, type_name: str) -> list[dict]:
    if not folder.is_dir():
        return []
    rows = []
    for child in sorted(folder.glob("*.png")):
        rows.append({"id": child.stem, "type": type_name, "source": child.as_posix()})
    return rows


def _const_block(text: str, name: str) -> str:
    match = re.search(rf"const {name}\b.*?=\s*\{{(.*?)\n\}}", text, re.S)
    return match.group(1) if match else ""


def _dict_keys(block: str) -> list[str]:
    return re.findall(r'^\t"([a-z0-9_]+)":', block, re.M)


def _merge(slots: list[dict]) -> list[dict]:
    seen: dict[tuple[str, str], dict] = {}
    for slot in slots:
        seen[(slot["type"], slot["id"])] = slot
    return [seen[key] for key in sorted(seen)]


def _talk_slots(repo: Path) -> list[dict]:
    path = repo / "scripts" / "data" / "talk_lines.gd"
    if not path.is_file():
        return []
    text = path.read_text(encoding="utf-8")
    ids = _dict_keys(_const_block(text, "LINES")) + _dict_keys(_const_block(text, "ONCE"))
    source = path.as_posix()
    return [{"id": name, "type": "npc", "source": source} for name in ids]


def _gear_slots(repo: Path) -> list[dict]:
    slots = _slot_pngs(repo / "assets" / "ui" / "gear", "equipment")
    path = repo / "scripts" / "data" / "catalog.gd"
    if path.is_file():
        ids = re.findall(r'"id"\s*:\s*"([a-z0-9_]+)"', path.read_text(encoding="utf-8"))
        slots += [{"id": name, "type": "equipment", "source": path.as_posix()} for name in ids]
    return slots


def coverage(repo: Path, *, write: bool = True) -> dict:
    sprites = repo / "assets" / "sprites"
    slots = []
    slots += _slot_dirs(sprites / "player", "character")
    slots += _slot_dirs(sprites / "enemies", "enemy")
    slots += _slot_pngs(sprites / "npcs", "npc")
    slots += _talk_slots(repo)
    slots += _gear_slots(repo)
    slots += _slot_pngs(sprites / "props", "decoration")
    slots += _slot_pngs(sprites / "buildings", "building")
    slots = _merge(slots)
    exported = {row["id"] for row in (_read(_export_index_path(repo)).get("subjects") or [])} if _export_index_path(repo).is_file() else set()
    open_slots = []
    for slot in slots:
        slot["exported"] = slot["id"] in exported
        if not slot["exported"]:
            open_slots.append(slot)
    doc = {
        "schema": "wdb.pipeline.coverage/1",
        "slots": len(slots),
        "open": len(open_slots),
        "missing": open_slots,
    }
    if write:
        _write(wip_dir(repo) / "coverage.json", doc)
    return doc


def _lock_path(repo: Path) -> Path:
    return wip_dir(repo) / "_studio" / "lock.json"


def read_lock(repo: Path) -> dict | None:
    path = _lock_path(repo)
    if not path.is_file():
        return None
    doc = _read(path)
    if not isinstance(doc, dict) or not doc.get("family") or not doc.get("holder"):
        raise ValueError(f"model lock is unreadable: {path}")
    return doc


def acquire_lock(repo: Path, family: str, holder: str) -> dict:
    if family not in set(MODEL_FAMILY.values()):
        raise ValueError(f"unknown model family {family}")
    if not holder:
        raise ValueError("lock holder is required")
    current = read_lock(repo)
    if current and current["holder"] != holder:
        raise ValueError(f"model lock held by {current['family']} ({current['holder']})")
    if current and current["family"] != family:
        raise ValueError(f"model lock held by {current['family']} ({current['holder']})")
    doc = {"family": family, "holder": holder, "since": current["since"] if current else _now()}
    _write(_lock_path(repo), doc)
    return doc


def release_lock(repo: Path, holder: str) -> None:
    path = _lock_path(repo)
    if not path.is_file():
        return
    current = read_lock(repo)
    if current and current["holder"] != holder:
        return
    path.unlink()


def request_cancel(repo: Path, job_id: str) -> Path:
    if not job_id or job_id in (".", "..") or "/" in job_id or "\\" in job_id:
        raise ValueError("job id is required")
    path = wip_dir(repo) / "_studio" / "cancel" / f"{job_id}.json"
    _write(path, {"job": job_id, "at": _now()})
    return path
