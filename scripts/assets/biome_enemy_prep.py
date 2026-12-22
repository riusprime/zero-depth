"""Cut biome enemy art into the game's +X facing pose, ready for VAT.

Run from the repo root, with GODOT pointing to the project engine if meshoptimizer
is unavailable. Inputs are the individual Tripo meshes after batch separation,
+Z forward, Y up, one indexed primitive with its original embedded colour map.

    python scripts/assets/biome_enemy_prep.py rootbinder thornback
    python scripts/assets/biome_enemy_prep.py --inspect  # all available inputs

--inspect draws front, side and plan views of each candidate cut into build/,
without installing models. Box coordinates below are fractions of each extent:
x (front) and z (right) in [-.5,.5], y in [0,1] from the ground up. A segment
keeps the original UVs. Both sides of a cut are closed with matching cap triangles.
"""
import argparse
import hashlib
import io
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

import hatchling_swarmer_prep as shared

mi = shared.mi_prep
beetle = shared.beetle
SOURCE = Path("art_raw/biome_enemies")
DEST = Path("assets/models/enemies")
HEIGHTS = {
    "rootbinder": 1.43, "thornback": 0.88, "acorn_beetle": 0.34,
    "bell_keeper": 1.59, "chain_wraith": 1.52, "brass_tick": 0.38,
    "carpet_rider": 1.20, "glassblower": 1.21, "clay_scarab": 0.29,
}
SMALL = {"acorn_beetle", "brass_tick", "clay_scarab"}
YAW = {"carpet_rider": 71}
# The watch is tilted away from its rear two legs in the raw scan.
ROLL = {"brass_tick": 16.0}


def read(name, source):
    pos, uv, faces, rgb = mi.read_glb(str(source / f"{name}.glb"))
    pos, _ = mi.to_game_frame(pos, HEIGHTS[name], YAW.get(name, 90))
    if name in ROLL:
        a = np.radians(ROLL[name])
        pos[:, :2] = pos[:, :2] @ np.array([[np.cos(a), np.sin(a)], [-np.sin(a), np.cos(a)]])
        pos, _ = mi.to_game_frame(pos, HEIGHTS[name], 0)
    # Weld duplicate vertices, retaining UV seams as locked borders.
    eps = np.ptp(pos, axis=0).max() * 2e-5
    keys = np.column_stack((np.round(pos / eps), np.round(uv * 1e6))).astype(np.int64)
    _, first, indices = np.unique(keys, axis=0, return_index=True, return_inverse=True)
    pos, uv, faces = pos[first], uv[first], indices.ravel()[faces]
    faces = faces[(np.diff(np.sort(faces), axis=1) > 0).all(axis=1)]
    _, welded = np.unique(np.round(pos / eps).astype(np.int64), axis=0, return_inverse=True)
    return pos, uv, faces, welded.ravel(), rgb


