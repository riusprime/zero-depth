"""Finish three prepared enemy GLBs without changing their rig or colour maps.

Run after mi_prep (Shield Bearer), bomb_drone_prep and o17_prep_scrap_hound.
The positions below are in the prepared meshes' metre frame. The UV samples
refer to quiet, evenly painted areas on those models' existing colour maps.
"""

import argparse
import hashlib
import io
import json
import math
import struct
from pathlib import Path

import numpy as np
from PIL import Image

import mi_prep
from faceted_parts import Part, X, Y, Z, unit

ASSETS = Path("assets/models/enemies")
TAG = "Zero Depth / scripts/assets/enemy_fittings.py, from the owner's prepared models"
DRONE = {
    "iron": (0, .45068, .19189), "steel": (0, .18311, .49561),
    "dark": (0, .07275, .03467), "bone": (0, .55127, .99365), "paint": (1, .45752, .47412),
}
HOUND = {
    "dark": (0, .05127, .43311), "steel": (0, .05127, .09131),
    "bolt": (0, .21436, .92822), "paint": (1, .13916, .67529),
}


def load_prepared(path):
    data = path.read_bytes()
    size = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + size])
    blob = memoryview(data)[28 + size:]
    if doc["asset"]["generator"] == TAG:
        return None

    def view(index):
        desc = doc["bufferViews"][index]
        start = desc["byteOffset"]
        return blob[start:start + desc["byteLength"]]

    def attr(primitive, key, width):
        desc = doc["accessors"][primitive["attributes"][key]]
        return np.frombuffer(view(desc["bufferView"]), "<f4").reshape(-1, width).copy()

    parts = {}
    for node in doc["nodes"]:
        if "mesh" not in node:
            continue
        prims = {}
        for p in doc["meshes"][node["mesh"]]["primitives"]:
            desc = doc["accessors"][p["indices"]]
            idx = np.frombuffer(view(desc["bufferView"]), "<u4")
            # The preparation tools split normals at triangle corners.
            assert np.array_equal(idx, np.arange(len(idx))), "Expected split corners"
            prims[p["material"]] = (attr(p, "POSITION", 3), attr(p, "NORMAL", 3), attr(p, "TEXCOORD_0", 2))
        parts[node["name"]] = (np.array(node["translation"]), prims)
    jpeg = bytes(view(doc["images"][0]["bufferView"]))
    return parts, jpeg, doc["materials"]


def plain_uv(uv, target):
    uv.reshape(-1, 3, 2)[:] = np.array(target) + np.array([[-1., -1.], [1., -1.], [-1., 1.]]) * .0005


def tune_uv(uv, texture, mask, target):
    # Inspect the triangle footprint, including its borders. Remap faces that
    # straddle a material cut to a clean patch on the same texture.
    tri = uv.reshape(-1, 3, 2)
    sample = np.concatenate([tri, (tri + np.roll(tri, 1, axis=1)) / 2, tri.mean(1)[:, None]], 1)
    dims = np.array(texture.shape[::-1])
    xy = np.clip((sample * dims).astype(int), 0, dims - 1)
    outliers = mask(texture[xy[:, :, 1], xy[:, :, 0]]).any(1)
    tri[outliers] = np.array(target) + np.array([[-1., -1.], [1., -1.], [-1., 1.]]) * .0005


def shield_bearer(parts, texture):
    # The unpainted iron and the pale tint mask share an atlas. At their
    # seam, a base face sampling mask texels creates a bright white chip.
    for _, surfaces in parts.values():
        plain_uv(surfaces[0][2], (.37158, .37939))
        tune_uv(surfaces[1][2], texture, lambda t: t < 142, (.51123, .27002))


def replace(parts, piece):
    key, pivot, prims = piece.output()
    parts[key] = (pivot, {mat: (v, n, uv) for mat, v, n, uv, _ in prims})


def append(parts, piece):
    surfaces = parts[piece.name][1]
    for mat, v, n, uv, _ in piece.output()[2]:
        surfaces[mat] = tuple(np.concatenate(pair) for pair in zip(surfaces[mat], (v, n, uv)))


def cover_cuts(parts, piece, groups, finish):
    """Seal the open edges where one rigid part turns against another."""
    borders = {}
    for positions, _, _ in parts[piece.name][1].values():
        for tri in positions.reshape(-1, 3, 3) + piece.pivot:
            for i, a in enumerate(tri):
                b = tri[i-1]
                key = tuple(sorted((tuple(a.round(5)), tuple(b.round(5)))))
                borders.setdefault(key, []).append((a, b))
    edges = [pairs[0] for pairs in borders.values() if len(pairs) == 1]
    for matches, outward in groups:
        rim = [(a, b) for a, b in edges if matches((a + b) / 2)]
        if rim:
            centre = np.mean(rim, axis=(0, 1)) - outward * .002
            for a, b in rim:
                piece.face(finish, [a, b, centre], outward)


def rotor_blades(rotor, angle):
    hub = rotor.pivot
    rotor.rod(hub - Y * .024, hub + Y * .013, .028, .028, "iron", 10)
    rotor.rod(hub + Y * .013, hub + Y * .0286, .026, .016, "bone", 10)
    # Closed, pitched blades belong wholly to the spinning joint. The old
    # cut left some of the blade tips attached to the stationary housing.
    for sign in (-1, 1):
        run = sign * (X * math.cos(angle) + Z * math.sin(angle))
        chord = np.cross(run, Y)
        rings = []
        for radius, width, sweep in [(.014, .009, 0), (.103, .024, .006),
                                     (.132, .023, .013), (.151, .02, .017), (.163, .01, .017)]:
            c = hub + run * radius + chord * sweep
            edge = (chord + Y * .18) * width
            rings.append([c - edge, c + Y * .006, c + edge, c - Y * .006])
        rotor.loft(rings, ["iron", "iron", "paint", "steel"])


