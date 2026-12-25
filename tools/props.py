"""Models the buildings, trees, street furniture and debris, and writes them as Luau modules.

Run from the repo root:  python3 tools/props.py
Needs: pip install numpy

Metres, y up. Everything stands on y = 0 at x = z = 0; +z faces the road.
"""
import base64
import math
import os
import random
import struct

import numpy as np

OUT = "src/shared/PropMesh"
props = {}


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


# --- Buildings: a ground floor, a repeatable middle and a roof ---------------------------

class Wall:
    """One side of a building. u runs along it seen from outside, left to right; out is away from it."""

    def __init__(self, kit, width, depth, side):
        self.kit = kit
        self.length = width if side in (0, 2) else depth
        self.turn = side * math.pi / 2
        self.away = depth / 2 if side in (0, 2) else width / 2

    def at(self, u, y, out=0.0):
        x, z = u - self.length / 2, self.away + out
        c, s = math.cos(self.turn), math.sin(self.turn)
        return (x * c + z * s, y, -x * s + z * c)

    def quad(self, material, u0, u1, y0, y1, out=0.0):
        self.kit.poly(material, [self.at(u0, y0, out), self.at(u1, y0, out), self.at(u1, y1, out), self.at(u0, y1, out)])

    def slab(self, material, u0, u1, y0, y1, depth, base=0.0):
        """A block standing out from the wall."""
        a, b = base, base + depth
        self.quad(material, u0, u1, y0, y1, b)
        k = self.kit.poly
        k(material, [self.at(u0, y1, b), self.at(u1, y1, b), self.at(u1, y1, a), self.at(u0, y1, a)])
        k(material, [self.at(u0, y0, a), self.at(u1, y0, a), self.at(u1, y0, b), self.at(u0, y0, b)])
        k(material, [self.at(u1, y0, b), self.at(u1, y0, a), self.at(u1, y1, a), self.at(u1, y1, b)])
        k(material, [self.at(u0, y0, a), self.at(u0, y0, b), self.at(u0, y1, b), self.at(u0, y1, a)])

    def opening(self, material, u0, u1, y0, y1, depth, fill, frame=None, bars=(1, 1), lit=False):
        """The sides of a hole, the pane in it and its frame."""
        k = self.kit.poly
        d = -depth
        k(material, [self.at(u0, y0, 0), self.at(u0, y0, d), self.at(u0, y1, d), self.at(u0, y1, 0)][::-1])
        k(material, [self.at(u1, y0, d), self.at(u1, y0, 0), self.at(u1, y1, 0), self.at(u1, y1, d)][::-1])
        k(material, [self.at(u0, y1, d), self.at(u1, y1, d), self.at(u1, y1, 0), self.at(u0, y1, 0)])
        k(material, [self.at(u0, y0, 0), self.at(u1, y0, 0), self.at(u1, y0, d), self.at(u0, y0, d)])
        self.quad(fill, u0, u1, y0, y1, d)
        if frame:
            w = 0.06
            for u in np.linspace(u0, u1, bars[0] + 1):
                c = min(max(u, u0 + w / 2), u1 - w / 2)
                self.quad(frame, c - w / 2, c + w / 2, y0, y1, d + 0.04)
            for y in np.linspace(y0, y1, bars[1] + 1):
                c = min(max(y, y0 + w / 2), y1 - w / 2)
                self.quad(frame, u0, u1, c - w / 2, c + w / 2, d + 0.045)

    def windows(self, material, y0, y1, holes, fill, **options):
        """A band of wall with holes [(u0, u1, bottom, top, fill or None)] in it, left to right."""
        u = 0.0
        for a, b, low, high, pane in holes:
            self.quad(material, u, a, y0, y1)
            self.quad(material, a, b, y0, low)
            self.quad(material, a, b, high, y1)
            self.opening(options.get("reveal", material), a, b, low, high, options.get("depth", 0.2), pane or fill, options.get("frame"), options.get("bars", (1, 1)))
            u = b
        self.quad(material, u, self.length, y0, y1)


def bays(length, count, share):
    size = length / count
    return [(size * (i + 0.5 - share / 2), size * (i + 0.5 + share / 2)) for i in range(count)]


GLASSES = ["Glass", "Glass", "Glass", "GlassLit"]


def pane(rng):
    return rng.choice(GLASSES)


