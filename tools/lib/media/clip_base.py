#!/usr/bin/env python3
"""Shared bottom layer for the `media.py clip` modules: ffmpeg primitives (probe, run, trim, join, caption,
side-by-side, X/GIF export), a font helper, and the pure-geometry / frame-pixel probes the fx, track and compose
modules share. Nothing here imports any other clip module, so the clip stack is a DAG: clip_edit (CLI + dispatch)
-> clip_compose -> clip_track / clip_promo -> clip_fx -> clip_base.

The names are also re-exported from clip_edit.py, which keeps its documented importable surface
(info, encode_seq, trim, join, caption, sbs, export) for the shots.py movie code.
"""
from __future__ import annotations

import json
import subprocess
import tempfile
from pathlib import Path

X_MAX = {"w": 1280, "h": 720, "sec": 140.0, "mb": 512.0, "gif_mb": 15.0}
H264 = ["-c:v", "libx264", "-preset", "slow", "-crf", "20", "-pix_fmt", "yuv420p", "-movflags", "+faststart"]

def _run(cmd: list[str]) -> None:
    p = subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", *cmd], capture_output=True, text=True)
    if p.returncode != 0:
        raise SystemExit("ffmpeg failed: " + (p.stderr.strip().splitlines() or ["?"])[-1])

def info(path: Path) -> dict:
    """{w, h, fps, sec, mb, codec} of the first video stream."""
    p = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
                        "stream=width,height,r_frame_rate,codec_name,nb_frames:format=duration,size", "-of", "json", str(path)],
                       capture_output=True, text=True)
    if p.returncode != 0:
        raise SystemExit("ffprobe failed on %s" % path)
    d = json.loads(p.stdout)
    st, fm = d["streams"][0], d["format"]
    num, den = (st.get("r_frame_rate") or "0/1").split("/")
    return {"w": int(st["width"]), "h": int(st["height"]), "fps": round(int(num) / max(1, int(den)), 2),
            "sec": round(float(fm.get("duration", 0)), 2), "mb": round(int(fm.get("size", 0)) / 1048576, 2), "codec": st.get("codec_name", "")}

def encode_seq(pattern: Path, fps: int, start: int, count: int, out: Path, size: tuple[int, int] = (0, 0)) -> Path:
    """PNG sequence (printf `pattern`, first index `start`, `count` frames) -> H.264 MP4, fitted into `size` when given."""
    fit = "scale=%d:%d:force_original_aspect_ratio=decrease:flags=lanczos," % size if size[0] > 0 and size[1] > 0 else ""
    _run(["-framerate", str(fps), "-start_number", str(start), "-i", str(pattern), "-frames:v", str(count),
          "-vf", fit + "pad=ceil(iw/2)*2:ceil(ih/2)*2", *H264, str(out)])
    return out

def trim(src: Path, start: float, end: float, out: Path) -> Path:
    _run(["-i", str(src), "-ss", "%.3f" % start, *(["-to", "%.3f" % end] if end > 0 else []), "-an", *H264, str(out)])
    return out

def join(srcs: list[Path], fade: float, out: Path, transition: str = "fade") -> Path:
    """Cross each cut by `fade` s with an xfade transition (clip_fx.TRANSITIONS); clips take the first one's size and fps."""
    first = info(srcs[0])
    norm = "scale=%d:%d:force_original_aspect_ratio=decrease,pad=%d:%d:(ow-iw)/2:(oh-ih)/2,fps=%s,format=yuv420p,settb=AVTB" % (
        first["w"], first["h"], first["w"], first["h"], first["fps"])
    parts = ["[%d:v]%s[v%d]" % (i, norm, i) for i in range(len(srcs))]
    last, at = "v0", 0.0
    for i in range(1, len(srcs)):
        at += info(srcs[i - 1])["sec"] - fade
        parts.append("[%s][v%d]xfade=transition=%s:duration=%.3f:offset=%.3f[x%d]" % (last, i, transition, fade, at, i))
        last = "x%d" % i
    cmd = [a for s in srcs for a in ("-i", str(s))]
    _run([*cmd, "-filter_complex", ";".join(parts), "-map", "[%s]" % last, "-an", *H264, str(out)])
    return out

def _font(font: str) -> str:
    if font:
        return font
    p = subprocess.run(["fc-match", "-f", "%{file}", "sans:charset=2192"], capture_output=True, text=True)  # a sans that has the arrow (DejaVu/Noto)
    return p.stdout.strip() if p.returncode == 0 else ""

