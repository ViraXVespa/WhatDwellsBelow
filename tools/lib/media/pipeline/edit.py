"""Text edit of a kept mesh: one whole-body still, then a refine of a copy.

`pipeline edit ID --text` draws that change on a Qwen still of the whole subject
in the subject's T-pose, then the chosen refiner builds a new glb from that
still and a copy of the kept mesh. The source glb is not overwritten. Neither
refiner reads the prompt. A failed mesh stays in the review report.

`--refiner hi3d` (the default) is Hi3D v1.0. `--refiner direct3d` is Direct3D-V3
stage 1536, the only Direct3D stage on this machine.
"""
from __future__ import annotations

import json
import math
import os
import subprocess
import tempfile
import threading
import time
from pathlib import Path

from media.pipeline import comfy_run, mesh_check, proportion, smooth

CKPT = "hi3d_v1_int8.safetensors"
DINO = "dinov2-large.safetensors"
CLIP = "clip-vit-large-patch14.safetensors"
BG = "birefnet.safetensors"
CHAIN = ("512", "1024", "1536")
STEPS = 25
REFINERS = ("hi3d", "direct3d")
DIRECT3D_RESOLUTION = 1536
DIRECT3D_STEPS = 8
DIRECT3D_GUIDANCE = 4.0
DIRECT3D_MAX_TOKENS = 150000
_COMFY_OUTPUTS = (
    Path(r"C:\Users\Vira\AppData\Local\Comfy-Desktop\ComfyUI-Installs\ComfyUI\ComfyUI\output"),
    Path(r"C:\Users\Vira\AppData\Local\Comfy-Desktop\ComfyUI-Shared\output"),
)


def _fits_failure(message: str) -> bool:
    text = message.lower()
    needles = ("out of memory", "outofmemory", "failed to allocate", "not enough memory", "cuda oom")
    return any(needle in text for needle in needles)


def _guard_prefix(prefix: str) -> None:
    leaf = prefix.replace("\\", "/").rstrip("/").split("/")[-1]
    if leaf.endswith("-hunyuan-body") or "hunyuan-body-digits" in leaf:
        raise ValueError("edit would overwrite a kept mesh")


def kept_source(root: Path, subject_id: str) -> Path:
    if not subject_id:
        raise ValueError("subject id is required")
    return root / "data" / "pipeline" / "wip" / "gen" / f"{subject_id}-hunyuan-body.glb"


def edit_dest(root: Path, subject_id: str) -> Path:
    """New glb. This is never the kept body and never the rejected digits mesh."""
    if not subject_id:
        raise ValueError("subject id is required")
    gen = root / "data" / "pipeline" / "wip" / "gen"
    dest = gen / f"{subject_id}-hunyuan-body-edit.glb"
    blocked = {
        gen / f"{subject_id}-hunyuan-body.glb",
        gen / f"{subject_id}-hunyuan-body-digits.glb",
    }
    if dest in blocked:
        raise ValueError("edit output collides with a kept mesh")
    return dest


def parse_refiner(raw: str | None) -> str:
    """Default is Hi3D. Direct3D-V3 is the other text-edit refiner."""
    if raw is None or not str(raw).strip():
        return "hi3d"
    name = str(raw).strip().lower()
    if name not in REFINERS:
        raise ValueError("unknown refiner " + name)
    return name


def parse_passes(raw: str | None) -> tuple[str, ...]:
    """Default chain is 512, then 1024, then 1536. One resolution is allowed."""
    if raw is None or not str(raw).strip():
        return CHAIN
    parts = tuple(piece.strip() for piece in str(raw).split(",") if piece.strip())
    if not parts:
        raise ValueError("edit passes are empty")
    unknown = [part for part in parts if part not in CHAIN]
    if unknown:
        raise ValueError("unknown edit pass " + ", ".join(unknown))
    order = [CHAIN.index(part) for part in parts]
    if order != sorted(order) or len(set(parts)) != len(parts):
        raise ValueError("edit passes must run 512, then 1024, then 1536")
    return parts