def split(name, c):
    x, y, z = c.T
    side = np.abs(z)
    labels = np.full(len(c), "body", dtype=object)
    pivots = {"body": np.zeros(3)}

    def take(part, mask, pivot):
        labels[mask] = part
        pivots[part] = np.asarray(pivot)

    if name in SMALL:
        for s, label in ((-1, "l"), (1, "r")):
            if name == "acorn_beetle":
                side_leg = (z - .117) * s
                legs = (side_leg > .134) & (y < .294)
                for j, mask in enumerate([x > .014, x <= .014], 1):
                    take(f"leg_{label}{j}", legs & mask, (.181 if j == 1 else -.25, .207, .117 + .143*s))
                continue
            elif name == "brass_tick":
                take("key_" + label, (s*z > .09) & (y > .659), (-.253, .65, .159*s))
                take(f"leg_{label}1", (s*z > .162) & (x > .077) & (y < .323), (.164, .277, .211*s))
                take(f"leg_{label}2", (s*z > .263) & (x <= .077) & (y < .433), (-.058, .386, .276*s))
                # Five legs in the scan, with the fifth centred in front like a spike.
                take("leg_l3", (side < .095) & (x > .212) & (y < .27), (.287, .274, .006))
                continue
            else:
                take("wing_" + label, (s*z > .154) & (y > .28) & ((side > .221) | (y < .637)), (.034, .451, .155*s))
                take(f"leg_{label}1", (s*z > .157) & (y < .31), (-.275, .316, .16*s))
                take(f"leg_{label}2", (s*z > .045) & (side < .157) & (y < .298), (-.273, .295, .101*s))
                take(f"leg_{label}3", (s*z > .116) & (side < .215) & (y > .644), (-.177, .616, .116*s))
        if name == "acorn_beetle":
            take("leaf", y > .537, (.041, .54, .118))
    elif name == "rootbinder":
        # The front root projects straight toward the target from above the two rear roots.
        take("left_leg", (x > .069) & (y < .324), (.07, .278, .024))
        take("right_leg", (x <= .069) & (z > 0) & (y < .232), (-.112, .23, .106))
        take("back_left_leg", (x <= .069) & (z < 0) & (y < .234), (-.053, .23, -.137))
        for s, label in ((-1, "left"), (1, "right")):
            fork = ((s*z > .277) & (y > .376)) | ((s*z > .136) & (y > .356) & (y < .489))
            take(label, fork, (.015, .467, .114*s))
    elif name == "thornback":
        for s, label in ((-1, "left_leg"), (1, "right_leg")):
            leg = ((z - .119) * s > .051) & (y < .436)
            take(label, leg & (x > .073), (.19, .441, .118 + .157*s))
            take("back_" + label, leg & (x <= .073), (-.089, .441, .118 + .157*s))
        tail = ((x < -.266) & (y < .593)) | ((z < -.262) & (y < .37)) | ((x < -.012) & (z < -.13) & (y < .151))
        take("tail", tail, (-.314, .542, .103))
        take("head", (x > .292) & (y > .19) & (y < .595), (.288, .486, .118))
        angles = np.rad2deg(np.arctan2(-z, x))
        for i in range(9):
            angle = (i - 4) * 33
            unit = np.radians(angle)
            tip = (np.abs(angles - angle) <= 16.5) & (y > .613) & (np.hypot(x, z) > .086)
            take(f"spine{i}", tip, (np.cos(unit)*.215, .61, -np.sin(unit)*.215))
    elif name == "bell_keeper":
        for s, label in ((-1, "left"), (1, "right")):
            take(label + "_leg", (s*z > 0) & (y < .454), (0, .468, .079*s))
            take(label, (s*z > .149) & (y < .553) & (y > .179), (0, .609, .315*s))
    elif name == "chain_wraith":
        take("left", (y < .33) & (z < .307), (-.019, .334, .222))
        take("right", (z < -.028) & (y > .292) & ( (y < .491) | (z < -.084) ), (0, .403, -.029))
    elif name == "carpet_rider":
        take("carpet", (x > .313) & (y < .154 + .542*side), (.277, .18, 0))
        take("fringe", (x < -.244) & (y < .31), (-.243, .147, 0))
        take("scarf", (x < -.109) & (y > .847), (-.108, .863, 0))
        for s, label in ((-1, "left"), (1, "right")):
            take("arm_" + label, (s*z > .132) & (y > (.625 - side * .369)) & (y < .683), (.022, .615, .132*s))
    elif name == "glassblower":
        for s, label in ((-1, "left"), (1, "right")):
            take("bellow_" + label, (s*z > .207) & (x < -.027) & (y > .207), (-.247,.49,.206*s))
        globe = (y > .722) & (x > .25)
        take("glass", globe, (.289, .796, -.296))
    else:
        raise ValueError(f"No rig for {name}")
    return labels, pivots


def clean_parts(labels, triangles):
    """Keep cut lines contiguous and leave separately modelled details intact."""
    labels = shared.islands(labels, triangles)
    adjacent = beetle.neighbours(triangles)
    seen = set()
    groups = {}
    for i, key in enumerate(labels):
        if i in seen:
            continue
        group = [i]
        seen.add(i)
        rim = {}
        for j in group:
            for n in adjacent[j]:
                other = labels[n]
                if key != other:
                    rim[other] = rim.get(other, 0) + 1
                elif n not in seen:
                    seen.add(n)
                    group.append(n)
        groups.setdefault(key, []).append((group, rim))
    for key, parts in groups.items():
        if key == "body":
            continue
        parts.sort(key=lambda part: len(part[0]), reverse=True)
        for group, rim in parts[1:]:
            # Avoid carrying a patch of knee on a passing sleeve, while preserving
            # any disconnected clapper, gem, claw or other free-floating trim.
            if rim and len(group) < .24 * len(parts[0][0]):
                labels[group] = max(rim, key=rim.get)
    return labels


