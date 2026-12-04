"""Subject workflows and the tile, frame, restack, and sound layouts.

Held aside from pipeline check. Fold this into one pipeline selftest when
the pipeline is finished. This file does not call Comfy and does not queue.
"""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib"))

from media.pipeline import factory, layouts, store  # noqa: E402


def _nodes(api: dict, class_type: str) -> list[dict]:
    return [node["inputs"] for node in api.values() if node.get("class_type") == class_type]


def _stars(name: str) -> list:
    doc = layouts.load(name)
    return [link for link in (doc.get("links") or []) if len(link) > 5 and link[5] == "*"]


def main() -> list[str]:
    bad: list[str] = []
    if tuple(store.TYPES) != layouts.SUBJECT_TYPES:
        bad.append("subject workflows do not match the content types")
    for type_name in store.TYPES:
        still_name = layouts.subject_layout(type_name)
        edit_name = layouts.subject_layout(type_name, edit=True)
        still = layouts.load(still_name)
        edit = layouts.load(edit_name)
        if still.get("id") != still_name or edit.get("id") != edit_name:
            bad.append(f"{type_name} workflow id does not match the file")
    saved = layouts.to_api(layouts.load("subject-enemy"))
    kept = layouts.qwen_still(
        "One enemy.", "blur", seed=1, prefix="pipeline/enemy",
        layout="subject-enemy", unet=None, steps=None, cfg=None,
    )
    if _nodes(kept, "UNETLoader") != _nodes(saved, "UNETLoader"):
        bad.append("a subject still replaced the saved unet")
    if _nodes(kept, "KSampler")[0].get("steps") != _nodes(saved, "KSampler")[0].get("steps"):
        bad.append("a subject still replaced the saved steps")
    if _nodes(kept, "KSampler")[0].get("cfg") != _nodes(saved, "KSampler")[0].get("cfg"):
        bad.append("a subject still replaced the saved cfg")
    over = layouts.qwen_still(
        "One enemy.", "blur", seed=1, prefix="pipeline/enemy",
        layout="subject-enemy", unet=None, steps=4, cfg=None,
    )
    if _nodes(over, "KSampler")[0].get("steps") != 4:
        bad.append("a passed step count did not reach the sampler")
    recipe = {
        "prompt": "The fully equipped design of this creature, front view.",
        "negative": "extra subject",
    }
    built = factory.graph_for(
        Path("."), {"id": "goblin", "type": "enemy", "name": "Goblin"}, recipe,
        step="description", seed=1, prompt=None, negative=None, steps=None,
    )
    spoken = " ".join(str(value) for node in built.values() for value in node.get("inputs", {}).values())
    if recipe["prompt"] not in spoken:
        bad.append("the enemy still did not keep the recipe prompt")
    if _nodes(built, "UNETLoader") != _nodes(saved, "UNETLoader"):
        bad.append("the enemy still did not keep the file unet")
    scaled = layouts.tile("A floor.", "text", seed=1, prefix="pipeline/tile", width=64, height=96)
    scale = _nodes(scaled, "ImageScale")
    if len(scale) != 1 or scale[0].get("width") != 64 or scale[0].get("height") != 96:
        bad.append("tile width and height did not bind")
    if scale and scale[0].get("upscale_method") != "nearest-exact":
        bad.append("tile scale is not nearest")
    if _stars("tile"):
        bad.append("tile.json has an unbound link")
    framed = layouts.frames("Next.", "blur", seed=2, prefix="pipeline/frame", reference="plate.png")
    loaders = [node for node in framed.values() if node.get("class_type") == "LoadImage"]
    if len(loaders) != 1 or loaders[0]["inputs"].get("image") != "plate.png":
        bad.append("a frame did not keep its picture")
    titles = layouts.picture_titles("restack")
    if len(titles) != 12 or titles[0] != "Picture" or titles[1] != "Picture 2":
        bad.append("restack does not have 12 picture slots")
    stacked = layouts.restack([f"{index}.png" for index in range(12)], prefix="pipeline/restack")
    modes = [
        node["inputs"].get("mode")
        for node in stacked.values()
        if node.get("class_type") == "PorterDuffImageComposite"
    ]
    if not modes or any(mode != "SRC_OVER" for mode in modes):
        bad.append("restack is not source-over")
    if _stars("restack"):
        bad.append("restack.json has an unbound link")
    heard = layouts.to_api(layouts.load("audio"))
    ckpt = _nodes(heard, "CheckpointLoaderSimple")
    if len(ckpt) != 1 or ckpt[0].get("ckpt_name") != "stable_audio_3.safetensors":
        bad.append("audio.json is not the Stable Audio 3 checkpoint")
    short = layouts.audio("A hit.", "music", seed=1, prefix="pipeline/audio", seconds=3)
    seconds = _nodes(short, "EmptyLatentAudio") + _nodes(short, "ConditioningStableAudio")
    if len(seconds) != 2 or any(row.get("seconds", row.get("seconds_total")) != 3 for row in seconds):
        bad.append("sound length did not bind both audio nodes")
    if _stars("audio"):
        bad.append("audio.json has an unbound link")
    return bad


if __name__ == "__main__":
    problems = main()
    if problems:
        print("\n".join(problems))
        raise SystemExit(1)
    print("ok")
