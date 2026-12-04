"""Reference graphs for the still weights that are not the pipeline default.

The default still is smooth.workflow_for, Qwen Image 2.1 int8. These graphs
are the other weights. A reference is a VAE latent on the positive only and
is held at timestep 0. The negative does not receive the picture. Z-Image-Turbo
has no SigLIP embedder, so an Omni VAE reference speckles the plate. A single
view puts picture 1 on the Fun ControlNet as a pose drawing, with no Canny.
Canny of a clothed bible copies that standing pose and those clothes. A
three-image sheet stays text-only so one silhouette is not forced onto every cell.
Z-Image-Turbo and Krea 2 Turbo are distilled for CFG 1, and at CFG 1 the sampler
skips the negative. Both graphs keep CFG at 1 and steer with Normalized Attention
Guidance, which reads that negative inside attention. Krea also asks for one
flat #FF00FF field, because a graded magenta field breaks the plate key.
"""
from __future__ import annotations

from . import smooth, store

QWEN_INT8 = smooth._UNET
QWEN_BF16 = "qwen_image_2.1_bf16.safetensors"
KLEIN = "flux-2-klein-base-4b-fp8.safetensors"
ZIMAGE = "z_image_turbo_int8_convrot.safetensors"
KREA = "krea2_turbo_fp8_scaled.safetensors"
ZIMAGE_CONTROL = "Z-Image-Turbo-Fun-Controlnet-Union.safetensors"
# The node's own default of 5 is hotter than the paper's working range.
NAG_SCALE = 2.5
NAG_ALPHA = 0.5
NAG_TAU = 1.5
_KREA_FIELD = (
    "Pure solid magenta (#FF00FF) background, even studio lighting, "
    "no gradients or shadows on the background."
)
# Krea draws the word "mannequin" as ball joints and crash-dummy pads.
_KREA_BODY = (
    "The skin is one continuous surface, like a clay sculpt. "
    "No joint cuts, no ball joints, no sockets, no segmented limbs, and no crash-test-dummy padding. "
    "The body is square to its camera and is not twisted. "
    "On a front or a back, both shoulders are the same distance from the camera. "
    "On a side, the far shoulder is hidden directly behind the near shoulder, "
    "and neither the front of the chest nor the back is visible."
)
_KREA_JOINT_BAN = (
    "mannequin joints, ball joint, shoulder socket, knee socket, segmented torso, "
    "crash test dummy, dummy padding, panel padding, plastic doll"
)
CAPS = {"qwen-int8": 16, "qwen-bf16": 16, "klein": 8, "zimage": 3, "krea": 3}


def _names(model: str, references: list[str] | None) -> list[str]:
    if model not in CAPS:
        raise ValueError(f"unknown still model {model}")
    names = [str(item) for item in (references or [])]
    if any(not item for item in names):
        raise ValueError("reference image is required")
    if len(names) > CAPS[model]:
        raise ValueError(f"{model} takes at most {CAPS[model]} references")
    return names


def _qwen(prompt: str, negative: str, prefix: str, names: list[str], *, unet: str, seed: int) -> dict:
    return smooth.qwen_graph(
        prompt, negative, seed=seed, prefix=prefix, unet=unet, references=names or None,
    )


def _klein(prompt: str, negative: str, prefix: str, names: list[str], *, seed: int) -> dict:
    graph = {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": KLEIN, "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen_3_4b_fp4_flux2.safetensors", "type": "flux2", "device": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": "flux2-vae.safetensors"}},
        "4": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt, "clip": ["2", 0]}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"text": negative, "clip": ["2", 0]}},
        "6": {"class_type": "CFGGuider", "inputs": {"model": ["1", 0], "positive": ["4", 0], "negative": ["5", 0], "cfg": 5.0}},
        "7": {"class_type": "KSamplerSelect", "inputs": {"sampler_name": "euler"}},
        "8": {"class_type": "Flux2Scheduler", "inputs": {"steps": 20, "width": store.PICTURE, "height": store.PICTURE}},
        "9": {"class_type": "EmptyFlux2LatentImage", "inputs": {"width": store.PICTURE, "height": store.PICTURE, "batch_size": 1}},
        "10": {"class_type": "RandomNoise", "inputs": {"noise_seed": seed}},
        "11": {
            "class_type": "SamplerCustomAdvanced",
            "inputs": {"noise": ["10", 0], "guider": ["6", 0], "sampler": ["7", 0], "sigmas": ["8", 0], "latent_image": ["9", 0]},
        },
        "12": {"class_type": "VAEDecode", "inputs": {"samples": ["11", 0], "vae": ["3", 0]}},
        "13": {"class_type": "SaveImage", "inputs": {"images": ["12", 0], "filename_prefix": prefix}},
    }
    if not names:
        return graph
    previous = ["4", 0]
    for index, name in enumerate(names):
        load = str(14 + index * 2)
        encoded = str(15 + index * 2)
        graph[load] = {"class_type": "LoadImage", "inputs": {"image": name}}
        graph[encoded] = {"class_type": "VAEEncode", "inputs": {"pixels": [load, 0], "vae": ["3", 0]}}
        held = str(30 + index)
        graph[held] = {"class_type": "ReferenceLatent", "inputs": {"conditioning": previous, "latent": [encoded, 0]}}
        previous = [held, 0]
    # Encode ids for eight references land on 29. The method node stays above that.
    graph["40"] = {
        "class_type": "FluxKontextMultiReferenceLatentMethod",
        "inputs": {"conditioning": previous, "reference_latents_method": "index_timestep_zero"},
    }
    graph["6"]["inputs"]["positive"] = ["40", 0]
    return graph


