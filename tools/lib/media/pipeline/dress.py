"""Place the default pieces on a body mesh, in a standing pose.

The bible cells say where each piece sits. The source glb stays. The dressed
file is a new glb whose meshes use the capture names. Hoops are part of the
ears. The gold band is part of the hair. A pass is not a look approval.
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

from . import mesh_check
from .layers import CAPTURE_ORDER, refuse_source

# From-top fractions on the standing bible. 0 is the top of the head.
_ARM_BAND = (0.17, 0.38)
_ARM_DROP_DEG = 82.0
_HEAD = 0.20
_HAIR_FACE = 0.09
_HAIR_BACK = 0.50
_HAIR_LOCK = 0.42
_NECK = (0.19, 0.33)
_COAT = (0.18, 0.56)
_COAT_HEM = (0.46, 0.56)
_PANTS = (0.50, 0.82)
_BOOTS = 0.78
_SKIN = (0.73, 0.48, 0.35, 1.0)
_HAIR = (0.16, 0.10, 0.08, 1.0)
_GOLD = (0.78, 0.60, 0.26, 1.0)
_NECK_COLOR = (0.28, 0.58, 0.32, 1.0)
_COAT_COLOR = (0.50, 0.16, 0.22, 1.0)
_PANTS_COLOR = (0.16, 0.18, 0.24, 1.0)
_BOOTS_COLOR = (0.45, 0.28, 0.16, 1.0)
_BROW = (0.12, 0.07, 0.05, 1.0)
_MOUTH = (0.55, 0.28, 0.28, 1.0)
_EYE = (0.93, 0.90, 0.84, 1.0)
_IRIS = (0.22, 0.38, 0.20, 1.0)
_PUPIL = (0.06, 0.05, 0.04, 1.0)


def write_pieces(path: Path, meshes: list[dict]) -> None:
    """Write one glb. Each mesh is a name plus primitives of points, faces, and a color."""
    if path.suffix.lower() != ".glb":
        raise ValueError(f"{path.name} is not a glb")
    blob = bytearray()
    views: list[dict] = []
    accessors: list[dict] = []

    def pad() -> None:
        blob.extend(b"\x00" * ((4 - len(blob) % 4) % 4))

    def add_array(array: np.ndarray, kind: str) -> int:
        raw = np.ascontiguousarray(array).tobytes()
        pad()
        offset = len(blob)
        blob.extend(raw)
        views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(raw)})
        view = len(views) - 1
        acc = {"bufferView": view, "componentType": 5126 if kind == "VEC3" else 5125, "count": int(array.shape[0]), "type": kind}
        if kind == "VEC3":
            acc["min"] = [float(v) for v in array.min(axis=0)]
            acc["max"] = [float(v) for v in array.max(axis=0)]
        accessors.append(acc)
        return len(accessors) - 1

    gl_meshes = []
    nodes = []
    materials = []
    colors: dict[tuple, int] = {}
    for mesh in meshes:
        primitives = []
        for prim in mesh["primitives"]:
            points = np.asarray(prim["points"], np.float32)
            faces = np.asarray(prim["faces"], np.uint32).reshape(-1, 3)
            if points.ndim != 2 or points.shape[1] != 3 or len(points) < 3 or len(faces) < 1:
                raise ValueError(f"{mesh['name']} has no faces")
            color = tuple(round(float(v), 4) for v in prim["color"])
            if color not in colors:
                colors[color] = len(materials)
                materials.append({"pbrMetallicRoughness": {"baseColorFactor": list(color), "metallicFactor": 0.0, "roughnessFactor": 0.8}, "doubleSided": True})
            primitives.append({
                "attributes": {"POSITION": add_array(points, "VEC3")},
                "indices": add_array(faces.reshape(-1), "SCALAR"),
                "material": colors[color],
            })
        nodes.append({"mesh": len(gl_meshes), "name": mesh["name"]})
        gl_meshes.append({"name": mesh["name"], "primitives": primitives})
    doc = {
        "asset": {"version": "2.0"},
        "scene": 0,
        "scenes": [{"nodes": list(range(len(nodes)))}],
        "nodes": nodes,
        "meshes": gl_meshes,
        "materials": materials,
        "accessors": accessors,
        "bufferViews": views,
        "buffers": [{"byteLength": len(blob)}],
    }
    path.parent.mkdir(parents=True, exist_ok=True)
    mesh_check._write_glb(path, doc, bytes(blob))


def mesh_names(path: Path) -> list[str]:
    """Mesh names in file order."""
    doc, _blob = mesh_check._chunks(path)
    return [mesh.get("name", "") for mesh in doc.get("meshes", [])]


def _smooth(value: np.ndarray, start: float, end: float) -> np.ndarray:
    span = max(end - start, 1e-4)
    weight = np.clip((value - start) / span, 0.0, 1.0)
    return weight * weight * (3.0 - 2.0 * weight)


def drop_arms(points: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Lower a T-pose's arms to the sides. The shoulder blends so the mesh does not tear."""
    pts = np.asarray(points, np.float64).copy()
    y = pts[:, 1]
    y0, y1 = float(y.min()), float(y.max())
    span = y1 - y0
    if span <= 0:
        raise ValueError("the body has no height")
    t = (y1 - y) / span
    hips = pts[(t > 0.55) & (t < 0.75)]
    if len(hips) < 4:
        raise ValueError("the body has no hips to measure the arms against")
    hip_half = float(np.percentile(np.abs(hips[:, 0]), 90))
    reach = np.abs(pts[:, 0])
    shaft = (reach > hip_half * 1.5) & (t > _ARM_BAND[0]) & (t < _ARM_BAND[1])
    if int(shaft.sum()) < 8:
        raise ValueError("the body has no T-pose arms to lower")
    posed = pts.copy()
    arm = np.zeros(len(pts), bool)
    for sign in (1.0, -1.0):
        side = np.sign(pts[:, 0]) == sign
        probe = shaft & side
        cy = float(np.median(pts[probe, 1]))
        slab = side & ((np.abs(y - cy) < span * 0.06) | (reach > hip_half * 1.5)) & (t < 0.5)
        if not np.any(slab):
            continue
        weight = _smooth(reach[slab], hip_half * 0.7, hip_half * 1.45)
        arm[np.flatnonzero(slab)[weight > 0.55]] = True
        cx = sign * hip_half
        ang = -sign * np.deg2rad(_ARM_DROP_DEG) * weight
        dx = pts[slab, 0] - cx
        dy = pts[slab, 1] - cy
        posed[slab, 0] = cx + dx * np.cos(ang) - dy * np.sin(ang)
        posed[slab, 1] = cy + dx * np.sin(ang) + dy * np.cos(ang)
    if int(arm.sum()) < 8:
        raise ValueError("the body has no T-pose arms to lower")
    hand_cut = float(np.percentile(reach[arm], 78))
    hands = arm & (reach >= hand_cut)
    return posed, arm, hands


