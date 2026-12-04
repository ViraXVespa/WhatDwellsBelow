"""Saved refiner sockets and subject graphs that still match the shared Qwen layout.

Held aside from pipeline check. This file does not queue Comfy.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lib"))

from media.pipeline import layouts, store  # noqa: E402
from media.studio import gaps  # noqa: E402
from media.studio import registry as studio_registry  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
PIPE = ROOT / "tools" / "data" / "comfy-workflows" / "pipeline"


def _load(name: str) -> dict:
    return json.loads((PIPE / name).read_text(encoding="utf-8"))


def _node(ui: dict, nid: int) -> dict:
    for node in ui["nodes"]:
        if node["id"] == nid:
            return node
    raise KeyError(nid)


def _resolution(ui: dict, nid: int) -> object:
    node = _node(ui, nid)
    names = node["properties"]["pipeline_widgets"]
    return node["widgets_values"][names.index("resolution")]


def _link(ui: dict, lid: int) -> list:
    for row in ui["links"]:
        if row[0] == lid:
            return row
    raise KeyError(lid)


def main() -> list[str]:
    bad: list[str] = []
    hi = _load("hi3d.json")
    load3d = _node(hi, 10)
    outs = load3d["outputs"]
    slot = outs[6] if len(outs) > 6 else {}
    if slot.get("name") != "model_3d" or slot.get("type") != "FILE_3D":
        bad.append(f"Load3D slot 6 is {slot.get('name')} {slot.get('type')}")
    values = load3d["widgets_values"]
    if values[0] != "3d/probe-sphere.obj":
        bad.append(f"Load3D model file is {values[0]}")
    if values[1:4] != ["upload3dmodel", "uploadExtraResources", "clear"]:
        bad.append("Load3D button widgets changed")
    if not isinstance(values[4], dict) or values[4].get("image") != "still.png":
        bad.append("Load3D preview dict was removed")
    named = load3d["properties"]["pipeline_widgets"]
    if len(named) != len(values):
        bad.append("Load3D widget names and values differ in length")
    if _link(hi, 8)[5] != "FILE_3D":
        bad.append(f"hi3d link 8 is {_link(hi, 8)[5]}")
    bg = _node(hi, 5)["outputs"][0]
    if bg.get("name") != "bg_model" or bg.get("type") != "BACKGROUND_REMOVAL":
        bad.append(f"background output is {bg.get('name')} {bg.get('type')}")
    if _link(hi, 1)[5] != "BACKGROUND_REMOVAL":
        bad.append(f"hi3d link 1 is {_link(hi, 1)[5]}")
    accepted = _node(hi, 11)["inputs"][0].get("type")
    if accepted != "FILE_3D_GLB,FILE_3D_GLTF,FILE_3D_OBJ,FILE_3D_STL,FILE_3D":
        bad.append(f"Get3DComponents input is {accepted}")

    direct = _load("direct3d.json")
    cleaned = _node(direct, 2)["outputs"][0]
    if cleaned.get("name") != "coarse_mesh_path" or cleaned.get("type") != "MESH_PATH":
        bad.append(f"direct3d output is {cleaned.get('name')} {cleaned.get('type')}")
    if _node(direct, 3)["inputs"][0].get("type") != "MESH_PATH":
        bad.append("direct3d mesh input is not MESH_PATH")
    if _link(direct, 1)[5] != "MESH_PATH":
        bad.append(f"direct3d link 1 is {_link(direct, 1)[5]}")

    refine = layouts.hi3d("still.png", "mesh.glb", ("512",), seed=1, prefix="pipeline/edit")
    image = refine["10"]["inputs"]["image"]
    if not isinstance(image, dict) or image.get("image") != "still.png":
        bad.append("hi3d queue did not write the preview dict")
    if refine["10"]["inputs"].get("model_file") != "mesh.glb":
        bad.append(f"hi3d queue model is {refine['10']['inputs'].get('model_file')}")

    names = {name for name, _base in gaps.placeholder_workflows(ROOT)}
    if "subject-enemy.json" not in names or "subject-enemy-edit.json" not in names:
        bad.append("placeholder list missed the enemy copies")
    if "qwen-still.json" in names or "qwen-edit.json" in names:
        bad.append("placeholder list included the shared graphs")
    if len(names) != 30:
        bad.append(f"placeholder count is {len(names)}")
    missing = [k for k, spec in studio_registry.SETUPS.items() if spec["status"] != "ready"]
    start = missing[0] if missing else ""
    if f"Start next: `{start}`" not in gaps.task_section(ROOT):
        bad.append("task gaps do not name the first open setup")
    gap_file = (ROOT / "design/refs/unified-content-pipeline/studio-build-gaps.md").read_text(encoding="utf-8")
    head = gap_file.split("## Model setups still open", 1)[0]
    if "## Start next" not in head or f"Start at `{start}`" not in head:
        bad.append("gap file does not start at the first open setup")
    # Qwen int8 still and edit are the shared graphs. The other image weights need their own files.
    other = (
        "qwen-bf16-still", "qwen-bf16-edit",
        "klein-still", "klein-edit",
        "zimage-still", "zimage-edit",
        "krea-still", "krea-edit",
    )
    for sid in other:
        spec = studio_registry.SETUPS.get(sid)
        if spec is None or spec["status"] == "ready":
            bad.append(f"{sid} is not an open gap")
        if (PIPE / f"{sid}.json").exists():
            bad.append(f"{sid}.json is on disk while the gap stays open")
        if f"`{sid}`" not in gap_file:
            bad.append(f"gap file does not name {sid}")
    still_ui = _load("qwen-still.json")
    if _resolution(still_ui, 4) != store.PICTURE or _resolution(still_ui, 9) != store.PICTURE:
        bad.append("qwen-still is not the picture size")
    tile_ui = _load("tile.json")
    if _resolution(tile_ui, 4) != store.PICTURE or _resolution(tile_ui, 9) != store.PICTURE:
        bad.append("tile still is not the picture size")
    scale = _node(tile_ui, 20)["widgets_values"]
    if scale[1] != store.CANVAS or scale[2] != store.CANVAS:
        bad.append("tile scale left the ship size")
    edited = _load("qwen-edit.json")
    if _resolution(edited, 4) != 0 or _resolution(edited, 9) != 0:
        bad.append("qwen-edit no longer keeps the source size")
    return bad


if __name__ == "__main__":
    problems = main()
    if problems:
        print("\n".join(problems))
        raise SystemExit(1)
    print("ok")
