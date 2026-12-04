"""One Klein edit from a source cell into a side T-pose.

Held aside from pipeline check. The graph is klein-pose.json. Picture is the
source cell, scaled up with nearest-neighbor so the pixels stay blocks. There
is no second picture and no second pass. The result is snapped back to the
256 source grid and the source palette.

The female bible is the baseline subject. The layout does not name her.
"""
from __future__ import annotations

import json
import sys
import traceback
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib"))

from media.pipeline import comfy_run, layouts, smooth  # noqa: E402

import pixel_pose  # noqa: E402

ROOT = pixel_pose.ROOT
OUT = ROOT / "data" / "pipeline" / "wip" / "gen" / "klein-pose"
LOG_PATH = OUT / "run.log"
STATE_PATH = OUT / "state.json"
SERVER = comfy_run.SERVER
SLOT = "left"
TAG = "side-klein"
_POSE = (
    "Edit Picture 1. Change only the pose. "
    "Picture 1 has one boot stepped ahead. Slide that boot back beside the other boot so the two boots overlap. "
    "Neither foot steps forward. "
    "Square the hips and the chest onto one side plane. Correct the source's slight turn. "
    "Do not turn the chest toward the camera. The torso stays one shoulder wide. "
    "Only one hand is visible. "
    "That hand is at the shoulder, facing the viewer at the camera, and the elbow is straight. "
    "It does not touch the scarf, the chest, or the coat. "
    "It does not reach the way the face looks. "
    "The other arm stays behind the body. Do not draw the other hand. "
    "Both legs are straight down, knees locked. "
)
_RELEASE = (
    "Sliding a boot is a pose change. The stepped boot in Picture 1 is not kept. "
    "Only one hand is visible. The other hand is not drawn."
)
_CAMERA = "The face looks to screen right. "


def emit(message: str) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    with LOG_PATH.open("a", encoding="utf-8") as handle:
        handle.write(message.rstrip() + "\n")
    print(message, flush=True)


def pose_prompt() -> str:
    return _POSE + _CAMERA + pixel_pose._KEEP + _RELEASE


def pose_negative() -> str:
    return pixel_pose._SIDE_NEGATIVE


def edit_workflow(reference: str) -> dict:
    return layouts.klein_pose(
        pose_prompt(),
        pose_negative(),
        seed=smooth._SEEDS[SLOT],
        prefix="pipeline/klein-pose-left",
        reference=reference,
    )


def load_state() -> dict:
    if not STATE_PATH.is_file():
        return {}
    return json.loads(STATE_PATH.read_text(encoding="utf-8"))


def save_state(state: dict) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    STATE_PATH.write_text(json.dumps(state, indent=2) + "\n", encoding="utf-8")