def _normals(points: np.ndarray, faces: np.ndarray) -> np.ndarray:
    acc = np.zeros_like(points)
    if len(faces) == 0:
        return acc
    a = points[faces[:, 1]] - points[faces[:, 0]]
    b = points[faces[:, 2]] - points[faces[:, 0]]
    face_n = np.cross(a, b)
    for corner in range(3):
        np.add.at(acc, faces[:, corner], face_n)
    # Face winding already points out of the body. Flipping toward the centroid
    # turns the inner arm, the knee, and the top of the foot inside out.
    length = np.linalg.norm(acc, axis=1)
    length[length < 1e-8] = 1.0
    return acc / length[:, None]


def _shell(points, faces, mask, normals, dist: float) -> tuple[np.ndarray, np.ndarray, np.ndarray] | None:
    """A cloth shell. A face is kept when two of its vertices are in the piece, so the edge does not hole."""
    keep = mask[faces].sum(axis=1) >= 2
    chosen = faces[keep]
    if len(chosen) == 0:
        return None
    used = np.unique(chosen)
    remap = np.full(len(points), -1, np.int64)
    remap[used] = np.arange(len(used))
    return points[used] + normals[used] * dist, remap[chosen], used


def _fan(center: np.ndarray, normal: np.ndarray, radius: float, n: int = 12) -> tuple[np.ndarray, np.ndarray]:
    normal = normal / max(np.linalg.norm(normal), 1e-8)
    helper = np.array([0.0, 1.0, 0.0]) if abs(normal[1]) < 0.9 else np.array([1.0, 0.0, 0.0])
    tangent = np.cross(normal, helper)
    tangent /= max(np.linalg.norm(tangent), 1e-8)
    bitangent = np.cross(normal, tangent)
    angles = np.linspace(0, 2 * np.pi, n, endpoint=False)
    ring = center + radius * (np.cos(angles)[:, None] * tangent + np.sin(angles)[:, None] * bitangent)
    pts = np.vstack([center, ring])
    faces = np.array([[0, i, 1 + (i % n)] for i in range(1, n + 1)], np.int64)
    return pts, faces


