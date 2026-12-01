"""Render a clip from a posed blend. The blend file is not saved.

Turnaround orbits the camera. Neutral renders one camera and copies that
picture onto every facing, for a blob or another object that has no front.
The hands are not re-rolled. MotionBricks is not called. This armature is
not the SOMA skeleton.

A clothed capture animates the whole stack with every piece visible, then
hides every mesh except one named piece and shoots those same frames. Each
piece is a transparent 128 frame on the same camera, pose, and origin.
Restack pastes them at 0,0 in capture order. Body thickness is a new body
sheet. A fused mesh is not split into layers. With no piece name, every
visible mesh is shot.
"""
from __future__ import annotations

import json
import math
import shutil
import subprocess
import tempfile
from pathlib import Path

from PIL import Image

from imglib import color, geom
from imglib.key import key_to_alpha

from . import store, turnaround

STANCES = ("turnaround", "neutral")
_DIR_SETS = {1: ("down",), 4: ("down", "left", "up", "right"), 8: turnaround.FACINGS}
_SWING = 0.45
_KNEE = 0.70
_ARM = 0.35
_BLENDER_CANDIDATES = (
    Path(r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"),
    Path(r"C:\Program Files\Blender Foundation\Blender 4.2\blender.exe"),
)

# Runs inside Blender. The source blend is a copy. This script does not save it.
_BLENDER = r"""
import json
import sys
from pathlib import Path

import bpy
from mathutils import Quaternion, Vector

spec = json.loads(Path(sys.argv[sys.argv.index("--") + 1]).read_text(encoding="utf-8"))
out = Path(spec["out"])
out.mkdir(parents=True, exist_ok=True)
arm = bpy.data.objects.get("FemaleStandIn")
cam = bpy.data.objects.get("Camera")
if cam is None or cam.data.type != "ORTHO":
    raise SystemExit("blend has no orthographic camera")
needed = ["thigh.L", "thigh.R", "shin.L", "shin.R", "foot.L", "foot.R", "upper_arm.L", "upper_arm.R"]
missing = needed if arm is None else [name for name in needed if name not in arm.pose.bones]
if missing and not spec.get("rest"):
    if arm is None:
        raise SystemExit("blend has no FemaleStandIn armature")
    raise SystemExit("missing bones: " + ",".join(missing))
base = {}
if arm is not None and not missing:
    for name in needed:
        base[name] = arm.pose.bones[name].rotation_quaternion.copy()
scene = bpy.context.scene
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.resolution_x = 512
scene.render.resolution_y = 512
scene.render.resolution_percentage = 100
piece = spec.get("piece")
if piece:
    found = False
    for obj in bpy.data.objects:
        if obj.type != "MESH":
            continue
        show = obj.name == piece
        obj.hide_render = not show
        if show:
            found = True
    if not found:
        raise SystemExit("missing piece " + str(piece))
target_z = 0.983
distance = 6.0

def place(yaw_deg):
    yaw = yaw_deg * 3.141592653589793 / 180.0
    loc = Vector((__import__("math").sin(yaw) * distance, __import__("math").cos(yaw) * distance, target_z))
    cam.location = loc
    cam.rotation_mode = "QUATERNION"
    cam.rotation_quaternion = (Vector((0.0, 0.0, target_z)) - loc).to_track_quat("-Z", "Y")

def apply(row):
    if not base:
        return
    for name, quat in base.items():
        arm.pose.bones[name].rotation_mode = "QUATERNION"
        arm.pose.bones[name].rotation_quaternion = quat.copy()
    def add(name, angle):
        bone = arm.pose.bones[name]
        bone.rotation_quaternion = bone.rotation_quaternion @ Quaternion((1.0, 0.0, 0.0), angle)
    add("thigh.L", row["thigh_l"])
    add("thigh.R", row["thigh_r"])
    add("shin.L", row["shin_l"])
    add("shin.R", row["shin_r"])
    add("upper_arm.L", row["arm_l"])
    add("upper_arm.R", row["arm_r"])
    add("foot.L", row["foot_l"])
    add("foot.R", row["foot_r"])
    bpy.context.view_layer.update()

written = []
for facing in spec["cameras"]:
    place(int(spec["yaws"][facing]))
    for row in spec["cycle"]:
        apply(row)
        dest = out / f"{facing}-{int(row['frame']):02d}.png"
        scene.render.filepath = str(dest)
        bpy.ops.render.render(write_still=True)
        written.append(dest.name)
print("WALK_RESULT " + json.dumps({"frames": written}))
"""


def stance_of(doc: dict) -> str:
    """Turnaround orbits. Neutral is one picture copied onto every facing."""
    data = ((doc.get("sections") or {}).get("animation") or {}).get("data") or {}
    if not isinstance(data, dict):
        return "turnaround"
    value = str(data.get("stance") or "turnaround").strip().lower()
    if value not in STANCES:
        raise ValueError(f"unknown stance {value}")
    return value


def facings_for(dirs: int) -> tuple[str, ...]:
    if dirs not in _DIR_SETS:
        raise ValueError("dirs must be 1, 4, or 8")
    return _DIR_SETS[dirs]


def cameras_for(stance: str, dirs: int) -> tuple[str, ...]:
    """Cameras to render. Neutral uses the front camera only."""
    if stance not in STANCES:
        raise ValueError(f"unknown stance {stance}")
    named = facings_for(dirs)
    if stance == "neutral":
        return ("down",)
    return named


def cycle(frames: int) -> list[dict]:
    """One looping walk. Opposite legs and arms stay opposed. Hands are not in the list."""
    if frames < 3:
        raise ValueError("a walk needs at least 3 frames")
    rows = []
    for index in range(frames):
        swing = math.sin(index / frames * math.tau)
        rows.append({
            "frame": index,
            "thigh_l": round(swing * _SWING, 4),
            "thigh_r": round(-swing * _SWING, 4),
            "shin_l": round(max(-swing, 0.0) * _KNEE, 4),
            "shin_r": round(max(swing, 0.0) * _KNEE, 4),
            "foot_l": round(-(swing * _SWING + max(-swing, 0.0) * _KNEE), 4),
            "foot_r": round(-(-swing * _SWING + max(swing, 0.0) * _KNEE), 4),
            "arm_l": round(-swing * _ARM, 4),
            "arm_r": round(swing * _ARM, 4),
        })
    return rows


def blend_for(root: Path, subject_id: str) -> Path:
    folder = store.wip_dir(root) / "blend"
    for name in (f"{subject_id}-idle.blend", f"{subject_id}.blend"):
        path = folder / name
        if path.is_file():
            return path
    raise ValueError(f"no posed blend for {subject_id}")


def blender_bin() -> Path:
    for path in _BLENDER_CANDIDATES:
        if path.is_file():
            return path
    found = shutil.which("blender")
    if found:
        return Path(found)
    raise ValueError("Blender is not installed")


def _finish(image: Path, dest: Path) -> None:
    im = Image.open(image).convert("RGBA")
    try:
        if im.getextrema()[3][0] == 255:
            im = key_to_alpha(im)
        small = im if im.size == (store.CANVAS, store.CANVAS) else geom.scale_nearest(im, size=(store.CANVAS, store.CANVAS))
        snapped = color.quantize_palette(small, 16)
        finished = geom.alpha_policy(snapped, "hard")
        dest.parent.mkdir(parents=True, exist_ok=True)
        finished.save(dest)
    finally:
        im.close()


def _sheet(images: list[Path], dest: Path) -> None:
    frames = [Image.open(path).convert("RGBA") for path in images]
    try:
        sheet = Image.new("RGBA", (store.CANVAS * len(frames), store.CANVAS), (0, 0, 0, 0))
        for index, frame in enumerate(frames):
            if frame.size != (store.CANVAS, store.CANVAS):
                raise ValueError(f"sheet frame is {frame.size[0]}x{frame.size[1]}")
            sheet.paste(frame, (index * store.CANVAS, 0))
        dest.parent.mkdir(parents=True, exist_ok=True)
        sheet.save(dest)
    finally:
        for frame in frames:
            frame.close()


def render_clip(
    root: Path,
    subject_id: str,
    *,
    clip: str,
    dirs: int = 8,
    frames: int = 8,
    stance: str | None = None,
    piece: str | None = None,
) -> dict:
    """Render the clip, pixel-finish it to 128, and write one strip per facing.

    A piece name hides every other mesh and writes that piece's frames beside
    the combined render. The blend file is still not saved.
    """
    if not clip or any(ch.isspace() for ch in clip):
        raise ValueError("clip name is required")
    if piece is not None:
        piece = str(piece).strip()
        if not piece or any(ch not in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_" for ch in piece):
            raise ValueError("piece name is required")
    doc = store.load_subject(root, subject_id)
    stance = stance or stance_of(doc)
    named = facings_for(dirs)
    cameras = cameras_for(stance, dirs)
    rows = cycle(frames) if clip == "walk" else [{"frame": 0, "thigh_l": 0, "thigh_r": 0, "shin_l": 0, "shin_r": 0, "foot_l": 0, "foot_r": 0, "arm_l": 0, "arm_r": 0}]
    source = blend_for(root, subject_id)
    folder = store.wip_dir(root) / "review" / f"{subject_id}-{clip}"
    if piece:
        folder = folder / piece
    raw = folder / "raw"
    if raw.exists():
        shutil.rmtree(raw)
    raw.mkdir(parents=True)
    blender = blender_bin()
    with tempfile.TemporaryDirectory(prefix="wdb-walk-") as tmp:
        copy = Path(tmp) / source.name
        shutil.copy2(source, copy)
        spec_path = Path(tmp) / "walk.json"
        script_path = Path(tmp) / "walk.py"
        payload = {
            "out": str(raw),
            "cameras": list(cameras),
            "yaws": {name: turnaround.yaw_for(name) for name in cameras},
            "cycle": rows,
            "rest": clip != "walk",
        }
        if piece:
            payload["piece"] = piece
        spec_path.write_text(json.dumps(payload), encoding="utf-8")
        script_path.write_text(_BLENDER, encoding="utf-8")
        proc = subprocess.run(
            [str(blender), "--background", str(copy), "--python", str(script_path), "--", str(spec_path)],
            capture_output=True, text=True, check=False,
        )
    if proc.returncode != 0 or "WALK_RESULT" not in proc.stdout:
        tail = (proc.stderr or proc.stdout or "blender failed")[-800:]
        raise ValueError(tail)
    written: dict[str, list[str]] = {}
    sheets: list[str] = []
    for facing in named:
        source_facing = "down" if stance == "neutral" else facing
        pixels = []
        for row in rows:
            src = raw / f"{source_facing}-{int(row['frame']):02d}.png"
            if not src.is_file():
                raise ValueError(f"missing render {src.name}")
            dest = folder / f"{facing}-{int(row['frame']):02d}.png"
            if stance == "neutral" and facing != "down":
                shutil.copy2(folder / f"down-{int(row['frame']):02d}.png", dest)
            else:
                _finish(src, dest)
            pixels.append(dest)
        sheet = folder / f"{facing}-sheet.png"
        _sheet(pixels, sheet)
        written[facing] = [path.name for path in pixels]
        sheets.append(sheet.name)
    report = {
        "status": "pass",
        "clip": clip,
        "stance": stance,
        "dirs": dirs,
        "frames": len(rows),
        "facings": written,
        "sheets": sheets,
        "source": source.name,
        "motionbricks": False,
    }
    if piece:
        report["piece"] = piece
    (folder / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def selftest() -> list[str]:
    """The cycle opposes the limbs. Neutral does not orbit. Blender is not launched."""
    bad: list[str] = []
    try:
        facings_for(3)
        bad.append("dirs 3 was accepted")
    except ValueError:
        pass
    if cameras_for("turnaround", 8) != turnaround.FACINGS:
        bad.append("turnaround did not orbit")
    if cameras_for("neutral", 8) != ("down",):
        bad.append("neutral orbited")
    if facings_for(4) != ("down", "left", "up", "right"):
        bad.append("four facings drifted")
    try:
        cycle(2)
        bad.append("a two-frame walk was accepted")
    except ValueError:
        pass
    rows = cycle(8)
    if len(rows) != 8:
        bad.append("walk cycle is not 8 frames")
    if abs(rows[2]["thigh_l"] + rows[2]["thigh_r"]) > 1e-6:
        bad.append("the legs are not opposed")
    if abs(rows[2]["arm_l"] + rows[2]["arm_r"]) > 1e-6:
        bad.append("the arms are not opposed")
    if any(name.startswith("hand") for name in rows[0]):
        bad.append("the walk re-rolls a hand")
    try:
        stance_of({"sections": {"animation": {"data": {"stance": "blob"}}}})
        bad.append("an unknown stance was accepted")
    except ValueError:
        pass
    if stance_of({}) != "turnaround":
        bad.append("a missing stance was not a turnaround")
    if stance_of({"sections": {"animation": {"data": {"stance": "neutral"}}}}) != "neutral":
        bad.append("neutral was dropped")
    if 'missing = needed if arm is None' not in _BLENDER:
        bad.append("a rest render still required the female armature")
    if 'if missing and not spec.get("rest")' not in _BLENDER:
        bad.append("a walk could render without bones")
    if "obj.hide_render = not show" not in _BLENDER:
        bad.append("a named piece did not hide the other meshes")
    if 'raise SystemExit("missing piece "' not in _BLENDER:
        bad.append("a named piece could render when the mesh is absent")
    return bad