def cpu_check() -> list[str]:
    bad: list[str] = []
    prompt = pose_prompt()
    if "Change only the pose" not in prompt or "the same subject" not in prompt:
        bad.append("prompt does not keep the subject")
    if "Picture 2" in prompt or "pose diagram" in prompt:
        bad.append("prompt still asks for a second picture")
    if "female" in prompt.lower() or "Remove the hair" in prompt:
        bad.append("prompt names a character or strips the source")
    if "out to the sides" in prompt or "at the camera" not in prompt or "elbow is straight" not in prompt:
        bad.append("prompt still aims the arm along the face")
    if "does not touch the scarf" not in prompt or "Slide that boot back" not in prompt:
        bad.append("prompt can still leave the hand or the stepped boot")
    if "The stepped boot in Picture 1 is not kept" not in prompt or "Only one hand is visible" not in prompt:
        bad.append("prompt still keeps the stepped boot or a second hand")
    if "mitten" in prompt or "glove" in prompt or "points" in prompt or "both hands" in prompt:
        bad.append("prompt adds a hand covering or a second hand")
    if "hand on the scarf" not in pose_negative() or "glove" not in pose_negative():
        bad.append("negative still allows a hand on the scarf or a glove")
    try:
        layouts.klein_pose("Edit.", "blur", seed=1, prefix="pipeline/klein-pose", reference="")
        bad.append("a klein pose with no picture was accepted")
    except ValueError:
        pass
    workflow = edit_workflow("left.png")
    if workflow["14"]["inputs"].get("image") != "left.png":
        bad.append("Picture is not the source cell")
    if sum(1 for node in workflow.values() if node.get("class_type") == "LoadImage") != 1:
        bad.append("klein pose kept a second picture")
    if workflow["1"]["inputs"].get("unet_name") != "flux-2-klein-base-4b-fp8.safetensors":
        bad.append("klein pose is not the base 4B weight")
    if workflow["2"]["inputs"].get("type") != "flux2":
        bad.append("klein pose text encoder is not flux2")
    if workflow["6"]["inputs"].get("cfg") != 5.0:
        bad.append("klein pose cfg is not 5")
    if workflow["7"]["inputs"].get("sampler_name") != "euler":
        bad.append("klein pose sampler is not euler")
    if workflow["8"]["inputs"].get("steps") != 20:
        bad.append("klein pose is not 20 steps")
    if workflow["9"]["inputs"].get("width") != 1024 or workflow["9"]["inputs"].get("height") != 1024:
        bad.append("klein pose latent is not 1024")
    if workflow["11"]["inputs"].get("latent_image") != ["9", 0]:
        bad.append("klein pose does not start from the empty latent")
    if workflow["30"]["inputs"].get("latent") != ["15", 0]:
        bad.append("the reference latent is not the encoded picture")
    if workflow["10"]["inputs"].get("noise_seed") != smooth._SEEDS[SLOT]:
        bad.append("klein pose seed was not bound")
    return bad


def pose_left(state: dict) -> None:
    row = state.get(SLOT) or {}
    locked_path = OUT / "locked" / f"{SLOT}.png"
    if row.get("status") == "ok" and row.get("pose") == TAG and locked_path.is_file():
        emit(f"pose skip {SLOT}")
        emit("DONE klein")
        return
    source_path = OUT / "source" / f"{SLOT}.png"
    smooth.bible_cell(ROOT, SLOT, source_path)
    with Image.open(source_path) as source:
        sent = pixel_pose.scale_source(source)
        sent_path = OUT / "sent" / f"{SLOT}.png"
        sent_path.parent.mkdir(parents=True, exist_ok=True)
        sent.save(sent_path)
        source_image = source.convert("RGB")
    name = comfy_run.upload_image(SERVER, sent_path)
    workflow = edit_workflow(name)
    raw_path = OUT / "raw" / f"{SLOT}.png"
    emit(f"PHASE klein {SLOT}")
    emit(f"start {SLOT} seed={smooth._SEEDS[SLOT]} cfg={workflow['6']['inputs']['cfg']}")
    comfy_run.run(SERVER, workflow, raw_path, timeout=1800)
    with Image.open(raw_path) as raw:
        size = raw.size
        locked = pixel_pose.pixel_lock(raw, source_image)
    locked_path.parent.mkdir(parents=True, exist_ok=True)
    locked.save(locked_path)
    state[SLOT] = {
        "status": "ok",
        "pose": TAG,
        "raw": f"{size[0]}x{size[1]}",
        "locked": f"{pixel_pose.SIZE}x{pixel_pose.SIZE}",
    }
    save_state(state)
    emit(f"pose saved {SLOT} raw={size[0]}x{size[1]}")
    emit("DONE klein")


def run() -> int:
    problems = cpu_check()
    if problems:
        for line in problems:
            emit(f"FAIL check {line}")
        return 1
    emit("check ok")
    busy = pixel_pose.queue_busy()
    if busy:
        emit(f"FAIL {busy}")
        return 1
    comfy_run.bind(ROOT)
    pose_left(load_state())
    return 0


def main() -> int:
    if len(sys.argv) > 1 and sys.argv[1] == "check":
        problems = cpu_check()
        if problems:
            for line in problems:
                print(line)
            return 1
        print("ok")
        return 0
    if len(sys.argv) > 1 and sys.argv[1] != SLOT:
        print("klein pose runs left only")
        return 1
    try:
        return run()
    except Exception:
        emit("FAIL klein crashed")
        emit(traceback.format_exc())
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
