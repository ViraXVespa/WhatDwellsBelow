"""Pose a source cell into a T-pose without redrawing the subject.

Held aside from pipeline check. The graph is pose.json. Picture 1 is the
source cell, scaled up with nearest-neighbor so the pixels stay blocks. The
edit changes the pose only. The result is snapped back to the 256 source grid
and the source palette.

The female bible is the baseline subject. The layout does not name her. An
enemy uses the same graph with its own cells. Other still models wait until
this Qwen pose holds all four views.

Later removals are the baseline's own subjects, one at a time. They are not
this run. Order: hair, coat, neckband, boots, pants, eyes, brows, nose, mouth, ears.
"""
from __future__ import annotations

import json
import sys
import traceback
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib"))

from media.pipeline import comfy_run, layouts, smooth  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "data" / "pipeline" / "wip" / "gen" / "pixel-pose"
LOG_PATH = OUT / "run.log"
STATE_PATH = OUT / "state.json"
SERVER = comfy_run.SERVER
SIZE = 256
SCALE = 4
SLOTS = ("front", "left", "right", "back")
# Outside in. Each id is an existing subject. This run does not remove them.
PEEL = (
    "female-hair",
    "female-coat",
    "female-neckband",
    "female-boots",
    "female-pants",
    "female-eyes",
    "female-brows",
    "female-nose",
    "female-mouth",
    "female-ears",
)
_KEEP = (
    "Keep the same subject, the same parts, the same colors, and the same camera. "
    "Each source pixel is a 4 by 4 block. Keep those blocks, the hard edges, and the flat colors. "
    "Keep the flat background color already in Picture 1. "
    "Do not add lighting, gradients, shadows, highlights, or smooth surfaces. "
    "Do not remove anything."
)
_POSE_FRONT = (
    "Edit Picture 1. Change only the pose. "
    "Put the figure in a T-pose. Both arms are straight out to the sides, horizontal, elbows locked. "
    "The legs are straight and the feet are apart. "
)
_POSE_SIDE = (
    "Edit Picture 1. Change only the pose. "
    "Picture 2 is a pose diagram. Match its pose. Do not copy its lines, its shapes, or its background. "
    "Square the hips and the chest onto one side plane. Correct the source's slight turn. "
    "Do not turn the chest toward the camera. The torso stays one shoulder wide. "
    "Picture 1 hides the far arm. Draw that arm. "
    "It leaves the far shoulder and extends straight back, horizontal, away from the face, and ends in a blunt mitten hand. "
    "The near arm extends forward, horizontal, the way the face looks, and ends in a blunt mitten hand. "
    "The two arms extend opposite ways. The far arm stays behind the torso and does not swing around to the front. "
    "Both legs are straight down, knees locked. "
    "The feet sit together under the hips. Neither foot steps forward. "
)
_POSE_BACK = (
    "Edit Picture 1. Change only the pose. "
    "Put the figure in a T-pose seen from behind. Both arms are straight out to the sides, horizontal, elbows locked. "
    "The legs are straight and the feet are apart. "
)
_CAMERA = {
    "front": "Keep the figure facing the camera. ",
    "left": "The face looks to screen right. ",
    "right": "The face looks to screen left. ",
    "back": "Keep the strict back view. The face stays hidden. Do not turn the figure around. Do not show the chest. ",
}
_NEGATIVE = (
    "photorealistic, smooth gradient, studio light, soft shadow, highlight, "
    "3d render, blur, anti-alias, different subject, removed parts"
)
_SIDE_NEGATIVE = (
    _NEGATIVE
    + ", front view, three-quarter view, chest facing the camera, missing arm, only one arm"
    + ", stride, walking pose, foot stepped forward, pointing finger, index finger, line drawing"
)
# The encode node returns an empty latent, and the picture is a reference on the
# conditioning. Denoise below 1 samples that empty latent and leaves the source.
_POSE_TAG = {
    "front": "front-arms",
    "back": "back-arms",
    "left": "side-chart",
    "right": "side-chart",
}


def emit(message: str) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    with LOG_PATH.open("a", encoding="utf-8") as handle:
        handle.write(message.rstrip() + "\n")
    print(message, flush=True)


