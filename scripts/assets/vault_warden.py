"""Build the Vault Warden from the approved single-mesh Tripo download.

Run python scripts/assets/vault_warden.py path/to/source.glb from the game root.
Requires numpy, Pillow and scipy. Shares the original cap writer with the Mine Layer.
"""

import hashlib
import io
import json
import re
import sys
from collections import Counter
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import ConvexHull

import warden_prep as w


def split(centres, rgb, neighbours):
    """Classify triangles in source units, before scaling the body to game height."""
    x, y, z = centres.T
    a = abs(z)
    labels = np.full(len(centres), "body", object)
    pivots = {"body": np.zeros(3), "head": np.array([.197, .444, 0])}
    gold = (rgb[:, 0] - rgb[:, 2] > .29) & (rgb[:, 0] > .56) & (y > .429)
    head = (x > .188) & (y > .371) & (y < .506) & (a < .087) & ~((a > .05) & (rgb[:, 0] > .48))
    labels[head] = "head"
    for sign, side in [(1, "r"), (-1, "l")]:
        arm, leg = f"arm_{side}_", f"leg_{side}_"
        for name, point in [
            (arm + "u", (.061, .533, .27)),
            (arm + "l", (.076, .384, .336)),
            (leg + "u", (-.21, .296, .14)),
            (leg + "l", (-.271, .183, .18)),
            (leg + "f", (-.296, .063, .17)),
        ]:
            pivots[name] = np.array(point) * [1, 1, sign]
        rear = (
            (z * sign > 0) & (x < -.106) & (y < .31) & (a > .066)
            & ((a < .247) | (x < -.184)) & ((y < .213) | (a > .105))
        )
        labels[rear] = leg + "u"
        labels[rear & (y < .155)] = leg + "l"
        labels[rear & (y < .083)] = leg + "f"
        front = (
            (z * sign > 0) & ~rear & ~gold & (y < .549) & (a > .145)
            & ((x > -.152) | (a > .304)) & ((a > .216) | (x > .083) | (y < .21))
        )
        wheel = ((x - .115) ** 2 + (y - .234) ** 2 < .192**2) & (a > .265)
        forearm = front & ((y < .343) | wheel | ((x > .185) & (y < .387)) | (a > .403))
        labels[front] = arm + "u"
        labels[forearm] = arm + "l"

    # Smooth the cuts, then attach isolated islands to the surrounding joint.
    for _ in range(3):
        for i, adj in enumerate(neighbours):
            values = [labels[k] for k in adj]
            for label in values:
                if values.count(label) >= 2 and labels[i] != label:
                    labels[i] = label
                    break
    for label in pivots:
        ids = np.flatnonzero(labels == label)
        index = {j: i for i, j in enumerate(ids)}
        rows, cols = zip(*[(index[j], index[k]) for j in ids for k in neighbours[j] if k in index])
        graph = csr_matrix((np.ones(len(rows)), (rows, cols)), shape=(len(ids), len(ids)))
        _, components = connected_components(graph, directed=False)
        for piece in set(components) - {np.bincount(components).argmax()}:
            group = ids[components == piece]
            others = Counter(labels[k] for j in group for k in neighbours[j] if labels[k] != label)
            if others:
                labels[group] = others.most_common(1)[0][0]
    return labels, pivots


def close_joints(caps, pivots, scale):
    """Dark rounded plugs cover gaps exposed by flexing the rigid pieces."""
    sizes = {"head": .099, "arm_u": .152, "arm_l": .146, "leg_u": .103, "leg_l": .085, "leg_f": .07}
    points = np.array([
        [np.sin(t) * np.cos(a), np.cos(t), np.sin(t) * np.sin(a)]
        for t in np.linspace(0, np.pi, 5) for a in np.arange(8) * np.pi / 4
    ])
    faces = points[ConvexHull(points).simplices].copy()
    normals = np.cross(faces[:, 1] - faces[:, 0], faces[:, 2] - faces[:, 0])
    flip = (normals * faces[:, 0]).sum(1) < 0
    faces[flip] = faces[flip, ::-1]
    for name, pivot in pivots.items():
        if name != "body":
            radius = sizes[name.replace("_l_", "_").replace("_r_", "_")]
            caps.setdefault(name, []).append((0, faces * radius * .76 + pivot * scale))


def gold(rgb):
    r, g, b = np.moveaxis(rgb, -1, 0)
    return (r > .49) & (r - b > .31) & (g > b * 1.48)