def prompt_for(spec: dict, text: str, *, slot: str = "front") -> dict:
    """The subject's whole-body still, plus the change. The change is not a crop."""
    change = " ".join(text.split())
    if not change:
        raise ValueError("edit text is required")
    graph = smooth.workflow_for(slot, spec)
    view = next((row for row in smooth.views_for(spec) if row["slot"] == slot), None)
    if view is None:
        raise ValueError(f"unknown edit slot {slot}")
    return {
        "prompt": graph["4"]["inputs"]["prompt"].rstrip() + " " + change,
        "negative": graph["4"]["inputs"]["negative_prompt"],
        "role": view["role"],
        "seed": view["seed"],
        "slot": slot,
    }


def build_still(
    prompt: str,
    negative: str,
    *,
    seed: int,
    prefix: str,
    reference: str | list[str] | None = None,
) -> dict:
    """Qwen Image 2.1 graph. Picture 1 is the view to draw. Later pictures do not set the camera."""
    if not prompt.strip():
        raise ValueError("edit text is required")
    _guard_prefix(prefix)
    encoded = {
        "clip": ["1", 0],
        "vae": ["3", 0],
        "prompt": prompt,
        "negative_prompt": negative,
        "resolution": 1024,
    }
    graph: dict[str, dict] = {
        "1": {
            "class_type": "CLIPLoader",
            "inputs": {"clip_name": "qwen3vl_8b_int8_convrot.safetensors", "type": "qwen_image", "device": "cpu"},
        },
        "2": {
            "class_type": "UNETLoader",
            "inputs": {"unet_name": "qwen_image_2.1_int8_convrot.safetensors", "weight_dtype": "default"},
        },
        "3": {
            "class_type": "VAELoader",
            "inputs": {"vae_name": "qwen_image_2.1_vae_bf16.safetensors"},
        },
        "4": {"class_type": "TextEncodeQwenImage21", "inputs": encoded},
        "5": {
            "class_type": "KSampler",
            "inputs": {
                "model": ["2", 0],
                "seed": seed,
                "steps": 12,
                "cfg": 1.5,
                "sampler_name": "euler",
                "scheduler": "simple",
                "positive": ["4", 0],
                "negative": ["4", 1],
                "latent_image": ["4", 2],
                "denoise": 1.0,
            },
        },
        "6": {"class_type": "VAEDecode", "inputs": {"samples": ["5", 0], "vae": ["3", 0]}},
        "7": {"class_type": "SaveImage", "inputs": {"images": ["6", 0], "filename_prefix": prefix}},
    }
    if reference:
        # Resolution 0 keeps the new latent on the reference size. The cell is a
        # timestep-0 reference. The negative encode does not receive it.
        smooth.attach_qwen_reference(graph, reference, match_size=True)
    return graph


def _preview(image_name: str) -> dict:
    """Load3D reads these preview files even when only the mesh output is wired."""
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