def pose_prompt(slot: str) -> str:
    body = {"front": _POSE_FRONT, "back": _POSE_BACK, "left": _POSE_SIDE, "right": _POSE_SIDE}.get(slot)
    if body is None:
        raise ValueError(f"unknown T-pose slot {slot}")
    return body + _CAMERA[slot] + _KEEP


def pose_negative(slot: str) -> str:
    if slot in ("left", "right"):
        return _SIDE_NEGATIVE
    if slot not in _CAMERA:
        raise ValueError(f"unknown T-pose slot {slot}")
    return _NEGATIVE


def edit_workflow(slot: str, reference: str, pose_guide: str | None = None) -> dict:
    return layouts.pose_edit(
        pose_prompt(slot),
        pose_negative(slot),
        seed=smooth._SEEDS[slot],
        prefix=f"pipeline/pose-{slot}",
        reference=reference,
        pose_guide=pose_guide,
    )


def _side_chart() -> Image.Image:
    """Profile facing screen right. The far arm leaves the back and extends left."""
    size = SIZE * SCALE
    image = Image.new("RGB", (size, size), (255, 255, 255))
    draw = ImageDraw.Draw(image)
    ink = (0, 0, 0)
    draw.ellipse([450, 120, 620, 290], outline=ink, width=16)
    draw.polygon([(600, 185), (700, 210), (595, 235)], fill=ink)
    draw.ellipse([545, 165, 580, 200], outline=ink, width=10)
    draw.rounded_rectangle([450, 290, 620, 720], radius=24, outline=ink, width=16)
    draw.rectangle([620, 330, 920, 400], outline=ink, width=16)
    draw.rectangle([920, 315, 980, 415], outline=ink, width=16)
    draw.rectangle([70, 300, 450, 370], outline=ink, width=16)
    draw.rectangle([30, 285, 70, 385], outline=ink, width=16)
    draw.rectangle([490, 720, 580, 900], outline=ink, width=16)
    draw.rectangle([490, 880, 700, 970], outline=ink, width=16)
    return image


def pose_chart(slot: str) -> Image.Image:
    """A side T diagram. It is not a character. The right view is the left view mirrored."""
    if slot not in ("left", "right"):
        raise ValueError(f"pose diagram is for a side view, not {slot}")
    chart = _side_chart()
    if slot == "right":
        return chart.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    return chart


def block_mode(image: Image.Image, size: int) -> Image.Image:
    """One color per source pixel. The color is the one that fills most of that block."""
    image = image.convert("RGB")
    width, height = image.size
    if width < size or height < size:
        return image.resize((size, size), Image.Resampling.NEAREST)
    block_w = width // size
    block_h = height // size
    fitted = image.resize((block_w * size, block_h * size), Image.Resampling.NEAREST)
    src = fitted.load()
    out = Image.new("RGB", (size, size))
    dst = out.load()
    for y in range(size):
        for x in range(size):
            counts: dict[tuple[int, int, int], int] = {}
            for by in range(block_h):
                for bx in range(block_w):
                    color = src[x * block_w + bx, y * block_h + by]
                    counts[color] = counts.get(color, 0) + 1
            dst[x, y] = max(counts, key=counts.get)
    return out


def palette_of(source: Image.Image) -> list[tuple[int, int, int]]:
    image = source.convert("RGB")
    if image.size != (SIZE, SIZE):
        raise ValueError(f"source palette needs {SIZE}x{SIZE}")
    pixels = image.load()
    found: set[tuple[int, int, int]] = set()
    for y in range(SIZE):
        for x in range(SIZE):
            found.add(pixels[x, y])
    if not found:
        raise ValueError("source palette is empty")
    return list(found)


def nearest_color(
    color: tuple[int, int, int], palette: list[tuple[int, int, int]]
) -> tuple[int, int, int]:
    red, green, blue = color
    best = palette[0]
    best_distance = (red - best[0]) ** 2 + (green - best[1]) ** 2 + (blue - best[2]) ** 2
    for item in palette[1:]:
        distance = (red - item[0]) ** 2 + (green - item[1]) ** 2 + (blue - item[2]) ** 2
        if distance < best_distance:
            best = item
            best_distance = distance
            if distance == 0:
                break
    return best


def pixel_lock(image: Image.Image, source: Image.Image) -> Image.Image:
    """Drop lighting. The pose stays on the source grid, in the source colors."""
    reduced = block_mode(image, SIZE)
    palette = palette_of(source)
    src = reduced.load()
    out = Image.new("RGB", (SIZE, SIZE))
    dst = out.load()
    for y in range(SIZE):
        for x in range(SIZE):
            dst[x, y] = nearest_color(src[x, y], palette)
    return out