def glow_faces(name, c, colors):
    """Keep the brightest facets of the eye distinct from ornaments and armour."""
    x, y, z = c.T
    r, g, b = colors.T
    eye_y = {
        "rootbinder": .495, "thornback": .383, "acorn_beetle": .391,
        "bell_keeper": .681, "chain_wraith": .589, "brass_tick": .491,
        "carpet_rider": .731, "glassblower": .616, "clay_scarab": .735,
    }[name]
    band = (x > .028) & (np.abs(z) < .202) & (np.abs(y - eye_y) < .139)
    if name == "rootbinder":
        strength = g - .47*b + .21*r
    elif name in {"chain_wraith","bell_keeper"}:
        strength = b + .35*r + .21*g
    elif name in {"thornback","glassblower","clay_scarab"}:
        if name == "thornback":
            band &= y < .467
        if name == "glassblower":
            band = (x > -.148) & (x < -.029) & (np.abs(z) < .053) & (np.abs(y - .657) < .06)
        strength = r + .71*g - .52*b
    else:
        if name == "carpet_rider":
            band &= (np.abs(z) < .063) & (np.abs(y - .701) < .036)
        strength = r - .348*g - .27*b
    if not band.any():
        return np.zeros(len(c), dtype=bool)
    idx = np.argmax(np.where(band, strength + .16*x, -1.0))
    near = band & (np.linalg.norm(c - c[idx], axis=1) < .088)
    return near & (strength > strength[idx] * .64)


def preview(name, vertices, faces, labels, colors, glow):
    """Orthographic geometry audit. Top row is the art, bottom row the joint labels."""
    size = 425
    image = Image.new("RGB", (size * 3, size * 2), "#22212d")
    draw = ImageDraw.Draw(image)
    flat = np.array([.5, 1, .7])
    vectors = vertices[faces]
    normals = np.cross(vectors[:,1] - vectors[:,0], vectors[:,2] - vectors[:,0])
    normals /= np.maximum(1e-10, np.linalg.norm(normals, axis=1, keepdims=True))
    light = np.clip(.82 + normals @ flat * .31, .48, 1.25)
    palette = ["#504c65", "#bd813c", "#7054dc", "#6db1cb", "#b56171", "#438353", "#dbbd50", "#63ceac"]
    keys = ["body"] + sorted(set(labels) - {"body"})
    parts = {k: palette[i % len(palette)] for i, k in enumerate(keys)}
    for view, (u, v, d) in enumerate(((2,1,0), (0,1,2), (0,2,1))):
        x = vectors[:,:,u] * (-1 if view == 0 else 1)
        y = vectors[:,:,v] - (.5 if v == 1 else 0)
        coords = np.stack(((.5 + .91*x + view)*size, (.5 - .91*y)*size), axis=2)
        for t in np.argsort(vectors[:,:,d].mean(1)):
            paint = tuple(np.clip(colors[t] * light[t] * 255, 0, 255).astype(int))
            draw.polygon(coords[t].flatten().tolist(), paint)
            p = (coords[t] + [0, size]).flatten().tolist()
            draw.polygon(p, "#fffec3" if glow[t] else parts[labels[t]])
        for i in range(11):
            a = (view + .045 + .091*i)*size
            b = (1.045 + .091*i)*size
            draw.line((a, size, a, size+12), fill="#ffffff")
            draw.line((view*size,b,view*size+12,b), fill="#ffffff")
    Path("build").mkdir(exist_ok=True)
    image.save(f"build/cuts-{name}.png")