def build_refine(
    image_name: str,
    mesh_name: str,
    passes: tuple[str, ...],
    *,
    seed: int,
    prefix: str,
) -> dict:
    """Hi3D chain. Remesh once, then each decoded mesh feeds the next pass."""
    if not image_name or not mesh_name:
        raise ValueError("edit refine needs a still and a mesh")
    if not passes:
        raise ValueError("edit passes are empty")
    _guard_prefix(prefix)
    graph: dict[str, dict] = {
        "1": {"class_type": "Hi3DCheckpointLoader", "inputs": {"ckpt_name": CKPT}},
        "2": {"class_type": "CLIPVisionLoader", "inputs": {"clip_name": DINO}},
        "3": {"class_type": "CLIPVisionLoader", "inputs": {"clip_name": CLIP}},
        "4": {"class_type": "LoadImage", "inputs": {"image": image_name}},
        "5": {"class_type": "LoadBackgroundRemovalModel", "inputs": {"bg_removal_name": BG}},
        "6": {
            "class_type": "RemoveBackground",
            "inputs": {"bg_removal_model": ["5", 0], "image": ["4", 0]},
        },
        "7": {
            "class_type": "ImageCropToMask",
            "inputs": {
                "images": ["4", 0],
                "masks": ["6", 0],
                "width": 1024,
                "height": 1024,
                "pad_factor": 1.2,
                "grow_mask": 0,
                "background": "#ffffff",
            },
        },
        "9": {
            "class_type": "Hi3DConditioning",
            "inputs": {"dino_vision": ["2", 0], "clip_vision": ["3", 0], "image": ["7", 0]},
        },
        "10": {
            "class_type": "Load3D",
            "inputs": {
                "model_file": mesh_name,
                "image": _preview(image_name),
                "width": 1024,
                "height": 1024,
            },
        },
        "11": {"class_type": "Get3DComponents", "inputs": {"model_3d": ["10", 6]}},
        "24": {
            "class_type": "RemeshMesh",
            "inputs": {
                "mesh": ["11", 0],
                "resolution": 1024,
                "sign_mode": "solid",
                "sign_mode.fill": 20,
                "sign_mode.qef": False,
                "band": 1,
                "project_back": 0,
                "fix_poles": False,
                "smooth_iters": 0,
                "drop_small_components": 0.01,
                "precluster_max_verts": 20000000,
            },
        },
    }
    mesh_from = ["24", 0]
    for index, resolution in enumerate(passes):
        if resolution not in CHAIN:
            raise ValueError(f"unknown edit pass {resolution}")
        stage = str(30 + index * 3)
        sampler = str(31 + index * 3)
        decode = str(32 + index * 3)
        graph[stage] = {
            "class_type": "Hi3DRefineStage",
            "inputs": {
                "positive": ["9", 0],
                "negative": ["9", 1],
                "mesh": mesh_from,
                "resolution": resolution,
            },
        }
        graph[sampler] = {
            "class_type": "Hi3DSampler",
            "inputs": {
                "model": ["1", 0],
                "positive": [stage, 0],
                "negative": [stage, 1],
                "latent": [stage, 2],
                "seed": seed,
                "steps": STEPS,
            },
        }
        graph[decode] = {
            "class_type": "VAEDecodeHi3D",
            "inputs": {"samples": [sampler, 0], "vae": ["1", 1]},
        }
        mesh_from = [decode, 0]
    graph["80"] = {"class_type": "SaveGLB", "inputs": {"mesh": mesh_from, "filename_prefix": prefix}}
    return graph


def build_direct3d(image_name: str, mesh_path: str, *, seed: int, prefix: str) -> dict:
    """Direct3D-V3, one stage. Stage 512 and 1024 are not on this machine."""
    if not image_name or not mesh_path:
        raise ValueError("edit refine needs a still and a mesh")
    _guard_prefix(prefix)
    leaf = prefix.replace("\\", "/").rstrip("/").split("/")[-1]
    return {
        "1": {"class_type": "LoadImage", "inputs": {"image": image_name}},
        "2": {
            "class_type": "Direct3DMeshPathClean",
            "inputs": {"absolute_or_input_relative_path": mesh_path},
        },
        "3": {
            "class_type": "Direct3DRefineFileClean",
            "inputs": {
                "coarse_mesh_path": ["2", 0],
                "image": ["1", 0],
                "resolution": DIRECT3D_RESOLUTION,
                "steps": DIRECT3D_STEPS,
                "guidance": DIRECT3D_GUIDANCE,
                "max_tokens": DIRECT3D_MAX_TOKENS,
                "token_fit": "shrink_to_fit",
                "seed": seed,
                "model": "wushuang98/Direct3D-V3",
                "dtype": "fp16",
                "offline": True,
                "use_alpha": True,
                "output_prefix": leaf,
                "file_format": "glb",
                "stage_mode": "single_stage",
                "start_resolution": str(DIRECT3D_RESOLUTION),
                "accel_mode": "lossless",
                "surface_extraction": "marching_cubes",
            },
        },
    }


def _as_glb(value: object) -> Path | None:
    if isinstance(value, str) and value.lower().endswith(".glb"):
        path = Path(value)
        if path.is_file():
            return path
    if isinstance(value, list):
        for row in value:
            found = _as_glb(row)
            if found is not None:
                return found
    if isinstance(value, dict):
        for key in ("filename", "path", "file_path"):
            if key in value:
                found = _as_glb(value[key])
                if found is not None:
                    return found
    return None


