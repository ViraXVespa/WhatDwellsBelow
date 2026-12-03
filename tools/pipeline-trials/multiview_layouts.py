"""The four-view compare layouts stay separate from the single-front body layout.

Held aside from pipeline check. Fold these trials into one pipeline selftest
when the pipeline is finished. This file does not call Comfy.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib"))

from media.pipeline import layouts  # noqa: E402


def main() -> list[str]:
    bad: list[str] = []
    body = layouts.hunyuan_body(
        "front.png", seed=3, prefix="pipeline/body", latent=4096, octree=256, steps=30, cfg=5.0, threshold=0.6,
    )
    if body["1"]["inputs"].get("ckpt_name") != "hunyuan_3d_v2.1.safetensors":
        bad.append("the body layout left the 2.1 checkpoint")
    if any(node["class_type"] == "Hunyuan3Dv2ConditioningMultiView" for node in body.values()):
        bad.append("the body layout took four views")
    views = layouts.hunyuan_multiview("f.png", "l.png", "b.png", "r.png", seed=4, prefix="pipeline/compare")
    if [views[str(nid)]["inputs"].get("image") for nid in (10, 11, 12, 13)] != ["f.png", "l.png", "b.png", "r.png"]:
        bad.append("the hunyuan multiview layout missed a picture")
    if views["1"]["inputs"].get("ckpt_name") != "hunyuan3d-dit-v2-mv_fp16.safetensors":
        bad.append("the hunyuan multiview layout is not the 2.0 checkpoint")
    if views["30"]["class_type"] != "Hunyuan3Dv2ConditioningMultiView" or views["20"]["inputs"].get("crop") != "none":
        bad.append("the hunyuan multiview layout is not four-view conditioning")
    if views["50"]["inputs"].get("cfg") != 7.5 or views["40"]["inputs"].get("resolution") != 3072 or "55" in views:
        bad.append("the hunyuan multiview layout changed the full checkpoint settings")
    turbo = layouts.hunyuan_multiview_turbo("f.png", "l.png", "b.png", "r.png", seed=5, prefix="pipeline/turbo")
    if turbo["1"]["inputs"].get("ckpt_name") != "hunyuan3d-dit-v2-mv-turbo_fp16.safetensors":
        bad.append("the turbo layout is not the turbo checkpoint")
    if (
        turbo["55"]["class_type"] != "FluxGuidance"
        or turbo["55"]["inputs"].get("guidance") != 3.5
        or turbo["55"]["inputs"].get("conditioning") != ["30", 0]
        or turbo["50"]["inputs"].get("positive") != ["55", 0]
        or turbo["50"]["inputs"].get("negative") != ["30", 1]
        or turbo["50"]["inputs"].get("cfg") != 4.0
    ):
        bad.append("the turbo layout did not keep FluxGuidance on the positive")
    saved = layouts.to_api(layouts.load("pixal-multiview"))
    pixal = layouts.pixal_multiview("f.png", "l.png", "b.png", "r.png", seed=3, prefix="pipeline/pixal")
    if saved["34"]["inputs"].get("seed") != 56 or saved["43"]["inputs"].get("seed") != 42 or saved["45"]["inputs"].get("seed") != 42:
        bad.append("the pixal layout did not keep the template seeds")
    if (
        pixal["1"]["inputs"].get("unet_name") != "pixal3d_multiview_int8_convrot.safetensors"
        or pixal["3"]["inputs"].get("vae_name") != "trellis_2_shape_vae_bf16.safetensors"
        or pixal["20"]["class_type"] != "Pixal3DMultiViewConditioning"
        or pixal["20"]["inputs"].get("fov") != 20.0
        or pixal["44"]["inputs"].get("target_resolution") != 1536
        or pixal["34"]["inputs"].get("seed") != 3
        or pixal["13"]["inputs"].get("image") != "r.png"
        or any("texture" in json.dumps(node) for node in pixal.values())
    ):
        bad.append("the pixal layout did not keep the shape chain")
    try:
        layouts.hunyuan_multiview("", "l.png", "b.png", "r.png", seed=1, prefix="pipeline/compare")
        bad.append("a multiview layout with no front plate was accepted")
    except ValueError:
        pass
    return bad


if __name__ == "__main__":
    problems = main()
    if problems:
        print("\n".join(problems))
        raise SystemExit(1)
    print("ok")
