"""Prepare the two Stowaways from one Tripo GLB for both horde rigs.
Run from the root with --inspect first. A Splitling wears the rider's closed
hood on a short tunic and reuses the carrier's legs, boots, scarf and knife.
"""
import argparse
import hashlib
import io
import json
from pathlib import Path

import numpy as np
from PIL import Image

import biome_enemy_prep as kit
import role_map

SOURCE = Path("art_raw/splitter/tripo-out/stowaways-baab1b96")
OUT = Path("assets/models/enemies/splitter.glb")
HEIGHT = 1.32


def classify(c, rgb, welded):
    x, y, z = c.T
    r, g, b = rgb.T
    # The tattered orange mantle runs down both sides to about boot height.
    mantle = (g > .27 * r) & (r > b * 1.85)
    cape = (x < -.035) | ((np.abs(z) > .146) & (x < .078))
    cape |= mantle & (x < .13) & ((np.abs(z) > .123) | (x < .02))
    lab = np.full(len(c), "carrier", dtype=object)
    lab[cape & (y > .105)] = "cloak"
    lab[(y > .245) & (z > .35 - .46 * y) & (z > .015)] = "cloak"
    lab[(y > .197) & (z > .095) & mantle & (g > .19)] = "cloak"
    lab[y > .671] = "rider"
    lab[(y > .68) & (x < .05) & (y < .804)] = "cloak"
    lab[(y > .655) & (y < .79) & (x > .02) & (z < -.163)] = "high_blade"
    lab[(y > .56) & (y <= .655) & (x > .11) & (z < -.211)] = "high_blade"
    lab[(y > .165) & (y < .432) & (z < -.142) & (x > .075)] = "blade"
    lab[(y < .402) & (np.abs(z) < .069) & (r > g * 2.4) & (x > .074)] = "scarf"
    for side, s in ((-1, "l"), (1, "r")):
        leg = (y < .34) & (z * side > 0) & (lab != "scarf") & (lab != "blade")
        leg &= (y < .16) | ((x > -.095) & (z * side < .235) & ~mantle)
        lab[leg] = "thigh_" + s
        lab[leg & (y < .191)] = "boot_" + s
    return kit.clean_parts(lab, welded)