def _glb_from_history(item: dict) -> Path | None:
    for node_out in (item.get("outputs") or {}).values():
        if isinstance(node_out, dict):
            for value in node_out.values():
                found = _as_glb(value)
                if found is not None:
                    return found
    return None


def _output_roots() -> list[Path]:
    roots: list[Path] = []
    named = os.environ.get("WDB_COMFY_OUTPUT", "").strip()
    if named:
        roots.append(Path(named))
    roots.extend(_COMFY_OUTPUTS)
    return roots


def _find_saved_glb(item: dict, prefix: str, started: float) -> Path:
    """The Direct3D node writes its own glb. History wins; otherwise the newest match."""
    found = _glb_from_history(item)
    if found is not None:
        return found
    leaf = prefix.replace("\\", "/").rstrip("/").split("/")[-1]
    newest: tuple[float, Path] | None = None
    for root in _output_roots():
        folder = root / "Direct3D-V3"
        if not folder.is_dir():
            continue
        for path in folder.glob(leaf + "_*.glb"):
            stamp = path.stat().st_mtime
            if stamp < started - 2:
                continue
            if newest is None or stamp > newest[0]:
                newest = (stamp, path)
    if newest is None:
        raise ValueError("Direct3D-V3 saved no mesh")
    return newest[1]