def _ring(center: np.ndarray, radius: float, tube: float, vertical: bool) -> tuple[np.ndarray, np.ndarray]:
    """A torus. vertical=False lies flat around the height axis (the circlet)."""
    major, minor = 18, 6
    pts = []
    for i in range(major):
        a = 2 * np.pi * i / major
        if vertical:
            axis = np.array([0.0, np.cos(a), np.sin(a)])
        else:
            axis = np.array([np.cos(a), 0.0, np.sin(a)])
        spine = center + radius * axis
        side = np.array([1.0, 0.0, 0.0]) if vertical else np.array([0.0, 1.0, 0.0])
        out = np.cross(axis, side)
        out /= max(np.linalg.norm(out), 1e-8)
        for j in range(minor):
            b = 2 * np.pi * j / minor
            pts.append(spine + tube * (np.cos(b) * out + np.sin(b) * side))
    points = np.asarray(pts, np.float64)
    faces = []
    for i in range(major):
        for j in range(minor):
            v0 = i * minor + j
            v1 = i * minor + (j + 1) % minor
            v2 = ((i + 1) % major) * minor + j
            v3 = ((i + 1) % major) * minor + (j + 1) % minor
            faces.append((v0, v2, v1))
            faces.append((v1, v2, v3))
    return points, np.asarray(faces, np.int64)


def _sheet(origin: np.ndarray, axis_u: np.ndarray, axis_v: np.ndarray, nu: int, nv: int) -> tuple[np.ndarray, np.ndarray]:
    pts = [origin + axis_u * (i / nu) + axis_v * (j / nv) for j in range(nv + 1) for i in range(nu + 1)]
    points = np.asarray(pts, np.float64)
    faces = []
    cols = nu + 1
    for j in range(nv):
        for i in range(nu):
            v0 = j * cols + i
            faces.append((v0, v0 + 1, v0 + cols))
            faces.append((v0 + 1, v0 + cols + 1, v0 + cols))
    return points, np.asarray(faces, np.int64)


def _taper(origin: np.ndarray, width0: float, width1: float, drop: float, z_shift: float, rows: int = 8) -> tuple[np.ndarray, np.ndarray]:
    """A hair tail, wide at the scalp and narrower as it falls. It stays behind the head."""
    pts = []
    cols = 5
    for j in range(rows + 1):
        v = j / rows
        half = (width0 + (width1 - width0) * v) / 2
        y = origin[1] - drop * v
        z = origin[2] + z_shift * v
        for i in range(cols):
            u = i / (cols - 1)
            pts.append((origin[0] - half + 2 * half * u, y, z))
    points = np.asarray(pts, np.float64)
    faces = []
    for j in range(rows):
        for i in range(cols - 1):
            v0 = j * cols + i
            faces.append((v0, v0 + 1, v0 + cols))
            faces.append((v0 + 1, v0 + cols + 1, v0 + cols))
    return points, np.asarray(faces, np.int64)


