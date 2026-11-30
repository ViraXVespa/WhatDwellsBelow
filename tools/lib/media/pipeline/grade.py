"""Numeric compare grade for one overlay or side-by-side.

Qwen3-VL scores five axes from 0 to 4. Proportion or silhouette at 2 or below
marks a rebuild. This module does not write a mesh and does not start Comfy.
The caller frees Comfy first and stops the model after the batch.

#FF0000 is the source frame. #00FF00 is the clay render. #FFFF00 is a pixel
where those borders land together. Hair, cloth, boots, and weapons are ignored.
"""
from __future__ import annotations

import json
from pathlib import Path

from . import vision_review

AXES = ("stance", "silhouette", "proportion", "parts", "facing")
# A 2 is only partly there. Those two axes are the body-file trigger.
WEAK = 2

ASK = """Grade the clay figure against the game sprite in this comparison.
Reply with one JSON object and nothing else:
{"scores":{"stance":0,"silhouette":0,"proportion":0,"parts":0,"facing":0},"notes":"one sentence"}
Each score is an integer from 0 to 4.
0 means absent or opposite. 1 means wrong. 2 means partly there. 3 means close. 4 means a match.

#FF0000 red follows the keyed silhouette of the source sprite.
#00FF00 green follows the keyed silhouette of the clay render.
#FFFF00 yellow is a pixel where those two edges land together.
The border is the outline of the opaque pixels. It is not a rectangle.

stance: pose and weight, including the arms and the legs.
silhouette: the outer body shape.
proportion: head, torso, and limb length and thickness.
parts: hands, feet, and joints point the same way.
facing: the nose points the same way as the sprite.

Ignore hair, cloth, coats, boots, and weapons. They are not on the clay body.
A coat or a boot that sticks past the nude body is not a miss.
A head, hand, or foot that is the wrong size or the wrong way is a miss.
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
    if not image.is_file():
        raise ValueError(f"no image {image}")
    reply = vision_review._ask(host, model, image, ASK, timeout, "scores")
    parsed = parse_grade(reply)
    parsed["image"] = str(image)
    parsed["model"] = model
    return parsed


def selftest() -> list[str]:
    bad: list[str] = []
    for hex_color in ("#FF0000", "#00FF00", "#FFFF00"):
        if hex_color not in ASK:
            bad.append(f"grade prompt dropped {hex_color}")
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
    return bad
