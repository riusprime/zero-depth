"""Fit four-joint weights to the three shipped elite meshes. Requires NumPy.

Run Godot 4.7.2 -s scripts/assets/elite_skin.gd -- extract, run this script,
then run the same Godot command with pack. No model or texture is rewritten.
Locations below are in metres in each character's unposed, Y-up frame.
"""
from pathlib import Path
import json
import numpy as np

DIR = Path(__file__).resolve().parents[2] / "build" / "elite-skin"


def surface(points, faces):
    # UV and flat normal seams split a single joint between as many as
    # a dozen triangle corners. Weld at submillimetre tolerance only for
    # the solve. The original vertices, indices and UVs are untouched.
    leader = np.arange(len(points))
    for shift in range(8):
        offset = np.array([(shift >> axis) & 1 for axis in range(3)]) * 0.5
        bins = np.floor(points / .0003 + offset).astype(np.int32)
        _, first, owner = np.unique(bins, axis=0, return_index=True, return_inverse=True)
        np.minimum.at(leader, first[owner.reshape(-1)], leader)
        leader = np.minimum(leader, leader[first[owner.reshape(-1)]])
    while np.any(leader != leader[leader]):
        leader = leader[leader]
    ids, index = np.unique(leader, return_inverse=True)
    index = index.reshape(-1)
    f = index[faces]
    edges = np.concatenate((f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]))
    a, b = np.unique(np.concatenate((edges, edges[:, ::-1])), axis=0).T
    # Keep floating crystals on a different joint from nearby cloth.
    component = np.arange(len(ids))
    for _ in range(len(ids)):
        old = component.copy()
        np.minimum.at(component, a, component[b])
        component = component[component]
        if np.array_equal(old, component):
            break
    floating = component != np.bincount(component).argmax()
    return points[ids], index, a, b, floating


def below(p, a, b, height, point):
    """Part connected to a landmark below the specified joint plane.

    The Breaker's fist wraps behind the knee and the Hunter's blades
    cross the calves. A screen-space or XYZ cut cannot separate them.
    """
    mask = (p[a, 1] < height) & (p[b, 1] < height)
    component = np.arange(len(p))
    for _ in range(len(p)):
        old = component.copy()
        np.minimum.at(component, a[mask], component[b[mask]])
        component = component[component]
        if np.array_equal(old, component):
            break
    return component == component[np.linalg.norm(p - point, axis=1).argmin()]


def breaker(p, floating, pin, a, b):
    x, y, z = p.T
    # The larger stone gauntlet spans the knee in a frontal projection.
    # Pin its outer rim and let distances *along the surface* separate them.
    pin("body", (abs(z) < .44) & (y > .8) & (y < 1.94))
    pin("body", (abs(z) < .58) & (y > 1.37) & (x < .19))
    pin("head", (abs(z) < .29) & (y > 1.81) & (x > .34))
    pin("back_slab", (x < -.60) & (y > 1.08))
    pin("arm_r", (z > .87) & (y > 1.29) & (y < 1.87))
    pin("arm_l", (z < -.83) & (y > 1.29) & (y < 1.93))
    pin("elbow_r", (z > .74) & (y < 1.14))
    pin("elbow_r", (z > .64) & (x > .71) & (y < 1.10))
    pin("elbow_l", (z < -.94) & (y < 1.03))
    for side, sign in [("r", 1), ("l", -1)]:
        leg = (sign*z > .03) & (sign*z < .56)
        pin("leg_" + side, leg & (y > .49) & (y < .72))
        pin("knee_" + side, leg & (y < .28))
    pin("knee_r", (z > 0) & (y < .085))
    pin("knee_l", (z < 0) & (y < .085))
    pin("elbow_r", below(p, a, b, 1.275, [.62, .5, 1.2]) & (y < 1.145))
    pin("elbow_l", below(p, a, b, 1.145, [.11, .45, -1.12]) & (y < 1.04))
    pin("back_slab", below(p, a, b, 1.28, [-.88, 1.17, 0]))
    pin("knee_r", below(p, a, b, .4, [-.36, .12, .29]))
    pin("knee_l", below(p, a, b, .4, [.28, .12, -.46]))