def scale_source(source: Image.Image) -> Image.Image:
    return source.convert("RGB").resize((SIZE * SCALE, SIZE * SCALE), Image.Resampling.NEAREST)


def load_state() -> dict:
    if not STATE_PATH.is_file():
        return {"poses": {}}
    return json.loads(STATE_PATH.read_text(encoding="utf-8"))


def save_state(state: dict) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    STATE_PATH.write_text(json.dumps(state, indent=2) + "\n", encoding="utf-8")


def queue_busy() -> str:
    try:
        with urllib.request.urlopen(SERVER.rstrip("/") + "/queue", timeout=30) as resp:
            body = json.loads(resp.read())
    except Exception as exc:
        return f"queue check failed: {exc}"
    running = body.get("queue_running") or []
    pending = body.get("queue_pending") or []
    if running or pending:
        return f"Comfy queue is not empty running={len(running)} pending={len(pending)}"
    return ""


def cpu_check() -> list[str]:
    bad: list[str] = []
    for slot in SLOTS:
        prompt = pose_prompt(slot)
        if "Change only the pose" not in prompt or "the same subject" not in prompt:
            bad.append(f"{slot} prompt does not keep the subject")
        if "female" in prompt.lower() or "Remove the hair" in prompt or "A female chest with breasts" in prompt:
            bad.append(f"{slot} prompt names a character or strips the source")
    if "out to the sides" not in pose_prompt("front"):
        bad.append("front prompt lost the wide arms")
    for slot in ("left", "right"):
        prompt = pose_prompt(slot)
        if "out to the sides" in prompt or "Draw that arm" not in prompt or "extends straight back" not in prompt:
            bad.append(f"{slot} prompt still asks for a front pose")
        if "Picture 2 is a pose diagram" not in prompt or "points" in prompt:
            bad.append(f"{slot} prompt has no pose diagram, or it still says points")
        if "one foot behind the other" in prompt or "Neither foot steps forward" not in prompt:
            bad.append(f"{slot} prompt keeps the source stride")
        if "three-quarter view" not in pose_negative(slot):
            bad.append(f"{slot} negative still allows a turned chest")
        if "only one arm" not in pose_negative(slot) or "both shoulders" in pose_negative(slot):
            bad.append(f"{slot} negative drops the far arm")
        if "foot stepped forward" not in pose_negative(slot) or "pointing finger" not in pose_negative(slot):
            bad.append(f"{slot} negative still allows a stride or a pointing hand")
    back = pose_prompt("back")
    if "face stays hidden" not in back or "Do not show the chest" not in back or "from behind" not in back:
        bad.append("back prompt can turn the figure around")
    for slot in ("left", "front"):
        workflow = edit_workflow(slot, f"{slot}.png")
        if workflow["5"]["inputs"].get("denoise") != 1.0:
            bad.append(f"{slot} edit denoise is not 1")
    guided = edit_workflow("left", "left.png", pose_guide="guide.png")
    if guided["5"]["inputs"].get("denoise") != 1.0:
        bad.append("side pose diagram changed the denoise")
    if guided.get("8", {}).get("inputs", {}).get("image") != "left.png":
        bad.append("Picture 1 is not the source cell")
    if guided.get("10", {}).get("inputs", {}).get("image") != "guide.png":
        bad.append("Picture 2 is not the pose diagram")
    if "11" in guided or "12" in guided:
        bad.append("unused pictures stayed on the side pose")
    left_chart = pose_chart("left")
    right_chart = pose_chart("right")
    if left_chart.size != (SIZE * SCALE, SIZE * SCALE) or left_chart.tobytes() == right_chart.tobytes():
        bad.append("side pose diagrams are the wrong size or match each other")
    pixels = left_chart.load()
    width, _height = left_chart.size
    left_ink = right_ink = 0
    for y in range(300, 420):
        for x in range(width):
            if pixels[x, y] != (255, 255, 255):
                if x < width // 2:
                    left_ink += 1
                else:
                    right_ink += 1
    if left_ink < 100 or right_ink < 100:
        bad.append("left pose diagram is missing an arm")
    if PEEL[0] != "female-hair" or PEEL[-1] != "female-ears" or len(PEEL) != 10:
        bad.append("peel order changed")
    source = Image.new("RGB", (SIZE, SIZE), (255, 0, 255))
    source.putpixel((1, 1), (120, 20, 40))
    big = scale_source(source)
    pixels = big.load()
    for y in range(SCALE):
        for x in range(SCALE):
            pixels[SCALE + x, SCALE + y] = (200, 80, 90)
    pixels[0, 0] = (180, 40, 200)
    locked = pixel_lock(big, source)
    if locked.size != (SIZE, SIZE):
        bad.append(f"lock size {locked.size}")
    if locked.getpixel((0, 0)) != (255, 0, 255):
        bad.append("magenta block was not snapped to the source plate")
    if locked.getpixel((1, 1)) != (120, 20, 40):
        bad.append("source color was not the majority of its block")
    colors = {locked.getpixel((x, y)) for x in range(SIZE) for y in range(SIZE)}
    if colors - {(255, 0, 255), (120, 20, 40)}:
        bad.append("lock invented a color")
    return bad


