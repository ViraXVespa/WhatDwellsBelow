"""Goblin walk blend: one mesh, its own armature, no female file.

Held aside from pipeline check. This file does not queue Comfy, does not
render a clip, and does not open the female idle blend.
"""
from __future__ import annotations

import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib"))

from media.pipeline import animate  # noqa: E402

_EQUIPMENT = ("coat", "pants", "boots", "hair", "neckband", "eyes", "brows", "nose", "mouth", "ears")


def main() -> list[str]:
    bad: list[str] = []
    if "FemaleStandIn" in animate._BLENDER:
        bad.append("a walk still names the female armature")
    if "female-idle" in animate._POSE or "FemaleStandIn" in animate._POSE:
        bad.append("the pose script names the female blend")
    if "ortho_scale = 4" in animate._POSE or "-6.0" in animate._POSE:
        bad.append("the pose script copied the camera numbers")
    if "bpy.ops.wm.save_as_mainfile" not in animate._POSE:
        bad.append("the pose blend is not written")
    spec = animate.pose_spec("goblin", "goblin-idle.blend")
    if spec["mesh"] != "goblin":
        bad.append("the pose mesh is not the goblin")
    names = [row["name"] for row in spec["skeleton"]]
    if set(names) != set(animate._WALK_BONES) or len(names) != len(animate._WALK_BONES):
        bad.append("the goblin armature is not the walk bones")
    groups = [row["group"] for row in spec["parts"] if row["group"]]
    if set(groups) != set(animate._WALK_BONES) or len(groups) != len(animate._WALK_BONES):
        bad.append("the goblin mesh split a bone off")
    if any(group in _EQUIPMENT for group in groups):
        bad.append("the goblin pose listed equipment")
    try:
        animate.write_pose(Path("female-idle.blend"), "goblin")
        bad.append("female-idle.blend was written")
    except ValueError:
        pass
    try:
        animate.write_pose(Path("goblin-idle.blend"), "female")
        bad.append("a female subject wrote a blend")
    except ValueError:
        pass
    if any(item.startswith("the pose") or item.startswith("a walk still") for item in bad):
        return bad
    try:
        with tempfile.TemporaryDirectory(prefix="wdb-pose-trial-") as tmp:
            dest = Path(tmp) / "goblin-idle.blend"
            animate.write_pose(dest, "goblin")
            if not dest.is_file() or dest.stat().st_size < 1000:
                bad.append("the goblin pose blend was not written")
    except ValueError as exc:
        bad.append(str(exc)[-500:])
    return bad


if __name__ == "__main__":
    problems = main()
    if problems:
        print("\n".join(problems))
        raise SystemExit(1)
    print("ok")
