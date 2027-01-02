"""Build the Mender's three rigid meshes and their flat colour swatches.

Run from the repo root with python scripts/assets/mender_prep.py. The model
faces +X, stands 1.45 m tall before its hover and uses HordeAvatar's existing
body, crystal and cross channels. The grey cloth swatches receive the player's
chosen enemy palette. The pale seams and eyes pulse with the heal beam.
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
    "night": "131622", "slate": "252839", "ash": "403d4c", "thread": "706170",
    "bronze": "81502d", "gold": "ce9043", "sun": "f8cc77", "bone": "ffeac4",
    "pine": "174a46", "jade": "2e9c79", "mint": "84ecb2", "light": "eaffda",
    "shade": "898989", "robe": "b9b9b9", "leaf": "e3e3e3", "crest": "fcfcfc",
}
SWATCHES = {key: (2 if key == "light" else int(i >= 12), (i % 4 + .5) / 4, (i // 4 + .5) / 4)
            for i, key in enumerate(PALETTE)}


def habit(body):
    # Dark inner bell and fluted, overlapping leaf-shaped skirts. The long
    # tails sweep behind the arms to leave the crystal visible from above.
    body.profile([(-.09, .11, .13, .15), (-.03, .37, .16, .18), (0, .66, .113, .145),
                  (-.01, .81, .15, .20)], ["slate", "pine", "robe"])
    for i in range(10):
        a = i * math.tau / 10
        ray = X * math.cos(a) + Z * math.sin(a)
        across = np.cross(Y, ray)
        rows = []
        for r, y, width, drag in [(.12, .51, .045, 0), (.19, .40, .074, -.026),
                                  (.245, .195, .078, -.076), (.265, .056 + .015 * (i % 3), 0, -.116)]:
            p = X * drag + Y * (y + (.045 if y < .3 else 0) * math.cos(a)) + ray * r
            rows.append([p - across * width, p + ray * (.32 * width), p + across * width])
        for top, low in zip(rows, rows[1:]):
            for k, colour in enumerate(["robe", "leaf"] if i % 2 == 0 else ["shade", "robe"]):
                panel = [top[k], top[k + 1], low[k + 1], low[k]]
                body.face(colour, panel, ray)
                body.face("pine", panel, -ray)
        if not i % 2:
            body.gem(rows[2][1] + ray * .003, [.017, .045, .017], "sun")
    body.profile([(-.022, .428, .194, .212), (-.02, .44, .197, .214), (-.017, .51, .174, .193),
                  (-.017, .531, .174, .192), (-.018, .553, .151, .176)],
                 ["gold", "slate", "gold", "bronze"], 12)
    body.gem((.176, .525, 0), [.03, .06, .05], "sun")
    body.gem((.192, .525, 0), [.022, .039, .031], "jade")
    # A short layered mantle with gilt edging.
    body.profile([(-.035, .716, .217, .323), (-.035, .735, .222, .328),
                  (-.033, .803, .18, .273), (0, .84, .134, .181)],
                 ["sun", ["leaf", "robe"], "crest"], 12)
    body.profile([(-.024, .79, .201, .285), (-.024, .81, .2, .28),
                  (0, .855, .185, .229), (0, .878, .165, .20)], ["bronze", "gold", "sun"], 12)
    body.gem((.195, .793, 0), [.036, .064, .052], "bone")
    body.gem((.219, .794, 0), [.02, .043, .033], "jade")


def hood(body):
    # A hollow rim around a recessed, unlit mask. Placing the pointed crown
    # farther back keeps the healer's floating insignia clear as it turns.
    shape = np.array([(0, .205), (.126, .139), (.181, .006), (.163, -.086),
                      (.082, -.14), (0, -.173), (-.082, -.14), (-.163, -.086),
                      (-.181, .006), (-.126, .139)])
    rings = []
    for x, y, s in [(-.293, 1.089, .17), (-.19, 1.033, .72), (-.046, .984, 1.12),
                    (.125, .98, 1.01), (.165, .983, .944), (.16, .983, .871),
                    (.111, .978, .79)]:
        rings.append(np.array([[x - dy * s * .12, y + dy * s, z * s] for z, dy in shape]))
    body.loft(rings[:5], ["shade", "robe", "leaf", "crest"], capped=False)
    body.face("shade", rings[0], -X)
    # Concentric front-facing bevels use explicit normals so the opening
    # remains visible on both sides of the cowl.
    for a, b, c in [(rings[4], rings[5], "sun"), (rings[5], rings[6], "bronze")]:
        for i in range(len(a)):
            body.face(c, [a[i - 1], a[i], b[i], b[i - 1]], X)
    body.face("night", rings[6], X)
    for sign in (-1, 1):
        body.gem((.135, .98, sign * .057), [.017, .035, .015], "light")
        body.gem((-.099, .88, sign * .195), [.046, .091, .043], "gold")
    body.gem((.14, 1.133, 0), [.029, .058, .047], "gold")
    body.gem((.163, 1.133, 0), [.018, .035, .028], "mint")


def hands(body, crystal):
    for s in (-1, 1):
        shoulder, elbow = (.009, .741, s * .235), (.147, .544, s * .254)
        cuff, palm = (.272, .591, s * .161), (.338, .591, s * .081)
        body.rod(shoulder, elbow, .079, .09, "shade", 8)
        body.rod(elbow, cuff, .092, .071, "leaf", 8)
        body.rod((.243, .58, .182 * s), cuff, .083, .075, "gold", 8)
        body.rod(cuff, palm, .056, .048, "ash")
        body.rod(palm, (.375, .625, s * .058), .043, .027, "slate")
    # The gem rises independently above the open palms as the beam starts.
    crystal.gem((.36, .741, 0), [.088, .141, .088], "mint")
    crystal.gem((.385, .741, 0), [.078, .129, .078], "light")
    crystal.arc((.359, .748, 0), Y, Z, .143, .009, "gold", 12, .5, math.tau - .5)
    for s in (-1, 1):
        crystal.gem((.359, .748, s * .144), [.019, .042, .027], "sun")


def sigil(cross, centre):
    # Six points give the cross a readable silhouette even when edge-on.
    cross.gem(centre, [.074, .074, .074], "sun")
    for axis in (X, Y, Z):
        for s in (-1, 1):
            cross.rod(centre + axis * s * .016, centre + axis * s * .09, .031, .031, "light", 8)
            cross.rod(centre + axis * s * .09, centre + axis * s * .104, .031, .02, "mint", 8)


def main(folder):
    body = Part("body", (0, 0, 0), SWATCHES)
    crystal = Part("crystal", (.36, .741, 0), SWATCHES)
    cross = Part("cross", (-.014, 1.346, 0), SWATCHES)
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
