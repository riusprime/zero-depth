"""Faceted solids for rigid animated model parts in the +X front, Y-up frame."""

import math
from collections import defaultdict

import numpy as np

Y = np.array([0., 1., 0.])
X = np.array([1., 0., 0.])
Z = np.array([0., 0., 1.])


def unit(v):
    return v / np.linalg.norm(v)


class Part:
    """Keep faces sharp, with a tiny inset UV triangle per painted facet."""

    def __init__(self, name, pivot, swatches):
        self.swatches = swatches
        self.name = name
        self.pivot = np.array(pivot)
        self.faces = defaultdict(list)

    def face(self, colour, corners, outward):
        points = np.array(corners, float)
        for i in range(1, len(points) - 1):
            tri = points[[0, i, i + 1]]
            normal = np.cross(tri[1] - tri[0], tri[2] - tri[0])
            if np.linalg.norm(normal) < 1e-10:
                continue
            if normal @ outward < 0:
                tri = tri[[0, 2, 1]]
                normal = -normal
            mat, u, v = self.swatches[colour]
            uv = np.array([[-1., -1.], [1., -1.], [-1., 1.]]) * .0005 + [u, v]
            self.faces[mat].append((tri - self.pivot, [unit(normal)] * 3, uv))

    def loft(self, rings, colours, capped=True):
        rings = [np.array(r) for r in rings]
        for lo, hi, tint in zip(rings, rings[1:], colours):
            centre = (lo.mean(0) + hi.mean(0)) / 2
            for i in range(len(lo)):
                q = [lo[i - 1], lo[i], hi[i], hi[i - 1]]
                col = tint if isinstance(tint, str) else tint[i % len(tint)]
                self.face(col, q, np.mean(q, axis=0) - centre)
        if capped:
            axis = rings[-1].mean(0) - rings[0].mean(0)
            for ring, tint, side in [(rings[0], colours[0], -axis), (rings[-1], colours[-1], axis)]:
                self.face(tint if isinstance(tint, str) else tint[0], ring, side)

    def profile(self, levels, colours, sides=10, z=0.):
        rings = []
        for x, y, rx, rz in levels:
            rings.append([(x + rx * math.cos(a), y, z + rz * math.sin(a))
                          for a in np.arange(sides) * math.tau / sides])
        self.loft(rings, colours)

    def rod(self, a, b, ra, rb, colour, sides=7):
        a, b = np.array(a), np.array(b)
        v = unit(b - a)
        u = unit(np.cross(v, X if abs(v[0]) < .8 else Y))
        w = np.cross(v, u)
        ring = np.array([u * math.cos(t) + w * math.sin(t)
                         for t in np.arange(sides) * math.tau / sides])
        self.loft([a + ring * ra, b + ring * rb], [colour])

    def arc(self, centre, u, v, radius, width, colour, sides, start=0., end=math.tau):
        points = [centre + radius * (math.cos(t) * u + math.sin(t) * v)
                  for t in np.linspace(start, end, sides + 1)]
        for a, b in zip(points, points[1:]):
            self.rod(a, b, width, width, colour, 5)

    def gem(self, centre, radii, colour):
        core = np.array(centre)
        ring = [core + n * radii for n in (X, Z, -X, -Z)]
        for d in (-1, 1):
            for i in range(4):
                tri = [ring[i - 1], ring[i], core + Y * d * radii]
                self.face(colour, tri, np.mean(tri, axis=0) - core)

    def output(self):
        primitives = []
        for mat, faces in sorted(self.faces.items()):
            attrs = [np.concatenate(a) for a in zip(*faces)]
            primitives.append((mat, *attrs, np.arange(len(faces) * 3)))
        return self.name, self.pivot, primitives
