"""Enemy still references, mesh choice, rig probe, and video seed text.

Held aside from pipeline check. This file does not queue Comfy, does not
launch a rigger, and does not make a clip.
"""
from __future__ import annotations

import sys
import tempfile
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib"))

from media.pipeline import factory, layouts, rig, store  # noqa: E402
from media.studio import registry as studio_registry  # noqa: E402
from media.studio.sim import SimBackend  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]


def _encodes(api: dict) -> list[dict]:
    return [node["inputs"] for node in api.values() if node.get("class_type") == "TextEncodeQwenImage21"]


def _loads(api: dict) -> list[dict]:
    return [node for node in api.values() if node.get("class_type") == "LoadImage"]


def _prompt(api: dict) -> str:
    rows = _encodes(api)
    for row in rows:
        text = str(row.get("prompt") or "")
        if text.startswith("Picture 1"):
            return text
    return str(rows[0].get("prompt") or "") if rows else ""


def main() -> list[str]:
    bad: list[str] = []
    if not hasattr(SimBackend, "_sim_rig") or not hasattr(SimBackend, "_sim_i2v"):
        bad.append("studio simulate is missing rig or i2v")
    bad.extend(studio_registry.check())
    default = layouts.mesh_spec(None)
    if default["views"] != ("front",) or default["family"] != "hunyuan" or default["layout"] != "hunyuan-body":
        bad.append(f"default mesh is {default['id']} {default['layout']} {default['family']}")
    multi = layouts.mesh_spec("hunyuan-mv")
    turbo = layouts.mesh_spec("hunyuan-mv-turbo")
    pixal = layouts.mesh_spec("pixal")
    if multi["family"] != turbo["family"] or multi["family"] != "hunyuan-mv":
        bad.append("multi-view layouts do not share the hunyuan-mv family")
    if multi["layout"] == turbo["layout"] or pixal["family"] != "pixal":
        bad.append("four-view layouts collapsed")
    if pixal["views"] != ("front", "left", "back", "right"):
        bad.append("pixal views changed")
    for name in ("hi3d", "direct3d"):
        try:
            layouts.mesh_spec(name)
        except ValueError:
            pass
        else:
            bad.append(f"{name} was offered as a mesh layout")
    try:
        layouts.mesh_graph("hunyuan", {"front": "a.png"}, seed=1, prefix="pipeline/x")
    except ValueError as exc:
        if "four-view" not in str(exc):
            bad.append(f"one-front graph said {exc}")
    else:
        bad.append("the one-front body built a four-view graph")

    recipe = factory.load_recipe(ROOT, "enemy", "description")
    doc = {"id": "goblin", "type": "enemy"}
    lead = factory.foe_lead(True)
    wired = factory.graph_for(
        ROOT, doc, recipe, step="description", seed=3, prompt=None, negative=None, steps=None,
        reference=["creature.png", "style.png"], preface=lead, match_size=False,
    )
    spoken = _prompt(wired)
    if not spoken.startswith(lead) or "fully equipped" not in spoken or "magenta" not in spoken:
        bad.append("enemy description dropped the creature lead or the recipe")
    if any(row.get("resolution") == 0 for row in _encodes(wired)):
        bad.append("enemy description matched the reference size")
    if any(row.get("resolution") != store.PICTURE for row in _encodes(wired)):
        bad.append("enemy description did not use the picture size")
    sampler = next(node for node in wired.values() if node["class_type"] == "KSampler")
    neg_inputs = wired[sampler["inputs"]["negative"][0]]["inputs"]
    if sampler["inputs"]["negative"][0] == sampler["inputs"]["positive"][0]:
        bad.append("the foe negative encode is the picture encode")
    if "vae" in neg_inputs or any(key.startswith("images.") for key in neg_inputs):
        bad.append("the foe negative encode was shown a picture")
    pos_inputs = wired[sampler["inputs"]["positive"][0]]["inputs"]
    if "vae" not in pos_inputs or not any(key.startswith("images.") for key in pos_inputs):
        bad.append("the foe positive encode has no picture")
    if "pixel art" in str(neg_inputs.get("prompt")):
        bad.append("a sprite still bans pixel art")
    if len(_loads(wired)) != 2:
        bad.append(f"enemy description kept {len(_loads(wired))} pictures")
    plain = factory.graph_for(
        ROOT, doc, recipe, step="description", seed=3, prompt=None, negative=None, steps=None,
    )
    bare = str(plain["4"]["inputs"]["prompt"])
    if "magenta" not in bare or bare.startswith("Picture 1"):
        bad.append("enemy description without a reference changed")
    custom = factory.graph_for(
        ROOT, doc, recipe, step="description", seed=3, prompt="A taller goblin.", negative=None, steps=None,
        reference=["creature.png"], preface=lead, match_size=False,
    )
    overridden = _prompt(custom)
    if not overridden.startswith(lead) or "A taller goblin." not in overridden:
        bad.append("a prompt override dropped the creature lead")

    plan = factory.foe_plan(ROOT, "goblin")
    sprite = plan["sprite"]
    if sprite is None or not sprite.is_file() or "wip" in sprite.as_posix():
        bad.append("goblin has no live roster sprite")
    elif sprite.name != "idle_down.png" or plan["cells"] != ("front", "left", "right"):
        bad.append("goblin still did not keep the sprite and three style cells")
    if "Picture 1" not in plan["lead"] or "Do not copy the person" not in plan["lead"] or "neckband" in plan["lead"]:
        bad.append("goblin style lead changed")
    if sprite is not None:
        stamp = sprite.stat().st_mtime_ns
        with tempfile.TemporaryDirectory(prefix="wdb-enemy-path-") as tmp:
            files = factory.foe_files(ROOT, "goblin", Path(tmp))
            if not files or files[0] != sprite or sprite.stat().st_mtime_ns != stamp:
                bad.append("the live sprite was rewritten")
            elif any(not path.name.endswith("-keyed.png") for path in files[1:]):
                bad.append("style cells were not keyed")
            plate = factory.creature_plate(sprite, Path(tmp) / "creature-plate.png")
            with Image.open(plate) as im:
                if im.size != (store.PICTURE, store.PICTURE) or im.mode != "RGB":
                    bad.append(f"creature plate is {im.size} {im.mode}")
            if sprite.stat().st_mtime_ns != stamp:
                bad.append("the creature plate wrote the live sprite")
    with tempfile.TemporaryDirectory(prefix="wdb-enemy-still-") as tmp:
        foe = store.create_subject(Path(tmp), "enemy", "Gob")
        paths = factory.make_still(Path(tmp), foe["id"], "description", count=1, dry=True)
        if len(paths) != 1 or "description-front-still" not in paths[0].name:
            bad.append(f"foe still name {paths[0].name if paths else 'missing'}")
    clip = factory.foe_clip_prompt("walk", "down")
    if "neckband" in clip or "burgundy" in clip or "person" not in clip:
        bad.append("enemy clip prompt used a character line")
    bad.extend(rig.selftest())
    return bad


if __name__ == "__main__":
    problems = main()
    if problems:
        print("\n".join(problems))
        raise SystemExit(1)
    print("ok")
