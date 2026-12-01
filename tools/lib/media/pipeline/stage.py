"""One camera, one light, and one world scale for a capture.

Characters, props, tiles, and effects read this record. A HUD icon is
front-on and does not use this camera. This module does not launch Blender.
"""
from __future__ import annotations

from . import store

WORLD_ID = "world"
HUD_ID = "hud"
_ORTHO_SCALE = 4
_WALK_FRAMES = 8


def world() -> dict:
    """The shared capture record. Pixels per unit is ship size over the ortho scale."""
    ship = store.CANVAS
    if ship % _ORTHO_SCALE != 0:
        raise ValueError("ship size does not divide by the camera scale")
    return {
        "id": WORLD_ID,
        "camera": {
            "id": "world-ortho",
            "type": "ORTHO",
            "ortho_scale": _ORTHO_SCALE,
            "location": (0.0, -6.0, 0.9),
            "euler_x": 1.5707963267948966,
        },
        "light": {"id": "flat", "kind": "FLAT", "shadows": False},
        "pixels_per_unit": ship // _ORTHO_SCALE,
        "ship_size": ship,
        "alpha": "straight",
        "filter": "nearest",
        "frames": _WALK_FRAMES,
    }


def hud() -> dict:
    """A front-on icon. It does not carry the world camera."""
    return {
        "id": HUD_ID,
        "front": True,
        "camera": {"id": "front", "orbit": False},
        "ship_size": store.CANVAS,
        "alpha": "straight",
        "filter": "nearest",
    }


def report(kind: str) -> dict:
    """Scale report for the stand-in blocks, a throwaway prop, or a HUD icon.

    The prop is a 1-unit cube. The stand-in body is 1 unit tall. Both convert
    that height with the shared pixels-per-unit.
    """
    if kind == "hud":
        icon = hud()
        return {
            "kind": "hud",
            "record": icon["id"],
            "front": True,
            "camera": icon["camera"]["id"],
            "ship_size": icon["ship_size"],
        }
    if kind not in ("stand-in", "prop"):
        raise ValueError(f"unknown stage kind {kind}")
    record = world()
    return {
        "kind": kind,
        "record": record["id"],
        "camera": record["camera"]["id"],
        "light": record["light"]["id"],
        "pixels_per_unit": record["pixels_per_unit"],
        "span": record["pixels_per_unit"],
        "ship_size": record["ship_size"],
        "alpha": record["alpha"],
        "filter": record["filter"],
        "frames": record["frames"],
    }


def stand_in_spec(out: str, frames: int, lift: float, probe: str) -> dict:
    """Camera, light, and ship size for the block capture. The bob length is the caller's."""
    record = world()
    camera = record["camera"]
    return {
        "out": out,
        "size": record["ship_size"],
        "ortho_scale": camera["ortho_scale"],
        "cam_x": camera["location"][0],
        "cam_y": camera["location"][1],
        "cam_z": camera["location"][2],
        "cam_rx": camera["euler_x"],
        "light": record["light"]["kind"],
        "alpha": record["alpha"],
        "filter": record["filter"],
        "frames": frames,
        "lift": lift,
        "probe": probe,
        "record": record["id"],
    }


def selftest() -> list[str]:
    """The prop and the stand-in name one scale. A HUD icon does not use that camera."""
    bad: list[str] = []
    try:
        stand = report("stand-in")
        prop = report("prop")
        icon = report("hud")
        if stand["record"] != prop["record"] or stand["record"] != WORLD_ID:
            bad.append("the prop left the world scale")
        if stand["pixels_per_unit"] != prop["pixels_per_unit"] or stand["span"] != prop["span"]:
            bad.append("the prop used a different pixels-per-unit")
        record = world()
        if stand["pixels_per_unit"] * record["camera"]["ortho_scale"] != record["ship_size"]:
            bad.append("pixels per unit does not match the ship size")
        if stand["camera"] != record["camera"]["id"] or stand["light"] != record["light"]["id"]:
            bad.append("the stand-in left the shared camera or light")
        if stand["frames"] != _WALK_FRAMES or stand["filter"] != "nearest" or stand["alpha"] != "straight":
            bad.append("the scale record dropped a ship field")
        if icon["record"] == stand["record"] or icon["camera"] == stand["camera"] or not icon["front"]:
            bad.append("a hud icon used the character camera")
        if "pixels_per_unit" in icon:
            bad.append("a hud icon kept the world scale")
        spec = stand_in_spec("out", 3, 0.2, "hoop")
        if spec["ortho_scale"] != record["camera"]["ortho_scale"] or spec["record"] != WORLD_ID:
            bad.append("the stand-in spec left the world camera")
        if spec["size"] != record["ship_size"] or spec["light"] != "FLAT" or spec["filter"] != "nearest":
            bad.append("the stand-in spec left the ship size")
        try:
            report("blob")
            bad.append("an unknown stage kind was accepted")
        except ValueError:
            pass
    except (KeyError, ValueError) as exc:
        bad.append(f"stage {exc}")
    return bad
