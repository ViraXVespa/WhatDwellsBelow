"""A repeated proportion miss edits the new still and states this view's reference.

Held aside from pipeline check. Fold these trials into one pipeline selftest
when the pipeline is finished. This file does not call Comfy.
"""
from __future__ import annotations

import json
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib"))

from media.pipeline import proportion, tune  # noqa: E402


def main() -> list[str]:
    bad: list[str] = []
    workflow = {
        "4": {"class_type": "TextEncodeQwenImage21", "inputs": {
            "clip": ["1", 0], "vae": ["3", 0],
            "prompt": "Body.", "negative_prompt": "blur",
            "images.image_1": ["8", 0],
        }},
        "5": {"class_type": "KSampler", "inputs": {"seed": 11, "cfg": 1.5, "positive": ["4", 0]}},
        "7": {"class_type": "SaveImage", "inputs": {"filename_prefix": "pipeline/side"}},
        "8": {"class_type": "LoadImage", "inputs": {"image": "front.png"}},
    }
    with tempfile.TemporaryDirectory(prefix="pipeline-trial-") as tmp:
        root = Path(tmp)
        checks = root / "data" / "pipeline" / "prompts"
        checks.mkdir(parents=True)
        doc = {
            "schema": "wdb.pipeline.vision-checks/1",
            "roles": {"side": {"flow": "prompt", "checks": [{"id": "proportion_mismatch", "fail_if": "A width drifted."}]}},
            "fix_library": {
                "proportion_mismatch": {
                    "add": "Match the head, thigh, and calf widths of the other views of this pose.",
                    "negative": "other views",
                },
            },
        }
        (checks / "vision-checks.json").write_text(json.dumps(doc), encoding="utf-8")
        image = root / "start.png"
        image.write_bytes(b"start")
        gates = proportion.gates_for({
            "measures": [
                {"id": "head", "view": "front", "min": 0.73, "max": 1.20},
                {"id": "thigh", "view": "front", "min": 0.44, "max": 0.50},
                {"id": "calf", "view": "front", "max": 0.32},
            ],
        })
        reviews = [
            _miss(0.76),
            _miss(0.90),
            {"verdict": "pass", "failed": [], "checks": []},
        ]
        prompts: list[str] = []
        images: list[str] = []
        negatives: list[str] = []

        def review(_path: Path) -> dict:
            return reviews.pop(0)

        def generate(patched: dict, turn: int, dest: Path) -> Path:
            prompts.append(patched["4"]["inputs"]["prompt"])
            negatives.append(patched["4"]["inputs"]["negative_prompt"])
            images.append(patched["8"]["inputs"]["image"])
            dest.write_bytes(f"turn{turn}".encode("ascii"))
            return dest

        report = tune.run_tune(
            root, image, "side", workflow, root / "drift", review, generate, turns=4, gates=gates,
        )
        first = prompts[0] if prompts else ""
        second = prompts[1] if len(prompts) > 1 else ""
        if report["status"] != "pass" or report["turns"] != 2:
            bad.append(f"a reference miss did not iterate ({report['status']} {report['turns']})")
        if images != ["turn-0.png", "turn-1.png"]:
            bad.append(f"a reference miss did not edit the new still ({images})")
        if (
            "0.76" not in first
            or "1.00" not in first
            or "a little larger" not in first
            or "this view" not in first
            or "other views" in first
            or "thigh" in first
            or "calf" in first
            or any("other views" in text for text in negatives)
        ):
            bad.append(f"the reference sentence did not replace the other-views line ({first})")
        if "0.90" not in second or "0.76" in second:
            bad.append(f"the next miss did not read the new head ({second})")
    return bad


def _miss(head: float) -> dict:
    return {
        "verdict": "fail",
        "failed": ["proportion_mismatch"],
        "checks": [],
        "proportion": {
            "view": "front",
            "failed": ["proportion_mismatch"],
            "head_ratio": head,
            "thigh_ratio": 0.47,
            "calf_ratio": 0.26,
            "reference": {"head_ratio": 1.00},
        },
    }


if __name__ == "__main__":
    problems = main()
    if problems:
        print("\n".join(problems))
        raise SystemExit(1)
    print("ok")