def _nag(model: list) -> dict:
    return {
        "class_type": "NAGuidance",
        "inputs": {
            "model": model,
            "nag_scale": NAG_SCALE,
            "nag_alpha": NAG_ALPHA,
            "nag_tau": NAG_TAU,
        },
    }


def _with_krea_field(prompt: str) -> str:
    text = " ".join(prompt.replace("mannequin", "clay figure").replace("Mannequin", "Clay figure").split())
    if _KREA_BODY not in text:
        text = text + " " + _KREA_BODY
    if _KREA_FIELD not in text:
        text = text + " " + _KREA_FIELD
    return text


def _with_krea_negative(negative: str) -> str:
    text = " ".join(negative.split())
    if "crash test dummy" in text:
        return text
    return text.rstrip(",") + ", " + _KREA_JOINT_BAN


def _zimage(prompt: str, negative: str, prefix: str, names: list[str], *, seed: int) -> dict:
    # Turbo's DiT has no siglip embedder. Omni VAE latents still set omni mode
    # and splice image tokens the distilled weight never trained on.
    # Picture 1 is a pose drawing. Canny of the clothed bible locks its stance.
    graph = {
        "1": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen_3_4b_fp8_mixed.safetensors", "type": "lumina2", "device": "default"}},
        "2": {"class_type": "UNETLoader", "inputs": {"unet_name": ZIMAGE, "weight_dtype": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": "ae.safetensors"}},
        "4": {"class_type": "ModelSamplingAuraFlow", "inputs": {"model": ["2", 0], "shift": 3.0}},
        "5": {"class_type": "EmptySD3LatentImage", "inputs": {"width": store.PICTURE, "height": store.PICTURE, "batch_size": 1}},
        "6": {
            "class_type": "TextEncodeZImageOmni",
            "inputs": {"clip": ["1", 0], "prompt": prompt, "auto_resize_images": True},
        },
        "16": {
            "class_type": "TextEncodeZImageOmni",
            "inputs": {"clip": ["1", 0], "prompt": negative, "auto_resize_images": True},
        },
        "15": _nag(["4", 0]),
        "8": {
            "class_type": "KSampler",
            "inputs": {
                "model": ["15", 0],
                "seed": seed,
                "steps": 8,
                "cfg": 1.0,
                "sampler_name": "res_multistep",
                "scheduler": "simple",
                "positive": ["6", 0],
                "negative": ["16", 0],
                "latent_image": ["5", 0],
                "denoise": 1.0,
            },
        },
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["3", 0]}},
        "10": {"class_type": "SaveImage", "inputs": {"images": ["9", 0], "filename_prefix": prefix}},
    }
    if names and len(names) < 3:
        graph["11"] = {"class_type": "LoadImage", "inputs": {"image": names[0]}}
        graph["13"] = {"class_type": "ModelPatchLoader", "inputs": {"name": ZIMAGE_CONTROL}}
        graph["14"] = {
            "class_type": "QwenImageDiffsynthControlnet",
            "inputs": {
                "model": ["4", 0],
                "model_patch": ["13", 0],
                "vae": ["3", 0],
                "image": ["11", 0],
                "strength": 0.9,
            },
        }
        graph["15"] = _nag(["14", 0])
    return graph