def pose_all(state: dict, slots: tuple[str, ...]) -> None:
    poses = state.setdefault("poses", {})
    emit("PHASE pose " + " ".join(slots))
    for slot in slots:
        row = poses.get(slot) or {}
        locked_path = OUT / "locked" / f"{slot}.png"
        if slot == "front" and row.get("status") == "ok" and "pose" not in row and locked_path.is_file():
            row["pose"] = _POSE_TAG["front"]
            poses[slot] = row
            save_state(state)
        if row.get("status") == "ok" and row.get("pose") == _POSE_TAG[slot] and locked_path.is_file():
            emit(f"pose skip {slot}")
            continue
        source_path = OUT / "source" / f"{slot}.png"
        smooth.bible_cell(ROOT, slot, source_path)
        with Image.open(source_path) as source:
            sent = scale_source(source)
            sent_path = OUT / "sent" / f"{slot}.png"
            sent_path.parent.mkdir(parents=True, exist_ok=True)
            sent.save(sent_path)
            source_image = source.convert("RGB")
        name = comfy_run.upload_image(SERVER, sent_path)
        guide_name = None
        if slot in ("left", "right"):
            chart_path = OUT / "sent" / f"{slot}-pose.png"
            pose_chart(slot).save(chart_path)
            guide_name = comfy_run.upload_image(SERVER, chart_path)
        seed = smooth._SEEDS[slot]
        workflow = edit_workflow(slot, name, pose_guide=guide_name)
        raw_path = OUT / "raw" / f"{slot}.png"
        emit(f"start {slot} seed={seed} denoise={workflow['5']['inputs']['denoise']}")
        comfy_run.run(SERVER, workflow, raw_path, timeout=1800)
        with Image.open(raw_path) as raw:
            size = raw.size
            locked = pixel_lock(raw, source_image)
        locked_path.parent.mkdir(parents=True, exist_ok=True)
        locked.save(locked_path)
        poses[slot] = {
            "status": "ok",
            "pose": _POSE_TAG[slot],
            "raw": f"{size[0]}x{size[1]}",
            "locked": f"{SIZE}x{SIZE}",
            "denoise": workflow["5"]["inputs"]["denoise"],
        }
        save_state(state)
        emit(f"pose saved {slot} raw={size[0]}x{size[1]}")
    emit("DONE pose")


def run() -> int:
    problems = cpu_check()
    if problems:
        for line in problems:
            emit(f"FAIL check {line}")
        return 1
    emit("check ok")
    busy = queue_busy()
    if busy:
        emit(f"FAIL {busy}")
        return 1
    comfy_run.bind(ROOT)
    state = load_state()
    pose_all(state, chosen_slots(sys.argv[1:]))
    return 0


def chosen_slots(argv: list[str]) -> tuple[str, ...]:
    picked = [item for item in argv if item in SLOTS]
    if not picked:
        return SLOTS
    return tuple(picked)


def main() -> int:
    if len(sys.argv) > 1 and sys.argv[1] == "check":
        problems = cpu_check()
        if problems:
            for line in problems:
                print(line)
            return 1
        print("ok")
        return 0
    try:
        return run()
    except Exception:
        emit("FAIL pose crashed")
        emit(traceback.format_exc())
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
