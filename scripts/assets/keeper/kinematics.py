"""Rig authoring in source units. Local rotation tracks are baked at simulation rate."""
import numpy as np


def vec(*a):
    return np.array(a, dtype=float)


def unit(v):
    return v / np.linalg.norm(v)


def rx(a):
    s, c = np.sin(np.radians(a)), np.cos(np.radians(a))
    return vec([1, 0, 0], [0, c, -s], [0, s, c])


def ry(a):
    s, c = np.sin(np.radians(a)), np.cos(np.radians(a))
    return vec([c, 0, s], [0, 1, 0], [-s, 0, c])


def rz(a):
    s, c = np.sin(np.radians(a)), np.cos(np.radians(a))
    return vec([c, -s, 0], [s, c, 0], [0, 0, 1])


def orient(yaw=0, pitch=0, roll=0):
    return ry(yaw) @ rx(pitch) @ rz(roll)


def frame(forward, up):
    z = unit(forward)
    x = unit(np.cross(up, z))
    return np.column_stack((x, np.cross(z, x), z))


def align(a, b):
    # Shortest swing, without extra twist.
    a, b = unit(a), unit(b)
    x, y, z = np.cross(a, b)
    k = vec([0, -z, y], [z, 0, -x], [-y, x, 0])
    return np.eye(3) + k + k @ k / (1 + a @ b)


def smooth(v, a, b):
    u = np.clip((v - a) / (b - a), 0, 1)
    return u * u * (3 - 2 * u)


def key(t, keys):
    """Monotonic cubic Hermite. Keys can arrive at unequal intervals."""
    t0, t1 = 0, 1
    while t1 + 1 < len(keys) and t > keys[t1][0]:
        t0, t1 = t1, t1 + 1
    a, b = keys[t0], keys[t1]
    d = b[0] - a[0]
    u = np.clip((t - a[0]) / d, 0, 1)
    v, w = vec(*a[1:]), vec(*b[1:])
    slope = (w - v) / d

    def tangent(i, other):
        if i < 0 or i == len(keys):
            return 0
        row = keys[i]
        m = (vec(*row[1:]) - vec(*other[1:])) / (row[0] - other[0])
        return np.where(m * slope > 0, np.sign(m) * np.minimum(
            np.minimum(abs(m), abs(slope)) * 2, abs(m + slope) / 2), 0)

    return (v + (w - v) * (u*u*(3 - 2*u))
            + d*u*(1-u)*((1-u)*tangent(t0-1, a) - u*tangent(t1+1, b)))


class Rig:
    def __init__(self, points, faces):
        self.rest, self.parent, self.clips = {}, {}, {}
        self.v = points
        self.faces = faces
        self.W = {}

    def add(self, name, parent, *pos):
        assert name not in self.rest and (parent in self.rest or not self.rest)
        self.rest[name] = vec(*pos)
        self.parent[name] = parent

    def paint(self, name, w):
        assert name in self.rest
        self.W[name] = self.W.get(name, 0) + w

    def split(self, a, b, weight, f):
        self.paint(a, weight * (1 - f))
        self.paint(b, weight * f)

    def skin(self, feather=0):
        weights = np.zeros((len(self.v), len(self.rest)))
        for j, k in enumerate(self.rest):
            if k in self.W:
                weights[:, j] = self.W[k]
        assert np.min(weights) >= -1e-6 and np.min(weights.sum(1)) > 0
        weights /= weights.sum(1, keepdims=True)
        if feather:
            # Weld UV seams only for diffusion, preserving source shading and UVs.
            _, r, remap = np.unique(self.v, axis=0, return_index=True, return_inverse=True)
            tri = remap.ravel()[self.faces]
            edges = np.concatenate((tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]))
            a, b = np.unique(np.concatenate((edges, edges[:, ::-1])), axis=0).T
            w = weights[r]
            for _ in range(feather):
                delta = np.zeros_like(w)
                np.add.at(delta, a, w[b] - w[a])
                w += .36 * delta / np.bincount(a, minlength=len(r)).clip(1)[:, None]
            weights = w[remap.ravel()]
        indices = np.argsort(-weights, axis=1, kind='stable')[:, :4]
        values = np.take_along_axis(weights, indices, axis=1)
        values[values < .006] = 0
        self.joints = indices.astype('u1')
        self.weights = values / values.sum(1, keepdims=True)

    def clip(self, name, ticks, pose):
        self.clips[name] = [pose(t).finish() for t in range(ticks+1)]


class Pose:
    """Each pivot inherits its parent transform unless a local track overrides it."""
    def __init__(self, rig, offset, rotation):
        self.rig = rig
        root = next(iter(rig.rest))
        self.p = {root: rig.rest[root] + offset}
        self.r = {root: rotation}
        self.local = {root: rotation}

    def world(self, bone, r):
        parent = self.rig.parent[bone]
        self.p[bone] = self.p[parent] + self.r[parent] @ (self.rig.rest[bone] - self.rig.rest[parent])
        self.r[bone] = r
        self.local[bone] = self.r[parent].T @ r

    def fk(self, bone, r=None):
        p = self.r[self.rig.parent[bone]]
        self.world(bone, p @ r if r is not None else p)

    def finish(self):
        for name in self.rig.rest:
            if name not in self.p:
                self.fk(name)
        return self

    def two_link(self, chain, target, bend, end_orientation, reference):
        """Plant an end effector offline. Solve bone angles only, never stretch lengths."""
        top, mid, end = chain
        rest = self.rig.rest
        self.fk(top)
        a = rest[mid] - rest[top]
        b = rest[end] - rest[mid]
        l, m = np.linalg.norm(a), np.linalg.norm(b)
        d = target - self.p[top]
        axis = unit(d)
        length = np.clip(np.linalg.norm(d), abs(l-m)+.001, l+m-.001)
        u = .5 * (length + (l*l-m*m) / length)
        pole = unit(bend - axis * (bend @ axis))
        knee = axis * u + pole * np.sqrt(max(0, l*l-u*u))
        self.world(top, frame(knee, pole) @ frame(a, reference).T)
        self.world(mid, frame(axis*length-knee, pole) @ frame(b, reference).T)
        self.world(end, end_orientation)