def original_paint(source):
    raw = Path(source).read_bytes()
    size = int.from_bytes(raw[12:16], "little")
    data = json.loads(raw[20:20 + size])
    view = data["bufferViews"][data["images"][0]["bufferView"]]
    start = 28 + size + view.get("byteOffset", 0)
    return raw[start:start + view["byteLength"]]


def build(source):
    points, uv, tris, welded, image, _, _ = w.load(source)
    if len(tris) != 7618 or image.shape != (2048, 2048, 3):
        raise ValueError("Expected the 7618-triangle Vault source with a 2048px texture")
    centres = points[tris].mean(1)
    rgb = w.fsp.tri_colour(image, uv, tris)
    labels, pivots = split(centres, rgb, w.fsp.neighbours(welded[tris]))
    scale = 1.2 / points[:, 1].max()
    world = points * scale
    world[:, 0] -= .094
    for name in pivots:
        if name != "body":
            pivots[name][0] -= .094 / scale
    order = list(pivots)
    parts = {n: tris[labels == n] for n in order}
    ordered = np.concatenate(list(parts.values()))
    _, indices = np.unique(welded[ordered].ravel(), return_inverse=True)
    vertices = np.zeros((indices.max() + 1, 3))
    vertices[indices] = world[ordered.ravel()]
    normals = w.mi_prep.corner_normals(vertices, indices.reshape(-1, 3))
    caps = w.fsp.cut_caps(parts, welded, world, set(), set())
    close_joints(caps, pivots, scale)

    x, y, z = centres.T
    hot = (rgb[:, 0] > .89) & (rgb[:, 1] > .62)
    glow = hot & (abs(z) < .042) & (
        ((labels == "head") & (y > .418)) | ((labels == "body") & ((y > .595) | (x < -.29)))
    )
    # Keep the rest geometry fixed while extending IK reach for planted steps
    # and the overhead tell. The native batch reads these same pivots.
    for side in ("r", "l"):
        pivots[f"leg_{side}_l"][0] = -.526 / scale
        pivots[f"arm_{side}_u"][1] = .752 / scale
    dark = np.argmin(np.linalg.norm(rgb - [.28, .2, .17], axis=1))
    nodes, report, cap, _ = w.write_parts(
        order, parts, {n: 2 * glow[labels == n].astype(int) for n in order},
        normals, caps, pivots, scale, world, uv, image, uv[tris[dark]].mean(0), gold,
    )
    # Only the body carries tintable enamel. Merge all other non-glow surfaces into stone.
    for name, _, prims in nodes:
        if name != "body":
            arrays = [np.concatenate([item[k] for item in prims if item[0] != 2]) for k in (1, 2, 3)]
            stone = (0, *arrays, np.arange(len(arrays[0])).reshape(-1, 3))
            prims[:] = [stone] + [item for item in prims if item[0] == 2]
    print(report, cap)
    shell = (labels == "body") & ~glow
    mask = np.zeros(len(tris), bool)
    mask[shell] = w.role_map.texel_share(image, uv, tris[shell], gold) >= w.role_map.ROLE_SHARE
    tint = w.role_map.tinted_map(image, uv, tris[mask], tris[~mask], gold)
    tint = np.minimum(tint * 1.14, 1)
    buf = io.BytesIO()
    Image.fromarray(np.uint8(np.clip(tint * 255, 0, 255))).save(buf, "JPEG", quality=96)
    mats = [w.mi_prep.material("base"), w.mi_prep.material("role"), w.mi_prep.material("glow", [1, .57, .06])]
    dst = Path("assets/models/enemies/warden.glb")
    w.mi_prep.write_glb(str(dst), "warden", nodes, buf.getvalue(), mats)
    dst.with_name("warden_albedo.jpg").write_bytes(buf.getvalue())
    dst.with_name("vault_paint.jpg").write_bytes(original_paint(source))
    manifest = Path("assets/models/manifest.json")
    digest = hashlib.sha256(dst.read_bytes()).hexdigest().encode()
    updated, count = re.subn(
        rb'("path": "assets/models/enemies/warden.glb",\s*"sha256": ")[0-9a-f]{64}',
        lambda m: m[1] + digest, manifest.read_bytes(),
    )
    if count != 1:
        raise ValueError("Expected a single Warden model entry in the manifest")
    manifest.write_bytes(updated)


if __name__ == "__main__":
    build(sys.argv[1])
