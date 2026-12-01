"""Eight orthographic facings for a mesh that faces world -Y.

Yaw 0 puts the camera on +Y and shows the back. Yaw increases toward +X.
The camera looks along its -Z, and its up axis is world +Z.

The idle sprites are named by the direction the nose points in the picture.
Front and back sit on that axis. The other six are the mirror of an orbit
that treated image-left as yaw 270. That orbit laid the left sprite over a
right-facing render. Front and back were unchanged by the mirror.
"""
from __future__ import annotations

FACINGS = (
    "down",
    "down_left",
    "left",
    "up_left",
    "up",
    "up_right",
    "right",
    "down_right",
)

# Degrees. Camera position is (sin(yaw), cos(yaw)) at the body's mid height.
YAW = {
    "down": 180,
    "down_left": 135,
    "left": 90,
    "up_left": 45,
    "up": 0,
    "up_right": 315,
    "right": 270,
    "down_right": 225,
}


def yaw_for(facing: str) -> int:
    key = facing.strip().lower().replace("-", "_")
    if key not in YAW:
        raise ValueError(f"unknown facing {facing}")
    return YAW[key]


# Scene nose axis, then bible cell, then the camera name. The capture scene
# faces world -Y. The glTF +Z record is the axis before import, so it is not
# a key here. The opposite nose swaps the side cameras. Front and back stay.
_CELL_CAMERA = {
    "-y": {"front": "down", "back": "up", "left": "left", "right": "right"},
    "+y": {"front": "down", "back": "up", "left": "right", "right": "left"},
}


def camera_for(axis: str, cell: str) -> str:
    """Camera whose face points the same way as the bible cell."""
    key = str(axis).strip().lower()
    side = str(cell).strip().lower()
    table = _CELL_CAMERA.get(key)
    if table is None:
        raise ValueError(f"unknown facing axis {axis}")
    if side not in table:
        raise ValueError(f"unknown cell {cell}")
    return table[side]


def selftest() -> list[str]:
    bad: list[str] = []
    if tuple(YAW) != FACINGS:
        bad.append("facing order drifted")
    if len(set(YAW.values())) != 8:
        bad.append("facing yaws are not unique")
    if YAW["down"] != 180 or YAW["up"] != 0:
        bad.append("front or back yaw moved")
    if YAW["left"] != 90:
        bad.append("left yaw is the mirrored orbit")
    for left_name, right_name in (
        ("left", "right"),
        ("down_left", "down_right"),
        ("up_left", "up_right"),
    ):
        if (YAW[left_name] + YAW[right_name]) % 360 != 0:
            bad.append(f"{left_name} is not the mirror of {right_name}")
    if camera_for("-y", "left") != "left" or camera_for("-y", "left") == "right":
        bad.append("left cell used the mirrored side camera")
    if camera_for("-y", "right") != "right":
        bad.append("right cell used the mirrored side camera")
    if camera_for("-y", "front") != "down" or camera_for("-y", "back") != "up":
        bad.append("front or back camera left the nose axis")
    if camera_for("+y", "left") != "right":
        bad.append("the opposite nose kept the mirrored side camera")
    try:
        camera_for("+z", "left")
        bad.append("a gltf axis was used as the scene nose")
    except ValueError:
        pass
    return bad
