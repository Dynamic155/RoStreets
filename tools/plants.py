"""Trees, bushes and grass. A crown is a dark core with thousands of small leaves over it; their normals point away
from the middle of each clump, so it takes the light as one soft shape and still has a leafy edge."""
import math
import random

import numpy as np

from kit import Kit, icosphere

UP = np.array([0.0, 1.0, 0.0])


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


def leaf(kit, material, at, way, normal, length, width, rng):
    """A bent, pointed leaf: two triangles a side, and a fold along the middle."""
    side = unit(np.cross(way, normal))
    tip = at + way * length - UP * length * 0.18
    mid = at + way * length * 0.45
    left, right = mid + side * width, mid - side * width
    for points in ((at, right, tip), (at, tip, left)):
        kit.poly(material, points, [normal] * 3)
        kit.poly(material, points[::-1], [normal] * 3)


def clump(kit, center, radius, rng, count, size, materials, flat=0.8, core="LeavesDark"):
    """A ball of leaves. far: what stands in for the leaves from a distance is the core itself."""
    center = np.array(center, float)
    verts, tris = icosphere(2)
    seed = rng.random() * 9
    shape = [center + v * radius * 0.66 * np.array([1, flat, 1]) * (1 + 0.16 * math.sin(v[0] * 4 + seed) + 0.12 * math.sin(v[2] * 5 + seed * 2)) for v in verts]
    for t in tris:
        kit.poly(core, [shape[i] for i in t], [unit(verts[i]) for i in t])
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(count):
        y = 1 - 2 * (i + 0.5) / count
        if y < -0.75:
            continue
        a, r = i * golden + rng.uniform(-0.3, 0.3), math.sqrt(1 - y * y)
        out = np.array([math.cos(a) * r, y, math.sin(a) * r])
        at = center + out * radius * np.array([1, flat, 1]) * rng.uniform(0.62, 0.95)
        way = unit(out * 0.75 + np.array([rng.uniform(-0.8, 0.8), rng.uniform(-0.5, 0.45), rng.uniform(-0.8, 0.8)]))
        normal = unit(out + UP * 0.35)
        s = size * rng.uniform(0.7, 1.3)
        # Every other leaf is there from close by only.
        leaf(kit, rng.choice(materials) + ("+" if i % 2 else ""), at, way, normal, s, s * 0.34, rng)


def limb(kit, a, b, ra, rb, rng, steps=8, bends=3):
    """A branch that does not know the way."""
    a, b = np.array(a, float), np.array(b, float)
    last, r = a, ra
    for i in range(1, bends + 1):
        t = i / bends
        p = a + (b - a) * t + (np.array([rng.uniform(-1, 1), 0, rng.uniform(-1, 1)]) * np.linalg.norm(b - a) * 0.05 if i < bends else 0)
        rr = ra + (rb - ra) * t
        kit.rod("Bark", last, p, r, rr, steps, False)
        last, r = p, rr


def tree(name, height, spread, seed, clumps, leaves, size, flat=0.8, materials=("Leaves", "Leaves", "LeavesLight"), core="LeavesDark"):
    rng = random.Random(seed)
    kit = Kit(name, [(0.4, 3, 0.4, 0, 1.5, 0)])
    fork = np.array([rng.uniform(-0.2, 0.2), height * 0.34, rng.uniform(-0.2, 0.2)])
    thick = height * 0.027
    for k in range(5):  # roots
        a = k * 1.2566 + rng.uniform(-0.3, 0.3)
        kit.rod("Bark", (math.cos(a) * thick * 2.6, -0.06, math.sin(a) * thick * 2.6), (0, thick * 2.4, 0), thick * 0.45, thick * 0.7, 6, False)
    limb(kit, (0, -0.2, 0), fork, thick * 1.15, thick * 0.8, rng, 9)
    spots = []
    for i in range(clumps):
        a = i * 2.4 + rng.uniform(-0.3, 0.3)
        r = spread * 0.62 * math.sqrt((i + 0.25) / clumps)
        y = height * (0.78 - 0.30 * (r / spread) + rng.uniform(-0.05, 0.06))
        spots.append((np.array([math.cos(a) * r, y, math.sin(a) * r]), spread * rng.uniform(0.46, 0.60)))
    for i, (c, r) in enumerate(spots):
        if i % 2 == 0 or i < 4:
            limb(kit, fork, c - UP * r * 0.2, thick * 0.45, thick * 0.12, rng, 6)
        clump(kit, c, r, rng, int(leaves * (r / spread) ** 2 * 5), size, materials, flat, core)