def _height_t(points: np.ndarray) -> np.ndarray:
    y = points[:, 1]
    return (float(y.max()) - y) / (float(y.max()) - float(y.min()))


def _flare(points: np.ndarray, y0: float, y1: float, amount: float, sleeve: np.ndarray) -> None:
    """Push the coat hem out. Sleeves are left alone, or the cuff flares at the hip line."""
    t = (y1 - points[:, 1]) / (y1 - y0)
    band = (t > _COAT_HEM[0]) & (t < _COAT_HEM[1]) & ~sleeve
    if not np.any(band):
        return
    radial = points[band][:, [0, 2]].copy()
    length = np.linalg.norm(radial, axis=1)
    length[length < 1e-6] = 1.0
    points[band, 0] += radial[:, 0] / length * amount
    points[band, 2] += radial[:, 1] / length * amount


def _widen(points: np.ndarray, factor: float) -> None:
    if len(points) == 0:
        return
    sign = np.sign(points[:, 0])
    sign[sign == 0] = 1
    center = sign * np.median(np.abs(points[:, 0]))
    points[:, 0] = center + (points[:, 0] - center) * factor
    z0 = float(np.median(points[:, 2]))
    points[:, 2] = z0 + (points[:, 2] - z0) * factor


def _pieces(posed: np.ndarray, faces: np.ndarray, arm: np.ndarray, hands: np.ndarray) -> list[dict]:
    t = _height_t(posed)
    normals = _normals(posed, faces)
    head = (t < _HEAD) & (np.abs(posed[:, 0]) < 0.35) & ~arm
    if int(head.sum()) < 4:
        raise ValueError("the posed body has no head")
    head_pts = posed[head]
    hx0, hx1 = float(head_pts[:, 0].min()), float(head_pts[:, 0].max())
    hy0, hy1 = float(head_pts[:, 1].min()), float(head_pts[:, 1].max())
    hz0, hz1 = float(head_pts[:, 2].min()), float(head_pts[:, 2].max())
    hcx, hcz = (hx0 + hx1) / 2, (hz0 + hz1) / 2
    half_x = max((hx1 - hx0) / 2, 1e-3)
    face = head & (posed[:, 2] > hcz) & (t > _HAIR_FACE) & (np.abs(posed[:, 0] - hcx) < half_x * 0.72)
    hair_mask = head & ~face
    chest = posed[(t > 0.30) & (t < 0.45) & ~arm]
    chest_half = float(np.percentile(np.abs(chest[:, 0]), 90)) if len(chest) else half_x
    # The neckband sits on the neck and the upper chest. It does not cap the shoulders, and it has no back tail.
    neck = (t > _NECK[0]) & (t < _NECK[1]) & ~arm & (np.abs(posed[:, 0]) < chest_half * 1.05) & (posed[:, 2] > hcz - 0.04)
    coat_mask = ((~arm & (t >= _COAT[0]) & (t <= _COAT[1]) & ~head) | (arm & ~hands))
    pants_mask = ~arm & (t >= _PANTS[0]) & (t <= _PANTS[1])
    boots_mask = ~arm & (t >= _BOOTS)
    made: dict[str, list[dict]] = {name: [] for name in CAPTURE_ORDER}
    y0, y1 = float(posed[:, 1].min()), float(posed[:, 1].max())

    def add(name: str, shell: tuple[np.ndarray, np.ndarray, np.ndarray] | None, color: tuple, flare: float = 0.0, widen: float = 1.0) -> None:
        if shell is None:
            raise ValueError(f"{name} has no faces on the body")
        pts, fac, used = shell
        if flare:
            _flare(pts, y0, y1, flare, arm[used])
        if widen != 1.0:
            _widen(pts, widen)
        made[name].append({"points": pts, "faces": fac, "color": color})

    made["body"].append({"points": posed, "faces": faces, "color": _SKIN})
    add("pants", _shell(posed, faces, pants_mask, normals, 0.01), _PANTS_COLOR)
    add("boots", _shell(posed, faces, boots_mask, normals, 0.02), _BOOTS_COLOR, widen=1.08)
    add("coat", _shell(posed, faces, coat_mask, normals, 0.016), _COAT_COLOR, flare=0.05)
    add("neckband", _shell(posed, faces, neck, normals, 0.022), _NECK_COLOR)
    add("hair", _shell(posed, faces, hair_mask, normals, 0.028), _HAIR)
    # Circlet, back hair, and the side locks belong to the hair piece.
    band_y = hy1 - 0.16 * (hy1 - hy0)
    band_r = (half_x + max((hz1 - hz0) / 2, 1e-3)) * 0.55
    circlet, circlet_f = _ring(np.array([hcx, band_y, hcz]), band_r, max(half_x * 0.06, 0.006), vertical=False)
    made["hair"].append({"points": circlet, "faces": circlet_f, "color": _GOLD})
    tail_drop = hy1 - (y1 - _HAIR_BACK * (y1 - y0))
    tail, tail_f = _taper(
        np.array([hcx, hy1 - 0.12 * (hy1 - hy0), hz0 - 0.03]),
        half_x * 1.7,
        half_x * 0.9,
        tail_drop,
        -0.07,
    )
    made["hair"].append({"points": tail, "faces": tail_f, "color": _HAIR})
    for sign in (-1.0, 1.0):
        lock, lock_f = _taper(
            np.array([hcx + sign * half_x * 1.05, hy1 - 0.35 * (hy1 - hy0), hcz - 0.01]),
            half_x * 0.55,
            half_x * 0.22,
            (y1 - y0) * 0.32,
            -0.04,
        )
        made["hair"].append({"points": lock, "faces": lock_f, "color": _HAIR})
    _face(made, hcx, hcz, hx0, hx1, hy0, hy1, hz1, half_x)
    return [{"name": name, "primitives": made[name]} for name in CAPTURE_ORDER]