def _krea(prompt: str, negative: str, prefix: str, names: list[str], *, seed: int) -> dict:
    prompt = _with_krea_field(prompt)
    negative = _with_krea_negative(negative)
    if not names:
        return {
            "1": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen3vl_4b_fp8_scaled.safetensors", "type": "krea2", "device": "cpu"}},
            "2": {"class_type": "UNETLoader", "inputs": {"unet_name": KREA, "weight_dtype": "default"}},
            "3": {"class_type": "VAELoader", "inputs": {"vae_name": "qwen_image_vae.safetensors"}},
            "4": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt, "clip": ["1", 0]}},
            "5": {"class_type": "CLIPTextEncode", "inputs": {"text": negative, "clip": ["1", 0]}},
            "6": _nag(["2", 0]),
            "7": {"class_type": "EmptyLatentImage", "inputs": {"width": store.PICTURE, "height": store.PICTURE, "batch_size": 1}},
            "8": {
                "class_type": "KSampler",
                "inputs": {
                    "model": ["6", 0], "seed": seed, "steps": 8, "cfg": 1.0,
                    "sampler_name": "euler", "scheduler": "simple",
                    "positive": ["4", 0], "negative": ["5", 0], "latent_image": ["7", 0], "denoise": 1.0,
                },
            },
            "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["3", 0]}},
            "10": {"class_type": "SaveImage", "inputs": {"images": ["9", 0], "filename_prefix": prefix}},
        }
    encoded = {
        "class_type": "TextEncodeQwenImageEditPlus",
        "inputs": {"clip": ["1", 0], "vae": ["3", 0], "prompt": prompt},
    }
    graph = {
        "1": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen3vl_4b_fp8_scaled.safetensors", "type": "krea2", "device": "cpu"}},
        "2": {"class_type": "UNETLoader", "inputs": {"unet_name": KREA, "weight_dtype": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": "qwen_image_vae.safetensors"}},
        "4": {"class_type": "LoraLoaderModelOnly", "inputs": {"model": ["2", 0], "lora_name": "krea2_style_reference.safetensors", "strength_model": 1.0}},
        "5": {"class_type": "ModelSamplingFlux", "inputs": {"model": ["4", 0], "max_shift": 1.15, "base_shift": 0.5, "width": store.PICTURE, "height": store.PICTURE}},
        "7": encoded,
        "8": {
            "class_type": "FluxKontextMultiReferenceLatentMethod",
            "inputs": {"conditioning": ["7", 0], "reference_latents_method": "index_timestep_zero"},
        },
        "18": {"class_type": "CLIPTextEncode", "inputs": {"text": negative, "clip": ["1", 0]}},
        "9": _nag(["5", 0]),
        "10": {"class_type": "EmptyLatentImage", "inputs": {"width": store.PICTURE, "height": store.PICTURE, "batch_size": 1}},
        "11": {"class_type": "CFGGuider", "inputs": {"model": ["9", 0], "positive": ["8", 0], "negative": ["18", 0], "cfg": 1.0}},
        "12": {"class_type": "KSamplerSelect", "inputs": {"sampler_name": "euler"}},
        "13": {"class_type": "BasicScheduler", "inputs": {"model": ["5", 0], "scheduler": "simple", "steps": 8, "denoise": 1.0}},
        "14": {"class_type": "RandomNoise", "inputs": {"noise_seed": seed}},
        "15": {
            "class_type": "SamplerCustomAdvanced",
            "inputs": {"noise": ["14", 0], "guider": ["11", 0], "sampler": ["12", 0], "sigmas": ["13", 0], "latent_image": ["10", 0]},
        },
        "16": {"class_type": "VAEDecode", "inputs": {"samples": ["15", 0], "vae": ["3", 0]}},
        "17": {"class_type": "SaveImage", "inputs": {"images": ["16", 0], "filename_prefix": prefix}},
    }
    for index, name in enumerate(names):
        nid = str(20 + index)
        graph[nid] = {"class_type": "LoadImage", "inputs": {"image": name}}
        encoded["inputs"][f"image{index + 1}"] = [nid, 0]
    return graph


def background_mask_graph(image_name: str, prefix: str) -> dict:
    """Mask from the installed BiRefNet weight. Krea's web remover is not on this machine."""
    if not image_name:
        raise ValueError("background mask needs an image")
    return {
        "1": {"class_type": "LoadImage", "inputs": {"image": image_name}},
        "2": {"class_type": "LoadBackgroundRemovalModel", "inputs": {"bg_removal_name": "birefnet.safetensors"}},
        "3": {"class_type": "RemoveBackground", "inputs": {"bg_removal_model": ["2", 0], "image": ["1", 0]}},
        "4": {"class_type": "MaskToImage", "inputs": {"mask": ["3", 0]}},
        "5": {"class_type": "SaveImage", "inputs": {"images": ["4", 0], "filename_prefix": prefix}},
    }


def graph_for(
    model: str,
    prompt: str,
    negative: str,
    prefix: str,
    references: list[str] | None = None,
    *,
    seed: int = 101,
) -> dict:
    """One still graph. references are Comfy input names, already keyed."""
    names = _names(model, references)
    if model == "qwen-int8":
        return _qwen(prompt, negative, prefix, names, unet=QWEN_INT8, seed=seed)
    if model == "qwen-bf16":
        return _qwen(prompt, negative, prefix, names, unet=QWEN_BF16, seed=seed)
    if model == "klein":
        return _klein(prompt, negative, prefix, names, seed=seed)
    if model == "zimage":
        return _zimage(prompt, negative, prefix, names, seed=seed)
    return _krea(prompt, negative, prefix, names, seed=seed)


def _has_picture(node: dict) -> bool:
    inputs = node.get("inputs") or {}
    for key, value in inputs.items():
        if key.startswith("image") or key in ("pixels", "latent"):
            if isinstance(value, list):
                return True
    return False


def selftest() -> list[str]:
    """Reference wiring only. Does not call Comfy."""
    bad: list[str] = []
    bare = graph_for("qwen-int8", "A figure.", "blur", "pipeline/bare")
    if bare["2"]["inputs"]["unet_name"] != QWEN_INT8 or "LoadImage" in str(bare):
        bad.append("the int8 still grew a reference or left its weight")
    if bare["4"]["inputs"].get("resolution") != store.PICTURE:
        bad.append("the int8 still left the picture size")
    heavy = graph_for("qwen-bf16", "A figure.", "blur", "pipeline/heavy", ["cell.png"])
    if heavy["2"]["inputs"]["unet_name"] != QWEN_BF16 or heavy["4"]["inputs"].get("vae") != ["3", 0]:
        bad.append("the bf16 still dropped the encoder VAE")
    if heavy["5"]["inputs"]["negative"] != ["9", 0] or _has_picture(heavy["9"]):
        bad.append("the bf16 negative was shown the reference")
    if heavy["4"]["inputs"].get("resolution") != store.PICTURE:
        bad.append("the bf16 still left the picture size")
    klein = graph_for("klein", "A figure.", "blur", "pipeline/klein", ["front.png", "bible.png"])
    if klein["6"]["inputs"]["positive"] != ["40", 0] or klein["6"]["inputs"]["negative"] != ["5", 0]:
        bad.append("Klein put a reference on the negative")
    if klein["40"]["inputs"]["reference_latents_method"] != "index_timestep_zero":
        bad.append("Klein left the reference on the offset method")
    full = graph_for("klein", "A figure.", "blur", "pipeline/klein8", [f"{i}.png" for i in range(8)])
    if full["40"]["class_type"] != "FluxKontextMultiReferenceLatentMethod" or full["29"]["class_type"] != "VAEEncode":
        bad.append("Klein's eighth reference overwrote the reference method")
    if klein["15"]["inputs"]["vae"] != ["3", 0] or klein["17"]["inputs"]["vae"] != ["3", 0]:
        bad.append("Klein did not VAE-encode both references")
    if _has_picture(klein["5"]):
        bad.append("Klein's negative text received a picture")
    zimage = graph_for("zimage", "A figure.", "blur", "pipeline/z", ["front.png", "bible.png"])
    if zimage["6"]["inputs"].get("vae") or zimage["6"]["inputs"].get("image1"):
        bad.append("Z-Image spliced an Omni reference into Turbo")
    if zimage["11"]["inputs"]["image"] != "front.png" or zimage["14"]["inputs"]["image"] != ["11", 0]:
        bad.append("Z-Image did not put the pose drawing on the controlnet")
    if "12" in zimage:
        bad.append("Z-Image ran Canny on the pose drawing")
    if zimage["15"]["inputs"]["model"] != ["14", 0] or zimage["8"]["inputs"]["model"] != ["15", 0]:
        bad.append("Z-Image left the Fun ControlNet off the sampler")
    if zimage["13"]["inputs"]["name"] != ZIMAGE_CONTROL:
        bad.append("Z-Image left the Fun ControlNet off the sampler")
    if zimage["8"]["inputs"]["negative"] != ["16", 0] or zimage["16"]["inputs"]["prompt"] != "blur":
        bad.append("Z-Image dropped the negative")
    if zimage["8"]["inputs"]["cfg"] != 1.0 or zimage["15"]["class_type"] != "NAGuidance":
        bad.append("Z-Image did not keep CFG 1 with NAG")
    if zimage["14"]["inputs"]["strength"] != 0.9:
        bad.append("Z-Image control strength left the pose setting")
    z3 = graph_for("zimage", "A figure.", "blur", "pipeline/z3", ["a.png", "b.png", "c.png"])
    if "11" in z3 or z3["6"]["inputs"].get("image1") or z3["15"]["inputs"]["model"] != ["4", 0]:
        bad.append("Z-Image forced the front control onto a three-image sheet")
    if z3["8"]["inputs"]["model"] != ["15", 0] or z3["16"]["inputs"]["prompt"] != "blur":
        bad.append("Z-Image sheet dropped the negative")
    k3 = graph_for("krea", "A figure.", "blur", "pipeline/k3", ["a.png", "b.png", "c.png"])
    if k3["7"]["inputs"].get("image3") != ["22", 0] or _has_picture(k3["18"]):
        bad.append("Krea dropped the third reference or showed it to the negative")
    q3 = graph_for("qwen-int8", "A figure.", "blur", "pipeline/q3", ["a.png", "b.png", "c.png"])
    if q3["4"]["inputs"].get("images.image_3") != ["11", 0] or q3["5"]["inputs"]["negative"] != ["9", 0]:
        bad.append("Qwen dropped the third reference or showed it to the negative")
    if _has_picture(q3["9"]):
        bad.append("Qwen's negative encode received a picture")
    krea = graph_for("krea", "A figure.", "blur", "pipeline/krea", ["front.png", "bible.png"])
    if krea["7"]["inputs"].get("vae") != ["3", 0] or krea["7"]["inputs"].get("image2") != ["21", 0]:
        bad.append("Krea did not VAE-encode both references")
    if krea["8"]["inputs"]["reference_latents_method"] != "index_timestep_zero":
        bad.append("Krea left the reference method unset")
    if krea["11"]["inputs"]["negative"] != ["18", 0] or _has_picture(krea["18"]):
        bad.append("Krea showed the reference to the negative")
    if krea["9"]["class_type"] != "NAGuidance" or krea["11"]["inputs"]["model"] != ["9", 0]:
        bad.append("Krea did not apply the negative through NAG")
    if krea["11"]["inputs"]["cfg"] != 1.0 or "#FF00FF" not in krea["7"]["inputs"]["prompt"]:
        bad.append("Krea left the distilled cfg or the flat field")
    bare_krea = graph_for("krea", "A figure.", "no ears", "pipeline/krea0")
    if not bare_krea["5"]["inputs"]["text"].startswith("no ears") or bare_krea["8"]["inputs"]["negative"] != ["5", 0]:
        bad.append("Krea text-only dropped the negative")
    if bare_krea["6"]["class_type"] != "NAGuidance" or bare_krea["8"]["inputs"]["cfg"] != 1.0:
        bad.append("Krea text-only left NAG or raised CFG")
    if klein["9"]["inputs"].get("width") != store.PICTURE or klein["8"]["inputs"].get("width") != store.PICTURE:
        bad.append("Klein did not use the picture size")
    if zimage["5"]["inputs"].get("width") != store.PICTURE:
        bad.append("Z-Image did not use the picture size")
    if krea["10"]["inputs"].get("width") != store.PICTURE or krea["5"]["inputs"].get("width") != store.PICTURE:
        bad.append("Krea did not use the picture size")
    if bare_krea["7"]["inputs"].get("width") != store.PICTURE:
        bad.append("Krea text-only did not use the picture size")
    worded = graph_for("krea", "A smooth bald mannequin.", "blur", "pipeline/krea-word", ["a.png"])
    spoken = worded["7"]["inputs"]["prompt"].lower()
    if "mannequin" in spoken or "continuous surface" not in spoken or "not twisted" not in spoken:
        bad.append("Krea still asked for a mannequin or dropped the square-body line")
    if "crash test dummy" not in worded["18"]["inputs"]["text"]:
        bad.append("Krea dropped the joint ban")
    mask = background_mask_graph("plate.png", "pipeline/mask")
    if mask["2"]["inputs"]["bg_removal_name"] != "birefnet.safetensors" or mask["4"]["inputs"]["mask"] != ["3", 0]:
        bad.append("the background mask did not use BiRefNet")
    try:
        background_mask_graph("", "pipeline/mask")
        bad.append("an empty plate was accepted for the mask")
    except ValueError:
        pass
    try:
        graph_for("zimage", "A figure.", "blur", "pipeline/z", ["a.png", "b.png", "c.png", "d.png"])
        bad.append("Z-Image accepted a fourth reference")
    except ValueError:
        pass
    return bad