tree("TreeRound", 8.0, 3.5, 21, 8, 105, 0.50)
tree("TreeWide", 10.0, 5.0, 22, 10, 105, 0.66, 0.68)
tree("TreeSmall", 5.0, 2.2, 23, 6, 80, 0.34)
tree("TreeBloom", 5.8, 3.2, 25, 8, 105, 0.36, 0.72, ("Blossom", "Blossom", "BlossomLight"), "BlossomDark")


def pine(name, height, spread, seed, rings):
    rng = random.Random(seed)
    kit = Kit(name, [(0.4, 3, 0.4, 0, 1.5, 0)])
    kit.rod("Bark", (0, -0.2, 0), (0, height * 0.98, 0), height * 0.024, 0.03, 8, False)
    for i in range(rings):
        t = i / (rings - 1)
        y = height * (0.17 + 0.80 * t)
        r = spread * (1 - t) ** 0.8 + 0.22
        count = max(5, int(13 * (1 - t * 0.5)))
        for k in range(count):  # one bough: a drooping ribbon with a ragged edge
            a = 2 * math.pi * (k + 0.5 * (i % 2)) / count + rng.uniform(-0.12, 0.12)
            long_ = r * rng.uniform(0.82, 1.12)
            way = np.array([math.cos(a), 0, math.sin(a)])
            side = np.array([-math.sin(a), 0, math.cos(a)])
            half = long_ * 0.27
            row = []
            for s in range(5):
                u = s / 4
                p = np.array([0, y, 0]) + way * long_ * u + UP * (0.16 * long_ * u - 0.46 * long_ * u * u)
                w = half * (math.sin(math.pi * min(1, 0.18 + u * 0.95)) ** 0.7 if s < 4 else 0.0)
                w *= 1.25 if s % 2 else 0.8
                row.append((p - side * w - UP * w * 0.35, p, p + side * w - UP * w * 0.35))
            up = unit(way * 0.45 + UP)
            material = "Needles" if rng.random() < 0.7 else "NeedlesLight"
            for (a0, b0, c0), (a1, b1, c1) in zip(row, row[1:]):
                for quad in ([b0, a0, a1, b1], [c0, b0, b1, c1]):
                    n = np.cross(quad[1] - quad[0], quad[2] - quad[0])
                    quad = quad if n[1] > 0 else quad[::-1]
                    kit.poly(material, quad, [up] * 4)
                    kit.poly("Needles", quad[::-1], [unit(way * 0.6 - UP * 0.2)] * 4)


pine("Pine", 10.5, 2.5, 31, 13)
pine("PineTall", 14.5, 2.9, 32, 16)

kit = Kit("Bush")
rng = random.Random(41)
for i, (x, z, r) in enumerate([(0, 0, 0.72), (0.7, 0.2, 0.52), (-0.62, 0.25, 0.56), (0.1, -0.5, 0.5)]):
    clump(kit, (x, r * 0.62, z), r, rng, 95, 0.24, ("Leaves", "LeavesLight"), 0.85)

kit = Kit("GrassTuft")
rng = random.Random(3)
for i in range(44):
    a, r, h, t = rng.uniform(0, 6.28), rng.uniform(0, 0.42), rng.uniform(0.18, 0.55), rng.uniform(0, 3.14)
    x, z = math.cos(a) * r, math.sin(a) * r
    dx, dz = math.cos(t) * 0.022, math.sin(t) * 0.022
    bend = np.array([math.cos(a) * 0.35 * h, h, math.sin(a) * 0.35 * h])
    low, mid = np.array([x, 0, z]), np.array([x, 0, z]) + bend * 0.55
    tip = low + bend + np.array([math.cos(a), 0, math.sin(a)]) * h * 0.25
    d = np.array([dx, 0, dz])
    n = [unit(UP + bend * 0.4)] * 4
    for quad in ([low - d, low + d, mid + d * 0.7, mid - d * 0.7], [mid - d * 0.7, mid + d * 0.7, tip, tip]):
        kit.poly("GrassBlade", quad[:3] if quad[2] is quad[3] else quad, n[:3] if quad[2] is quad[3] else n)
        back = (quad[:3] if quad[2] is quad[3] else quad)[::-1]
        kit.poly("GrassBlade", back, n[:len(back)])