def hunter(p, floating, pin, a, b):
    x, y, z = p.T
    pin("body", (abs(z) < .155) & (y < 1.52))
    pin("body", (abs(z) < .211) & (y > 1.17) & (x < .13))
    pin("head", ((x > .27) & (y > 1.33)) | (y > 1.70))
    for side, sign in [("r", 1), ("l", -1)]:
        away = z * sign
        # The curved tips extend below the knee. Their depth, not height,
        # distinguishes them from the feet and the flared shin armour.
        pin("blade_" + side, (away > .32) & (y > 1.22) & (y < 1.50))
        pin("elbow_" + side, (away > .55) & (y > .86) & (y < 1.16))
        pin("elbow_" + side, (away > .55) & (x > .125) & (y > .13))
        pin("elbow_" + side, (away > .735) & (y > .19))
        leg = (away > .215) & (away < .54)
        pin("leg_" + side, leg & (y > .735) & (y < .978))
        pin("knee_" + side, leg & (y < .50))
        pin("knee_" + side, (away > .33) & (y < .105))
        pin("elbow_" + side, below(p, a, b, 1.16, [.5, .31, .76*sign]) & (y < 1.077))
        pin("knee_" + side, below(p, a, b, .55, [-.28, .14, .49*sign]))
    pin("shards", floating)


def conduit(p, floating, pin, a, b):
    x, y, z = p.T
    radius = np.hypot(x, z)
    # The old part cut split both the inclined copper collar and the staff.
    # The collar has a flat side and the shaft leans left from its foot.
    pin("body", (radius < .29) & (y > .81) & (y < 1.64))
    pin("hem", (y < .60) | ((y < 1.08) & (x < -.24)))
    pin("head", (y > 1.76) & (abs(z) < .35))
    pin("ring", (radius > .39) & (abs(y - (1.37 - .32*x)) < .183))
    pin("staff", (np.abs(z - (.27 - .447*y)) < .088) & (x > .181) & (x < .347))
    pin("staff", (z < -.18) & (x > .188) & (y > 1.12) & (y < 1.35))
    pin("staff", (z < -.535) & (y > 1.82))
    pin("shards", floating)


def solve(name, rules):
    source = DIR / ("elite_" + name)
    joints = json.loads(source.with_suffix(".json").read_text())
    with source.with_suffix(".bin").open("rb") as f:
        n = int.from_bytes(f.read(4), "little")
        v = np.fromfile(f, "<f4", n*3).reshape(-1, 3)
        tris = np.fromfile(f, "<i4").reshape(-1, 3)
    p, index, a, b, floating = surface(v, tris)
    labels = list(joints)
    pins = np.full(len(p), -1)

    def pin(joint, mask):
        pins[mask] = labels.index(joint)

    rules(p, floating, pin, a, b)
    if set(pins[pins >= 0]) != set(range(len(labels))):
        raise ValueError(f"{name}: a bone has no anchors")
    weights = np.zeros((len(p), len(joints)))
    locked = np.where(pins >= 0)[0]
    weights[locked, pins[locked]] = 1
    # Discrete harmonic interpolation across the unpainted joint seams.
    # A short edge carries more weight than a long one.
    w = 1 / np.maximum(.016, np.linalg.norm(p[a] - p[b], axis=1))
    w /= np.bincount(a, weights=w)[a]
    def blur(values):
        return np.stack([np.bincount(a, weights=w * row[b], minlength=len(p))
                         for row in values.T], axis=1)
    for _ in range(160):
        smoothed = blur(weights)
        smoothed[locked] = weights[locked]
        weights = smoothed
    weights = .85*weights + .15*blur(weights)
    weights **= 1.38
    # Four influences per point, quantized consistently across shared corners.
    top = np.argsort(-weights, axis=1)[:, :4]
    influence = np.take_along_axis(weights, top, axis=1)
    if influence.sum(1).min() <= 0:
        raise ValueError("Unbound vertex")
    influence /= influence.sum(1, keepdims=True)
    influence = np.rint(influence*2048).astype(int)
    influence[:, 0] += 2048 - influence.sum(1)
    bones = np.array([joints[j] for j in labels])[top]
    bones[influence == 0] = 0
    with source.with_suffix(".weights").open("wb") as f:
        bones[index].astype("<i4").tofile(f)
        (influence[index]/2048).astype("<f4").tofile(f)
    print(name, len(v), "corners,", len(p), "distinct vertices,",
          int((influence[:, 1] > 0).sum()), "blended")
    return v, tris, weights[index], labels


if __name__ == "__main__":
    for key, rule in [("breaker", breaker), ("rift_hunter", hunter), ("conduit", conduit)]:
        solve(key, rule)
