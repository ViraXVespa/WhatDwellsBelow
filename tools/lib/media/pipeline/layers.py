"""Restack piece sheets that were shot from one shared animation.

The stand-in draws body, eyes, and coat parented together, then each piece
alone, on the same poses and the same origin. Restack pastes those sheets
at 0,0 in capture order. A fused Pixal mesh is not a layer source. Blender
is not launched.
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw

from . import store

CAPTURE_ORDER = (
    "body", "pants", "boots", "coat", "neckband",
    "eyes", "brows", "nose", "mouth", "ears", "hair",
)
STAND_IN = ("body", "eyes", "coat")
_BOB = (0, 4, 8)
STAND_FRAMES = len(_BOB)
_BODY = (186, 140, 110, 255)
_EYES = (20, 40, 90, 255)
_COAT = (120, 32, 48, 255)


def refuse_source(name: str) -> None:
    """A fused clothed mesh is not split into layers."""
    low = Path(name).name.lower()
    if "female" in low and "pixal" in low:
        raise ValueError("a fused mesh is not a layer source")


def layer_name(subject_id: str, piece: str, frame: int) -> str:
    return f"{subject_id}-layer-{piece}-{frame:02d}.png"


def overlay_name(subject_id: str, body: str, frame: int) -> str:
    return f"{subject_id}-overlay-{body}-{frame:02d}.png"


def piece_frame(name: str, frame: int) -> Image.Image:
    """One piece on a transparent 128 frame. Eyes and the coat use the body's bob."""
    if frame < 0 or frame >= len(_BOB):
        raise ValueError(f"missing piece {name}")
    if name not in STAND_IN:
        raise ValueError(f"missing piece {name}")
    image = Image.new("RGBA", (store.CANVAS, store.CANVAS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    bob = _BOB[frame]
    if name == "body":
        draw.rectangle((46, 24 + bob, 82, 112 + bob), fill=_BODY)
    elif name == "eyes":
        draw.rectangle((54, 34 + bob, 60, 40 + bob), fill=_EYES)
        draw.rectangle((68, 34 + bob, 74, 40 + bob), fill=_EYES)
    else:
        draw.rectangle((40, 58 + bob, 88, 100 + bob), fill=_COAT)
    return image


def restack(sheets: list[Image.Image]) -> Image.Image:
    """Paste each sheet at 0,0. Later sheets cover earlier ones."""
    if not sheets:
        raise ValueError("missing piece")
    size = sheets[0].size
    if size != (store.CANVAS, store.CANVAS):
        raise ValueError(f"sheet is {size[0]}x{size[1]}")
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    for sheet in sheets:
        if sheet.mode != "RGBA" or sheet.size != size:
            raise ValueError(f"sheet is {sheet.size[0]}x{sheet.size[1]}")
        canvas.alpha_composite(sheet)
    return canvas


def combined_frame(frame: int) -> Image.Image:
    """The full stack for this pose, in capture order."""
    sheets = [piece_frame(name, frame) for name in STAND_IN]
    try:
        return restack(sheets)
    finally:
        for sheet in sheets:
            sheet.close()


def capture_order(pieces: set[str]) -> list[str]:
    """Known pieces in capture order. An unknown name fails."""
    if not pieces:
        raise ValueError("missing piece")
    unknown = sorted(pieces - set(CAPTURE_ORDER))
    if unknown:
        raise ValueError(f"missing piece {unknown[0]}")
    return [name for name in CAPTURE_ORDER if name in pieces]


def selftest() -> list[str]:
    """Parented stand-ins. Restack matches the combined frames. Blender is not launched."""
    bad: list[str] = []
    opened: list[Image.Image] = []
    try:
        combined = []
        isolated: dict[str, list[Image.Image]] = {name: [] for name in STAND_IN}
        for frame in range(len(_BOB)):
            for name in STAND_IN:
                isolated[name].append(piece_frame(name, frame))
            combined.append(restack([isolated[name][frame] for name in STAND_IN]))
        opened.extend(combined)
        for frames in isolated.values():
            opened.extend(frames)
        for frame, image in enumerate(combined):
            stacked = restack([isolated[name][frame] for name in STAND_IN])
            opened.append(stacked)
            if stacked.tobytes() != image.tobytes():
                bad.append("restack missed the combined frame")
                break
        if combined[0].tobytes() == combined[1].tobytes():
            bad.append("the stack did not move")
        eye = isolated["eyes"][0]
        moved = isolated["eyes"][1]
        if eye.getpixel((57, 36))[3] == 0 or moved.getpixel((57, 36))[3] != 0:
            bad.append("eyes did not move with the body")
        if moved.getpixel((57, 40))[3] == 0:
            bad.append("eyes left the body")
        wrong = restack([isolated[name][0] for name in ("eyes", "body", "coat")])
        opened.append(wrong)
        if wrong.tobytes() == combined[0].tobytes():
            bad.append("capture order did not matter")
        if combined[0].getpixel((57, 36))[:3] != _EYES[:3]:
            bad.append("the eyes were covered")
        if wrong.getpixel((57, 36))[:3] == _EYES[:3]:
            bad.append("a later body did not cover the eyes")
        try:
            piece_frame("hoop", 0)
            bad.append("a missing piece was drawn")
        except ValueError:
            pass
        try:
            capture_order(set())
            bad.append("an empty stack was accepted")
        except ValueError:
            pass
        try:
            refuse_source("female-pixal-4view-tex_00001_.glb")
            bad.append("the fused mesh was accepted")
        except ValueError:
            pass
        try:
            refuse_source("female-hunyuan-body.glb")
        except ValueError:
            bad.append("the kept body was refused")
        try:
            refuse_source("pixal-sphere.glb")
        except ValueError:
            bad.append("a pixal name without the female mesh was refused")
    finally:
        for image in opened:
            image.close()
    return bad