def encode(name, pos, uv, tris, welded, labels, pivots, lit, rgb):
    """Split one mesh into capped primitives while keeping welded normals."""
    order = sorted(set(labels))
    parts = {p: tris[labels == p] for p in order}
    caps = beetle.cut_caps(parts, welded, pos, set(), set())
    _, src, ids = np.unique(welded, return_index=True, return_inverse=True)
    normals = mi.corner_normals(pos[src], ids.ravel()[tris])
    nodes = []
    for part in order:
        pivot = pivots[part] * np.ptp(pos, axis=0)
        prims = []
        for surface in (0, 1):
            selection = (labels == part) & (lit == bool(surface))
            indices = tris[selection]
            if not len(indices):
                continue
            p = pos[indices].reshape(-1, 3)
            n = normals[selection].reshape(-1, 3)
            tex = uv[indices].reshape(-1, 2)
            if surface == 0:
                # A cut cap extends the texture of the closest face on this part.
                # Sampling at its centroid keeps the atlas' unrelated UV islands
                # from bleeding black wedges across the carpet and back plates.
                centers = pos[indices].mean(axis=1)
                shades = normals[selection].mean(axis=1)
                samples = uv[indices].mean(axis=1)
                for _, fan in caps.get(part, []):
                    fn, _ = mi.face_normals(fan.reshape(-1, 3), np.arange(len(fan)*3).reshape(-1, 3))
                    edge = fan[:, :2].mean(axis=1)
                    nearest = np.square(edge[:, None] - centers).sum(axis=2).argmin(axis=1)
                    fn = fn * .35 + shades[nearest] * .65
                    fn /= np.maximum(1e-8, np.linalg.norm(fn, axis=1, keepdims=True))
                    p = np.vstack((p, fan.reshape(-1, 3)))
                    n = np.vstack((n, fn.repeat(3, axis=0)))
                    tex = np.vstack((tex, samples[nearest].repeat(3, axis=0)))
            # Keep authored seams, deduplicate corners shared within a smooth patch.
            stream = np.column_stack((p - pivot, n, tex)).astype(np.float32)
            stream, inv = np.unique(stream, axis=0, return_inverse=True)
            prims.append((surface, stream[:,:3], stream[:,3:6], stream[:,6:], inv.reshape(-1,3)))
        nodes.append((part, pivot, prims))
    im = Image.fromarray(np.clip(rgb * 255, 0, 255).round().astype(np.uint8))
    limit = 512 if name in SMALL else 1024
    im.thumbnail((limit, limit), Image.Resampling.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, "JPEG", quality=mi.JPEG_QUALITY)
    mats = [mi.material("base"), mi.material("glow", [1., 1., 1.])]
    mi.write_glb(str(DEST / f"{name}.glb"), name, nodes, buf.getvalue(), mats)


def process(name, source, inspect):
    pos, uv, tris, welded, rgb = read(name, source)
    # Reserve headroom for dark joint caps, especially the nine back plates.
    budget = 1150 if name in SMALL else (3850 if name == "thornback" else 4200)
    if not inspect and len(tris) > budget:
        tris = mi.simplify(pos, tris, budget, lock_border=True)
    normalized = pos / np.ptp(pos, axis=0)
    c = normalized[tris].mean(1)
    colors = beetle.tri_colour(rgb, uv, tris)
    labels, pivots = split(name, c)
    labels = clean_parts(labels, welded[tris])
    lit = glow_faces(name, c, colors)
    if inspect:
        preview(name, normalized, tris, labels, colors, lit)
    else:
        # Keep the furnace (not its long projecting pipe) over its contact shadow.
        if name == "glassblower":
            pos[:, 0] += .246 * np.ptp(pos[:, 0])
            for pivot in pivots.values():
                pivot[0] += .246
        encode(name, pos, uv, tris, welded, labels, pivots, lit, rgb)
    print(name, np.ptp(pos, axis=0).round(2), len(tris), "glow", lit.sum(),
          {p:int((labels == p).sum()) for p in sorted(set(labels))}, flush=True)


def register(names):
    manifest = Path("assets/models/manifest.json")
    data = json.loads(manifest.read_text(encoding="utf-8"))
    rows = {item["id"]: item for item in data["models"]}
    for name in names:
        path = DEST / f"{name}.glb"
        rows[name] = {"id": name, "path": path.as_posix(), "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
    data["models"] = list(rows.values())
    data["biome_enemies"] = (
        "Original Tripo art from three enemy batches. Pivots, cut surfaces and VAT motion "
        "by scripts/assets/biome_enemy_prep.py and src/presentation/world_view/biome_foes."
    )
    manifest.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("names", nargs="*")
    parser.add_argument("--source", type=Path, default=SOURCE)
    parser.add_argument("--inspect", action="store_true")
    args = parser.parse_args()
    names = args.names or [n for n in HEIGHTS if (args.source / f"{n}.glb").is_file()]
    if not names:
        parser.error(f"No individual enemy GLBs in {args.source}")
    for name in names:
        process(name, args.source, args.inspect)
    if not args.inspect:
        register(names)


if __name__ == "__main__":
    main()
