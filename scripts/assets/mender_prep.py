"""Faceted Wispwood Mender, facing +X with feet at y=0 and the crest at 1.45 m.

Run python scripts/assets/mender_prep.py from the project root. The greyscale
leaf swatches take the active support palette. The hood lining, gold bindings,
ivory and mint stone retain their colours. The same three pivots drive the
close avatar, crowd bake and Codex render.
"""

import argparse
import hashlib
import io
import math
from pathlib import Path

import numpy as np
from PIL import Image

import mi_prep
from faceted_parts import Part, X, Y, Z

PALETTE = {
    "night": "15111a", "shade": "392a24", "bark": "574237", "wood": "78604d",
    "bronze": "845221", "gold": "d0933e", "sun": "f8c763", "bone": "fff0bc",
    "mint": "9adf94", "dew": "cbffbd", "frost": "f3fff2", "light": "ffffff",
    "lining": "727272", "leaf": "acacac", "robe": "dddddd", "crest": "fcfcfc",
}
SWATCHES = {key: (2 if key == "light" else int(i >= 12), (i % 4 + .5) / 4, (i // 4 + .5) / 4)
            for i, key in enumerate(PALETTE)}


def blade(body, start, bend, tip, width, tangent, outward, top, lower):
    """Fold a convex leaf along its spine, with a dark green lining."""
    base, mid, end = [np.array(p) for p in (start, bend, tip)]
    rib = mid + outward * .043
    root = base + outward * .027
    for side in (-1, 1):
        a = base + tangent * side * width * .59
        b = mid + tangent * side * width
        for points, color in [([root, a, b, rib], top), ([rib, b, end], lower)]:
            body.face(color, points, outward)
            body.face("lining", points, -outward)


def habit(body):
    body.profile([(-.047, .34, .092, .124), (-.025, .48, .152, .182),
                  (-.025, .736, .145, .179), (0, .84, .121, .137)],
                 ["lining", "leaf", "robe"])
    blade(body, (.101, .704, 0), (.185, .388, 0), (.232, .237, 0),
          .086, Z, X, "leaf", "robe")
    for s in (-1, 1):
        # The inner pair spans the underarm in profile, leaving a separate
        # lower point visible between the long rear leaves and ivory talons.
        blade(body, (-.076, .737, .131*s), (-.093, .436, .199*s), (-.177, .156, .203*s),
              .185, X, Z*s, "lining", "leaf")
        blade(body, (-.024, .758, .146*s), (.018, .604, .225*s), (.038, .385, .343*s),
              .13, X, Z*s, "leaf", "robe")
        # Paired rear tails separate around a negative space below the body.
        blade(body, (-.111, .688, .072*s), (-.219, .265, .17*s), (-.331, 0, .106*s),
              .125, Z, -X, "leaf", "lining")
        blade(body, (-.085, .702, .115*s), (-.206, .532, .292*s), (-.423, .351, .40*s),
              .139, X, Z*s, "robe", "leaf")
        blade(body, (.068, .717, .085*s), (.079, .4, .236*s), (.098, .208, .369*s),
              .123, -.8*X + .6*s*Z, .6*X + .8*s*Z, "robe", "crest")
        # Warm ivory talons cap only the forward leaves.
        root = np.array([.093, .25, .326*s])
        body.rod(root, root - .035*Y + .013*s*Z, .055, .052, "gold", 6)
        body.rod(root - .035*Y + .013*s*Z, (.165, .067, .337*s), .052, .003, "bone", 6)
        blade(body, (.013, .825, .107*s), (.003, .761, .264*s), (.031, .596, .39*s),
              .223, X, .65*Y + .76*Z*s, "robe", "crest")
    # Collared V, rising at the shoulders with two bevels for the gilt trim.
    rings = []
    for h, rx, rz in [(.748, .209, .291), (.766, .221, .304), (.792, .214, .293),
                      (.8, .203, .285), (.902, .109, .147)]:
        rings.append([(rx*math.cos(t), h + .066*abs(math.sin(t)), rz*math.sin(t))
                      for t in np.arange(12) * math.tau/12])
    body.loft(rings, ["bronze", "gold", "sun", "leaf"])


def hood(body):
    # The long pointed cap folds back into the silhouette in the gameplay view.
    # Rotate its cross-sections as the tip descends, avoiding a pinched seam.
    shape = np.array([(0, 1), (.59, .66), (.96, .29), (1, -.1), (.77, -.49),
                      (0, -1), (-.77, -.49), (-1, -.1), (-.96, .29), (-.59, .66)])
    rings = []
    for x, y, ry, rz, degrees in [(.212, 1.012, .157, .182, 0), (.131, 1.056, .182, .23, 0),
                                   (-.023, 1.088, .191, .235, 0), (-.183, 1.107, .154, .183, 7),
                                   (-.301, 1.084, .132, .144, 24), (-.424, 1.007, .112, .104, 35),
                                   (-.531, .883, .073, .072, 60), (-.607, .74, .034, .047, 72),
                                   (-.657, .613, .003, .004, 75)]:
        t = math.radians(degrees)
        up = Y*math.cos(t) - X*math.sin(t)
        rings.append(np.array([x*X + y*Y + v*ry*up + u*rz*Z for u, v in shape]))
    body.loft(rings, ["crest", "robe", "robe", "leaf", "leaf", "robe", "leaf", "bone"], capped=False)
    for k in (3, 5, 7):
        a, b, c = rings[k-1:k+2]
        centre = b.mean(0)
        rim = b + (b-centre) * .067
        body.loft([b + (a-b)*.128, rim + (a-b)*.071, rim + (c-b)*.117, b + (c-b)*.175],
                  ["sun", "gold", "bronze"], capped=False)
    # A raised diamond lip frames the deeply recessed dark mask.
    mouth = np.array([[.243 - .014*abs(v), 1.012 + v*.135, u*.159]
                      for u, v in [(0, 1), (.4, .63), (.75, .24), (1, -.04), (.65, -.41),
                                   (0, -1), (-.65, -.41), (-1, -.04), (-.75, .24), (-.4, .63)]])
    centre = np.array([.2, 1.012, 0])
    inner = centre + (mouth-centre) * .83 - X*.038
    for a, b, tint in [(rings[0], mouth, "robe"), (mouth, inner, "lining")]:
        for j in range(len(a)):
            body.face(tint, [a[j-1], a[j], b[j], b[j-1]], X)
    body.face("night", inner, X)
    for s in (-1, 1):
        body.gem((.212, 1.026, .048*s), [.021, .034, .019], "bone")


def hands(body, crystal):
    # The upper arms vanish into the epaulets. Both forearms and the chalice
    # ride on the stone pivot so the hands follow the reach into the beam.
    for s in (-1, 1):
        elbow = np.array([.183, .589, .184*s])
        body.rod((.044, .735, .168*s), elbow, .046, .032, "bark")
        palm = np.array([.348, .584, .076*s])
        crystal.rod(elbow, palm, .033, .027, "bark")
        crystal.rod(palm, (.389, .565, .018*s), .035, .023, "wood")
        crystal.gem(palm + .018*Y, [.041, .035, .036], "bone")
    crystal.profile([(.395, .524, .003, .004), (.395, .562, .029, .028),
                     (.395, .61, .024, .023), (.395, .65, .081, .082)],
                    ["gold", "bronze", "gold"], 8)
    # Colour the crystal's facets separately. Only the inner spark uses the
    # emissive channel, keeping the silhouette visible at full heal strength.
    up = np.array([.395, .92, 0])
    down = np.array([.395, .604, 0])
    ring = [.395*X + .761*Y + .103*(math.cos(t)*X + math.sin(t)*Z)
            for t in np.arange(6) * math.tau/6]
    for k, point in enumerate(ring):
        outward = (point + ring[k-1])*.5 - crystal.pivot
        crystal.face(["frost", "dew", "mint"][k%3], [up, point, ring[k-1]], outward)
        crystal.face("light" if k%3 == 0 else "mint", [down, point, ring[k-1]], outward)
    for angle in (.65, -.65, 2.24, -2.24):
        ray = math.cos(angle)*X + math.sin(angle)*Z
        points = [.395*X + y*Y + radius*ray for y, radius in [
            (.626, .042), (.677, .114), (.729, .128), (.77, .119)]]
        for j, tint in enumerate(["bronze", "gold", "sun"]):
            crystal.rod(points[j], points[j+1], .019, .003 if j==2 else .02, tint, 5)


def sigil(cross, centre):
    # A four-petalled ivory star with a gold centre, mounted above the hood.
    for axis, across in [(Y, Z), (Z, Y), (-Y, Z), (-Z, Y)]:
        foot, tip = centre + axis*.009, centre + axis*.137
        mid = centre + axis*.057
        corners = [mid + .021*X, mid + .037*across, mid - .021*X, mid - .037*across]
        for j, point in enumerate(corners):
            normal = (point + corners[j-1])*.5 - mid
            for end in (foot, tip):
                cross.face("bone", [end, point, corners[j-1]], normal)
    cross.gem(centre + .018*X, [.034, .032, .032], "gold")
    cross.gem(centre + .036*X, [.018, .013, .013], "light")


def main(folder):
    body = Part("body", (0, 0, 0), SWATCHES)
    crystal = Part("crystal", (.395, .761, 0), SWATCHES)
    cross = Part("cross", (.111, 1.313, 0), SWATCHES)
    habit(body)
    hood(body)
    hands(body, crystal)
    sigil(cross, cross.pivot)
    nodes = [p.output() for p in (body, crystal, cross)]
    swatches = np.array([list(bytes.fromhex(c)) for c in PALETTE.values()], dtype=np.uint8)
    surface = Image.fromarray(swatches.reshape(4, 4, 3)).resize((128, 128), Image.Resampling.NEAREST)
    buf = io.BytesIO()
    surface.save(buf, "JPEG", quality=96, subsampling=0)
    folder.mkdir(exist_ok=True, parents=True)
    path = folder / "mender.glb"
    materials = [mi_prep.material("base"), mi_prep.material("role"), mi_prep.material("glow", [1., 1., 1.])]
    mi_prep.write_glb(path, "mender", nodes, buf.getvalue(), materials,
                      generator="Zero Depth / scripts/assets/mender_prep.py")
    (folder / "mender_albedo.jpg").write_bytes(buf.getvalue())
    print(path, sum(len(t) for p in (body, cross, crystal) for t in p.faces.values()), "tris",
          hashlib.sha256(path.read_bytes()).hexdigest())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=Path("assets/models/enemies"))
    main(parser.parse_args().out)
