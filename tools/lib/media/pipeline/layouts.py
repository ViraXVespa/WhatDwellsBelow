"""Saved ComfyUI layouts. The CLI fills titled inputs and queues the file.

The graph that runs is the JSON in tools/data/comfy-workflows/pipeline/.
Open that file in ComfyUI to change a step. Node titles are the inputs:
Prompt, Negative, Picture, Picture 2, Picture 3, Picture 4, Seed, Prefix, Max length.
A missing file fails the call. Names here are not specific to one game.
"""
from __future__ import annotations

import copy
import json
from pathlib import Path

from . import store

DIR = Path(__file__).resolve().parents[3] / "data" / "comfy-workflows" / "pipeline"

# One picture workflow and one edit workflow per content subject. The studio
# fills the titled inputs. The saved model, steps, cfg, and denoise stay.
SUBJECT_TYPES = (
    "character", "customization", "npc", "enemy", "sub-boss", "boss",
    "equipment", "item", "projectile", "decoration", "resource", "ui",
    "biome", "building", "vfx",
)

FILES = {
    "qwen-still": "qwen-still.json",
    "qwen-edit": "qwen-edit.json",
    "pose": "pose.json",
    "klein-pose": "klein-pose.json",
    "review": "review.json",
    "hunyuan-body": "hunyuan-body.json",
    "hunyuan-multiview": "hunyuan-multiview.json",
    "hunyuan-multiview-turbo": "hunyuan-multiview-turbo.json",
    "pixal-multiview": "pixal-multiview.json",
    "hi3d": "hi3d.json",
    "direct3d": "direct3d.json",
    "tile": "tile.json",
    "frames": "frames.json",
    "restack": "restack.json",
    "audio": "audio.json",
}
for _subject in SUBJECT_TYPES:
    FILES[f"subject-{_subject}"] = f"subject-{_subject}.json"
    FILES[f"subject-{_subject}-edit"] = f"subject-{_subject}-edit.json"

# Seed widgets get a frontend-only control value immediately after the seed.
_SEED_CLASSES = {"KSampler", "Hi3DSampler"}
_SKIP = {"MarkdownNote"}

# Output type for a link, keyed by source class and slot. Unknown slots use "*".
_OUT = {
    ("CLIPLoader", 0): "CLIP",
    ("UNETLoader", 0): "MODEL",
    ("VAELoader", 0): "VAE",
    ("TextEncodeQwenImage21", 0): "CONDITIONING",
    ("TextEncodeQwenImage21", 1): "CONDITIONING",
    ("TextEncodeQwenImage21", 2): "LATENT",
    ("KSampler", 0): "LATENT",
    ("VAEDecode", 0): "IMAGE",
    ("LoadImage", 0): "IMAGE",
    ("ImageOnlyCheckpointLoader", 0): "MODEL",
    ("ImageOnlyCheckpointLoader", 1): "CLIP_VISION",
    ("ImageOnlyCheckpointLoader", 2): "VAE",
    ("CLIPVisionEncode", 0): "CLIP_VISION_OUTPUT",
    ("CLIPVisionLoader", 0): "CLIP_VISION",
    ("Hunyuan3Dv2Conditioning", 0): "CONDITIONING",
    ("Hunyuan3Dv2Conditioning", 1): "CONDITIONING",
    ("Hunyuan3Dv2ConditioningMultiView", 0): "CONDITIONING",
    ("Hunyuan3Dv2ConditioningMultiView", 1): "CONDITIONING",
    ("ModelSamplingAuraFlow", 0): "MODEL",
    ("FluxGuidance", 0): "CONDITIONING",
    ("CFGOverride", 0): "MODEL",
    ("RescaleCFG", 0): "MODEL",
    ("ModelSamplingSD3", 0): "MODEL",
    ("Pixal3DMultiViewConditioning", 0): "CONDITIONING",
    ("Pixal3DMultiViewConditioning", 1): "CONDITIONING",
    ("EmptyTrellis2LatentStructure", 0): "LATENT",
    ("VaeDecodeStructureTrellis2", 0): "VOXEL",
    ("Trellis2ShapeStage", 0): "CONDITIONING",
    ("Trellis2ShapeStage", 1): "CONDITIONING",
    ("Trellis2ShapeStage", 2): "LATENT",
    ("Trellis2UpsampleStage", 0): "CONDITIONING",
    ("Trellis2UpsampleStage", 1): "CONDITIONING",
    ("Trellis2UpsampleStage", 2): "LATENT",
    ("VaeDecodeShapeTrellis", 0): "MESH",
    ("EmptyLatentHunyuan3Dv2", 0): "LATENT",
    ("VAEDecodeHunyuan3D", 0): "VOXEL",
    ("VoxelToMesh", 0): "MESH",
    ("Hi3DCheckpointLoader", 0): "MODEL",
    ("Hi3DCheckpointLoader", 1): "VAE",
    ("LoadBackgroundRemovalModel", 0): "BACKGROUND_REMOVAL",
    ("RemoveBackground", 0): "MASK",
    ("ImageCropToMask", 0): "IMAGE",
    ("Hi3DConditioning", 0): "CONDITIONING",
    ("Hi3DConditioning", 1): "CONDITIONING",
    ("Load3D", 0): "IMAGE",
    ("Load3D", 1): "MASK",
    ("Load3D", 2): "STRING",
    ("Load3D", 3): "IMAGE",
    ("Load3D", 4): "LOAD3D_CAMERA",
    ("Load3D", 5): "VIDEO",
    ("Load3D", 6): "FILE_3D",
    ("Load3D", 7): "LOAD3D_MODEL_INFO",
    ("Get3DComponents", 0): "MESH",
    ("RemeshMesh", 0): "MESH",
    ("Hi3DRefineStage", 0): "CONDITIONING",
    ("Hi3DRefineStage", 1): "CONDITIONING",
    ("Hi3DRefineStage", 2): "LATENT",
    ("Hi3DSampler", 0): "LATENT",
    ("VAEDecodeHi3D", 0): "MESH",
    ("Direct3DMeshPathClean", 0): "MESH_PATH",
    ("TextGenerateV2", 0): "STRING",
    ("TextGenerateV2", 1): "STRING",
    ("ImageCrop", 0): "IMAGE",
    ("Canny", 0): "IMAGE",
    ("ComfySwitchNode", 0): "*",
    ("SaveText", 0): "STRING",
    ("CLIPTextEncode", 0): "CONDITIONING",
    ("CFGGuider", 0): "GUIDER",
    ("KSamplerSelect", 0): "SAMPLER",
    ("Flux2Scheduler", 0): "SIGMAS",
    ("EmptyFlux2LatentImage", 0): "LATENT",
    ("RandomNoise", 0): "NOISE",
    ("SamplerCustomAdvanced", 0): "LATENT",
    ("SamplerCustomAdvanced", 1): "LATENT",
    ("VAEEncode", 0): "LATENT",
    ("ReferenceLatent", 0): "CONDITIONING",
    ("FluxKontextMultiReferenceLatentMethod", 0): "CONDITIONING",
    ("ImageScale", 0): "IMAGE",
    ("SplitImageWithAlpha", 0): "IMAGE",
    ("SplitImageWithAlpha", 1): "MASK",
    ("PorterDuffImageComposite", 0): "IMAGE",
    ("PorterDuffImageComposite", 1): "MASK",
    ("JoinImageWithAlpha", 0): "IMAGE",
    ("CheckpointLoaderSimple", 0): "MODEL",
    ("CheckpointLoaderSimple", 1): "CLIP",
    ("CheckpointLoaderSimple", 2): "VAE",
    ("ConditioningStableAudio", 0): "CONDITIONING",
    ("ConditioningStableAudio", 1): "CONDITIONING",
    ("EmptyLatentAudio", 0): "LATENT",
    ("VAEDecodeAudio", 0): "AUDIO",
}