def solo_parts(nodes, uv, faces, color, surface):
    """Use the passenger's closed hood for the smaller form. Build a short mantle
    and jerkin under it instead of leaving the back of a severed cloak exposed.
    The new facets use swatches in the same texture, keeping a single VAT draw.
    """
    palette = {
        "vest": (.21, .17, .18), "shadow": (.116, .085, .083),
        "metal": (.41, .32, .29), "sleeve": (.31, .257, .242),
        "bright": (.91, .35, .117), "rust": (.72, .219, .07),
        "hem": (.54, .174, .058), "deep": (.41, .106, .052),
        "bone": (.88, .75, .61)
    }
    texels = {}
    for key, target in palette.items():
        score = np.square(color - target).sum(1) + (surface != 0)
        texels[key] = uv[faces[np.argmin(score)]].mean(0)

    def form(center, layers, sides, bias=0):
        """Ring loft. Layers specify y, x and z radii, x offset, and material."""
        rings = []
        tris = []
        keys = []
        for j, (y, rx, rz, shift, key) in enumerate(layers):
            ring = []
            for i in range(sides):
                angle = i * 2 * np.pi / sides + bias
                ring.append([shift + rx * np.cos(angle), y, rz * np.sin(angle)])
            if j:
                for i in range(sides):
                    k = (i + 1) % sides
                    tris.extend([[rings[-1][i], ring[i], ring[k]],
                                 [rings[-1][i], ring[k], rings[-1][k]]])
                    keys.extend([key, key])
            rings.append(ring)
        for i in range(1, sides - 1):
            tris.extend([[rings[0][0], rings[0][i], rings[0][i+1]],
                         [rings[-1][0], rings[-1][i+1], rings[-1][i]]])
            keys.extend([layers[0][-1], layers[-1][-1]])
        return (np.asarray(tris) + center, keys)

    def pack(shapes, pivot):
        v = (np.vstack([s[0] for s in shapes]) - pivot) * HEIGHT
        fn, _ = kit.mi.face_normals(v.reshape(-1, 3), np.arange(v.size // 3).reshape(-1, 3))
        tex = np.asarray([texels[key] for s in shapes for key in s[1]])
        vertex = np.column_stack((v.reshape(-1, 3), fn.repeat(3, 0), tex.repeat(3, 0)))
        v, inv = np.unique(vertex.astype(np.float32), axis=0, return_inverse=True)
        return (0, v[:, :3], v[:, 3:6], v[:, 6:], inv.reshape(-1, 3))

    # These are the surfaces already baked with normals, UVs and capped edges.
    hood = next(prims for name, _, prims in nodes if name == "rider")
    center = np.array([0., .35, 0.])
    # Shift the upper hood down onto the shoulders, re-centre the eye socket.
    solo = [(mat, pos * .96 + np.array([.032, .046, .031]) * HEIGHT, n, tex, idx)
            for mat, pos, n, tex, idx in hood]
    vest = form([0,0,0], [(.24,.119,.162,.0,"shadow"),(.31,.14,.164,.0,"vest"),
                        (.42,.125,.18,0,"sleeve"),(.49,.08,.105,0,"vest")], 10)
    collar = form([.0,0,0], [(.38,.132,.137,.04,"deep"),(.407,.144,.171,.035,"rust"),
                            (.465,.119,.144,.02,"hem")], 9)
    arm = form([.077,0,.139], [(.296,.042,.044,.02,"shadow"),(.353,.071,.061,.035,"vest"),
                              (.397,.04,.055,0,"sleeve")], 7)
    cuff = form([.127,0,.14], [(.318,.044,.045,0,"metal"),(.34,.051,.056,0,"sleeve"),
                               (.38,.04,.041,.013,"metal")], 6)
    solo.append(pack([vest, collar, arm, cuff], center))
    nodes.append(("solo", center * HEIGHT, solo))
    cape_center = np.array([-.045, .435, 0])
    mantle = form([-.116,0,0], [(.177,.055,.207,-.064,"deep"),(.198,.064,.212,-.06,"hem"),
                                 (.34,.092,.183,-.01,"rust"),(.446,.092,.19,.04,"bright"),
                                 (.48,.063,.149,.061,"hem")], 10)
    # Tapered and notched hem. Vertices of adjacent facets share the same displacement.
    v = mantle[0]
    v[:, :, 1] -= (v[:, :, 1] < .24) * (.023 + .025 * np.cos(34.0 * v[:, :, 2]))
    nodes.append(("mantle", cape_center * HEIGHT, [pack([mantle], cape_center)]))


def prepare(inspect):
    kit.HEIGHTS["model"] = 1.0
    kit.YAW["model"] = 0
    p, uv, faces, welded, rgb = kit.read("model", SOURCE)
    c = p[faces].mean(1)
    color = kit.beetle.tri_colour(rgb, uv, faces)
    labels = classify(c, color, welded[faces])
    r, g, b = color.T
    eyes = (r > .88) & (g > .2) & (b < .15) & (c[:, 0] > .145) & (c[:, 2] < 0)
    print("Parts", {k:int((labels == k).sum()) for k in sorted(set(labels))})
    print("Eyes", np.unique(labels[eyes],return_counts=True))
    if inspect:
        kit.preview("stow", p, faces, labels, color, eyes)
        return
    # Separate red cloth for palette swaps, amber eyes for emissive animation.
    def cloth(rgb):
        red, green, blue = np.moveaxis(rgb, -1, 0)
        return (red > .28) & (green < red * .32) & (blue < red * .32)
    # Keep both painted scarlet hoods. The scarf takes the melee palette.
    role = cloth(color) & ~eyes & (labels == "scarf")
    rgb = role_map.tinted_map(rgb, uv, faces[role], faces[~role], cloth)
    surface = role.astype(int) + 2 * eyes.astype(int)
    # Centre the ankle pair, level both soles and bake real metre pivots.
    p[:, 0] -= .015
    pivots = {
        "carrier": [.0, .35, 0], "rider": [0, .68, 0],
        "blade": [.065, .38, -.144], "high_blade": [.032, .723, -.177],
        "cloak": [-.046, .698, 0], "scarf": [.123, .38, .011],
        "thigh_l": [.002, .32, -.11], "thigh_r": [.002, .32, .11],
        "boot_l": [.012, .195, -.14], "boot_r": [.012, .195, .14],
    }
    assert set(pivots) == set(labels)
    for k in ("boot_l", "boot_r"):
        verts = np.unique(faces[labels == k])
        p[verts, 1] -= p[verts, 1].min()
    p *= HEIGHT
    # Close the cuts. Borrow a nearby texture sample from the same piece, never
    # an interpolated UV between unrelated islands on opposite sides of the map.
    per_part = {k: faces[labels == k] for k in pivots}
    caps = kit.beetle.cut_caps(per_part, welded, p, set(), set())
    _, src, ids = np.unique(welded, return_index=True, return_inverse=True)
    normals = kit.mi.corner_normals(p[src], ids.ravel()[faces])
    nodes = []
    count = 0
    for part, pivot in pivots.items():
        pivot = np.array(pivot) * HEIGHT
        primitives = []
        for slot in (0, 1, 2):
            mask = (labels == part) & (surface == slot)
            ix = faces[mask]
            if not len(ix):
                continue
            points = p[ix].reshape(-1, 3)
            norms = normals[mask].reshape(-1, 3)
            tex = uv[ix].reshape(-1, 2)
            if slot == 0:
                centers = p[ix].mean(1)
                samples = uv[ix].mean(1)
                for _, fan in caps.get(part, []):
                    fn, _ = kit.mi.face_normals(fan.reshape(-1, 3), np.arange(len(fan)*3).reshape(-1, 3))
                    near = np.square(fan[:, :2].mean(1)[:, None] - centers).sum(axis=2).argmin(axis=1)
                    points = np.vstack((points, fan.reshape(-1,3)))
                    norms = np.vstack((norms, fn.repeat(3, axis=0)))
                    tex = np.vstack((tex, samples[near].repeat(3, axis=0)))
            stream = np.column_stack((points - pivot, norms, tex)).astype(np.float32)
            stream, inv = np.unique(stream, axis=0, return_inverse=True)
            count += inv.size // 3
            primitives.append((slot, stream[:, :3], stream[:, 3:6], stream[:, 6:], inv.reshape(-1, 3)))
        nodes.append((part, pivot, primitives))
    solo_parts(nodes, uv, faces, color, surface)
    stats = {k:sum(len(prim[-1]) for prim in prims) for k, _, prims in nodes}
    print("Solo", sum(v for k,v in stats.items() if k not in ("carrier","rider","high_blade","cloak")))
    assert sum(stats.values()) < 10000 and np.all(np.isfinite(normals))
    tex = Image.fromarray(np.clip(rgb * 255, 0, 255).round().astype(np.uint8))
    tex.thumbnail((1024, 1024), Image.Resampling.LANCZOS)
    buf = io.BytesIO()
    tex.save(buf, "JPEG", quality=kit.mi.JPEG_QUALITY)
    mats = [kit.mi.material("base"), kit.mi.material("role"), kit.mi.material("glow", [1., 1., 1.])]
    kit.mi.write_glb(str(OUT), "splitter", nodes, buf.getvalue(), mats)
    manifest = Path("assets/models/manifest.json")
    data = json.loads(manifest.read_text(encoding="utf-8"))
    row = next(m for m in data["models"] if m["id"] == "splitter")
    row["sha256"] = hashlib.sha256(OUT.read_bytes()).hexdigest()
    manifest.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    print("Baked", count, "triangles", tex.size, row["sha256"])


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--inspect", action="store_true")
    prepare(cli.parse_args().inspect)