def _write_report(dest: Path, report: dict) -> None:
    lines = [
        "# mesh edit",
        "",
        f"status: {report['status']}",
        f"source: {report['source']}",
        "",
        "This is a progress record. A failed mesh is not for approval.",
        "",
    ]
    for step in report["steps"]:
        lines.append("## " + ",".join(step["passes"]))
        lines.append("")
        if step.get("prompt_id"):
            lines.append(f"prompt: {step['prompt_id']}")
        if step.get("error"):
            lines.append(f"error: {step['error']}")
        if step.get("mesh"):
            lines.append(
                f"mesh: {step['mesh']} verts={step.get('verts')} span={step.get('span')} "
                f"share={step.get('share')} empty={step.get('empty') or 'none'}"
            )
        if step.get("proportion"):
            lines.append(f"proportion: {step['proportion']}")
        lines.append(f"action: {step['action']}")
        lines.append("")
    dest.mkdir(parents=True, exist_ok=True)
    (dest / "report.md").write_text("\n".join(lines), encoding="utf-8")
    (dest / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")


def run_refine(
    source: Path,
    image: Path,
    dest: Path,
    review: Path,
    *,
    subject_id: str,
    gates: dict,
    server: str,
    passes: tuple[str, ...],
    seed: int = 42,
    timeout: float = 3600,
    refiner: str = "hi3d",
) -> dict:
    """Refine a copy of the source mesh. The source file stays put."""
    refiner = parse_refiner(refiner)
    if not subject_id:
        raise ValueError("subject id is required")
    if not source.is_file():
        raise ValueError(f"missing mesh {source}")
    if not image.is_file():
        raise ValueError(f"missing still {image}")
    if _blocked_still(image.name):
        raise ValueError("that still is not a refine source")
    if source.resolve() == dest.resolve():
        raise ValueError("edit would overwrite the source mesh")
    if dest.name.endswith("-hunyuan-body.glb") or "hunyuan-body-digits" in dest.name:
        raise ValueError("edit would overwrite a kept mesh")
    before = source.stat().st_size
    image_name = comfy_run.upload_image(server, image)
    mesh_name = ""
    if refiner == "hi3d":
        mesh_name = comfy_run.upload_file(server, source, subfolder="3d")
    attempt = ("1536",) if refiner == "direct3d" else passes
    retried = False
    steps: list[dict] = []
    status = "fail"
    kept: Path | None = None
    while True:
        step: dict = {"passes": list(attempt), "refiner": refiner, "action": "stop", "seed": seed}
        if refiner == "direct3d":
            prefix = f"wdb-{subject_id}-direct3d"
            workflow = build_direct3d(image_name, str(source.resolve()), seed=seed, prefix=prefix)
        else:
            prefix = f"wdb-gen/{subject_id}-edit"
            workflow = build_refine(image_name, mesh_name, attempt, seed=seed, prefix=prefix)
        print("refine " + refiner + " " + ",".join(attempt), flush=True)
        started = time.time()
        try:
            prompt_id = comfy_run.queue(server, workflow)
            step["prompt_id"] = prompt_id
            print(f"refine prompt {prompt_id}", flush=True)
            item = comfy_run.wait(server, prompt_id, timeout)
            glb = review / ("refine-" + refiner + "-" + "-".join(attempt) + ".glb")
            if refiner == "direct3d":
                saved = _find_saved_glb(item, prefix, started)
                glb.parent.mkdir(parents=True, exist_ok=True)
                glb.write_bytes(saved.read_bytes())
            else:
                comfy_run.save_3d(server, item, glb)
            measured = mesh_check.check_glb(glb)
            step["mesh"] = str(glb)
            step["verts"] = measured["verts"]
            step["span"] = measured["span"]
            step["empty"] = measured["empty"]
            step["share"] = measured.get("share")
            if measured["ok"]:
                sized = proportion.check_glb(glb, gates)
                step["proportion"] = sized["reason"]
                if sized["ok"]:
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    dest.write_bytes(glb.read_bytes())
                    step["action"] = "kept"
                    status = "pass"
                    kept = dest
                else:
                    step["error"] = sized["reason"]
            else:
                step["error"] = measured["reason"]
        except ValueError as exc:
            step["error"] = str(exc)
            if (
                refiner == "hi3d"
                and _fits_failure(step["error"])
                and not retried
                and attempt != ("512",)
            ):
                step["action"] = "smaller"
                retried = True
                steps.append(step)
                attempt = ("512",)
                continue
        steps.append(step)
        break
    if source.stat().st_size != before:
        raise ValueError("edit changed the source mesh")
    report = {
        "status": status,
        "refiner": refiner,
        "source": str(source),
        "glb": str(kept) if kept else "",
        "steps": steps,
    }
    _write_report(review, report)
    return report


def _blocked_still(name: str) -> bool:
    """The failed finger still is not a refine source."""
    return "female-edit-head" in name


def _vram_now() -> int | None:
    try:
        proc = subprocess.run(
            ["nvidia-smi", "--query-gpu=memory.used", "--format=csv,noheader,nounits"],
            capture_output=True,
            text=True,
            timeout=15,
            check=False,
        )
    except OSError:
        return None
    if proc.returncode != 0:
        return None
    line = (proc.stdout or "").strip().splitlines()
    if not line:
        return None
    try:
        return int(line[0].strip())
    except ValueError:
        return None


def _write_probe_obj(path: Path) -> None:
    """A watertight sphere of about fifty thousand vertices. Not a character."""
    rings, segs = 160, 320
    lines: list[str] = []
    for i in range(rings + 1):
        theta = (i / rings) * math.pi
        for j in range(segs):
            phi = (j / segs) * 2 * math.pi
            x = math.sin(theta) * math.cos(phi)
            y = math.cos(theta)
            z = math.sin(theta) * math.sin(phi)
            lines.append(f"v {x:.5f} {y:.5f} {z:.5f}")
    for i in range(rings):
        for j in range(segs):
            a = i * segs + j + 1
            b = i * segs + (j + 1) % segs + 1
            c = (i + 1) * segs + j + 1
            d = (i + 1) * segs + (j + 1) % segs + 1
            lines.append(f"f {a} {c} {d} {b}")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def _write_probe_png(path: Path) -> None:
    from PIL import Image, ImageDraw
    img = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    ImageDraw.Draw(img).ellipse((96, 16, 416, 496), fill=(210, 180, 150, 255))
    img.save(path)


def probe_stage(server: str | None = None, timeout: float = 3600) -> dict:
    """Run Direct3D-V3 stage 1536 on a stand-in sphere and return the VRAM peak.

    The stand-in is not a character mesh. The failed finger still is not read.
    """
    server = server or comfy_run.SERVER
    stop = threading.Event()
    peak = {"baseline": _vram_now(), "peak": _vram_now()}

    def _sample() -> None:
        while not stop.wait(0.5):
            used = _vram_now()
            if used is None:
                continue
            current = peak["peak"]
            if current is None or used > current:
                peak["peak"] = used

    thread = threading.Thread(target=_sample, name="wdb-vram", daemon=True)
    thread.start()
    status = "fail"
    error = ""
    try:
        with tempfile.TemporaryDirectory(prefix="wdb-d3d-probe-") as folder:
            root = Path(folder)
            mesh = root / "probe-sphere.obj"
            image = root / "probe-still.png"
            _write_probe_obj(mesh)
            _write_probe_png(image)
            if _blocked_still(image.name) or "female" in mesh.name:
                raise ValueError("probe used a blocked source")
            image_name = comfy_run.upload_image(server, image)
            workflow = build_direct3d(
                image_name, str(mesh.resolve()), seed=1, prefix="wdb-probe-direct3d",
            )
            started = time.time()
            prompt_id = comfy_run.queue(server, workflow)
            item = comfy_run.wait(server, prompt_id, timeout)
            saved = _find_saved_glb(item, "wdb-probe-direct3d", started)
            status = "pass"
            saved.unlink(missing_ok=True)
    except (OSError, ValueError, RuntimeError) as exc:
        error = str(exc)
    finally:
        stop.set()
        thread.join(timeout=2)
    return {
        "status": status,
        "baseline_mib": peak["baseline"],
        "peak_mib": peak["peak"],
        "error": error,
        "resolution": DIRECT3D_RESOLUTION,
    }


def probe_hi3d(server: str | None = None, timeout: float = 3600) -> dict:
    """Run the Hi3D chain on a stand-in sphere and return the VRAM peak.

    The stand-in is not a character mesh. The failed finger still is not read.
    """
    server = server or comfy_run.SERVER
    stop = threading.Event()
    peak = {"baseline": _vram_now(), "peak": _vram_now()}

    def _sample() -> None:
        while not stop.wait(0.5):
            used = _vram_now()
            if used is None:
                continue
            current = peak["peak"]
            if current is None or used > current:
                peak["peak"] = used

    thread = threading.Thread(target=_sample, name="wdb-vram-hi3d", daemon=True)
    thread.start()
    status = "fail"
    error = ""
    verts = 0
    try:
        with tempfile.TemporaryDirectory(prefix="wdb-hi3d-probe-") as folder:
            root = Path(folder)
            mesh = root / "probe-sphere.obj"
            image = root / "probe-still.png"
            _write_probe_obj(mesh)
            _write_probe_png(image)
            if _blocked_still(image.name) or "female" in mesh.name:
                raise ValueError("probe used a blocked source")
            image_name = comfy_run.upload_image(server, image)
            mesh_name = comfy_run.upload_file(server, mesh, subfolder="3d")
            workflow = build_refine(
                image_name, mesh_name, CHAIN, seed=1, prefix="wdb-gen/probe-hi3d",
            )
            print("hi3d probe " + ",".join(CHAIN), flush=True)
            prompt_id = comfy_run.queue(server, workflow)
            print(f"hi3d probe prompt {prompt_id}", flush=True)
            item = comfy_run.wait(server, prompt_id, timeout)
            glb = root / "probe-hi3d.glb"
            comfy_run.save_3d(server, item, glb)
            measured = mesh_check.check_glb(glb)
            verts = int(measured.get("verts") or 0)
            if measured["ok"]:
                status = "pass"
            else:
                error = str(measured.get("reason") or "mesh check failed")
            glb.unlink(missing_ok=True)
    except (OSError, ValueError, RuntimeError) as exc:
        error = str(exc)
    finally:
        stop.set()
        thread.join(timeout=2)
    print(
        f"HI3D_PROBE status={status} peak={peak['peak']} verts={verts}",
        flush=True,
    )
    if error:
        print(f"HI3D_PROBE error={error}", flush=True)
    return {
        "status": status,
        "baseline_mib": peak["baseline"],
        "peak_mib": peak["peak"],
        "error": error,
        "verts": verts,
        "passes": list(CHAIN),
    }


def selftest() -> list[str]:
    """The still keeps the subject's pose, and the refine writes a new glb."""
    bad: list[str] = []
    spec = {"id": "crate", "label": "crate", "shape": "A square crate."}
    try:
        prompt_for(spec, "   ")
        bad.append("blank edit text was accepted")
    except ValueError:
        pass
    try:
        parse_passes("1536,512")
        bad.append("a reversed pass list was accepted")
    except ValueError:
        pass
    try:
        parse_passes("256")
        bad.append("an unknown pass was accepted")
    except ValueError:
        pass
    if parse_passes(None) != CHAIN:
        bad.append("the default chain is not 512, 1024, 1536")
    spoken = prompt_for(spec, "A round window.")
    if "round window" not in spoken["prompt"] or "Full-body" not in spoken["prompt"]:
        bad.append("the edit still dropped the whole subject")
    if "T-pose" not in spoken["prompt"]:
        bad.append("the edit still dropped the mesh pose")
    if "thumb" in spoken["prompt"].lower() or "finger" in spoken["prompt"].lower():
        bad.append("a crate edit grew a hand")
    if "chibi" in spoken["prompt"].lower() or "short legs" in spoken["prompt"].lower():
        bad.append("the edit still asks for a chibi head")
    if "realistic proportions" in spoken["negative"]:
        bad.append("the edit negative bans realistic proportions")
    still = build_still(spoken["prompt"], spoken["negative"], seed=spoken["seed"], prefix="wdb-gen/crate-edit-still")
    blob = json.dumps(still)
    if "LoadImage" in blob or "image_1" in blob:
        bad.append("a text still copied a plate")
    if still["4"]["inputs"]["resolution"] != 1024:
        bad.append("a text still dropped the square latent")
    if still["1"]["inputs"]["device"] != "cpu":
        bad.append("the edit encoder is not on CPU")
    referenced = build_still(
        spoken["prompt"], spoken["negative"], seed=1, prefix="wdb-gen/crate-edit-still", reference="plate.png",
    )
    ref_inputs = referenced["4"]["inputs"]
    if ref_inputs.get("images.image_1") != ["8", 0] or ref_inputs.get("resolution") != 0 or ref_inputs.get("vae") != ["3", 0]:
        bad.append("a reference still did not keep the reference size")
    if referenced["5"]["inputs"]["negative"] != ["9", 0] or "vae" in referenced["9"]["inputs"]:
        bad.append("the negative encode was shown the reference")
    if referenced["8"]["inputs"]["image"] != "plate.png":
        bad.append("a reference still dropped its image")
    paired = build_still(
        spoken["prompt"], spoken["negative"], seed=1, prefix="wdb-gen/crate-edit-still",
        reference=["back.png", "front.png"],
    )
    paired_inputs = paired["4"]["inputs"]
    if paired_inputs.get("images.image_1") != ["8", 0] or paired_inputs.get("images.image_2") != ["10", 0]:
        bad.append("an edit dropped the second reference")
    if paired["8"]["inputs"]["image"] != "back.png" or paired["10"]["inputs"]["image"] != "front.png":
        bad.append("an edit put the later picture in the camera slot")
    if paired["5"]["inputs"]["negative"] != ["9", 0] or "images.image_1" in paired["9"]["inputs"]:
        bad.append("an edit showed the negative a reference")
    try:
        build_still("x", "y", seed=1, prefix="wdb-gen/crate-hunyuan-body")
        bad.append("a kept-body still prefix was accepted")
    except ValueError:
        pass
    root = Path("C:/wdb-edit-selftest")
    dest = edit_dest(root, "female")
    source = kept_source(root, "female")
    if dest.name != "female-hunyuan-body-edit.glb" or dest == source:
        bad.append("edit dest is the kept body")
    if "digits" in dest.name:
        bad.append("edit dest is the digits mesh")
    refine = build_refine("still.png", "3d/female-hunyuan-body.glb", CHAIN, seed=42, prefix="wdb-gen/female-edit")
    stages = [node for node in refine.values() if node["class_type"] == "Hi3DRefineStage"]
    decodes = [key for key, node in refine.items() if node["class_type"] == "VAEDecodeHi3D"]
    if [node["inputs"]["resolution"] for node in stages] != ["512", "1024", "1536"]:
        bad.append("the refine chain is not 512, then 1024, then 1536")
    if stages[0]["inputs"]["mesh"] != ["24", 0]:
        bad.append("the first pass skipped the remesh")
    if stages[1]["inputs"]["mesh"] != [decodes[0], 0]:
        bad.append("1024 did not take the decoded 512 mesh")
    if refine["80"]["inputs"]["mesh"] != [decodes[-1], 0]:
        bad.append("save is not the last decode")
    if refine["24"]["inputs"]["sign_mode"] != "solid" or refine["24"]["inputs"]["sign_mode.fill"] != 20:
        bad.append("the remesh is not the solid watertight pass")
    if refine["7"]["inputs"]["pad_factor"] != 1.2 or refine["7"]["inputs"]["background"] != "#ffffff":
        bad.append("the crop is not the whole subject on white")
    if refine["10"]["inputs"]["model_file"] != "3d/female-hunyuan-body.glb":
        bad.append("the refine graph dropped the source mesh")
    names = {node["class_type"] for node in refine.values()}
    if "Hunyuan3Dv2Conditioning" in names or "ImageOnlyCheckpointLoader" in names:
        bad.append("the refine graph rebuilt the body")
    one = build_refine("still.png", "3d/crate.glb", ("512",), seed=1, prefix="wdb-gen/crate-edit")
    if sum(node["class_type"] == "Hi3DRefineStage" for node in one.values()) != 1:
        bad.append("a single pass ran the whole chain")
    if not _fits_failure("CUDA out of memory"):
        bad.append("an out-of-memory error was missed")
    if _fits_failure("node Hi3D missing"):
        bad.append("a missing node was treated as a fit failure")
    try:
        build_refine("still.png", "3d/crate.glb", ("512",), seed=1, prefix="wdb-gen/crate-hunyuan-body-digits")
        bad.append("a digits prefix was accepted")
    except ValueError:
        pass
    if parse_refiner(None) != "hi3d" or parse_refiner("Hi3D") != "hi3d":
        bad.append("the default refiner is not Hi3D")
    if parse_refiner("direct3d") != "direct3d":
        bad.append("direct3d was not accepted")
    try:
        parse_refiner("trellis")
        bad.append("an unknown refiner was accepted")
    except ValueError:
        pass
    if not _blocked_still("female-edit-head.png") or _blocked_still("crate-still.png"):
        bad.append("the blocked still check moved")
    direct = build_direct3d("still.png", "C:/meshes/crate.obj", seed=7, prefix="wdb-gen/crate-direct3d")
    refine_node = direct["3"]["inputs"]
    if direct["3"]["class_type"] != "Direct3DRefineFileClean":
        bad.append("direct3d did not use the file refiner")
    if refine_node["resolution"] != 1536 or refine_node["stage_mode"] != "single_stage":
        bad.append("direct3d is not a single stage 1536")
    if refine_node["start_resolution"] != "1536":
        bad.append("direct3d would look for a lower stage")
    if refine_node["offline"] is not True:
        bad.append("direct3d would fetch weights")
    if direct["2"]["inputs"]["absolute_or_input_relative_path"] != "C:/meshes/crate.obj":
        bad.append("direct3d dropped the source mesh")
    if any(node["class_type"].startswith("Hi3D") for node in direct.values()):
        bad.append("the direct3d graph loaded Hi3D")
    blob = json.dumps(direct)
    if "512" in blob or "1024" in blob:
        bad.append("the direct3d graph names a stage that is not on disk")
    try:
        build_direct3d("still.png", "C:/meshes/crate.obj", seed=1, prefix="wdb-gen/crate-hunyuan-body")
        bad.append("a kept-body direct3d prefix was accepted")
    except ValueError:
        pass
    with tempfile.TemporaryDirectory(prefix="wdb-d3d-hist-") as folder:
        sample = Path(folder) / "saved.glb"
        sample.write_bytes(b"glb")
        found = _glb_from_history({"outputs": {"3": {"text": [str(sample)]}}})
        if found != sample:
            bad.append("a saved direct3d path was missed")
    return bad