def _face(made, hcx, hcz, hx0, hx1, hy0, hy1, hz1, half_x) -> None:
    head_h = max(hy1 - hy0, 1e-3)
    eye_y = hy1 - 0.58 * head_h
    eye_x = half_x * 0.34
    eye_z = hz1 - 0.01
    eye_r = half_x * 0.30
    for sign in (-1.0, 1.0):
        center = np.array([hcx + sign * eye_x, eye_y, eye_z])
        white, white_f = _fan(center, np.array([0.0, 0.0, 1.0]), eye_r)
        iris, iris_f = _fan(center + np.array([0.0, 0.0, 0.002]), np.array([0.0, 0.0, 1.0]), eye_r * 0.55)
        pupil, pupil_f = _fan(center + np.array([0.0, 0.0, 0.004]), np.array([0.0, 0.0, 1.0]), eye_r * 0.22)
        made["eyes"].append({"points": white, "faces": white_f, "color": _EYE})
        made["eyes"].append({"points": iris, "faces": iris_f, "color": _IRIS})
        made["eyes"].append({"points": pupil, "faces": pupil_f, "color": _PUPIL})
        brow_y = eye_y + eye_r * 1.15
        brow, brow_f = _sheet(
            np.array([hcx + sign * (eye_x - eye_r), brow_y, eye_z]),
            np.array([sign * eye_r * 2.2, eye_r * 0.15, 0.0]),
            np.array([0.0, eye_r * 0.28, 0.0]),
            3, 1,
        )
        made["brows"].append({"points": brow, "faces": brow_f, "color": _BROW})
    nose, nose_f = _fan(np.array([hcx, eye_y - eye_r * 1.3, hz1 + 0.012]), np.array([0.0, 0.0, 1.0]), eye_r * 0.45)
    made["nose"].append({"points": nose, "faces": nose_f, "color": (0.62, 0.38, 0.28, 1.0)})
    mouth, mouth_f = _sheet(
        np.array([hcx - eye_x * 0.7, eye_y - eye_r * 2.5, hz1 + 0.006]),
        np.array([eye_x * 1.4, 0.0, 0.0]),
        np.array([0.0, eye_r * 0.28, 0.0]),
        4, 1,
    )
    made["mouth"].append({"points": mouth, "faces": mouth_f, "color": _MOUTH})
    ear_y = eye_y - eye_r * 0.2
    for sign, x in ((-1.0, hx0), (1.0, hx1)):
        ear, ear_f = _fan(np.array([x, ear_y, hcz]), np.array([sign, 0.0, 0.0]), eye_r * 0.7)
        made["ears"].append({"points": ear, "faces": ear_f, "color": _SKIN})
        hoop_c = np.array([x + sign * eye_r * 0.2, ear_y - eye_r * 1.15, hcz + half_x * 0.15])
        hoop, hoop_f = _ring(hoop_c, eye_r * 0.72, max(eye_r * 0.1, 0.004), vertical=True)
        made["ears"].append({"points": hoop, "faces": hoop_f, "color": _GOLD})