def shopfront(w, material, trim, rng, height, front=True):
    if not front:
        holes = [(a, b, 1.2, 2.9, pane(rng)) for a, b in bays(w.length, max(2, int(w.length // 4.5)), 0.4)]
        w.windows(material, 0, height, holes, "Glass", frame=trim, bars=(2, 1))
        return
    n = max(2, round(w.length / 5))
    holes = []
    for i, (a, b) in enumerate(bays(w.length, n, 0.82)):
        holes.append((a, b, 0.05 if i == n // 2 else 0.55, 3.1, "GlassLit" if rng.random() < 0.5 else "Glass"))
    w.windows(material, 0, height, holes, "Glass", frame=trim, bars=(3, 1), depth=0.35)


def building(name, width, depth, ground, floor, floors, make_ground, make_floor, make_roof, seed):
    rng = random.Random(seed)
    kit = Kit(name + "Ground", [(width, ground, depth, 0, ground / 2, 0)])
    for side in range(4):
        make_ground(Wall(kit, width, depth, side), side, rng, ground)
    kit = Kit(name + "Middle")
    for level in range(floors):
        for side in range(4):
            make_floor(Wall(kit, width, depth, side), side, rng, level * floor, floor)
    kit = Kit(name + "Roof")
    make_roof(kit, width, depth, rng)


def flat_roof(wall, edge, parapet=0.9, overhang=0.0, extras=True):
    def make(kit, w, d, rng):
        kit.poly("Roofing", [(-w / 2, 0.05, d / 2), (w / 2, 0.05, d / 2), (w / 2, 0.05, -d / 2), (-w / 2, 0.05, -d / 2)])
        for side in range(4):
            s = Wall(kit, w, d, side)
            s.slab(wall, 0, s.length, 0, parapet, 0.3, -0.3)
            s.slab(edge, -overhang, s.length + overhang, parapet, parapet + 0.18, 0.42 + overhang, -0.34)
        if extras:
            kit.box("Metal", (2.4, 1.3, 1.6), (w * 0.22, 0.75, -d * 0.18), skip="y")
            kit.box("Trim", (2.0, 0.1, 1.2), (w * 0.22, 1.42, -d * 0.18), skip="y")
            kit.box(wall, (3.2, 2.5, 3.0), (-w * 0.2, 1.3, -d * 0.15), skip="y")
            kit.rod("Metal", (w * 0.05, 0, -d * 0.3), (w * 0.05, 1.8, -d * 0.3), 0.22, steps=8)
            kit.rod("Metal", (-w * 0.2, 2.5, -d * 0.15), (-w * 0.2, 6.2, -d * 0.15), 0.035, 0.015, steps=5)
    return make


# Brick walk-up: arched-looking lintels, sills, awnings and a heavy cornice.
def brick_ground(w, side, rng, h):
    shopfront(w, "Brick", "Trim", rng, h, side in (0,))
    w.slab("Stone", 0, w.length, h - 0.35, h - 0.1, 0.12)
    if side == 0:
        for a, b in bays(w.length, max(2, round(w.length / 5)), 0.86):
            y, out = 3.25, 1.25
            for face in (1, -1):
                pts = [w.at(a, y + 0.55, 0.02), w.at(b, y + 0.55, 0.02), w.at(b, y, out), w.at(a, y, out)]
                w.kit.poly("Awning", pts[::-1] if face > 0 else pts)
            w.kit.poly("Awning", [w.at(a, y - 0.22, out), w.at(b, y - 0.22, out), w.at(b, y, out), w.at(a, y, out)])


def brick_floor(w, side, rng, y, h):
    n = max(2, round(w.length / 3.1))
    holes = [(a, b, y + 0.95, y + 2.6, pane(rng)) for a, b in bays(w.length, n, 0.42)]
    w.windows("Brick", y, y + h, holes, "Glass", frame="Frame", bars=(1, 2))
    for a, b, low, high, _ in holes:
        w.slab("Stone", a - 0.1, b + 0.1, low - 0.14, low, 0.1)
        w.slab("Stone", a - 0.12, b + 0.12, high, high + 0.24, 0.05)


building("Brick", 15, 13, 4.2, 3.3, 3, brick_ground, brick_floor, flat_roof("Brick", "Stone", 1.0, 0.25), 1)


# Stone with tall piers between the windows.
def stone_ground(w, side, rng, h):
    shopfront(w, "Stone", "Trim", rng, h, side == 0)
    w.slab("StoneDark", 0, w.length, 0, 0.5, 0.08)
    w.slab("Stone", -0.05, w.length + 0.05, h - 0.4, h, 0.3)


def stone_floor(w, side, rng, y, h):
    n = max(2, round(w.length / 3))
    size = w.length / n
    holes = [(a, b, y + 0.75, y + 2.85, pane(rng)) for a, b in bays(w.length, n, 0.5)]
    w.windows("Stone", y, y + h, holes, "Glass", frame="Trim", bars=(2, 1), depth=0.28)
    for i in range(n + 1):
        c = min(max(i * size, 0.3), w.length - 0.3)
        w.slab("Stone", c - 0.3, c + 0.3, y, y + h, 0.26)
    for a, b, low, high, _ in holes:
        w.quad("StoneDark", a, b, y + 0.05, low - 0.1, 0.03)


building("Stone", 20, 16, 5.2, 3.6, 3, stone_ground, stone_floor, flat_roof("Stone", "StoneDark", 1.3, 0.1), 2)


# Glass office: a curtain wall of panes and thin fins.
def glass_ground(w, side, rng, h):
    n = max(3, round(w.length / 4))
    w.windows("StoneDark", 0, h, [(a, b, 0.1, h - 0.9, "GlassLit" if side == 0 else "Glass") for a, b in bays(w.length, n, 0.86)], "Glass", frame="Metal", bars=(2, 1), depth=0.6)
    if side == 0:
        c = w.length / 2
        w.slab("Metal", c - 3.5, c + 3.5, 3.5, 3.7, 2.2)


def glass_floor(w, side, rng, y, h):
    n = max(4, round(w.length / 1.7))
    size = w.length / n
    w.quad("Spandrel", 0, w.length, y, y + 0.85, 0)
    lit = rng.random() < 0.35
    for i in range(n):
        w.quad("GlassLit" if rng.random() < (0.55 if lit else 0.08) else "GlassBlue", i * size, (i + 1) * size, y + 0.85, y + h, 0)
    for i in range(n + 1):
        c = min(max(i * size, 0.05), w.length - 0.05)
        w.slab("Metal", c - 0.04, c + 0.04, y, y + h, 0.14)
    w.slab("Metal", 0, w.length, y + 0.8, y + 0.9, 0.08)


building("Glass", 24, 20, 5.5, 3.8, 3, glass_ground, glass_floor, flat_roof("Spandrel", "Metal", 1.4, 0.0), 3)


# Plastered flats with balconies.
def flats_ground(w, side, rng, h):
    n = max(2, round(w.length / 4))
    holes = [(a, b, 0.05 if (side == 0 and i == n // 2) else 1.0, 2.6, pane(rng)) for i, (a, b) in enumerate(bays(w.length, n, 0.45))]
    w.windows("Plaster", 0, h, holes, "Glass", frame="Frame", bars=(2, 1))
    w.slab("StoneDark", 0, w.length, 0, 0.7, 0.06)


def flats_floor(w, side, rng, y, h):
    n = max(2, round(w.length / 4.2))
    holes = [(a, b, y + (0.1 if side in (0, 2) and i % 2 == 0 else 0.95), y + 2.4, pane(rng)) for i, (a, b) in enumerate(bays(w.length, n, 0.5))]
    w.windows("Plaster", y, y + h, holes, "Glass", frame="Frame", bars=(2, 1))
    for i, (a, b, *_) in enumerate(holes):
        if side in (0, 2) and i % 2 == 0:
            w.slab("Stone", a - 0.5, b + 0.5, y - 0.12, y + 0.08, 1.3)
            for u in np.arange(a - 0.45, b + 0.5, 0.42):
                w.slab("Trim", u - 0.015, u + 0.015, y + 0.08, y + 1.05, 0.03, 1.22)
            w.slab("Trim", a - 0.5, b + 0.5, y + 1.05, y + 1.11, 0.06, 1.2)
        else:
            w.slab("Stone", a - 0.06, b + 0.06, y + 0.83, y + 0.95, 0.08)


building("Flats", 17, 13, 3.4, 3.0, 3, flats_ground, flats_floor, flat_roof("Plaster", "StoneDark", 0.8, 0.15), 4)


# Concrete slab block with ribbon windows.
def slab_ground(w, side, rng, h):
    shopfront(w, "Concrete", "Trim", rng, h, side == 0)


def slab_floor(w, side, rng, y, h):
    w.windows("Concrete", y, y + h, [(0.6, w.length - 0.6, y + 1.05, y + 2.75, None)], "Glass", frame="Trim", bars=(max(4, round(w.length / 1.6)), 1), depth=0.3)
    for i in range(3):
        a = rng.uniform(1, w.length - 4)
        w.quad("GlassLit", a, a + 1.5, y + 1.1, y + 2.7, -0.28)
    w.slab("Concrete", 0, w.length, y + 0.85, y + 1.05, 0.22)
    w.slab("Concrete", 0, w.length, y + 2.75, y + 2.9, 0.3)


building("Slab", 22, 14, 4.4, 3.5, 3, slab_ground, slab_floor, flat_roof("Concrete", "Concrete", 1.0, 0.1), 5)


# Low corner shop with a sign board.
def shop_ground(w, side, rng, h):
    shopfront(w, "Plaster", "Trim", rng, h, side == 0)
    if side == 0:
        w.slab("Sign", 0.6, w.length - 0.6, 3.4, 4.35, 0.18)
        w.slab("Trim", 0.5, w.length - 0.5, 4.35, 4.45, 0.24)


building("Shop", 13, 11, 4.8, 3, 0, shop_ground, lambda *a: None, flat_roof("Plaster", "StoneDark", 0.6, 0.1), 6)
del props["ShopMiddle"]


# --- Houses -------------------------------------------------------------------------------

def house(name, w, d, h, wall, roof, seed, garage=True):
    rng = random.Random(seed)
    kit = Kit(name, [(w, h + 1.5, d, 0, (h + 1.5) / 2, 0)])
    for side in range(4):
        s = Wall(kit, w, d, side)
        levels = 2 if h > 4 else 1
        for level in range(levels):
            y, fh = level * h / levels, h / levels
            n = max(2, round(s.length / 3.6))
            holes = []
            for i, (a, b) in enumerate(bays(s.length, n, 0.42)):
                door = side == 0 and level == 0 and i == n // 2
                holes.append((a + (0.25 if door else 0), b - (0.25 if door else 0), y + (0.02 if door else 0.9), y + 2.2, "Door" if door else pane(rng)))
            s.windows(wall, y, y + fh, holes, "Glass", frame="Frame", bars=(2, 2), depth=0.14)
            for a, b, low, high, p in holes:
                if p != "Door":
                    s.slab("Frame", a - 0.08, b + 0.08, low - 0.1, low, 0.09)
        s.slab("StoneDark", 0, s.length, 0, 0.35, 0.05)
    rise, over = d * 0.34, 0.5
    e, r = d / 2 + over, w / 2 + over
    drop = over * rise / (d / 2)
    for sgn in (1, -1):
        top, low = [(-r, h + rise, 0), (r, h + rise, 0)], [(-r, h - drop, sgn * e), (r, h - drop, sgn * e)]
        out = [low[0], low[1], top[1], top[0]]
        kit.poly(roof, out if sgn > 0 else out[::-1])
        under = [(p[0], p[1] - 0.16, p[2]) for p in out]
        kit.poly("Frame", under[::-1] if sgn > 0 else under)
        kit.box("Frame", (2 * r, 0.18, 0.06), (0, h - drop - 0.05, sgn * e))
    for sgn in (1, -1):
        gable = [(sgn * w / 2, h, d / 2), (sgn * w / 2, h, -d / 2), (sgn * w / 2, h + rise, 0)]
        kit.poly(wall, gable if sgn > 0 else gable[::-1])
        for z in (1, -1):
            a, b = (sgn * r, h - drop, z * e), (sgn * r, h + rise, 0)
            pts = [a, b, (b[0], b[1] - 0.18, b[2]), (a[0], a[1] - 0.18, a[2])]
            kit.poly("Frame", pts if z * sgn > 0 else pts[::-1])
    kit.box("Brick", (0.8, rise + 1.2, 0.8), (w * 0.28, h + rise * 0.75, -d * 0.12), skip="y")
    if garage:
        gx = -w / 2 - 2.1
        kit.box(wall, (4.2, 2.9, d * 0.7), (gx, 1.45, 0), skip="yX")
        kit.box("StoneDark", (4.5, 0.16, d * 0.7 + 0.4), (gx, 2.98, 0))
        for i in range(4):
            kit.box("Frame", (3.0, 0.52, 0.05), (gx, 0.32 + i * 0.56, d * 0.35 + 0.02), skip="z")
        kit.colliders.append((4.2, 2.9, d * 0.7, gx, 1.45, 0))
    kit.box("Stone", (1.8, 0.2, 1.4), (w / max(2, round(w / 3.6)) * 0.5 * (1 if round(w / 3.6) % 2 == 0 else 0), 0.1, d / 2 + 0.7), skip="yz")


house("HouseA", 11, 8, 3.0, "Plaster", "RoofTile", 11)
house("HouseB", 9.5, 8.5, 5.8, "Brick", "RoofSlate", 12)
house("HouseC", 13, 7.5, 3.0, "Timber", "RoofSlate", 13, garage=False)

# --- Trees and hedges ------------------------------------------------------------------------


def tree(name, height, spread, seed, clumps):
    rng = random.Random(seed)
    kit = Kit(name, [(0.4, 3, 0.4, 0, 1.5, 0)])
    lean = rng.uniform(-0.25, 0.25)
    fork = (lean * 0.5, height * 0.38, 0.1)
    kit.rod("Bark", (0, -0.3, 0), fork, height * 0.032, height * 0.022, 8, False)
    for i in range(5):
        a = i * 2 * math.pi / 5 + rng.uniform(-0.3, 0.3)
        r = spread * rng.uniform(0.45, 0.65)
        end = (math.cos(a) * r, height * rng.uniform(0.55, 0.72), math.sin(a) * r)
        kit.rod("Bark", fork, end, height * 0.014, height * 0.006, 6, False)
    for i in range(clumps):
        a = i * 2.4 + rng.uniform(-0.3, 0.3)
        r = spread * 0.62 * math.sqrt((i + 0.3) / clumps)
        y = height * (0.80 - 0.26 * (r / spread) + rng.uniform(-0.05, 0.07))
        kit.blob("Leaves" if i % 3 else "LeavesLight", (math.cos(a) * r, y, math.sin(a) * r), spread * rng.uniform(0.42, 0.55), seed * 50 + i, 0.22, 0.78, 3 if i < 3 else 2)


tree("TreeRound", 8.5, 3.4, 21, 9)
tree("TreeWide", 10.5, 4.8, 22, 11)
tree("TreeSmall", 5.2, 1.9, 23, 6)

pine = Kit("Pine", [(0.4, 3, 0.4, 0, 1.5, 0)])
pine.rod("Bark", (0, -0.3, 0), (0, 9.5, 0), 0.24, 0.05, 8, False)
for i in range(7):
    t = i / 6
    y, r = 2.0 + t * 7.2, 2.7 * (1 - t) ** 0.85 + 0.35
    steps, ring = 14, []
    for k in range(steps):
        a = 2 * math.pi * k / steps + i
        rr = r * (1 if k % 2 else 0.72)
        ring.append((math.cos(a) * rr, y - (0.45 if k % 2 else 0.1), math.sin(a) * rr))
    for k in range(steps):
        p, q = ring[k], ring[(k + 1) % steps]
        pine.poly("Needles", [q, p, (0, y + 1.9, 0)])
        pine.poly("Needles", [p, q, (0, y + 0.1, 0)])

bush = Kit("Bush")
for i, (x, z, r) in enumerate([(0, 0, 0.75), (0.7, 0.2, 0.55), (-0.6, 0.25, 0.6), (0.1, -0.5, 0.5)]):
    bush.blob("Leaves" if i % 2 else "LeavesLight", (x, r * 0.6, z), r, 70 + i, 0.25, 0.85, 2)
grass = Kit("GrassTuft")
g = random.Random(3)
for i in range(26):
    a, r, h, t = g.uniform(0, 6.28), g.uniform(0, 0.35), g.uniform(0.25, 0.6), g.uniform(0, 3.14)
    x, z = math.cos(a) * r, math.sin(a) * r
    dx, dz = math.cos(t) * 0.03, math.sin(t) * 0.03
    tip = (x * 1.7, h, z * 1.7)
    grass.poly("GrassBlade", [(x - dx, 0, z - dz), (x + dx, 0, z + dz), tip])
    grass.poly("GrassBlade", [(x + dx, 0, z + dz), (x - dx, 0, z - dz), tip])

# --- Street furniture --------------------------------------------------------------------------

lamp = Kit("StreetLamp", [(0.25, 6, 0.25, 0, 3, 0)])
lamp.rod("Metal", (0, 0, 0), (0, 0.9, 0), 0.11, 0.10)
lamp.rod("Metal", (0, 0.9, 0), (0, 7.4, 0), 0.075, 0.05)
for a, b in (((0, 7.4, 0), (0, 7.85, 0.5)), ((0, 7.85, 0.5), (0, 8.0, 1.3)), ((0, 8.0, 1.3), (0, 8.02, 2.0))):
    lamp.rod("Metal", a, b, 0.045, steps=8)
lamp.box("Metal", (0.30, 0.12, 0.75), (0, 8.04, 2.25))
lamp.box("Lamp", (0.22, 0.04, 0.58), (0, 7.97, 2.27))

mast = Kit("HighwayLamp", [])
mast.rod("Metal", (0, 0.8, 0), (0, 11, 0), 0.11, 0.06)
for s in (-1, 1):
    mast.rod("Metal", (0, 11, 0), (s * 2.2, 11.5, 0), 0.045, steps=8)
    mast.box("Metal", (0.8, 0.12, 0.32), (s * 2.5, 11.52, 0))
    mast.box("Lamp", (0.62, 0.04, 0.24), (s * 2.5, 11.45, 0))


def signal_head(kit, x, y, z):
    kit.box("Trim", (0.36, 1.05, 0.22), (x, y, z))
    kit.box("Trim", (0.52, 1.22, 0.03), (x, y, z - 0.05))
    for i, lens in enumerate(("SignalRed", "SignalAmber", "SignalGreen")):
        cy = y + 0.32 - i * 0.32
        kit.rod(lens, (x, cy, z + 0.10), (x, cy, z + 0.135), 0.115, 0.10, 16)
        for k in range(6):  # a hood over each lens
            a0, a1 = math.pi * k / 6, math.pi * (k + 1) / 6
            p = [(x + math.cos(t) * 0.135, cy + math.sin(t) * 0.135) for t in (a0, a1)]
            q = [(p[0][0], p[0][1], z + 0.11), (p[1][0], p[1][1], z + 0.11), (p[1][0], p[1][1], z + 0.29), (p[0][0], p[0][1], z + 0.29)]
            kit.poly("Trim", q)
            kit.poly("Trim", q[::-1])


# +z faces the traffic it stops; its arm reaches out over +x, or -x for traffic that keeps left.
for name, arm in (("TrafficLight", 1), ("TrafficLightLeft", -1)):
    signal = Kit(name, [(0.3, 5, 0.3, 0, 2.5, 0)])
    signal.rod("Metal", (0, 0, 0), (0, 6.0, 0), 0.10, 0.075)
    signal.rod("Metal", (0, 5.7, 0), (arm * 4.6, 6.05, 0), 0.06, 0.045, 8)
    signal_head(signal, 0.0, 3.0, 0.2)
    signal_head(signal, arm * 4.3, 5.75, 0.16)
    signal.box("Metal", (0.34, 0.5, 0.2), (0, 1.2, -0.14))


def post(name, height=2.4):
    kit = Kit(name, [])
    kit.rod("Metal", (0, 0, 0), (0, height, 0), 0.035, steps=8)
    return kit


def disc(kit, material, r, y, z, steps=28, back="Metal"):
    pts = [(math.cos(a) * r, y + math.sin(a) * r, z) for a in np.linspace(0, 2 * math.pi, steps, endpoint=False)]
    kit.poly(material, pts)
    if back:
        kit.poly(back, [(x, yy, zz - 0.012) for x, yy, zz in reversed(pts)])


speed = post("SpeedSign")
disc(speed, "SignRed", 0.38, 2.35, 0.045)
disc(speed, "SignWhite", 0.30, 2.35, 0.050, back=None)
stop = post("StopSign")
disc(stop, "SignWhite", 0.42, 2.3, 0.045, 8)
disc(stop, "SignRed", 0.385, 2.3, 0.050, 8, None)
warn = post("WarnSign")
tri = lambda r, z: [(math.cos(a) * r, 2.2 + math.sin(a) * r, z) for a in (math.radians(210), math.radians(330), math.radians(90))]
warn.poly("SignRed", tri(0.55, 0.045))
warn.poly("Metal", tri(0.55, 0.035)[::-1])
warn.poly("SignWhite", tri(0.38, 0.050))
warn.box("Trim", (0.07, 0.22, 0.004), (0, 2.27, 0.053))
warn.box("Trim", (0.07, 0.06, 0.004), (0, 2.09, 0.053))
for name, way in (("Chevron", 1), ("ChevronLeft", -1)):  # points towards +x or -x
    chevron = post(name, 1.5)
    chevron.box("SignRed", (0.7, 0.8, 0.03), (0, 1.35, 0.05))
    for sgn in (1, -1):
        pts = [(way * x, y, 0.068) for x, y in ((-0.18, 1.35 + sgn * 0.36), (0.02, 1.35 + sgn * 0.36), (0.24, 1.35), (0.04, 1.35))]
        chevron.poly("SignWhite", pts if sgn * way < 0 else pts[::-1])

gantry = Kit("Gantry", [])  # spans one direction of the highway, middle over x = 0
for x in (-8.2, 8.2):
    gantry.rod("Metal", (x, 0, 0), (x, 7.4, 0), 0.17, 0.15, 12)
for y, z in ((6.4, 0.35), (7.3, 0.35), (6.4, -0.35), (7.3, -0.35)):
    gantry.rod("Metal", (-8.2, y, z), (8.2, y, z), 0.05, steps=6)
for i in range(12):
    x = -8.2 + 16.4 * i / 12
    s = 16.4 / 12
    for z in (0.35, -0.35):
        gantry.rod("Metal", (x, 6.4 if i % 2 else 7.3, z), (x + s, 7.3 if i % 2 else 6.4, z), 0.025, steps=5, caps=False)
for x in (-3.9, 3.9):
    gantry.box("SignWhite", (6.4, 2.7, 0.06), (x, 6.9, 0.45))
    gantry.box("SignGreen", (6.24, 2.54, 0.02), (x, 6.9, 0.49), skip="z")

bin_ = Kit("Bin", [(0.5, 1, 0.5, 0, 0.5, 0)])
bin_.rod("Trim", (0, 0.05, 0), (0, 0.85, 0), 0.23, 0.26, 14)
bin_.rod("Metal", (0, 0.85, 0), (0, 0.93, 0), 0.28, 0.28, 14)
bin_.rod("Trim", (0, 0.93, 0), (0, 1.02, 0), 0.2, 0.08, 14)
hydrant = Kit("Hydrant", [(0.3, 0.8, 0.3, 0, 0.4, 0)])
hydrant.rod("SignRed", (0, 0, 0), (0, 0.08, 0), 0.17, 0.17, 12)
hydrant.rod("SignRed", (0, 0.08, 0), (0, 0.58, 0), 0.11, 0.11, 12)
hydrant.rod("SignRed", (0, 0.58, 0), (0, 0.74, 0), 0.14, 0.05, 12)
hydrant.rod("SignRed", (-0.19, 0.45, 0), (0.19, 0.45, 0), 0.05, 0.05, 10)
hydrant.rod("Metal", (0, 0.40, 0), (0, 0.40, 0.17), 0.065, 0.065, 10)
bench = Kit("Bench", [(1.8, 0.8, 0.6, 0, 0.4, 0)])
for i in range(4):
    bench.box("Wood", (1.8, 0.04, 0.1), (0, 0.45, 0.2 - i * 0.12))
for i in range(3):
    bench.box("Wood", (1.8, 0.1, 0.035), (0, 0.6 + i * 0.13, -0.24 - i * 0.03))
for x in (-0.75, 0.75):
    bench.box("Trim", (0.05, 0.43, 0.42), (x, 0.215, 0.02))
    bench.box("Trim", (0.05, 0.5, 0.05), (x, 0.68, -0.29))
planter = Kit("Planter", [(1.8, 0.6, 0.8, 0, 0.3, 0)])
planter.box("Concrete", (1.8, 0.55, 0.8), (0, 0.275, 0), skip="y")
for i, x in enumerate((-0.5, 0.05, 0.55)):
    planter.blob("LeavesLight" if i % 2 else "Leaves", (x, 0.72, 0), 0.40, 90 + i, 0.25, 0.8, 2)
shelter = Kit("BusStop", [(4, 2.5, 0.15, 0, 1.25, -0.75)])
for x in (-1.95, 1.95):
    for z in (-0.75, 0.65):
        shelter.box("Trim", (0.07, 2.45, 0.07), (x, 1.225, z))
shelter.box("Trim", (4.2, 0.1, 1.8), (0, 2.5, -0.02))
shelter.box("Glass", (3.8, 1.9, 0.03), (0, 1.3, -0.75))
shelter.box("Glass", (0.03, 1.9, 1.3), (-1.95, 1.3, -0.05))
shelter.box("GlassLit", (0.1, 1.7, 1.1), (1.95, 1.25, -0.05))
shelter.box("Wood", (2.4, 0.06, 0.36), (0, 0.48, -0.5))
for x in (-0.9, 0.9):
    shelter.box("Trim", (0.06, 0.45, 0.3), (x, 0.225, -0.5))
pole = Kit("PowerPole", [(0.3, 6, 0.3, 0, 3, 0)])
pole.rod("Wood", (0, -0.2, 0), (0, 9.2, 0), 0.15, 0.10, 10)
for y in (8.7, 7.9):
    pole.box("Wood", (2.2, 0.12, 0.1), (0, y, 0.12))
    for x in (-0.95, -0.4, 0.4, 0.95):
        pole.rod("Frame", (x, y + 0.06, 0.12), (x, y + 0.24, 0.12), 0.045, 0.03, 8)
fence = Kit("Fence", [(4, 1, 0.1, 0, 0.5, 0)])
for x in (-2, 0):
    fence.box("Wood", (0.1, 1.2, 0.1), (x, 0.6, 0))
for y in (0.4, 0.95):
    fence.box("Wood", (4, 0.12, 0.04), (0, y, 0.06))
board = Kit("Billboard", [(0.4, 4, 0.4, -2.5, 2, 0), (0.4, 4, 0.4, 2.5, 2, 0)])
for x in (-2.5, 2.5):
    board.rod("Metal", (x, 0, 0), (x, 4.2, 0), 0.14, 0.14, 10)
board.box("Trim", (9.2, 3.7, 0.25), (0, 5.9, 0))
board.box("Poster", (8.9, 3.4, 0.02), (0, 5.9, 0.14), skip="z")
barrier = Kit("RoadClosed", [(3, 1.1, 0.4, 0, 0.55, 0)])
for i in range(8):
    barrier.box("SignRed" if i % 2 else "SignWhite", (0.375, 0.3, 0.05), (-1.3125 + i * 0.375, 0.95, 0))
    barrier.box("SignWhite" if i % 2 else "SignRed", (0.375, 0.3, 0.05), (-1.3125 + i * 0.375, 0.5, 0))
for x in (-1.2, 1.2):
    barrier.box("Metal", (0.06, 1.15, 0.06), (x, 0.575, -0.06))
    barrier.box("Metal", (0.08, 0.06, 0.9), (x, 0.03, 0))

# --- On the road ---------------------------------------------------------------------------------

manhole = Kit("Manhole")
manhole.rod("Rail", (0, 0, 0), (0, 0.014, 0), 0.36, 0.35, 28)
for i in range(-3, 4):
    half = math.sqrt(max(0, 0.29 ** 2 - (i * 0.08) ** 2))
    if half > 0.05:
        manhole.box("Trim", (half * 2, 0.006, 0.025), (0, 0.016, i * 0.08), skip="y")
drain = Kit("Drain")
drain.box("Trim", (0.42, 0.01, 0.62), (0, 0.006, 0), skip="y")
for i in range(8):
    drain.box("Rail", (0.36, 0.014, 0.035), (0, 0.012, -0.26 + i * 0.075), skip="y")


def scatter(name, seed, count, spread, make):
    kit, rng = Kit(name), random.Random(seed)
    for i in range(count):
        a, r = rng.uniform(0, 6.283), spread * rng.random() ** 0.7
        make(kit, rng, i, math.cos(a) * r, math.sin(a) * r)


def leaf(kit, rng, i, x, z):
    size, t, curl = rng.uniform(0.05, 0.11), rng.uniform(0, 6.28), rng.uniform(0.01, 0.05)
    c, s, y = math.cos(t), math.sin(t), rng.uniform(0.006, 0.03)
    spot = lambda u, w, h: (x + (u * c - w * s) * size, y + h, z + (u * s + w * c) * size)
    tip, base, left, right = spot(1, 0, curl), spot(-1, 0, 0), spot(0, -0.55, curl), spot(0, 0.55, curl * 0.6)
    material = ("LeafBrown", "LeafGold", "LeafRed")[i % 3]
    for tri_ in ((base, right, tip), (base, tip, left)):
        n = np.cross(np.subtract(tri_[1], tri_[0]), np.subtract(tri_[2], tri_[0]))
        kit.poly(material, tri_ if n[1] > 0 else tri_[::-1])


scatter("LeavesA", 31, 90, 1.7, leaf)
scatter("LeavesB", 32, 46, 1.1, leaf)


def stone(low, high):
    def make(kit, rng, i, x, z):
        r = rng.uniform(low, high)
        kit.blob("Rubble" if i % 3 else "StoneDark", (x, r * 0.4, z), r, 200 + i * 7 + int(low * 1000), 0.3, 0.7, 1)
    return make


scatter("Rubble", 33, 22, 0.75, stone(0.015, 0.06))
scatter("Grit", 34, 46, 1.4, stone(0.008, 0.022))
branch = Kit("Branch")
branch.rod("Bark", (-0.9, 0.05, 0), (0.1, 0.06, 0.12), 0.035, 0.026, 7)
branch.rod("Bark", (0.1, 0.06, 0.12), (0.95, 0.09, -0.05), 0.026, 0.012, 7)
branch.rod("Bark", (-0.2, 0.06, 0.08), (0.25, 0.14, 0.55), 0.018, 0.008, 6)
branch.rod("Bark", (0.4, 0.07, 0.06), (0.75, 0.05, -0.4), 0.015, 0.006, 6)
r_ = random.Random(8)
for i in range(16):
    leaf(branch, r_, i, r_.uniform(0.2, 1.0), r_.uniform(-0.45, 0.6))
litter = Kit("Litter")
litter.rod("SignRed", (0, 0.035, 0), (0.12, 0.035, 0.03), 0.033, 0.033, 12)
litter.rod("SignWhite", (0.5, 0.04, 0.3), (0.60, 0.045, 0.36), 0.04, 0.028, 12)
for x, z, t in ((-0.4, 0.2, 0.4), (0.2, -0.4, 1.3), (-0.15, 0.55, 2.2)):
    litter.box("SignWhite", (0.21, 0.004, 0.15), (x, 0.008, z), t)
tread = Kit("TireScrap")
for i in range(9):
    a0, a1 = 0.2 * i, 0.2 * (i + 1)
    p = lambda a, y, z: (math.sin(a) * 0.45 - 0.35, max(0.012, y + (1 - math.cos(a)) * 0.12), z + math.cos(a) * 0.45)
    q = [p(a0, 0.02, -0.1), p(a1, 0.02, -0.1), p(a1, 0.02, 0.1), p(a0, 0.02, 0.1)]
    tread.poly("RubberDark", q)
    tread.poly("RubberDark", q[::-1])
cone = Kit("Cone", [])
cone.box("Trim", (0.38, 0.04, 0.38), (0, 0.02, 0))
for y0, y1, m in ((0.04, 0.28, "ConeOrange"), (0.28, 0.42, "SignWhite"), (0.42, 0.52, "ConeOrange"), (0.52, 0.6, "SignWhite"), (0.6, 0.72, "ConeOrange")):
    rad = lambda y: 0.15 - 0.17 * (y - 0.04)
    cone.rod(m, (0, y0, 0), (0, y1, 0), rad(y0), rad(y1), 14, False)


# --- Writing ---------------------------------------------------------------------------------------

def encode(triangles):
    index, corners, tris = {}, [], []
    for tri_ in triangles:
        ids = []
        for co, n in tri_:
            key = (round(co[0], 4), round(co[1], 4), round(-co[2], 4), *(max(-127, min(127, round(v * 127))) for v in (n[0], n[1], -n[2])))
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
        data += struct.pack("<3b", *c[3:])
    for t in tris:
        data += struct.pack("<3H", *t)
    return bytes(data), len(tris)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        os.remove(os.path.join(OUT, f))
    total, size = 0, 0
    lines = ["--!strict\n-- Written by tools/props.py. Colliders are {sx, sy, sz, x, y, z} in metres.\nreturn {\n"]
    for name, kit in props.items():
        chunks = {}
        count = 0
        for material, tris in kit.faces.items():
            data, n = encode(tris)
            count += n
            chunks[material] = base64.b64encode(data).decode()
        body = "return {\n" + "".join(f'\t{m} = "{t}",\n' for m, t in sorted(chunks.items())) + "}\n"
        assert len(body) < 195000, (name, len(body))
        with open(f"{OUT}/{name}.luau", "w") as f:
            f.write(body)
        total += count
        size += len(body)
        boxes = ", ".join("{ " + ", ".join(f"{v:g}" for v in c) + " }" for c in kit.colliders)
        lines.append(f"\t{name} = {{ {boxes} }},\n" if boxes else f"\t{name} = {{}},\n")
        print(f"{name:16} {count:6} triangles  {len(chunks)} materials")
    lines.append("} :: { [string]: { { number } } }\n")
    with open(f"{OUT}/Manifest.luau", "w") as f:
        f.writelines(lines)
    print("total", total, "triangles,", size // 1024, "KB")
