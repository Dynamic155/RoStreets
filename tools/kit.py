"""What tools/props.py and its parts build with: faces collected by material, and how they are written down.

A material that ends in "+" is fine detail. The game shows it near the car only.
"""
import base64
import math
import random
import struct

import numpy as np

props = {}

# Small things in plain colours. They share one mesh, coloured corner by corner, called Mixed.
MIXED = {
    "Trim": (40, 41, 44), "Frame": (224, 221, 211), "White": (226, 225, 220), "Pipe": (96, 98, 98), "Cardboard": (170, 132, 88), "Curtain": (206, 196, 176), "Blind": (188, 180, 160),
    "GoodsA": (176, 62, 44), "GoodsB": (52, 104, 146), "GoodsC": (204, 160, 62), "ClothA": (150, 48, 52), "ClothB": (58, 84, 122), "ClothC": (216, 196, 150), "ShopFloor": (134, 118, 100),
    "Terracotta": (168, 92, 62), "Flower": (222, 120, 150), "StoneDark": (100, 96, 90), "SignRed": (176, 30, 32), "SignWhite": (234, 234, 230),
    "SignBlue": (34, 84, 140), "SignYellow": (226, 172, 44), "BoxRed": (158, 52, 42), "BoxBlue": (42, 82, 128), "BoxGreen": (52, 104, 82), "BoxOrange": (204, 104, 40), "BoxGrey": (150, 154, 156),
    "HullRed": (128, 38, 34), "HullBlack": (34, 38, 46), "Deck": (104, 74, 60), "Sail": (240, 238, 230), "Pitch": (74, 122, 52),
}


class Kit:
    """Collects faces by material."""

    def __init__(self, name, colliders=()):
        self.name = name
        self.faces = {}
        self.colliders = list(colliders)  # (sx, sy, sz, x, y, z)
        props[name] = self

    def poly(self, material, points, normals=None):
        points = [np.array(p, float) for p in points]
        if normals is None:
            n = np.cross(points[1] - points[0], points[2] - points[0])
            if np.linalg.norm(n) < 1e-9 and len(points) > 3:
                n = np.cross(points[2] - points[0], points[3] - points[0])
            length = np.linalg.norm(n)
            if length < 1e-9:
                return
            normals = [n / length] * len(points)
        for i in range(2, len(points)):
            tri = [points[0], points[i - 1], points[i]]
            if np.linalg.norm(np.cross(tri[1] - tri[0], tri[2] - tri[0])) > 1e-8:
                self.faces.setdefault(material, []).append(list(zip(tri, [normals[0], normals[i - 1], normals[i]])))

    def box(self, material, size, center, turn=0.0, skip=""):
        """skip leaves out faces nobody can see: any of x X y Y z Z (capital is the positive side)."""
        x, y, z = (s / 2 for s in size)
        c, s = math.cos(turn), math.sin(turn)

        def p(a, b, d):
            px, pz = a * x, d * z
            return (center[0] + px * c + pz * s, center[1] + b * y, center[2] - px * s + pz * c)

        sides = {"Y": [(-1, 1, 1), (1, 1, 1), (1, 1, -1), (-1, 1, -1)], "y": [(-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)],
                 "Z": [(-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)], "z": [(1, -1, -1), (-1, -1, -1), (-1, 1, -1), (1, 1, -1)],
                 "X": [(1, -1, 1), (1, -1, -1), (1, 1, -1), (1, 1, 1)], "x": [(-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1)]}
        for side, corners in sides.items():
            if side not in skip:
                self.poly(material, [p(*q) for q in corners])

    def rod(self, material, a, b, ra, rb=None, steps=10, caps=True):
        """A round bar from a to b, thinner at one end if asked."""
        rb = ra if rb is None else rb
        a, b = np.array(a, float), np.array(b, float)
        d = (b - a) / np.linalg.norm(b - a)
        u = np.cross(d, (0, 0, 1) if abs(d[2]) < 0.9 else (1, 0, 0))
        u /= np.linalg.norm(u)
        w = np.cross(d, u)
        ring = [u * math.cos(t) + w * math.sin(t) for t in np.linspace(0, 2 * math.pi, steps, endpoint=False)]
        for i in range(steps):
            p, q = ring[i], ring[(i + 1) % steps]
            self.poly(material, [a + p * ra, a + q * ra, b + q * rb, b + p * rb], [p, q, q, p])
        if caps:
            self.poly(material, [b + p * rb for p in ring])
            self.poly(material, [a + p * ra for p in reversed(ring)])

    def blob(self, material, center, radius, seed, rough=0.18, flat=1.0, detail=2):
        """A lumpy ball: foliage, rocks."""
        verts, tris = icosphere(detail)
        rng = np.random.default_rng(seed)
        waves = [(rng.normal(size=3) * f, rng.uniform(0, 6.28), 1 / f) for f in (1.7, 2.6, 4.1, 5.5)]
        scale = np.array([1 + sum(a * math.sin(v @ k + ph) for k, ph, a in waves) * rough for v in verts])
        shape = verts * scale[:, None] * radius * np.array([1, flat, 1]) + np.array(center)
        normals = np.zeros_like(shape)
        for t in tris:
            n = np.cross(shape[t[1]] - shape[t[0]], shape[t[2]] - shape[t[0]])
            for i in t:
                normals[i] += n
        normals /= np.linalg.norm(normals, axis=1)[:, None]
        for t in tris:
            self.poly(material, [shape[i] for i in t], [normals[i] for i in t])