def _text(text: str, h: int, pos: str, font: str, x: str = "(w-text_w)/2", enable: str = "", tmp: Path | None = None) -> str:
    """drawtext over a dark box; the text goes through a file so quotes and colons need no escaping."""
    tf = (tmp or Path(tempfile.mkdtemp())) / ("cap%d.txt" % abs(hash((text, x))))
    tf.write_text(text, encoding="utf-8")
    size = max(14, h // 18)
    y = "h*0.05" if pos == "top" else "h-text_h-h*0.06"
    ff = _font(font)
    return "drawtext=textfile='%s':%sfontsize=%d:fontcolor=white:box=1:boxcolor=black@0.55:boxborderw=%d:x=%s:y=%s%s" % (
        tf, ("fontfile='%s':" % ff) if ff else "", size, size // 3, x, y, (":enable='%s'" % enable) if enable else "")

def caption(src: Path, text: str, out: Path, start: float = 0.0, end: float = 0.0, pos: str = "bottom", font: str = "",
            cues: list | None = None) -> Path:
    """One caption (text, start, end) or timed cues [(start, end, text), ...] (end 0 = to the end of the clip)."""
    i = info(src)
    cues = cues or [(start, end, text)]
    with tempfile.TemporaryDirectory() as td:
        vf = ",".join(_text(c[2], i["h"], pos, font, enable=("between(t,%.3f,%.3f)" % (c[0], c[1])) if c[1] > 0 else "", tmp=Path(td)) for c in cues)
        _run(["-i", str(src), "-vf", vf, "-an", *H264, str(out)])
    return out

def sbs(before: Path, after: Path, out: Path, labels: tuple[str, str] = ("Before", "After"), font: str = "", stack: str = "h") -> Path:
    """Before | after at the before clip's height (stack v: before over after at its width); the shorter clip holds its
    last frame; labels top-left of each part."""
    a, b = info(before), info(after)
    h = a["h"] - a["h"] % 2
    fitk = "scale=-2:%d" % h if stack != "v" else "scale=%d:-2" % (a["w"] - a["w"] % 2)
    hold = [max(0.0, b["sec"] - a["sec"]), max(0.0, a["sec"] - b["sec"])]
    with tempfile.TemporaryDirectory() as td:
        legs = []
        for k, lab in enumerate(labels):
            legs.append("[%d:v]%s,fps=%s,tpad=stop_mode=clone:stop_duration=%.3f,%s[s%d]" % (
                k, fitk, a["fps"], hold[k], _text(lab, h, "top", font, x="w*0.03", tmp=Path(td)), k))
        _run(["-i", str(before), "-i", str(after), "-filter_complex", ";".join(legs) + ";[s0][s1]%s=inputs=2[o]" % ("vstack" if stack == "v" else "hstack"),
              "-map", "[o]", "-an", *H264, str(out)])
    return out

def export(src: Path, kind: str, out: Path, width: int = 0) -> tuple[Path, list[str]]:
    """X-ready copy: MP4 (H.264, fits 1280x720, <=60 fps) or GIF (palette, 15 fps). Returns (out, limit problems)."""
    i = info(src)
    if kind == "gif":
        w = width or min(640, i["w"])
        _run(["-i", str(src), "-vf", "fps=15,scale=%d:-2:flags=lanczos,split[a][b];[a]palettegen=stats_mode=diff[p];"
              "[b][p]paletteuse=dither=bayer:bayer_scale=5" % w, str(out)])
    else:
        # portrait (or a taller-than-wide source): the X box turned on its side, 720x1280
        tall = kind == "portrait" or i["h"] > i["w"]
        w = width or (X_MAX["h"] if tall else X_MAX["w"])
        _run(["-i", str(src), "-vf", "scale='min(%d,iw)':'min(%d,ih)':force_original_aspect_ratio=decrease,"
              "pad=ceil(iw/2)*2:ceil(ih/2)*2,fps='min(60,source_fps)'" % (w, X_MAX["w"] if tall else X_MAX["h"]), "-an", *H264, str(out)])
    o = info(out) if kind != "gif" else {**info(out), "mb": round(out.stat().st_size / 1048576, 2)}
    bad = []
    if o["sec"] > X_MAX["sec"]:
        bad.append("longer than %d s" % X_MAX["sec"])
    if o["mb"] > (X_MAX["gif_mb"] if kind == "gif" else X_MAX["mb"]):
        bad.append("%.1f MB over the X limit" % o["mb"])
    return out, bad

def aspect_box(b, aspect: float, w: int, h: int, pad: float = 0.0, min_w: float = 0.0):
    """Grow box b by `pad` (share of its size) to `aspect` (w/h) around its centre, at least min_w wide, inside the frame."""
    cx, cy = b[0] + b[2] / 2, b[1] + b[3] / 2
    bw, bh = b[2] * (1 + 2 * pad), b[3] * (1 + 2 * pad)
    bw = max(bw, bh * aspect, min_w)
    bw = min(bw, w, h * aspect)
    bh = bw / aspect
    x = min(max(0.0, cx - bw / 2), w - bw)
    y = min(max(0.0, cy - bh / 2), h - bh)
    return round(x, 1), round(y, 1), round(bw, 1), round(bh, 1)

def _px(src: Path, t: float, xy: tuple[int, int]) -> tuple:
    """The RGB pixel at xy of the frame at t seconds (selftest probe shared by the fx, track and compose tests)."""
    with tempfile.TemporaryDirectory() as td:
        _run(["-ss", "%.3f" % t, "-i", str(src), "-frames:v", "1", str(Path(td) / "p.png")])
        from PIL import Image
        return Image.open(Path(td) / "p.png").convert("RGB").getpixel(xy)