def layout_path(name: str) -> Path:
    """Path of one saved layout. An unknown name fails."""
    leaf = FILES.get(name)
    if leaf is None:
        known = ", ".join(sorted(FILES))
        raise ValueError(f"unknown layout {name}. Known: {known}")
    return DIR / leaf


def load(name: str) -> dict:
    """Read one UI layout. A missing file fails."""
    path = layout_path(name)
    if not path.is_file():
        raise ValueError(f"layout file is missing: {path.name}")
    doc = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(doc, dict) or not isinstance(doc.get("nodes"), list):
        raise ValueError(f"{path.name} is not a ComfyUI layout")
    return doc


def _is_link(value: object, nodes: set[str]) -> bool:
    return (
        isinstance(value, list)
        and len(value) == 2
        and isinstance(value[0], str)
        and isinstance(value[1], int)
        and value[0] in nodes
    )


def _widget_type(value: object) -> str:
    if isinstance(value, bool):
        return "BOOLEAN"
    if isinstance(value, int) and not isinstance(value, bool):
        return "INT"
    if isinstance(value, float):
        return "FLOAT"
    return "STRING" if isinstance(value, str) else "*"


def api_to_ui(ident: str, api: dict, titles: dict[str, str], slots: dict[str, dict[str, str]], note: str) -> dict:
    """Turn an API prompt into a UI layout our binder can read back.

    `titles` maps a node id to the title a person sees. `slots` maps a node id
    to {title: input name} so the CLI can set that input without using the node id.
    """
    nodes_present = set(api)
    used: dict[str, int] = {}
    for node in api.values():
        for value in (node.get("inputs") or {}).values():
            if _is_link(value, nodes_present):
                src, slot = value
                used[src] = max(used.get(src, -1), slot)
    ui_nodes = []
    links = []
    link_id = 1
    order = 0
    for raw_id, node in api.items():
        nid = int(raw_id)
        class_type = node["class_type"]
        inputs_out = []
        names: list[str] = []
        values: list[object] = []
        for key, value in (node.get("inputs") or {}).items():
            if _is_link(value, nodes_present):
                src, slot = value
                src_type = api[src]["class_type"]
                kind = _OUT.get((src_type, slot), "*")
                links.append([link_id, int(src), slot, nid, len(inputs_out), kind])
                inputs_out.append({"name": key, "type": kind, "link": link_id})
                link_id += 1
                continue
            kind = _widget_type(value)
            inputs_out.append({
                "name": key,
                "type": kind,
                "link": None,
                "widget": {"name": key},
            })
            names.append(key)
            values.append(value)
            if key == "seed" and class_type in _SEED_CLASSES:
                names.append("_control")
                values.append("fixed")
        out_count = used.get(raw_id, -1) + 1
        outputs = []
        for slot in range(out_count):
            kind = _OUT.get((class_type, slot), "*")
            outputs.append({
                "name": kind,
                "type": kind,
                "slot_index": slot,
                "links": [row[0] for row in links if row[1] == nid and row[2] == slot],
            })
        ui_nodes.append({
            "id": nid,
            "type": class_type,
            "pos": [40 + (order % 4) * 340, 40 + (order // 4) * 280],
            "size": [320, 160],
            "flags": {},
            "order": order,
            "mode": 0,
            "inputs": inputs_out,
            "outputs": outputs,
            "properties": {
                "Node name for S&R": class_type,
                "pipeline_widgets": names,
                "pipeline_slots": slots.get(raw_id, {}),
            },
            "widgets_values": values,
            "title": titles.get(raw_id, class_type),
        })
        order += 1
    if note:
        ui_nodes.append({
            "id": 9000,
            "type": "MarkdownNote",
            "pos": [40, 40 + ((order // 4) + 1) * 280],
            "size": [640, 180],
            "flags": {},
            "order": order,
            "mode": 0,
            "inputs": [],
            "outputs": [],
            "properties": {"Node name for S&R": "MarkdownNote"},
            "widgets_values": [note],
            "title": "How this step runs",
        })
    return {
        "id": ident,
        "revision": 0,
        "last_node_id": max([9000] + [int(key) for key in api]),
        "last_link_id": max([0] + [row[0] for row in links]),
        "nodes": ui_nodes,
        "links": links,
        "groups": [],
        "config": {},
        "extra": {"pipeline_layout": ident},
        "version": 0.4,
    }


def to_api(ui: dict, slots: dict[str, object] | None = None, drop: set[str] | None = None) -> dict:
    """UI layout to an API prompt. Slot values win over the saved widgets. Dropped nodes are omitted."""
    wanted = slots or {}
    skip = set(drop or [])
    by_id = {}
    assigned: dict[int, dict[str, object]] = {}
    for node in ui.get("nodes") or []:
        if node.get("type") in _SKIP or node.get("mode") == 2:
            continue
        by_id[int(node["id"])] = node
        props = node.get("properties") or {}
        named = props.get("pipeline_slots") or {}
        for slot, input_name in named.items():
            if slot in wanted:
                assigned.setdefault(int(node["id"]), {})[str(input_name)] = wanted[slot]
        title = str(node.get("title") or "")
        widgets = [str(item) for item in (props.get("pipeline_widgets") or []) if not str(item).startswith("_")]
        if title in wanted and title not in named and len(widgets) == 1:
            assigned.setdefault(int(node["id"]), {})[widgets[0]] = wanted[title]
    api: dict[str, dict] = {}
    for nid, node in by_id.items():
        if str(nid) in skip:
            continue
        props = node.get("properties") or {}
        names = [str(item) for item in (props.get("pipeline_widgets") or [])]
        values = list(node.get("widgets_values") or [])
        if len(names) != len(values):
            title = node.get("title") or node.get("type")
            raise ValueError(f"{title} widget list does not match the saved values")
        inputs: dict[str, object] = {}
        for name, value in zip(names, values):
            if name.startswith("_"):
                continue
            inputs[name] = value
        inputs.update(assigned.get(nid, {}))
        for inp in node.get("inputs") or []:
            link = inp.get("link")
            if link is None:
                continue
            row = next((item for item in ui.get("links") or [] if item[0] == link), None)
            if row is None or str(row[1]) in skip:
                continue
            inputs[str(inp.get("name"))] = [str(row[1]), row[2]]
        api[str(nid)] = {"class_type": node.get("type"), "inputs": inputs}
    return api


def _sampler(api: dict) -> dict:
    found = [node for node in api.values() if node.get("class_type") == "KSampler"]
    if len(found) != 1:
        raise ValueError("the layout needs one sampler")
    return found[0]


def _link_id(value: object) -> str | None:
    if isinstance(value, list) and value and isinstance(value[0], str):
        return value[0]
    return None


def _drop_nodes(api: dict, drop: set[str]) -> None:
    for nid in drop:
        api.pop(nid, None)
    for node in api.values():
        for key, value in list(node["inputs"].items()):
            if _link_id(value) in drop:
                del node["inputs"][key]


def _strip_pictures(api: dict) -> dict:
    """Remove reference loaders and the separate negative encode. The sampler uses the main encode."""
    sampler = _sampler(api)
    main = _link_id(sampler["inputs"].get("positive"))
    neg = _link_id(sampler["inputs"].get("negative"))
    drop = {nid for nid, node in api.items() if node["class_type"] == "LoadImage"}
    if neg and neg != main:
        drop.add(neg)
    _drop_nodes(api, drop)
    if main and main in api:
        for key in list(api[main]["inputs"]):
            if key.startswith("images."):
                del api[main]["inputs"][key]
    if main:
        sampler["inputs"]["negative"] = [main, 1]
    return api


def _keep_pictures(
    api: dict,
    pictures: list[str],
    *,
    picture_ids: list[str],
    match_size: bool,
    negative: str,
    vision_only: bool = False,
) -> dict:
    """Bind pictures in title order. picture_ids follows Picture, then Picture 2 and up.

    vision_only leaves the picture on the text encoder and drops the VAE, so the diffusion
    sequence does not splice those pixels.
    """
    if len(pictures) > len(picture_ids):
        raise ValueError(f"this layout has {len(picture_ids)} picture slots")
    for nid, name in zip(picture_ids, pictures):
        if nid not in api or api[nid].get("class_type") != "LoadImage":
            raise ValueError("picture slot is missing")
        api[nid]["inputs"]["image"] = name
    _drop_nodes(api, set(picture_ids[len(pictures):]))
    sampler = _sampler(api)
    main = _link_id(sampler["inputs"].get("positive"))
    neg = _link_id(sampler["inputs"].get("negative"))
    if neg and neg in api and neg != main:
        kept = api[neg]["inputs"]
        kept["prompt"] = negative
        kept["negative_prompt"] = negative
        for key in list(kept):
            if key == "vae" or key.startswith("images."):
                del kept[key]
        if match_size:
            kept["resolution"] = 0
        sampler["inputs"]["negative"] = [neg, 0]
    if main and main in api and match_size:
        api[main]["inputs"]["resolution"] = 0
    if vision_only and main and main in api:
        api[main]["inputs"].pop("vae", None)
    return api


# One front plate, or four pictures. Hi3D and Direct3D stay refiners on edit.
MESHES = {
    "hunyuan": {"layout": "hunyuan-body", "family": "hunyuan", "views": ("front",), "label": "Hunyuan3D 2.1"},
    "hunyuan-mv": {
        "layout": "hunyuan-multiview", "family": "hunyuan-mv",
        "views": ("front", "left", "back", "right"), "label": "Hunyuan3D 2.0 multi-view",
    },
    "hunyuan-mv-turbo": {
        "layout": "hunyuan-multiview-turbo", "family": "hunyuan-mv",
        "views": ("front", "left", "back", "right"), "label": "Hunyuan3D 2.0 multi-view turbo",
    },
    "pixal": {
        "layout": "pixal-multiview", "family": "pixal",
        "views": ("front", "left", "back", "right"), "label": "Pixal3D multiview",
    },
}


def mesh_spec(name: str | None) -> dict:
    """The saved body layout for one mesh choice. The default is one front still."""
    key = name or "hunyuan"
    spec = MESHES.get(key)
    if spec is None:
        known = ", ".join(MESHES)
        raise ValueError(f"unknown mesh {key}. Choose {known}")
    return {"id": key, **spec}


def mesh_graph(name: str | None, views: dict[str, str], *, seed: int, prefix: str) -> dict:
    """API prompt for a four-view mesh layout. The one-front body keeps its own stages."""
    spec = mesh_spec(name)
    if spec["views"] == ("front",):
        raise ValueError("the one-front body is not a four-view graph")
    missing = [slot for slot in spec["views"] if not str(views.get(slot) or "").strip()]
    if missing:
        raise ValueError(f"{spec['label']} needs {', '.join(missing)}")
    front, left, back, right = (views[slot] for slot in spec["views"])
    if spec["layout"] == "hunyuan-multiview":
        return hunyuan_multiview(front, left, back, right, seed=seed, prefix=prefix)
    if spec["layout"] == "hunyuan-multiview-turbo":
        return hunyuan_multiview_turbo(front, left, back, right, seed=seed, prefix=prefix)
    if spec["layout"] == "pixal-multiview":
        return pixal_multiview(front, left, back, right, seed=seed, prefix=prefix)
    raise ValueError(f"no graph for {spec['layout']}")


def subject_layout(type_name: str, *, edit: bool = False) -> str:
    """Saved picture workflow for one content subject. Edit is the reference graph."""
    name = f"subject-{type_name}-edit" if edit else f"subject-{type_name}"
    if name not in FILES:
        raise ValueError(f"no workflow for {type_name}")
    return name


def qwen_still(
    prompt: str,
    negative: str,
    *,
    seed: int,
    prefix: str,
    layout: str = "qwen-still",
    unet: str | None = "qwen_image_2.1_int8_convrot.safetensors",
    steps: int | None = 12,
    cfg: float | None = 1.5,
    references: str | list[str] | None = None,
    match_size: bool = False,
    vision_only: bool = False,
) -> dict:
    """API prompt for a Qwen Image 2.1 still layout.

    Pass unet, steps, or cfg as None to keep the value saved in the file.
    """
    if not str(prompt).strip():
        raise ValueError("still text is required")
    pictures = []
    if references:
        pictures = [references] if isinstance(references, str) else [str(item) for item in references]
        if not pictures or any(not item for item in pictures):
            raise ValueError("reference image is required")
    slots: dict[str, object] = {
        "Prompt": prompt,
        "Negative": negative,
        "Seed": seed,
        "Prefix": prefix,
    }
    ids = picture_ids(layout) if pictures else []
    if pictures and len(pictures) > len(ids):
        raise ValueError(f"this layout has {len(ids)} picture slots")
    api = to_api(load(layout), slots)
    if unet is not None:
        for node in api.values():
            if node.get("class_type") == "UNETLoader":
                node["inputs"]["unet_name"] = unet
    if steps is not None or cfg is not None:
        sampler = _sampler(api)
        if steps is not None:
            sampler["inputs"]["steps"] = steps
        if cfg is not None:
            sampler["inputs"]["cfg"] = cfg
    if not pictures:
        return _strip_pictures(api)
    return _keep_pictures(
        api, pictures, picture_ids=ids, match_size=match_size, negative=negative, vision_only=vision_only,
    )


def qwen_edit(
    prompt: str,
    negative: str,
    *,
    seed: int,
    prefix: str,
    reference: str | list[str] | None = None,
    layout: str = "qwen-edit",
) -> dict:
    """API prompt for an edit layout. A reference keeps its own size. No reference uses the picture size."""
    if not str(prompt).strip():
        raise ValueError("edit text is required")
    pictures = []
    if reference:
        pictures = [reference] if isinstance(reference, str) else [str(item) for item in reference]
        if not pictures or any(not item for item in pictures):
            raise ValueError("reference image is required")
    ids = picture_ids(layout) if pictures else []
    if pictures and len(pictures) > len(ids):
        raise ValueError(f"this layout has {len(ids)} picture slots")
    api = to_api(load(layout), {
        "Prompt": prompt,
        "Negative": negative,
        "Seed": seed,
        "Prefix": prefix,
    })
    if not pictures:
        for node in api.values():
            if node.get("class_type") == "TextEncodeQwenImage21":
                node["inputs"]["resolution"] = store.PICTURE
        return _strip_pictures(api)
    return _keep_pictures(api, pictures, picture_ids=ids, match_size=True, negative=negative)


def pose_edit(
    prompt: str,
    negative: str,
    *,
    seed: int,
    prefix: str,
    reference: str,
    pose_guide: str | None = None,
) -> dict:
    """API prompt for the pose layout. Denoise stays 1. The latent is empty.

    A pose guide is Picture 2. It is a diagram, not a second character.
    """
    if not reference:
        raise ValueError("pose picture is required")
    pictures: str | list[str] = reference
    if pose_guide:
        pictures = [reference, pose_guide]
    workflow = qwen_edit(prompt, negative, seed=seed, prefix=prefix, reference=pictures, layout="pose")
    try:
        sampler = _sampler(workflow)
    except ValueError:
        raise ValueError("pose sampler is missing") from None
    if sampler["inputs"].get("denoise") != 1.0:
        raise ValueError("pose denoise must stay at 1 because the latent is empty")
    return workflow


def klein_pose(
    prompt: str,
    negative: str,
    *,
    seed: int,
    prefix: str,
    reference: str,
) -> dict:
    """API prompt for the Klein pose layout. One picture. No second pass.

    The sample is a full denoise of an empty latent. The picture is a VAE
    reference on the positive only, held at the first timestep.
    """
    if not str(prompt).strip():
        raise ValueError("edit text is required")
    if not reference:
        raise ValueError("pose picture is required")
    api = to_api(load("klein-pose"), {
        "Prompt": prompt,
        "Negative": negative,
        "Picture": reference,
        "Seed": seed,
        "Prefix": prefix,
    })
    pictures = [node for node in api.values() if node.get("class_type") == "LoadImage"]
    if len(pictures) != 1 or pictures[0]["inputs"].get("image") != reference:
        raise ValueError("klein pose takes one picture")
    method = api.get("40", {}).get("inputs", {})
    if method.get("reference_latents_method") != "index_timestep_zero":
        raise ValueError("klein pose reference is not held at the first timestep")
    guider = api.get("6", {}).get("inputs", {})
    if guider.get("positive") != ["40", 0]:
        raise ValueError("klein pose positive skipped the reference")
    if guider.get("negative") != ["5", 0]:
        raise ValueError("klein pose negative took the picture")
    return api


def hunyuan_body(
    front: str,
    *,
    seed: int,
    prefix: str,
    latent: int,
    octree: int,
    steps: int,
    cfg: float,
    threshold: float,
) -> dict:
    """API prompt for the single-view Hunyuan body layout."""
    if not front:
        raise ValueError("body views missing front")
    api = to_api(load("hunyuan-body"), {"Picture": front, "Seed": seed, "Prefix": prefix})
    api["40"]["inputs"]["resolution"] = latent
    api["50"]["inputs"]["steps"] = steps
    api["50"]["inputs"]["cfg"] = cfg
    api["60"]["inputs"]["octree_resolution"] = octree
    api["70"]["inputs"]["threshold"] = threshold
    return api


def _four_views(front: str, left: str, back: str, right: str) -> dict[str, str]:
    views = {
        "Picture": str(front).strip(),
        "Picture 2": str(left).strip(),
        "Picture 3": str(back).strip(),
        "Picture 4": str(right).strip(),
    }
    if any(not item for item in views.values()):
        raise ValueError("multiview needs front, left, back, and right")
    return views


def hunyuan_multiview(front: str, left: str, back: str, right: str, *, seed: int, prefix: str) -> dict:
    """API prompt for the Hunyuan3D 2.0 four-view layout. The body layout stays one front still."""
    return to_api(load("hunyuan-multiview"), {
        **_four_views(front, left, back, right), "Seed": seed, "Prefix": prefix,
    })


def hunyuan_multiview_turbo(front: str, left: str, back: str, right: str, *, seed: int, prefix: str) -> dict:
    """API prompt for the Hunyuan3D 2.0 turbo four-view layout. Guidance is 3.5 and cfg is 4."""
    return to_api(load("hunyuan-multiview-turbo"), {
        **_four_views(front, left, back, right), "Seed": seed, "Prefix": prefix,
    })


def pixal_multiview(front: str, left: str, back: str, right: str, *, seed: int, prefix: str) -> dict:
    """API prompt for the Pixal3D four-view shape layout. The texture bake is not in this file."""
    return to_api(load("pixal-multiview"), {
        **_four_views(front, left, back, right), "Seed": seed, "Prefix": prefix,
    })


_HI3D_CHAIN = ("512", "1024", "1536")


def _hi3d_triple(index: int) -> tuple[str, str, str]:
    return (str(30 + index * 3), str(31 + index * 3), str(32 + index * 3))


def _remap_link(value: object, mapping: dict[str, str]) -> object:
    if isinstance(value, list) and len(value) == 2 and isinstance(value[0], str) and value[0] in mapping:
        return [mapping[value[0]], value[1]]
    return value


def _load3d_preview(image_name: str) -> dict:
    """The Load3D viewport the refiner reads. The saved file keeps a preview, and the queue replaces it."""
    return {
        "image": image_name,
        "mask": image_name,
        "normal": image_name,
        "recording": "",
        "camera_info": {
            "position": {"x": 0, "y": 1, "z": 3},
            "target": {"x": 0, "y": 1, "z": 0},
            "zoom": 1,
            "cameraType": "perspective",
            "fov": 35,
        },
    }


def hi3d(image_name: str, mesh_name: str, passes: tuple[str, ...], *, seed: int, prefix: str) -> dict:
    """API prompt for the Hi3D layout.

    The file stores the full 512, 1024, 1536 chain. A shorter run keeps that
    order and renumbers the kept passes from node 30, the same way a chain
    built for only those passes would. The first pass always starts from the remesh.
    """
    if not image_name or not mesh_name:
        raise ValueError("edit refine needs a still and a mesh")
    if not passes:
        raise ValueError("edit passes are empty")
    api = to_api(load("hi3d"), {"Picture": image_name, "Prefix": prefix})
    api["10"]["inputs"]["model_file"] = mesh_name
    api["10"]["inputs"]["image"] = _load3d_preview(image_name)
    saved: dict[str, dict[str, dict]] = {}
    for index, resolution in enumerate(_HI3D_CHAIN):
        stage, sampler, decode = _hi3d_triple(index)
        if stage not in api or sampler not in api or decode not in api:
            raise ValueError(f"hi3d layout is missing the {resolution} pass")
        saved[resolution] = {
            "stage": copy.deepcopy(api[stage]),
            "sampler": copy.deepcopy(api[sampler]),
            "decode": copy.deepcopy(api[decode]),
            "ids": (stage, sampler, decode),
        }
    drop = [nid for triple in saved.values() for nid in triple["ids"]]
    for nid in drop:
        api.pop(nid, None)
    for node in api.values():
        for key, value in list(node["inputs"].items()):
            if isinstance(value, list) and value and value[0] in drop:
                del node["inputs"][key]
    mesh_from = ["24", 0]
    last = ""
    for index, resolution in enumerate(passes):
        src = saved.get(resolution)
        if src is None:
            raise ValueError(f"unknown edit pass {resolution}")
        stage_id, sampler_id, decode_id = _hi3d_triple(index)
        mapping = {
            src["ids"][0]: stage_id,
            src["ids"][1]: sampler_id,
            src["ids"][2]: decode_id,
        }
        stage = src["stage"]
        sampler = src["sampler"]
        decode = src["decode"]
        for node in (stage, sampler, decode):
            for key, value in list(node["inputs"].items()):
                node["inputs"][key] = _remap_link(value, mapping)
        stage["inputs"]["mesh"] = mesh_from
        stage["inputs"]["resolution"] = resolution
        sampler["inputs"]["seed"] = seed
        api[stage_id] = stage
        api[sampler_id] = sampler
        api[decode_id] = decode
        mesh_from = [decode_id, 0]
        last = decode_id
    if "80" not in api:
        raise ValueError("hi3d layout is missing SaveGLB")
    api["80"]["inputs"]["mesh"] = [last, 0]
    api["80"]["inputs"]["filename_prefix"] = prefix
    return api


def direct3d(image_name: str, mesh_path: str, *, seed: int, prefix: str) -> dict:
    """API prompt for the Direct3D-V3 stage 1536 layout."""
    if not image_name or not mesh_path:
        raise ValueError("edit refine needs a still and a mesh")
    leaf = prefix.replace("\\", "/").rstrip("/").split("/")[-1]
    api = to_api(load("direct3d"), {"Picture": image_name, "Seed": seed})
    api["2"]["inputs"]["absolute_or_input_relative_path"] = mesh_path
    api["3"]["inputs"]["output_prefix"] = leaf
    api["3"]["inputs"]["seed"] = seed
    return api


def review(
    image_name: str,
    prompt: str,
    *,
    prefix: str = "pipeline/review",
    max_length: int = 16384,
    width: int = 512,
    height: int = 512,
    x: int = 0,
    y: int = 0,
    filter_on: bool = False,
    low: float = 0.4,
    high: float = 0.8,
) -> dict:
    """API prompt for the vision layout. The CLIP type is the one saved in the file."""
    if not image_name:
        raise ValueError("review image is required")
    if not str(prompt).strip():
        raise ValueError("review text is required")
    api = to_api(load("review"), {
        "Picture": image_name,
        "Prompt": prompt,
        "Prefix": prefix,
        "Max length": max_length,
    })
    api["2"]["inputs"]["width"] = width
    api["2"]["inputs"]["height"] = height
    api["2"]["inputs"]["x"] = x
    api["2"]["inputs"]["y"] = y
    api["3"]["inputs"]["low_threshold"] = low
    api["3"]["inputs"]["high_threshold"] = high
    api["4"]["inputs"]["switch"] = bool(filter_on)
    return api


def _picture_nodes(name: str) -> list[tuple[int, str, str]]:
    """LoadImage nodes in title order: Picture, then Picture 2 and up."""
    found: list[tuple[int, str, str]] = []
    for node in load(name).get("nodes") or []:
        if node.get("type") != "LoadImage":
            continue
        title = str(node.get("title") or "")
        if title == "Picture":
            order = 1
        elif title.startswith("Picture "):
            rest = title.split(" ", 1)[1]
            if not rest.isdigit():
                continue
            order = int(rest)
        else:
            continue
        found.append((order, title, str(node["id"])))
    if not found:
        raise ValueError(f"{name} has no picture title")
    found.sort()
    return found


def picture_titles(name: str) -> list[str]:
    """LoadImage titles on a layout, Picture then Picture 2 and up."""
    return [title for _order, title, _nid in _picture_nodes(name)]


def picture_ids(name: str) -> list[str]:
    """LoadImage node ids in the same order as picture_titles."""
    return [nid for _order, _title, nid in _picture_nodes(name)]


def tile(
    prompt: str,
    negative: str,
    *,
    seed: int,
    prefix: str,
    width: int | None = None,
    height: int | None = None,
) -> dict:
    """API prompt for tile.json. Width and height stay as saved when omitted."""
    if not str(prompt).strip():
        raise ValueError("tile text is required")
    slots: dict[str, object] = {
        "Prompt": prompt,
        "Negative": negative,
        "Seed": seed,
        "Prefix": prefix,
    }
    if width is not None:
        slots["Width"] = int(width)
    if height is not None:
        slots["Height"] = int(height)
    return _strip_pictures(to_api(load("tile"), slots))


def frames(
    prompt: str,
    negative: str,
    *,
    seed: int,
    prefix: str,
    reference: str,
) -> dict:
    """API prompt for one frame. frames.json is one edit of Picture."""
    if not reference:
        raise ValueError("frame picture is required")
    return qwen_edit(
        prompt, negative, seed=seed, prefix=prefix, reference=reference, layout="frames",
    )


def restack(pictures: list[str], *, prefix: str) -> dict:
    """API prompt for restack.json. One uploaded name per Picture title, in order."""
    titles = picture_titles("restack")
    if len(pictures) != len(titles):
        raise ValueError(
            f"restack.json has {len(titles)} picture slots and this frame has {len(pictures)}"
        )
    if any(not item for item in pictures):
        raise ValueError("restack picture is required")
    slots: dict[str, object] = {"Prefix": prefix}
    for title, name in zip(titles, pictures):
        slots[title] = name
    api = to_api(load("restack"), slots)
    modes = [
        node["inputs"].get("mode")
        for node in api.values()
        if node.get("class_type") == "PorterDuffImageComposite"
    ]
    if not modes or any(mode != "SRC_OVER" for mode in modes):
        raise ValueError("restack is not source-over")
    return api


def audio(
    prompt: str,
    negative: str,
    *,
    seed: int,
    prefix: str,
    seconds: float | None = None,
) -> dict:
    """API prompt for audio.json. Seconds stays as saved when omitted."""
    if not str(prompt).strip():
        raise ValueError("sound text is required")
    slots: dict[str, object] = {
        "Prompt": prompt,
        "Negative": negative,
        "Seed": seed,
        "Prefix": prefix,
    }
    if seconds is not None:
        if float(seconds) <= 0:
            raise ValueError("sound length must be greater than zero")
        slots["Seconds"] = float(seconds)
    return to_api(load("audio"), slots)


def selftest() -> list[str]:
    """Layouts load and the API prompt keeps the node contract. No GPU."""
    bad: list[str] = []
    for name in FILES:
        path = layout_path(name)
        if not path.is_file():
            bad.append(f"missing layout {path.name}")
    if bad:
        return bad
    try:
        load("nope")
        bad.append("an unknown layout name was accepted")
    except ValueError:
        pass
    still = qwen_still("A figure.", "blur", seed=4, prefix="pipeline/still")
    if any(node["class_type"] == "LoadImage" for node in still.values()):
        bad.append("a text still kept a reference picture")
    if still["5"]["inputs"].get("negative") != ["4", 1]:
        bad.append("a text still did not use the main negative")
    if still["1"]["inputs"].get("device") != "cpu" or still["1"]["inputs"].get("type") != "qwen_image":
        bad.append("the still encoder is not the Qwen Image CPU load")
    if still["4"]["inputs"].get("resolution") != store.PICTURE:
        bad.append("a text still did not use the picture size")
    if "fixed" in json.dumps(still["5"]["inputs"]):
        bad.append("the seed control was sent to Comfy")
    referred = qwen_still(
        "A figure.", "blur", seed=4, prefix="pipeline/still", references=["a.png", "b.png"], match_size=True,
    )
    if referred["8"]["inputs"].get("image") != "a.png" or referred["10"]["inputs"].get("image") != "b.png":
        bad.append("reference pictures were not bound in order")
    if "11" in referred or "12" in referred:
        bad.append("unused picture slots stayed in the prompt")
    if referred["4"]["inputs"].get("resolution") != 0 or referred["5"]["inputs"].get("negative") != ["9", 0]:
        bad.append("a matched reference did not keep its own size")
    if "vae" in referred["9"]["inputs"] or any(key.startswith("images.") for key in referred["9"]["inputs"]):
        bad.append("the negative encode was shown a picture")
    if "vae" not in referred["4"]["inputs"] or not any(key.startswith("images.") for key in referred["4"]["inputs"]):
        bad.append("the positive encode was not shown a picture")
    edited = qwen_edit("Change it.", "blur", seed=2, prefix="pipeline/edit", reference="plate.png")
    if edited["4"]["inputs"].get("resolution") != 0 or edited["8"]["inputs"].get("image") != "plate.png":
        bad.append("the edit layout did not take the picture")
    bare = qwen_edit("Change it.", "blur", seed=2, prefix="pipeline/edit")
    if any(node["class_type"] == "LoadImage" for node in bare.values()):
        bad.append("an edit with no picture kept a loader")
    if bare["4"]["inputs"].get("resolution") != store.PICTURE:
        bad.append("an edit with no picture did not use the picture size")
    body = hunyuan_body("front.png", seed=3, prefix="pipeline/body", latent=4096, octree=256, steps=30, cfg=5.0, threshold=0.6)
    if body["70"]["inputs"].get("algorithm") != "surface net":
        bad.append("the body layout is not surface net")
    if body["10"]["inputs"].get("image") != "front.png":
        bad.append("the body layout missed the front picture")
    try:
        hunyuan_body("", seed=1, prefix="pipeline/body", latent=1, octree=1, steps=1, cfg=1.0, threshold=0.5)
        bad.append("a body with no front plate was accepted")
    except ValueError:
        pass
    refine = hi3d("still.png", "mesh.glb", ("512",), seed=1, prefix="pipeline/edit")
    if "33" in refine or refine["80"]["inputs"].get("mesh") != ["32", 0]:
        bad.append("a one-pass refine kept a later stage")
    if refine["30"]["inputs"].get("mesh") != ["24", 0]:
        bad.append("the first refine pass did not start from the remesh")
    preview = refine["10"]["inputs"].get("image")
    if not isinstance(preview, dict) or preview.get("image") != "still.png":
        bad.append("the refine preview did not use the still")
    mid = hi3d("still.png", "mesh.glb", ("1024",), seed=2, prefix="pipeline/edit")
    if mid["30"]["inputs"].get("resolution") != "1024" or mid["30"]["inputs"].get("mesh") != ["24", 0]:
        bad.append("a lone 1024 pass did not renumber onto the remesh")
    if "33" in mid or mid["80"]["inputs"].get("mesh") != ["32", 0]:
        bad.append("a lone 1024 pass kept the full-chain node ids")
    pair = hi3d("still.png", "mesh.glb", ("512", "1024"), seed=3, prefix="pipeline/edit")
    if pair["33"]["inputs"].get("mesh") != ["32", 0] or pair["80"]["inputs"].get("mesh") != ["35", 0] or "36" in pair:
        bad.append("a two-pass refine did not feed the first decode into the second")
    full = hi3d("still.png", "mesh.glb", ("512", "1024", "1536"), seed=9, prefix="pipeline/edit")
    if full["80"]["inputs"].get("mesh") != ["38", 0] or full["31"]["inputs"].get("seed") != 9:
        bad.append("the full refine chain did not end on the last pass")
    mesh = direct3d("still.png", "C:/meshes/crate.obj", seed=7, prefix="pipeline/crate-direct3d")
    if mesh["3"]["inputs"].get("output_prefix") != "crate-direct3d" or mesh["3"]["inputs"].get("seed") != 7:
        bad.append("the direct3d layout missed the prefix or the seed")
    seen = review("picture.png", "Name one color.", width=64, height=32, x=1, y=2, filter_on=True, low=0.2, high=0.7)
    if seen["6"]["class_type"] != "TextGenerateV2":
        bad.append("review is not Generate Text")
    if seen["5"]["inputs"].get("clip_name") != "qwen3vl_8b_int8_convrot.safetensors":
        bad.append("review is not the int8 Qwen3-VL weight")
    if seen["5"]["inputs"].get("type") == "qwen_image":
        bad.append("review used the image-encoder type, which has no generate()")
    if seen["2"]["inputs"].get("width") != 64 or seen["4"]["inputs"].get("switch") is not True:
        bad.append("review crop or filter was not bound")
    if seen["6"]["inputs"].get("max_length") != 16384:
        bad.append("review max length is not 16384")
    from .comfy_run import weights_of
    if weights_of(seen) != "qwen3vl_8b_int8_convrot.safetensors":
        bad.append("review did not report its CLIP weight")
    if weights_of(still) != "qwen3vl_8b_int8_convrot.safetensors|qwen_image_2.1_int8_convrot.safetensors":
        bad.append("a still did not report its CLIP and diffusion weights")
    return bad