def icosphere(detail):
    g = (1 + 5 ** 0.5) / 2
    verts = [np.array(v, float) / math.sqrt(1 + g * g) for v in
             [(-1, g, 0), (1, g, 0), (-1, -g, 0), (1, -g, 0), (0, -1, g), (0, 1, g), (0, -1, -g), (0, 1, -g), (g, 0, -1), (g, 0, 1), (-g, 0, -1), (-g, 0, 1)]]
    tris = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
            (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(detail - 1):
        middle, new = {}, []

        def mid(a, b):
            key = (min(a, b), max(a, b))
            if key not in middle:
                m = verts[a] + verts[b]
                verts.append(m / np.linalg.norm(m))
                middle[key] = len(verts) - 1
            return middle[key]

        for a, b, c in tris:
            ab, bc, ca = mid(a, b), mid(b, c), mid(c, a)
            new += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        tris = new
    return np.array(verts), tris


def shade(kit, reach=1.6, rays=20, floor=True):
    """How much sky each corner of a model sees, from 0 to 1: the soft dark in recesses and under ledges."""
    import bpy  # noqa: F401  brings mathutils along
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    verts, tris = [], []
    for material, faces in kit.faces.items():
        if material.rstrip("+") in ("PaneClear",):
            continue
        for tri_ in faces:
            tris.append((len(verts), len(verts) + 1, len(verts) + 2))
            verts += [tuple(co) for co, _ in tri_]
    if floor:
        n = len(verts)
        verts += [(-60, 0, -60), (-60, 0, 60), (60, 0, 60), (60, 0, -60)]
        tris += [(n, n + 1, n + 2), (n, n + 2, n + 3)]
    tree = BVHTree.FromPolygons(verts, tris)
    rng = random.Random(4)
    ways = []
    for k in range(rays):  # evenly over the half dome, more towards the middle
        z = math.sqrt((k + 0.5) / rays)
        a = k * 2.399963
        r = math.sqrt(1 - z * z)
        ways.append((r * math.cos(a), r * math.sin(a), z))
    known = {}

    def at(co, normal, middle):
        # Looked at from just inside the face, so that a corner does not see round itself.
        co, normal, middle = Vector(co), Vector(normal), Vector(middle)
        key = (round(co.x, 3), round(co.y, 3), round(co.z, 3), round(normal.x, 1), round(normal.y, 1), round(normal.z, 1))
        if key not in known:
            u = normal.cross(Vector((0, 0, 1)) if abs(normal.z) < 0.9 else Vector((1, 0, 0))).normalized()
            w = normal.cross(u)
            start = co + (middle - co) * min(0.45, 0.45 / max((middle - co).length, 1e-6)) + normal * 0.012
            open_ = 0.0
            for x, y, z in ways:
                hit = tree.ray_cast(start, u * x + w * y + normal * z, reach)
                open_ += 1 if hit[0] is None else (hit[3] / reach) ** 0.7 * 0.8
            known[key] = 0.30 + 0.70 * open_ / rays
        return known[key]
    return at


def merged(kit):
    """The faces of a model by the mesh they end up in, each with its colour or None."""
    out = {}
    for material, faces in kit.faces.items():
        plain, plus = material.rstrip("+"), "+" if material.endswith("+") else ""
        color = MIXED.get(plain)
        out.setdefault("Mixed" + plus if color else material, []).extend((tri_, color) for tri_ in faces)
    return out


def encode(triangles, light=None):
    """light: gives how open a corner is. Corners then end in one byte of light, or in three of colour times light."""
    index, corners, tris = {}, [], []
    for tri_, color in triangles:
        ids = []
        middle = sum(np.asarray(co) for co, _ in tri_) / 3 if light else None
        for co, n in tri_:
            key = (round(co[0], 4), round(co[1], 4), round(-co[2], 4), *(max(-127, min(127, round(v * 127))) for v in (n[0], n[1], -n[2])))
            if light:
                seen = round(light(co, n, middle) * 15) / 15
                key += tuple(round(v * seen) for v in color) if color else (round(seen * 255),)
            elif color:
                key += color
            if key not in index:
                index[key] = len(corners)
                corners.append(key)
            ids.append(index[key])
        if len(set(ids)) == 3:
            tris.append((ids[0], ids[2], ids[1]))
    low = [min(c[i] for c in corners) for i in range(3)]
    size = [max(max(c[i] for c in corners) - low[i], 1e-4) for i in range(3)]
    data = bytearray(struct.pack("<II6f", len(corners), len(tris), *low, *size))
    for c in corners:
        data += struct.pack("<3H", *(round((c[i] - low[i]) / size[i] * 65535) for i in range(3)))
    for c in corners:
        data += struct.pack("<3b", *c[3:6])
    for t in tris:
        data += struct.pack("<3H", *t)
    for c in corners:
        data += bytes(c[6:])
    return bytes(data), len(tris)