def keep_main_island(surfaces):
    # A few blade tips were attached to the hull and even to the claws.
    # Identify them by connectivity so a repair never trims the body.
    positions = np.concatenate([p for p, _, _ in surfaces.values()])
    verts, inverse = np.unique((positions * 10000).round(), axis=0, return_inverse=True)
    ids = mi_prep.components(len(verts), inverse.reshape(-1, 3))[inverse.ravel()]
    keep = ids == np.argmax(np.bincount(ids))
    for mat, (p, n, uv) in surfaces.items():
        use, keep = keep[:len(p)], keep[len(p):]
        surfaces[mat] = (p[use], n[use], uv[use])


def bomb_drone(parts, texture):
    pivot, hull = parts["hull"]
    keep_main_island(hull)
    keep_main_island(parts["cradle"][1])
    # Two triangles on the crest were assigned to the charcoal visor.
    centres = hull[0][0].reshape(-1, 3, 3).mean(1) + pivot
    crest = np.repeat((centres[:, 0] > .15) & (centres[:, 1] > .39) & (centres[:, 2] < -.017), 3)
    hull[1] = tuple(np.concatenate((a, b[crest])) for a, b in zip(hull[1], hull[0]))
    hull[0] = tuple(a[~crest] for a in hull[0])
    tune_uv(hull[1][2], texture, lambda t: t < 150, DRONE["paint"][1:])
    casing = Part("hull", pivot, DRONE)
    cover_cuts(parts, casing, [(lambda p: p[2] > .16, Z), (lambda p: p[2] < -.16, -Z),
                               (lambda p: p[1] < .20, -Y)], "iron")
    append(parts, casing)
    cradle = Part("cradle", parts["cradle"][0], DRONE)
    cover_cuts(parts, cradle, [(lambda p: p[1] > .14, Y)], "iron")
    append(parts, cradle)
    for key, angle in zip(["dl", "dr", "ul", "ur"], [-1.47, .83, .79, -1.34]):
        arm_id, rotor_id = "arm_" + key, "rotor_" + key
        root, hub = parts[arm_id][0], parts[rotor_id][0]
        arm, rotor = Part(arm_id, root, DRONE), Part(rotor_id, hub, DRONE)
        motor = hub - Y * .057
        along = unit(motor - root)
        arm.rod(root - Z * np.sign(root[2]) * .09, root, .038, .034, "dark")
        arm.rod(root - along * .021, motor, .026, .023, "iron")
        arm.rod(root - along * .027, root + along * .021, .046, .044, "bone", 8)
        arm.rod(motor - along * .083, motor - along * .05, .034, .032, "bone", 8)
        arm.profile([(hub[0], hub[1] + y, r, r) for y, r in
                     [(-.094, .046), (-.078, .066), (-.05, .068), (-.044, .068),
                      (-.031, .057), (-.02, .036)]],
                    ["dark", "iron", "paint", "steel", "iron"], 10, z=hub[2])
        rotor_blades(rotor, angle)
        replace(parts, arm)
        replace(parts, rotor)


def scrap_hound(parts, texture):
    # A rigid collar overlaps both sides of the head cut, with the pivot
    # tucked under the first plate. The visor and jaw remain on the head.
    neck = Part("body_f", parts["body_f"][0], HOUND)
    head = Part("head", parts["head"][0], HOUND)
    cover_cuts(parts, head, [(lambda p: True, -X)], "dark")
    append(parts, head)
    mid = np.array([.358, .447, .004])
    axis = unit(X - .28 * Y)
    up = np.cross(Z, axis)
    rings = []
    for distance, h, w in [(-.091, .09, .09), (-.037, .135, .12), (-.018, .14, .126),
                            (.009, .137, .124), (.019, .13, .118), (.071, .086, .083)]:
        rings.append([mid + axis * distance + h * math.cos(a) * up + w * math.sin(a) * Z
                      for a in np.arange(12) * math.tau / 12])
    neck.loft(rings, ["dark", "paint", "dark", "steel", "paint"])
    for side in (-1, 1):
        centre = mid - axis * .01
        neck.rod(centre + side * Z * .119, centre + side * Z * .138, .032, .027, "steel", 8)
        neck.rod(centre + side * Z * .136, centre + side * Z * .142, .015, .014, "bolt", 6)
    append(parts, neck)


def main(source, out):
    out.mkdir(exist_ok=True, parents=True)
    for fit in (shield_bearer, bomb_drone, scrap_hound):
        name = fit.__name__
        path = source / (name + ".glb")
        asset = load_prepared(path)
        if not asset:
            continue
        parts, jpeg, materials = asset
        fit(parts, np.asarray(Image.open(io.BytesIO(jpeg)).convert("L")))
        nodes = [(key, pivot, [(m, v, n, uv, np.arange(len(v))) for m, (v, n, uv) in surfaces.items()])
                 for key, (pivot, surfaces) in parts.items()]
        dst = out / path.name
        mi_prep.write_glb(dst, name, nodes, jpeg, materials, generator=TAG)
        print(dst, hashlib.sha256(dst.read_bytes()).hexdigest())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=ASSETS)
    parser.add_argument("--out", type=Path, default=ASSETS)
    args = parser.parse_args()
    main(args.source, args.out)