def dress(src: Path, dest: Path) -> dict:
    """Write the standing pieces. The source file is not opened for write."""
    if src.resolve() == dest.resolve():
        raise ValueError("the dressed file has to be a new file")
    refuse_source(src.name)
    before = src.read_bytes()
    points, faces = mesh_check.load_primitive(src)
    if not faces:
        raise ValueError(f"{src.name} has no triangles")
    posed, arm, hands = drop_arms(np.asarray(points, np.float64))
    meshes = _pieces(posed, np.asarray(faces, np.int64), arm, hands)
    names = [mesh["name"] for mesh in meshes]
    if names != list(CAPTURE_ORDER):
        raise ValueError("the dressed pieces left the capture order")
    write_pieces(dest, meshes)
    if src.read_bytes() != before:
        raise ValueError("dress rewrote its source")
    return {"src": src.name, "dest": dest.name, "pieces": names, "verts": len(points)}


def stack_overlay(render: Path, reference: Path, dest: Path) -> dict:
    """Fit both figures and write a half-mix plus a side-by-side. Magenta on the reference is empty."""
    ref = Image.open(reference).convert("RGBA")
    clay = Image.open(render).convert("RGBA")
    ref_mask = _figure(ref)
    clay_mask = _figure(clay)
    if ref_mask.sum() < 16 or clay_mask.sum() < 16:
        raise ValueError("overlay has no figure")
    fitted, fitted_mask = _fit_figure(clay, clay_mask, ref_mask)
    iou = _iou(fitted_mask, ref_mask)
    base = Image.new("RGBA", ref.size, (0, 0, 0, 255))
    base.paste(fitted, (0, 0), fitted)
    top = ref.copy()
    alpha = top.getchannel("A").point(lambda value: value // 2)
    top.putalpha(alpha)
    mixed = Image.alpha_composite(base, top)
    side = Image.new("RGBA", (ref.width * 2, ref.height), (0, 0, 0, 255))
    side.paste(ref, (0, 0))
    side.paste(base, (ref.width, 0))
    dest.parent.mkdir(parents=True, exist_ok=True)
    mixed.save(dest)
    beside = dest.with_name(dest.stem + "-side" + dest.suffix)
    side.save(beside)
    ref.close()
    clay.close()
    return {"iou": round(iou, 3), "overlay": dest.name, "side": beside.name}


def _figure(im: Image.Image) -> np.ndarray:
    arr = np.asarray(im)
    rgb = arr[:, :, :3].astype(np.int16)
    magenta = (np.abs(rgb[:, :, 0] - 255) + rgb[:, :, 1] + np.abs(rgb[:, :, 2] - 255)) < 90
    return (arr[:, :, 3] > 16) & ~magenta


def _fit_figure(im: Image.Image, mask: np.ndarray, ref_mask: np.ndarray) -> tuple[Image.Image, np.ndarray]:
    ys, xs = np.where(mask)
    ry, rx = np.where(ref_mask)
    src_h = max(int(ys.max() - ys.min()), 1)
    dst_h = max(int(ry.max() - ry.min()), 1)
    scale = dst_h / src_h
    resized = im.resize((max(1, round(im.width * scale)), max(1, round(im.height * scale))), Image.Resampling.BILINEAR)
    sm = np.array(Image.fromarray(mask).resize(resized.size, Image.Resampling.NEAREST))
    sy, sx = np.where(sm)
    canvas = Image.new("RGBA", (ref_mask.shape[1], ref_mask.shape[0]), (0, 0, 0, 0))
    cmask = np.zeros(ref_mask.shape, bool)
    if len(sy) == 0:
        return canvas, cmask
    dx = int(round((rx.min() + rx.max()) / 2 - (sx.min() + sx.max()) / 2))
    dy = int(round(ry.min() - sy.min()))
    canvas.paste(resized, (dx, dy), resized)
    y0 = max(0, dy)
    x0 = max(0, dx)
    y1 = min(cmask.shape[0], dy + sm.shape[0])
    x1 = min(cmask.shape[1], dx + sm.shape[1])
    sy0 = y0 - dy
    sx0 = x0 - dx
    cmask[y0:y1, x0:x1] = sm[sy0:sy0 + (y1 - y0), sx0:sx0 + (x1 - x0)]
    return canvas, cmask


def _iou(a: np.ndarray, b: np.ndarray) -> float:
    union = np.logical_or(a, b).sum()
    if union == 0:
        return 0.0
    return float(np.logical_and(a, b).sum() / union)


def _box(x0, x1, y0, y1, z0, z1, n: int = 3) -> tuple[np.ndarray, np.ndarray]:
    xs = np.linspace(x0, x1, n)
    ys = np.linspace(y0, y1, n)
    zs = np.linspace(z0, z1, n)
    grid = np.array(np.meshgrid(xs, ys, zs, indexing="ij"))
    pts = grid.reshape(3, -1).T
    index = np.full((n, n, n), -1, np.int64)
    index.reshape(-1)[:] = np.arange(len(pts))
    faces = []

    def quad(a, b, c, d) -> None:
        faces.append((a, b, c))
        faces.append((a, c, d))

    for i in range(n - 1):
        for j in range(n - 1):
            quad(index[i, j, 0], index[i + 1, j, 0], index[i + 1, j + 1, 0], index[i, j + 1, 0])
            quad(index[i, j, -1], index[i, j + 1, -1], index[i + 1, j + 1, -1], index[i + 1, j, -1])
            quad(index[i, 0, j], index[i, 0, j + 1], index[i + 1, 0, j + 1], index[i + 1, 0, j])
            quad(index[i, -1, j], index[i + 1, -1, j], index[i + 1, -1, j + 1], index[i, -1, j + 1])
            quad(index[0, i, j], index[0, i + 1, j], index[0, i + 1, j + 1], index[0, i, j + 1])
            quad(index[-1, i, j], index[-1, i, j + 1], index[-1, i + 1, j + 1], index[-1, i + 1, j])
    return pts, np.asarray(faces, np.int64)


def _stand_in() -> tuple[np.ndarray, np.ndarray]:
    parts = [
        _box(-0.12, 0.12, 1.62, 1.95, -0.12, 0.12, 4),
        _box(-0.2, 0.2, 0.9, 1.55, -0.1, 0.12, 4),
        _box(0.2, 1.0, 1.36, 1.48, -0.05, 0.05, 4),
        _box(-1.0, -0.2, 1.36, 1.48, -0.05, 0.05, 4),
        _box(0.06, 0.18, 0.0, 0.9, -0.08, 0.08, 5),
        _box(-0.18, -0.06, 0.0, 0.9, -0.08, 0.08, 5),
    ]
    points = np.vstack([part[0] for part in parts])
    faces = []
    start = 0
    for part in parts:
        faces.append(part[1] + start)
        start += len(part[0])
    return points, np.vstack(faces)


def selftest() -> list[str]:
    """Arms drop, every capture piece is written, hoops stay on the ears, and the source file stays."""
    import tempfile

    bad: list[str] = []
    points, faces = _stand_in()
    arm_index = int(np.argmax(points[:, 0]))
    torso_index = int(np.argmin(np.abs(points[:, 0]) + np.abs(points[:, 1] - 1.2)))
    posed, arm, _hands = drop_arms(points)
    if posed[arm_index, 1] > points[arm_index, 1] - 0.2 or abs(posed[arm_index, 0]) > 0.55:
        bad.append("an arm did not drop to the side")
    if abs(posed[torso_index, 1] - points[torso_index, 1]) > 1e-6:
        bad.append("the torso moved with the arms")
    if not arm[arm_index]:
        bad.append("the outstretched hand was not an arm")
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        src = root / "stand-body.glb"
        dest = root / "stand-dressed.glb"
        write_pieces(src, [{"name": "body", "primitives": [{"points": points, "faces": faces, "color": _SKIN}]}])
        before = src.read_bytes()
        try:
            report = dress(src, dest)
        except ValueError as exc:
            bad.append(str(exc))
            report = {}
        if src.read_bytes() != before:
            bad.append("dress rewrote its source")
        if report.get("pieces") != list(CAPTURE_ORDER):
            bad.append("the dressed pieces left the capture order")
        elif mesh_names(dest) != list(CAPTURE_ORDER):
            bad.append("the dressed file renamed a piece")
        else:
            doc, _blob = mesh_check._chunks(dest)
            gold = [0.78, 0.6, 0.26, 1.0]
            for piece in ("hair", "ears"):
                mesh = doc["meshes"][list(CAPTURE_ORDER).index(piece)]
                found = False
                for prim in mesh["primitives"]:
                    color = doc["materials"][prim["material"]]["pbrMetallicRoughness"]["baseColorFactor"]
                    if all(abs(color[i] - gold[i]) < 0.02 for i in range(3)):
                        found = True
                if not found:
                    bad.append(f"{piece} lost its gold")
        try:
            dress(src, src)
            bad.append("dress wrote onto its source")
        except ValueError:
            pass
        try:
            dress(root / "female-pixal-4view.glb", dest)
            bad.append("a fused mesh was dressed")
        except ValueError:
            pass
        ref = root / "ref.png"
        clay = root / "clay.png"
        mixed = root / "mix.png"
        plate = Image.new("RGBA", (32, 40), (255, 0, 255, 255))
        draw_box = plate.load()
        for y in range(8, 32):
            for x in range(8, 24):
                draw_box[x, y] = (120, 30, 40, 255)
        plate.save(ref)
        plate.save(clay)
        score = stack_overlay(clay, ref, mixed)
        if score["iou"] < 0.9:
            bad.append("a matched overlay missed")
        narrow = Image.new("RGBA", (32, 40), (255, 0, 255, 255))
        px = narrow.load()
        for y in range(8, 32):
            for x in range(12, 18):
                px[x, y] = (120, 30, 40, 255)
        narrow_path = root / "narrow.png"
        narrow.save(narrow_path)
        worse = stack_overlay(narrow_path, ref, root / "worse.png")
        if worse["iou"] >= score["iou"] - 0.05:
            bad.append("a narrow overlay scored as a match")
        plate.close()
        narrow.close()
    return bad
