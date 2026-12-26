"""The buildings. Each is a ground floor, a middle that repeats and a roof, so a few models make many streets.

Nothing here is meant to be any one country: brick walk-ups, stone offices, plastered flats with washing on the
balconies, a market hall, a filling station. The front (+z) has shops one can look into.
"""
import math
import random

import numpy as np

from kit import Kit, props


class Wall:
    """One side of a building. u runs along it seen from outside, left to right; out is away from it."""

    def __init__(self, kit, width, depth, side):
        self.kit = kit
        self.side = side
        self.length = width if side in (0, 2) else depth
        self.turn = side * math.pi / 2
        self.away = depth / 2 if side in (0, 2) else width / 2

    def at(self, u, y, out=0.0):
        x, z = u - self.length / 2, self.away + out
        c, s = math.cos(self.turn), math.sin(self.turn)
        return (x * c + z * s, y, -x * s + z * c)

    def poly(self, material, points):
        """Corners as (u, y, out), anticlockwise seen from outside."""
        self.kit.poly(material, [self.at(*p) for p in points])

    def quad(self, material, u0, u1, y0, y1, out=0.0):
        if u1 - u0 > 1e-4 and y1 - y0 > 1e-4:
            self.poly(material, [(u0, y0, out), (u1, y0, out), (u1, y1, out), (u0, y1, out)])

    def slab(self, material, u0, u1, y0, y1, depth, base=0.0, skip=""):
        """A block standing out from the wall. skip: t top, b bottom, l left, r right, f front."""
        a, b = base, base + depth
        if "f" not in skip:
            self.quad(material, u0, u1, y0, y1, b)
        if "t" not in skip:
            self.poly(material, [(u0, y1, b), (u1, y1, b), (u1, y1, a), (u0, y1, a)])
        if "b" not in skip:
            self.poly(material, [(u0, y0, a), (u1, y0, a), (u1, y0, b), (u0, y0, b)])
        if "r" not in skip:
            self.poly(material, [(u1, y0, b), (u1, y0, a), (u1, y1, a), (u1, y1, b)])
        if "l" not in skip:
            self.poly(material, [(u0, y0, a), (u0, y0, b), (u0, y1, b), (u0, y1, a)])

    def rod(self, material, a, b, r, steps=6, caps=False):
        self.kit.rod(material, self.at(*a), self.at(*b), r, None, steps, caps)

    def moulding(self, material, profile, u0=None, u1=None, mitre=True):
        """A profile [(y, out), ...] from the bottom up, run along the wall. Mitred where it meets the next side."""
        u0 = 0.0 if u0 is None else u0
        u1 = self.length if u1 is None else u1
        k = 1 if mitre else 0
        for (y0, o0), (y1, o1) in zip(profile, profile[1:]):
            self.poly(material, [(u0 - o0 * k, y0, o0), (u1 + o0 * k, y0, o0), (u1 + o1 * k, y1, o1), (u0 - o1 * k, y1, o1)])

    def reveal(self, material, u0, u1, y0, y1, depth):
        """The four sides of a hole."""
        d = -depth
        self.poly(material, [(u0, y0, d), (u0, y0, 0), (u0, y1, 0), (u0, y1, d)][::-1])
        self.poly(material, [(u1, y0, 0), (u1, y0, d), (u1, y1, d), (u1, y1, 0)][::-1])
        self.poly(material, [(u0, y1, d), (u1, y1, d), (u1, y1, 0), (u0, y1, 0)])
        self.poly(material, [(u0, y0, 0), (u1, y0, 0), (u1, y0, d), (u0, y0, d)])

    def band(self, material, y0, y1, holes):
        """Wall with holes [(u0, u1, bottom, top)] in it, left to right."""
        u = 0.0
        for a, b, low, high in holes:
            self.quad(material, u, a, y0, y1)
            self.quad(material, a, b, y0, low)
            self.quad(material, a, b, high, y1)
            u = b
        self.quad(material, u, self.length, y0, y1)

    def frame(self, material, u0, u1, y0, y1, out, bars=(1, 1), width=0.07, thick=0.05, fine=True):
        """The outer frame of a window with its glazing bars. Bars are fine detail."""
        for a, b, c, d, skip in ((u0, u1, y0, y0 + width, "blr"), (u0, u1, y1 - width, y1, "tlr"), (u0, u0 + width, y0 + width, y1 - width, "ltb"), (u1 - width, u1, y0 + width, y1 - width, "rtb")):
            self.slab(material, a, b, c, d, thick, out, skip)
        thin = material + "+" if fine else material
        for i in range(1, bars[0]):
            u = u0 + (u1 - u0) * i / bars[0]
            self.slab(thin, u - 0.022, u + 0.022, y0 + width, y1 - width, thick * 0.8, out, "tb")
        for i in range(1, bars[1]):
            y = y0 + (y1 - y0) * i / bars[1]
            self.slab(thin, u0 + width, u1 - width, y - 0.022, y + 0.022, thick * 0.7, out, "lr")


def bays(length, count, share):
    size = length / count
    return [(size * (i + 0.5 - share / 2), size * (i + 0.5 + share / 2)) for i in range(count)]


# ---------------------------------------------------------------- Windows and what hangs about them

def window(w, wall, u0, u1, y0, y1, rng, frame="Frame", depth=0.18, bars=(2, 1), sill=None, plain=False):
    """A window set back into the wall, with somebody living behind it."""
    d = -depth
    w.reveal(wall, u0, u1, y0, y1, depth)
    w.quad("GlassLit" if rng.random() < 0.28 else "Glass", u0, u1, y0, y1, d)
    if plain:
        w.quad(frame, u0, u1, y0, y0 + 0.07, d + 0.02)
        w.quad(frame, u0, u1, y1 - 0.07, y1, d + 0.02)
        return
    w.frame(frame, u0, u1, y0, y1, d, bars)
    pick, wide, tall = rng.random(), u1 - u0, y1 - y0
    if pick < 0.30:  # curtains, drawn apart in soft folds
        for a, b in ((u0 + 0.07, u0 + wide * rng.uniform(0.16, 0.34)), (u1 - wide * rng.uniform(0.16, 0.34), u1 - 0.07)):
            n = max(2, int((b - a) / 0.09))
            for i in range(n):
                p, q = a + (b - a) * i / n, a + (b - a) * (i + 1) / n
                w.poly("Curtain+", [(p, y0 + 0.07, d + (0.006 if i % 2 else 0.028)), (q, y0 + 0.07, d + (0.028 if i % 2 else 0.006)), (q, y1 - 0.07, d + (0.028 if i % 2 else 0.006)), (p, y1 - 0.07, d + (0.006 if i % 2 else 0.028))])
    elif pick < 0.52:  # a blind, let down part of the way
        w.quad("Blind", u0 + 0.06, u1 - 0.06, y1 - tall * rng.uniform(0.25, 0.8), y1 - 0.06, d + 0.012)
    if sill:
        w.slab(sill, u0 - 0.09, u1 + 0.09, y0 - 0.10, y0, 0.11 + depth, -depth, "")


def arched(w, wall, u0, u1, y0, spring, top, rng, frame="Frame", depth=0.2, keystone=None):
    """A window under a shallow brick arch. The wall between spring and top is made here."""
    rise, steps = top - spring - 0.22, 6
    curve = [(u0 + (u1 - u0) * i / steps, spring + rise * math.sin(math.pi * i / steps) ** 0.8) for i in range(steps + 1)]
    d = -depth
    for (a, ya), (b, yb) in zip(curve, curve[1:]):
        w.poly(wall, [(a, ya, 0), (b, yb, 0), (b, top, 0), (a, top, 0)])
        w.poly(wall, [(a, ya, 0), (a, ya, d), (b, yb, d), (b, yb, 0)])
        # Voussoirs: the ring of bricks on edge.
        w.poly("BrickDark", [(a, ya, 0.02), (b, yb, 0.02), (b, yb + 0.20, 0.02), (a, ya + 0.20, 0.02)])
        w.poly("Glass", [(a, spring, d), (b, spring, d), (b, yb, d), (a, ya, d)])
    w.poly(wall, [(u0, y0, 0), (u0, y0, d), (u0, spring, d), (u0, spring, 0)])
    w.poly(wall, [(u1, y0, d), (u1, y0, 0), (u1, spring, 0), (u1, spring, d)])
    w.poly(wall, [(u0, y0, 0), (u1, y0, 0), (u1, y0, d), (u0, y0, d)])
    w.quad("GlassLit" if rng.random() < 0.28 else "Glass", u0, u1, y0, spring, d)
    w.frame(frame, u0, u1, y0, spring, d, (2, 2))
    if rng.random() < 0.35:
        w.quad("Blind", u0 + 0.06, u1 - 0.06, spring - (spring - y0) * rng.uniform(0.2, 0.6), spring - 0.05, d + 0.012)
    w.slab("Stone", u0 - 0.10, u1 + 0.10, y0 - 0.12, y0, 0.12 + depth, -depth)
    if keystone:
        c = (u0 + u1) / 2
        w.poly(keystone, [(c - 0.07, spring + rise - 0.02, 0.05), (c + 0.07, spring + rise - 0.02, 0.05), (c + 0.12, top, 0.05), (c - 0.12, top, 0.05)])


def cooler(w, u, y, rng):
    """An air conditioner on brackets, dripping since 1994."""
    w.slab("White+", u - 0.42, u + 0.42, y, y + 0.58, 0.32, 0.10)
    n = 14
    ring = [(u - 0.12 + 0.21 * math.cos(2 * math.pi * k / n), y + 0.29 + 0.21 * math.sin(2 * math.pi * k / n), 0.425) for k in range(n)]
    w.poly("Trim+", ring)
    for k in range(5):
        w.slab("White+", u - 0.33, u + 0.09, y + 0.11 + k * 0.09, y + 0.125 + k * 0.09, 0.012, 0.425, "lrtb")
    for s in (-0.3, 0.3):
        w.slab("Metal+", u + s - 0.02, u + s + 0.02, y - 0.05, y, 0.42, 0.0)
    w.rod("White+", (u + 0.42, y + 0.1, 0.12), (u + 0.52, y - 0.5, 0.05), 0.018)


def drainpipe(w, u, y0, y1):
    w.rod("Pipe", (u, y0, 0.09), (u, y1, 0.09), 0.055, 7)
    for y in np.arange(y0 + 0.8, y1, 1.6):
        w.slab("Pipe+", u - 0.085, u + 0.085, y, y + 0.05, 0.15)


def balcony(w, u0, u1, y, rng, rail="Trim", deck="Stone"):
    out = 1.25
    w.slab(deck, u0, u1, y - 0.16, y + 0.04, out)
    n = max(4, int((u1 - u0) / 0.14))
    top = y + 1.02
    style = rng.random()
    if style < 0.4:  # a solid front with a rail on it
        w.slab("Plaster", u0, u1, y + 0.04, y + 0.80, 0.09, out - 0.10)
        for a, b in ((u0, u0 + 0.09), (u1 - 0.09, u1)):
            w.slab("Plaster", a, b, y + 0.04, y + 0.80, out - 0.10)
    else:
        for i in range(n + 1):
            u = u0 + 0.03 + (u1 - u0 - 0.06) * i / n
            w.slab(rail + "+", u - 0.011, u + 0.011, y + 0.04, top, 0.022, out - 0.06, "tb")
        for side in (u0 + 0.02, u1 - 0.04):
            for k in range(6):
                o = 0.1 + k * 0.19
                w.slab(rail + "+", side, side + 0.02, y + 0.04, top, 0.02, o, "tb")
    w.slab(rail, u0, u1, top, top + 0.05, 0.06, out - 0.08)
    for a in (u0, u1 - 0.05):
        w.slab(rail, a, a + 0.05, top, top + 0.05, out - 0.05)
    # What people keep out there.
    pick = rng.random()
    if pick < 0.38:
        line = y + 1.72
        w.rod("Trim+", (u0 + 0.05, line, out - 0.35), (u1 - 0.05, line, out - 0.35), 0.008, 4)
        u = u0 + 0.12
        while u < u1 - 0.55:
            wide, long_ = rng.uniform(0.32, 0.6), rng.uniform(0.45, 0.95)
            cloth = rng.choice(["ClothA+", "ClothB+", "ClothC+", "White+"])
            pts = [(u, line - long_, out - 0.31), (u + wide, line - long_ - 0.02, out - 0.38), (u + wide, line, out - 0.35), (u, line, out - 0.35)]
            w.poly(cloth, pts)
            w.poly(cloth, pts[::-1])
            u += wide + rng.uniform(0.05, 0.25)
    elif pick < 0.75:
        for _ in range(rng.randint(1, 3)):
            u, r = rng.uniform(u0 + 0.3, u1 - 0.3), rng.uniform(0.13, 0.2)
            w.kit.rod("Terracotta+", w.at(u, y + 0.04, out - 0.35), w.at(u, y + 0.34, out - 0.35), r * 0.75, r, 8)
            leafy(w.kit, w.at(u, y + 0.55, out - 0.35), 0.34, rng, 26)


def leafy(kit, center, radius, rng, count, material="LeavesLight+"):
    """A handful of leaves round a point."""
    for _ in range(count):
        a, h, r = rng.uniform(0, 6.283), rng.uniform(-0.8, 1), radius * rng.uniform(0.35, 1)
        out = np.array([math.cos(a) * math.sqrt(1 - h * h * 0.8), h, math.sin(a) * math.sqrt(1 - h * h * 0.8)])
        p = np.array(center) + out * r
        side = np.cross(out, (0, 1, 0.1))
        side /= np.linalg.norm(side)
        tip = p + out * 0.16 + np.array([0, -0.05, 0])
        n = out / np.linalg.norm(out)
        quad = [p, p + (tip - p) * 0.5 + side * 0.055, tip, p + (tip - p) * 0.5 - side * 0.055]
        kit.poly(material, quad, [n] * 4)
        kit.poly(material, quad[::-1], [n] * 4)


# ---------------------------------------------------------------- Shops

def goods(w, u0, u1, y0, out, rng, rows, gap=0.36, deep=0.24):
    """Shelves with things on them, seen through the window."""
    for r in range(rows):
        y = y0 + r * gap
        w.slab("Wood", u0, u1, y - 0.03, y, deep, out, "lrb")
        u = u0 + 0.04
        while u < u1 - 0.12:
            wide, tall = rng.uniform(0.08, 0.26), rng.uniform(0.10, gap - 0.08)
            w.slab(rng.choice(["GoodsA", "GoodsB", "GoodsC", "White", "Cardboard"]) + "+", u, min(u + wide, u1), y, y + tall, deep * 0.7, out, "b")
            u += wide + rng.uniform(0.01, 0.06)


def shop(w, u0, u1, h, rng, kind, frame="Trim", wall="Plaster"):
    """One shop between two piers: a window, a door and a room behind them."""
    top, deep, d = h - 1.05, 2.6, -0.32
    door = rng.choice([0, 1])
    dw = 1.15
    du = u0 + 0.1 if door == 0 else u1 - 0.1 - dw
    a, b = (du + dw, u1) if door == 0 else (u0, du)
    # The room.
    w.poly("ShopFloor", [(u0, 0.03, 0), (u1, 0.03, 0), (u1, 0.03, -deep), (u0, 0.03, -deep)])
    w.poly("ShopWall", [(u0, top, -deep), (u1, top, -deep), (u1, top, 0), (u0, top, 0)])
    w.quad("ShopWall", u0, u1, 0.03, top, -deep)
    w.poly("ShopWall", [(u0, 0.03, 0), (u0, 0.03, -deep), (u0, top, -deep), (u0, top, 0)][::1])
    w.poly("ShopWall", [(u1, 0.03, -deep), (u1, 0.03, 0), (u1, top, 0), (u1, top, -deep)][::1])
    for t in (0.3, 0.7):  # strip lights
        c = u0 + (u1 - u0) * t
        w.slab("ShopLight", c - 0.06, c + 0.06, top - 0.05, top, 1.3, -2.1, "t")
    if kind == "shelves":
        goods(w, u0 + 0.15, u1 - 0.15, 0.45, -deep + 0.02, rng, 6)
        goods(w, a + 0.2, b - 0.2, 0.75, -0.95, rng, 1, 0.5, 0.4)
        w.slab("Wood", a + 0.2, b - 0.2, 0.03, 0.72, 0.4, -0.95)
    elif kind == "bar":
        w.slab("Wood", u0 + 0.4, u1 - 0.4, 0.03, 1.08, 0.5, -1.9)
        w.slab("White", u0 + 0.35, u1 - 0.35, 1.08, 1.13, 0.6, -1.95)
        goods(w, u0 + 0.5, u1 - 0.5, 1.45, -deep + 0.02, rng, 3)
        for k in range(int((u1 - u0 - 1) / 0.75)):
            u = u0 + 0.8 + k * 0.75
            w.rod("Metal+", (u, 0.03, -1.05), (u, 0.72, -1.05), 0.025)
            w.kit.rod("GoodsA+", w.at(u, 0.72, -1.05), w.at(u, 0.79, -1.05), 0.17, 0.17, 10)
        for k in range(2):  # lamps over the bar
            u = u0 + (u1 - u0) * (0.33 + 0.34 * k)
            w.rod("Trim+", (u, top - 0.7, -1.6), (u, top, -1.6), 0.008, 4)
            w.kit.rod("ShopLight+", w.at(u, top - 0.86, -1.6), w.at(u, top - 0.7, -1.6), 0.14, 0.05, 8)
    elif kind == "clothes":
        for k in range(3):
            u = a + 0.45 + (b - a - 0.9) * k / 2
            w.kit.rod("White+", w.at(u, 0.4, -0.85), w.at(u, 1.05, -0.85), 0.05, 0.13, 8)
            w.kit.rod(["ClothA+", "ClothB+", "ClothC+"][k], w.at(u, 1.0, -0.85), w.at(u, 1.6, -0.85), 0.17, 0.2, 9)
            w.kit.rod("White+", w.at(u, 1.62, -0.85), w.at(u, 1.86, -0.85), 0.06, 0.09, 8)
        w.slab("Wood", a + 0.1, b - 0.1, 0.03, 0.4, 0.7, -1.2)
        w.rod("Metal", (u0 + 0.3, 1.7, -2.2), (u1 - 0.3, 1.7, -2.2), 0.02)
        for k in range(int((u1 - u0 - 0.8) / 0.16)):
            u = u0 + 0.4 + k * 0.16
            w.slab(rng.choice(["ClothA+", "ClothB+", "ClothC+", "GoodsC+"]), u - 0.03, u + 0.03, 0.8, 1.68, 0.4, -2.4, "t")
    elif kind == "shut":  # closed, the shutter down and written on
        y = 0.05
        while y < top - 0.05:
            w.poly("Shutter", [(u0, y, -0.12), (u1, y, -0.12), (u1, y + 0.07, -0.07), (u0, y + 0.07, -0.07)])
            w.poly("Shutter", [(u0, y + 0.07, -0.07), (u1, y + 0.07, -0.07), (u1, y + 0.10, -0.12), (u0, y + 0.10, -0.12)])
            y += 0.10
        w.slab("Trim", u0, u1, top - 0.28, top, 0.22, -0.16)
        return
    # The window, on a low wall.
    w.slab("StoneDark", a, b, 0, 0.42, 0.30, d, "lr")
    w.quad("PaneClear+", a, b, 0.42, top, d + 0.02)
    w.frame(frame, a, b, 0.42, top, d, (max(2, round((b - a) / 1.3)), 1), 0.08, 0.08, False)
    w.slab(frame, a, b, top - 0.62, top - 0.56, 0.07, d, "lr")
    # The door.
    w.frame(frame, du, du + dw, 0.02, top, d, (1, 1), 0.09, 0.08, False)
    w.slab(frame, du + 0.09, du + dw - 0.09, 2.10, 2.18, 0.08, d, "lr")
    w.frame(rng.choice(["Door", frame]), du + 0.10, du + dw - 0.10, 0.04, 2.10, d + 0.01, (1, 1), 0.11, 0.05, False)
    w.quad("PaneClear+", du, du + dw, 0.1, top, d + 0.02)
    u = du + (dw - 0.17 if door == 0 else 0.17)
    w.rod("Metal+", (u, 0.95, d + 0.11), (u, 1.35, d + 0.11), 0.014)
    if rng.random() < 0.7:
        w.quad("White+", du + 0.42, du + 0.74, 1.42, 1.62, d + 0.045)


KINDS = ["shelves", "bar", "clothes", "shelves", "shut", "bar"]
FASCIA = {}  # where each building has room for names: [(x, y, z, width, height)] on its front


def shops(w, name, wall, rng, h, count, pier, frame="Trim", awnings=0.5, sign="Sign"):
    """A row of shops with piers between them, and boards over them for their names."""
    spots = bays(w.length, count, 1 - pier * count / w.length)
    w.band(wall, 0, h, [(a, b, 0, h - 1.05) for a, b in spots])
    for i, (a, b) in enumerate(spots):
        top = h - 1.05
        for u, sgn in ((a, 1), (b, -1)):
            pts = [(u, 0, 0), (u, 0, -0.32), (u, top, -0.32), (u, top, 0)]
            w.poly(wall, pts if sgn > 0 else pts[::-1])
        w.poly(wall, [(a, top, -0.32), (b, top, -0.32), (b, top, 0), (a, top, 0)][::1])
        kind = KINDS[(i + rng.randint(0, 5)) % len(KINDS)]
        shop(w, a, b, h, rng, kind, frame)
        w.slab(sign, a - 0.05, b + 0.05, h - 0.98, h - 0.40, 0.10)
        w.slab("Trim", a - 0.10, b + 0.10, h - 0.40, h - 0.34, 0.18)
        c = (a + b) / 2
        FASCIA.setdefault(name, []).append((c - w.length / 2, h - 0.69, w.away + 0.115, b - a - 0.2, 0.42))
        if kind != "shut" and rng.random() < awnings:
            awning(w, a, b, h - 1.08)


def awning(w, a, b, y):
    out, n = 1.15, max(4, round((b - a) / 0.32))
    for i in range(n):
        p, q = a + (b - a) * i / n, a + (b - a) * (i + 1) / n
        cloth = "Awning" if i % 2 else "White"
        top = [(p, y - 0.42, out), (q, y - 0.42, out), (q, y, 0.03), (p, y, 0.03)]
        w.poly(cloth, top)
        w.poly(cloth, top[::-1])
        m = (p + q) / 2
        flap = [(p, y - 0.42, out), (p, y - 0.58, out + 0.01), (m, y - 0.63, out + 0.01), (q, y - 0.58, out + 0.01), (q, y - 0.42, out)]
        w.poly(cloth, flap)
        w.poly(cloth, flap[::-1])
    for u in (a + 0.04, b - 0.04):
        w.rod("Metal+", (u, y - 0.42, out - 0.02), (u, y - 0.45, 0.02), 0.013, 5)


def side_ground(w, wall, rng, h, plinth="StoneDark"):
    """The other sides: a few windows, a back door, pipes and meters."""
    n = max(2, round(w.length / 3.6))
    holes = []
    door = rng.randrange(n) if w.side == 2 else -1
    for i, (a, b) in enumerate(bays(w.length, n, 0.40)):
        holes.append((a, b, 0.02, 2.2) if i == door else (a, b, 1.35, 2.75))
    w.band(wall, 0, h, holes)
    for i, (a, b, low, high) in enumerate(holes):
        if i == door:
            w.reveal(wall, a, b, low, high, 0.16)
            w.quad("Door", a, b, low, high, -0.16)
            w.slab("Metal+", b - 0.22, b - 0.10, 1.0, 1.05, 0.05, -0.16)
        else:
            window(w, wall, a, b, low, high, rng, "Trim", 0.16, (2, 1), "Stone", w.side == 2)
    w.slab(plinth, 0, w.length, 0, 0.45, 0.05, 0, "b")
    if w.side != 0:
        u = w.length * 0.5
        w.slab("Metal+", u - 0.25, u + 0.25, 1.1, 1.8, 0.18)
        drainpipe(w, 0.35, 0, h)


# ---------------------------------------------------------------- Roofs

def roof(wall, cornice, parapet=0.9, material=None, kit_out=True, water=False):
    """cornice: a profile [(y, out)] from the wall's top; the parapet stands on it."""
    def make(kit, w, d, rng):
        cap = material or wall
        cornice_ = ([(cornice[0][0], 0)] if cornice[0][1] > 0 else []) + cornice
        high = cornice[-1][0]
        for side in range(4):
            s = Wall(kit, w, d, side)
            s.moulding(cap, cornice_)
            last = cornice[-1][1]
            s.poly(cap, [(-last, high, last), (s.length + last, high, last), (s.length, high, 0), (0, high, 0)])
            s.quad(wall, 0, s.length, high, high + parapet, 0)
            s.slab(cap, -0.08, s.length + 0.08, high + parapet, high + parapet + 0.12, 0.42, -0.34)
            s.poly(wall, [(s.length - 0.3, 0.1, -0.3), (0.3, 0.1, -0.3), (0.3, high + parapet, -0.3), (s.length - 0.3, high + parapet, -0.3)])
        y = 0.1
        kit.poly("Roofing", [(-w / 2, y, d / 2), (w / 2, y, d / 2), (w / 2, y, -d / 2), (-w / 2, y, -d / 2)])
        if not kit_out:
            return
        hut = (-w * 0.2, y + 1.3, -d * 0.14)
        kit.box(wall, (3.0, 2.6, 2.8), hut, skip="y")
        kit.box(cap, (3.3, 0.14, 3.1), (hut[0], y + 2.65, hut[2]), skip="")
        kit.box("Door", (0.9, 2.0, 0.05), (hut[0], y + 1.0, hut[2] + 1.42), skip="z")
        for k in range(2):  # air handling
            x, z = w * (0.10 + 0.17 * k), -d * 0.2
            kit.box("Metal", (1.5, 1.0, 1.1), (x, y + 0.65, z), skip="y")
            kit.box("Trim", (1.3, 0.12, 0.9), (x, y + 0.08, z))
            kit.rod("Trim", (x, y + 1.15, z), (x, y + 1.27, z), 0.42, 0.42, 12)
        kit.rod("Metal", (w * 0.02, y, d * 0.12), (w * 0.02, y + 1.1, d * 0.12), 0.10, None, 7)
        kit.box("Metal", (0.36, 0.05, 0.36), (w * 0.02, y + 1.2, d * 0.12))
        x, z = hut[0] + 1.0, hut[2] - 0.8  # an aerial
        kit.rod("Metal", (x, y + 2.7, z), (x, y + 5.4, z), 0.025, 0.018, 5)
        for k in range(5):
            half = 0.55 - k * 0.07
            kit.rod("Metal", (x - half, y + 4.3 + k * 0.22, z), (x + half, y + 4.3 + k * 0.22, z), 0.010, None, 4)
        if water:  # a tank on legs
            x, z, r = w * 0.24, d * 0.14, 1.35
            for sx in (-0.8, 0.8):
                for sz in (-0.8, 0.8):
                    kit.rod("Metal", (x + sx, y, z + sz), (x + sx, y + 2.3, z + sz), 0.07, None, 6)
            for a, b in (((-0.8, -0.8), (0.8, 0.8)), ((0.8, -0.8), (-0.8, 0.8))):
                kit.rod("Metal", (x + a[0], y + 0.2, z + a[1]), (x + b[0], y + 2.2, z + b[1]), 0.03, None, 5)
            kit.rod("Metal", (x, y + 2.3, z), (x, y + 2.42, z), r + 0.12, None, 16)
            kit.rod("Wood", (x, y + 2.42, z), (x, y + 5.0, z), r, r * 0.96, 16)
            kit.rod("Trim", (x, y + 5.0, z), (x, y + 5.9, z), r * 1.06, 0.06, 16)
            for k in range(4):
                kit.rod("Trim", (x, y + 2.75 + k * 0.65, z), (x, y + 2.80 + k * 0.65, z), r * 1.015, None, 16)
    return make


STYLES = {}


def building(name, width, depth, ground, floor, floors, make_ground, make_floor, make_roof, seed, most):
    rng = random.Random(seed)
    kit = Kit(name + "Ground", [(width, ground, depth, 0, ground / 2, 0)])
    for side in range(4):
        make_ground(Wall(kit, width, depth, side), side, rng, ground)
    if most:
        kit = Kit(name + "Middle")
        for level in range(floors):
            for side in range(4):
                make_floor(Wall(kit, width, depth, side), side, rng, level * floor, floor)
    kit = Kit(name + "Roof")
    make_roof(kit, width, depth, rng)
    STYLES[name] = (width, depth, ground, floors * floor if most else 0, most)


# ---------------------------------------------------------------- Brick walk-up

def brick_ground(w, side, rng, h):
    if side == 0:
        shops(w, "Brick", "Brick", rng, h, 3, 0.75)
    else:
        side_ground(w, "Brick", rng, h)
    w.moulding("Stone", [(h - 0.26, 0), (h - 0.20, 0.10), (h - 0.08, 0.10), (h, 0.02)])


def brick_floor(w, side, rng, y, h):
    n = max(2, round(w.length / 3.0))
    spots = bays(w.length, n, 0.40)
    if side == 0:
        w.band("Brick", y, y + h, [(a, b, y + 0.85, y + h - 0.35) for a, b in spots])
        for i, (a, b) in enumerate(spots):
            arched(w, "Brick", a, b, y + 0.85, y + 2.32, y + h - 0.35, rng, keystone="Stone")
            if rng.random() < 0.16:
                cooler(w, (a + b) / 2, y + 0.16, rng)
        for i in range(n + 1):  # shallow piers
            c = min(max(i * w.length / n, 0.28), w.length - 0.28)
            w.slab("Brick", c - 0.28, c + 0.28, y, y + h, 0.10, 0, "" if y == 0 else "tb")
    else:
        w.band("Brick", y, y + h, [(a, b, y + 0.9, y + 2.5) for a, b in spots])
        for a, b in spots:
            window(w, "Brick", a, b, y + 0.9, y + 2.5, rng, "Frame", 0.16, (2, 2), "Stone", side == 2)
        drainpipe(w, 0.35, y, y + h)
    for k in range(2):  # a string course
        w.slab("BrickDark", 0, w.length, y + h - 0.12 + k * 0.07, y + h - 0.07 + k * 0.07, 0.03 + 0.03 * k, 0, "lr")


building("Brick", 15, 13, 4.2, 3.3, 3, brick_ground, brick_floor,
         roof("Brick", [(0, 0.02), (0.10, 0.16), (0.24, 0.16), (0.40, 0.40), (0.62, 0.44)], 0.7, "Stone", water=True), 1, 2)


# ---------------------------------------------------------------- Stone office

def stone_ground(w, side, rng, h):
    if side == 0:
        n = 5
        spots = bays(w.length, n, 0.68)
        w.band("Stone", 0, h, [(a, b, 0, h - 1.05) for a, b in spots])
        for i, (a, b) in enumerate(spots):
            top = h - 1.05
            for u, sgn in ((a, 1), (b, -1)):
                pts = [(u, 0, 0), (u, 0, -0.32), (u, top, -0.32), (u, top, 0)]
                w.poly("Stone", pts if sgn > 0 else pts[::-1])
            if i == 2:  # the way in: steps, columns and a gable
                w.reveal("Stone", a, b, 0, top, 0.92)
                w.quad("Trim", a, b, 0, top, -0.9)
                w.frame("Metal", a + 0.2, b - 0.2, 0.3, 3.1, -0.88, (2, 1), 0.12, 0.08, False)
                w.quad("GlassLit", a + 0.3, b - 0.3, 0.4, 3.0, -0.87)
                for k in range(3):
                    w.slab("StoneDark", a - 0.3, b + 0.3, k * 0.13, (k + 1) * 0.13, 1.15 - k * 0.32, 0, "b")
                for u in (a - 0.05, b + 0.05):
                    w.kit.rod("Stone", w.at(u, 0.39, 0.32), w.at(u, top - 0.1, 0.32), 0.24, 0.20, 14)
                    w.slab("Stone", u - 0.32, u + 0.32, 0, 0.45, 0.62)
                    w.slab("Stone", u - 0.30, u + 0.30, top - 0.18, top, 0.60)
                w.slab("Stone", a - 0.5, b + 0.5, top, top + 0.40, 0.66)
                c = (a + b) / 2
                w.poly("Stone", [(a - 0.6, top + 0.40, 0.70), (b + 0.6, top + 0.40, 0.70), (c, top + 1.0, 0.70)])
                w.poly("Stone", [(b + 0.6, top + 0.40, 0.70), (b + 0.6, top + 0.40, 0), (c, top + 1.0, 0), (c, top + 1.0, 0.70)])
                w.poly("Stone", [(c, top + 1.0, 0.70), (c, top + 1.0, 0), (a - 0.6, top + 0.40, 0), (a - 0.6, top + 0.40, 0.70)])
            else:
                shop(w, a, b, h, rng, KINDS[i % len(KINDS)], "Trim")
        for k in range(8):  # joints between the blocks
            y = 0.5 + k * 0.52
            if y < h - 1.1:
                for i in range(n + 1):
                    lo = 0 if i == 0 else spots[i - 1][1]
                    hi = w.length if i == n else spots[i][0]
                    w.slab("StoneDark+", lo, hi, y, y + 0.03, 0.004, 0, "lrtb")
    else:
        side_ground(w, "Stone", rng, h)
    w.moulding("Stone", [(h - 0.55, 0), (h - 0.48, 0.12), (h - 0.30, 0.14), (h - 0.18, 0.34), (h, 0.36)])
    w.poly("Stone", [(-0.36, h, 0.36), (w.length + 0.36, h, 0.36), (w.length, h, 0), (0, h, 0)])


def stone_floor(w, side, rng, y, h):
    n = max(2, round(w.length / 3.1))
    size = w.length / n
    spots = bays(w.length, n, 0.46)
    w.band("Stone", y, y + h, [(a, b, y + 0.75, y + 2.85) for a, b in spots])
    for i, (a, b) in enumerate(spots):
        window(w, "Stone", a, b, y + 0.75, y + 2.85, rng, "Trim", 0.26, (2, 2), "Stone", side == 2)
        if side == 0:
            c, t = (a + b) / 2, y + 2.85
            if round(y / h) % 2 == 0:  # a small gable over every other row
                w.poly("Stone", [(a - 0.2, t + 0.14, 0.20), (b + 0.2, t + 0.14, 0.20), (c, t + 0.52, 0.20)])
                w.poly("Stone", [(b + 0.2, t + 0.14, 0.20), (b + 0.2, t + 0.14, 0), (c, t + 0.52, 0), (c, t + 0.52, 0.20)])
                w.poly("Stone", [(c, t + 0.52, 0.20), (c, t + 0.52, 0), (a - 0.2, t + 0.14, 0), (a - 0.2, t + 0.14, 0.20)])
            w.slab("Stone", a - 0.2, b + 0.2, t + 0.02, t + 0.14, 0.20)
            w.slab("Stone", a, b, y + 0.16, y + 0.56, 0.05)
    if side in (0, 1, 3):
        for i in range(n + 1):
            c = min(max(i * size, 0.3), w.length - 0.3)
            w.slab("Stone", c - 0.24, c + 0.24, y, y + h, 0.16, 0, "" if y == 0 else "tb")
            w.slab("Stone", c - 0.30, c + 0.30, y + h - 0.22, y + h - 0.06, 0.24)
    else:
        drainpipe(w, 0.4, y, y + h)


building("Stone", 20, 16, 5.2, 3.6, 3, stone_ground, stone_floor,
         roof("Stone", [(0, 0.05), (0.12, 0.20), (0.35, 0.22), (0.50, 0.50), (0.60, 0.72), (0.85, 0.76)], 0.95), 2, 3)


# ---------------------------------------------------------------- Glass office

def glass_ground(w, side, rng, h):
    n = max(3, round(w.length / 4))
    size = w.length / n
    if side == 0:  # a lobby one can see into
        w.quad("StoneDark", 0, w.length, h - 0.9, h, 0)
        top, deep = h - 0.9, 5.5
        w.poly("ShopFloor", [(0.5, 0.03, 0), (w.length - 0.5, 0.03, 0), (w.length - 0.5, 0.03, -deep), (0.5, 0.03, -deep)])
        w.poly("White", [(0.5, top, -deep), (w.length - 0.5, top, -deep), (w.length - 0.5, top, 0), (0.5, top, 0)])
        w.quad("Wood", 0.5, w.length - 0.5, 0.03, top, -deep)
        w.poly("White", [(0.5, 0.03, 0), (0.5, 0.03, -deep), (0.5, top, -deep), (0.5, top, 0)])
        w.poly("White", [(w.length - 0.5, 0.03, -deep), (w.length - 0.5, 0.03, 0), (w.length - 0.5, top, 0), (w.length - 0.5, top, -deep)])
        c = w.length / 2
        w.slab("White", c - 2.0, c + 2.0, 0.03, 1.1, 0.7, -4.2)
        w.slab("StoneDark", c - 2.05, c + 2.05, 1.1, 1.16, 0.8, -4.25)
        for k in range(5):
            u = 2.5 + k * (w.length - 5) / 4
            w.slab("ShopLight", u - 0.5, u + 0.5, top - 0.04, top, 0.5, -3.0, "t")
        for u in (3.2, w.length - 3.2):
            w.slab("GoodsC", u - 0.9, u + 0.9, 0.2, 0.55, 0.8, -3.2)
            w.slab("GoodsC", u - 0.9, u + 0.9, 0.5, 1.0, 0.2, -3.3)
            w.kit.rod("StoneDark", w.at(u + 1.6, 0.03, -2.6), w.at(u + 1.6, 0.6, -2.6), 0.25, 0.32, 10)
            leafy(w.kit, w.at(u + 1.6, 1.3, -2.6), 0.8, rng, 70)
        w.quad("PaneClear+", 0.5, w.length - 0.5, 0.05, top, -0.28)
        for i in range(n * 2 + 1):
            u = min(max(i * size / 2, 0.55), w.length - 0.55)
            w.slab("Metal", u - 0.035, u + 0.035, 0.03, top, 0.14, -0.34, "tb")
        w.slab("Metal", 0.5, w.length - 0.5, 2.35, 2.43, 0.12, -0.33, "lr")
        for u in (0.0, w.length - 0.52):
            w.slab("StoneDark", u, u + 0.52, 0, top, 0.02, 0, "tb")
        w.slab("Metal", c - 3.2, c + 3.2, 2.75, 2.92, 2.3)  # a canopy
        for u in (c - 3.0, c + 3.0):
            w.rod("Metal+", (u, 2.92, 2.1), (u, 4.3, 0), 0.02)
        FASCIA["Glass"] = [(0, h - 0.45, w.away + 0.02, 7, 0.55)]
    else:
        spots = bays(w.length, n, 0.86)
        w.band("StoneDark", 0, h, [(a, b, 0.5, h - 0.9) for a, b in spots])
        for a, b in spots:
            window(w, "StoneDark", a, b, 0.5, h - 0.9, rng, "Metal", 0.3, (3, 1), None, side == 2)


def glass_floor(w, side, rng, y, h):
    n = max(4, round(w.length / 1.7))
    size = w.length / n
    w.slab("Spandrel", 0, w.length, y, y + 0.80, 0.05, 0, "lr")
    lit = rng.random() < 0.4
    for i in range(n):
        # No two panes hang quite alike, which is what makes glass look like glass.
        a, b, k = i * size, (i + 1) * size, rng.uniform(-0.012, 0.012)
        mat = "GlassLit" if rng.random() < (0.45 if lit else 0.08) else "GlassBlue"
        w.poly(mat, [(a, y + 0.8, k), (b, y + 0.8, -k), (b, y + h, k), (a, y + h, -k)])
        if side == 0 and rng.random() < 0.30:
            w.quad("Blind", a + 0.05, b - 0.05, y + h - rng.uniform(0.5, 2.2), y + h - 0.02, 0.018)
    for i in range(n + 1):
        c = min(max(i * size, 0.05), w.length - 0.05)
        w.slab("Metal", c - 0.03, c + 0.03, y, y + h, 0.18, 0, "" if y == 0 else "tb")
    w.slab("Metal", 0, w.length, y + 0.78, y + 0.86, 0.10, 0, "lr")
    if side in (1, 3):
        for k in range(3):  # sun shades
            w.slab("Metal+", 0, w.length, y + h - 0.25 - k * 0.22, y + h - 0.22 - k * 0.22, 0.42, 0.02, "lr")


building("Glass", 24, 20, 5.5, 3.8, 3, glass_ground, glass_floor,
         roof("Spandrel", [(0, 0.05), (0.30, 0.20), (0.42, 0.20)], 1.4, "Metal"), 3, 5)


# ---------------------------------------------------------------- Plastered flats

def flats_ground(w, side, rng, h):
    if side == 0:
        n = 4
        spots = bays(w.length, n, 0.42)
        holes = [(a, b, 0.0 if i == 1 else 1.0, 2.5) for i, (a, b) in enumerate(spots)]
        w.band("Plaster", 0, h, holes)
        for i, (a, b, low, high) in enumerate(holes):
            if i == 1:  # the street door, letter boxes and bells
                w.reveal("Plaster", a, b, low, high, 0.5)
                w.quad("Door", a, b, low, 2.12, -0.5)
                w.frame("Frame", a, b, 0.02, 2.12, -0.5, (2, 1), 0.09, 0.05, False)
                w.quad("GlassLit", a, b, 2.12, high, -0.5)
                for k in range(8):
                    u, y = b + 0.14 + (k % 2) * 0.17, 1.15 + (k // 2) * 0.13
                    w.slab("Metal+", u, u + 0.15, y, y + 0.11, 0.05)
                for k in range(2):
                    w.slab("StoneDark", a - 0.25, b + 0.25, k * 0.10, (k + 1) * 0.10, 0.7 - k * 0.3)
                w.slab("Stone", a - 0.4, b + 0.4, 2.62, 2.74, 0.9)
            else:
                window(w, "Plaster", a, b, low, high, rng, "Frame", 0.2, (2, 1), "Stone")
                for k in range(int((b - a) / 0.13)):  # burglar bars
                    u = a + 0.07 + k * 0.13
                    w.slab("Trim+", u - 0.007, u + 0.007, low, high, 0.014, -0.04, "tb")
                w.slab("Trim+", a, b, (low + high) / 2, (low + high) / 2 + 0.02, 0.02, -0.04, "lr")
        w.slab("TileGreen", 0, spots[1][0], 0, 0.85, 0.04, 0, "b")
        w.slab("TileGreen", spots[1][1], w.length, 0, 0.85, 0.04, 0, "b")
    else:
        side_ground(w, "Plaster", rng, h)


def flats_floor(w, side, rng, y, h):
    n = max(2, round(w.length / 4.2))
    spots = bays(w.length, n, 0.46)
    if side in (0, 2):
        holes = [(a, b, y + (0.06 if i % 2 == 0 else 0.95), y + 2.4) for i, (a, b) in enumerate(spots)]
        w.band("Plaster", y, y + h, holes)
        for i, (a, b, low, high) in enumerate(holes):
            window(w, "Plaster", a, b, low, high, rng, "Frame", 0.18, (3 if i % 2 == 0 else 2, 1), None if i % 2 == 0 else "Stone", side == 2)
            if i % 2 == 0:
                balcony(w, a - 0.55, b + 0.55, y, rng)
            elif side == 0:
                if rng.random() < 0.5:
                    cooler(w, (a + b) / 2, y + 0.18, rng)
                else:  # shutters folded back
                    for u in (a - 0.52, b + 0.04):
                        w.slab("Door", u, u + 0.48, low, high, 0.04)
                        for k in range(10):
                            w.slab("Door+", u + 0.05, u + 0.43, low + 0.08 + k * 0.135, low + 0.13 + k * 0.135, 0.015, 0.04, "lr")
    else:
        w.band("Plaster", y, y + h, [(a, b, y + 0.95, y + 2.3) for a, b in spots])
        for a, b in spots:
            window(w, "Plaster", a, b, y + 0.95, y + 2.3, rng, "Frame", 0.16, (2, 1), "Stone")
        drainpipe(w, w.length - 0.4, y, y + h)
    w.slab("Stone", 0, w.length, y - 0.05, y + 0.03, 0.05, 0, "lr")


building("Flats", 17, 13, 3.4, 3.0, 3, flats_ground, flats_floor,
         roof("Plaster", [(0, 0.02), (0.10, 0.14), (0.28, 0.18)], 0.85, "StoneDark"), 4, 3)


# ---------------------------------------------------------------- Concrete slab block

def slab_ground(w, side, rng, h):
    if side == 0:
        shops(w, "Slab", "Concrete", rng, h, 4, 0.7, "Trim", 0.25)
        for a, b in bays(w.length, 4, 1.0)[1:]:
            w.slab("Concrete", a - 0.24, a + 0.24, 0, h, 0.36, 0, "tb")
    else:
        side_ground(w, "Concrete", rng, h)


def slab_floor(w, side, rng, y, h):
    a, b, low, high = 0.5, w.length - 0.5, y + 1.0, y + 2.75
    w.band("Concrete", y, y + h, [(a, b, low, high)])
    w.reveal("Concrete", a, b, low, high, 0.45)
    n = max(4, round(w.length / 1.6))
    for i in range(n):
        p, q = a + (b - a) * i / n, a + (b - a) * (i + 1) / n
        w.quad("GlassLit" if rng.random() < 0.2 else "Glass", p, q, low, high, -0.45)
        if rng.random() < 0.4:
            w.quad("Blind", p + 0.05, q - 0.05, high - rng.uniform(0.4, 1.4), high, -0.435)
        w.slab("Trim", p - 0.03, p + 0.03, low, high, 0.06, -0.45, "tb")
    w.slab("Trim", a, b, low, low + 0.07, 0.08, -0.45, "lr")
    if side in (0, 2):  # fins of concrete against the sun
        for i in range(0, n + 1, 2):
            u = a + (b - a) * i / n
            w.slab("Concrete", u - 0.06, u + 0.06, low - 0.25, high + 0.2, 0.55, -0.1)
        w.slab("Concrete", 0, w.length, high + 0.2, high + 0.34, 0.60)
    w.slab("Concrete", 0, w.length, low - 0.25, low - 0.02, 0.24)
    for k in range(int(w.length / 2.2)):  # joints and the marks of the boards it was poured in
        w.slab("StoneDark+", k * 2.2 + 1.1, k * 2.2 + 1.12, y, low - 0.25, 0.003, 0, "lrtb")


building("Slab", 22, 14, 4.4, 3.5, 3, slab_ground, slab_floor,
         roof("Concrete", [(0, 0.05), (0.02, 0.30), (0.40, 0.30)], 0.8), 5, 4)


# ---------------------------------------------------------------- A narrow house squeezed in between

def narrow_ground(w, side, rng, h):
    if side == 0:
        shops(w, "Narrow", "TileGreen", rng, h, 1, 1.3, "Door", 1.0)
        w.quad("Door", 0.12, 0.62, 0.02, 2.2, 0.02)
    else:
        side_ground(w, "Plaster", rng, h)


def narrow_floor(w, side, rng, y, h):
    if side == 0:  # a bay that leans out over the street
        c, half, out = w.length / 2, 1.9, 0.75
        w.quad("Plaster", 0, c - half - 0.6, y, y + h)
        w.quad("Plaster", c + half + 0.6, w.length, y, y + h)
        for a, b in ((0.35, c - half - 0.9), (c + half + 0.9, w.length - 0.35)):
            w.slab("Stone", a, b, y + 0.2, y + h - 0.3, 0.05)
        pts = [(c - half - 0.6, 0), (c - half, out), (c + half, out), (c + half + 0.6, 0)]
        for (a, oa), (b, ob) in zip(pts, pts[1:]):
            def on(t, yy, k=0.0):
                return (a + (b - a) * t, yy, oa + (ob - oa) * t + k)
            low, high = y + 0.85, y + 2.65
            w.poly("Timber", [on(0, y), on(1, y), on(1, low), on(0, low)])
            w.poly("Timber", [on(0, high), on(1, high), on(1, y + h), on(0, y + h)])
            parts = 3 if oa == ob else 1
            for i in range(parts):
                p, q = i / parts, (i + 1) / parts
                w.poly("GlassLit" if rng.random() < 0.3 else "Glass", [on(p, low, -0.05), on(q, low, -0.05), on(q, high, -0.05), on(p, high, -0.05)])
                e = 0.03 if parts > 1 else 0.10
                for u0, u1 in ((p, p + e), (q - e, q)):
                    w.poly("Frame", [on(u0, low), on(u1, low), on(u1, high), on(u0, high)])
                for v0, v1 in ((low, low + 0.08), (high - 0.08, high), (low + 1.15, low + 1.20)):
                    w.poly("Frame", [on(p, v0), on(q, v0), on(q, v1), on(p, v1)])
        for yy in (y, y + h - 0.02):
            ring = [(u, yy, o) for u, o in pts]
            w.poly("Timber", ring[::-1] if yy == y else ring)
        w.slab("Frame", c - half - 0.1, c + half + 0.1, y + h - 0.16, y + h - 0.04, 0.10, out)
    elif side == 2:
        spots = bays(w.length, 2, 0.4)
        w.band("Plaster", y, y + h, [(a, b, y + 0.9, y + 2.4) for a, b in spots])
        for a, b in spots:
            window(w, "Plaster", a, b, y + 0.9, y + 2.4, rng, "Frame", 0.16, (2, 1), None, True)
    else:
        w.quad("Plaster", 0, w.length, y, y + h)
        drainpipe(w, 0.5, y, y + h)


building("Narrow", 8.5, 12, 4.2, 3.2, 3, narrow_ground, narrow_floor,
         roof("Plaster", [(0, 0.02), (0.12, 0.18), (0.30, 0.22), (0.48, 0.46), (0.60, 0.48)], 0.5, "Frame", kit_out=False), 7, 1)


# ---------------------------------------------------------------- One-storey shop

def shop_ground(w, side, rng, h):
    if side == 0:
        shops(w, "Shop", "Plaster", rng, h, 2, 0.9, "Door", 1.0)
    else:
        side_ground(w, "Plaster", rng, h, "TileGreen")


def shop_roof(kit, w, d, rng):
    roof("Plaster", [(0, 0.02), (0.08, 0.12), (0.22, 0.14)], 0.55, "StoneDark", kit_out=False)(kit, w, d, rng)
    s = Wall(kit, w, d, 0)
    c = w / 2  # a stepped front, with room for a name
    s.slab("Plaster", c - 3.4, c + 3.4, 0.7, 1.75, 0.25, -0.22)
    s.slab("Plaster", c - 2.2, c + 2.2, 1.75, 2.25, 0.25, -0.22)
    s.slab("StoneDark", c - 3.5, c + 3.5, 1.72, 1.80, 0.34, -0.27)
    s.slab("StoneDark", c - 2.3, c + 2.3, 2.25, 2.34, 0.34, -0.27)
    for x, z in ((3.2, -2.2), (-2.8, -1.0)):
        kit.box("White", (1.0, 0.8, 0.8), (x, 0.55, z), skip="y")
        kit.rod("Trim", (x, 0.95, z), (x, 1.0, z), 0.32, None, 10)
    kit.rod("Metal", (-4.5, 0.1, -3), (-4.5, 1.7, -3), 0.16, None, 8)
    kit.rod("Metal", (-4.5, 1.6, -3), (-4.5, 1.95, -2.8), 0.17, 0.19, 8)


building("Shop", 13, 11, 4.4, 3, 0, shop_ground, None, shop_roof, 6, 0)


# ---------------------------------------------------------------- Filling station: stands in place of a building

def station():
    kit = Kit("Station", [(16, 3.4, 7, 0, 1.7, -7.0), (0.5, 4.6, 0.5, -5, 2.3, 2), (0.5, 4.6, 0.5, 5, 2.3, 2), (1.0, 1.7, 2.6, -5, 0.85, 2), (1.0, 1.7, 2.6, 5, 0.85, 2)])
    rng = random.Random(9)
    kit.poly("Plaza", [(-13, 0.02, 9), (13, 0.02, 9), (13, 0.02, -11), (-13, 0.02, -11)])
    # The roof over the pumps.
    kit.box("White", (15.5, 0.75, 8.5), (0, 5.0, 2))
    kit.box("SignRed", (15.6, 0.32, 8.6), (0, 4.98, 2))
    for x in (-5, 0, 5):
        for z in (0, 4):
            kit.box("ShopLight", (1.1, 0.03, 0.5), (x, 4.61, z), skip="Y")
    for x in (-5, 5):
        kit.box("White", (0.42, 4.65, 0.42), (x, 2.3, 2), skip="yY")
        kit.box("Kerb", (1.5, 0.16, 5.4), (x, 0.09, 2), skip="y")
        for z in (0.6, 3.4):  # pumps
            kit.box("White", (0.62, 1.65, 0.95), (x, 1.0, z), skip="y")
            kit.box("SignRed", (0.66, 0.32, 0.99), (x, 1.72, z))
            for s in (-1, 1):
                kit.box("Trim", (0.02, 0.36, 0.6), (x + s * 0.32, 1.33, z))
                kit.box("Trim+", (0.09, 0.26, 0.10), (x + s * 0.36, 0.92, z + 0.28))
                pts = [(x + s * 0.40, 0.88, z + 0.28), (x + s * 0.55, 0.42, z + 0.15), (x + s * 0.52, 0.32, z - 0.15), (x + s * 0.36, 1.05, z - 0.34)]
                for a, b in zip(pts, pts[1:]):
                    kit.rod("Trim+", a, b, 0.018, None, 5, False)
    # The shop behind.
    h, w, d = 3.4, 16, 7
    inner = Kit("_station")
    for side in range(4):
        wall = Wall(inner, w, d, side)
        if side == 0:
            shops(wall, "Station", "White", rng, h + 0.6, 2, 0.8, "Trim", 0)
        else:
            side_ground(wall, "White", rng, h + 0.6)
    roof("White", [(0, 0.05), (0.02, 0.35), (0.45, 0.35)], 0.1, "SignRed", kit_out=False)(rk := Kit("_roof"), w, d, rng)
    for part, up in ((inner, 0), (rk, h + 0.6)):
        for material, faces in part.faces.items():
            kit.faces.setdefault(material, []).extend([[(np.array(co) + np.array([0, up, -7.0]), n) for co, n in f] for f in faces])
    del props["_station"], props["_roof"]
    FASCIA["Station"] = [(x, y, z - 7.0, a, b) for x, y, z, a, b in FASCIA["Station"]]
    # The price board by the road.
    for x in (10.2, 11.8):
        kit.rod("Metal", (x, 0, 7), (x, 5.4, 7), 0.08, None, 8)
    kit.box("SignRed", (2.3, 0.9, 0.28), (11, 5.7, 7))
    kit.box("White", (2.2, 2.2, 0.24), (11, 4.1, 7))
    for k in range(3):
        for s in (-1, 1):
            kit.box("Trim", (1.9, 0.52, 0.02), (11, 4.8 - k * 0.68, 7 + s * 0.13))
    # Bits and pieces: tires for sale, an ice chest, a bin.
    for k in range(4):
        kit.rod("RubberDark", (-9.6, 0.1 + k * 0.22, -3.0), (-9.6, 0.3 + k * 0.22, -3.0), 0.33, None, 14)
    kit.box("White", (1.6, 1.0, 0.7), (6.6, 0.52, -3.0), skip="y")
    kit.box("GoodsB", (1.4, 0.35, 0.02), (6.6, 0.6, -2.64))


station()


# ---------------------------------------------------------------- Houses

def gable_roof(kit, w, d, h, material, wall, rise_share=0.36, over=0.55, tiles=True):
    rise = d * rise_share
    e, r = d / 2 + over, w / 2 + over
    drop = over * rise / (d / 2)
    slope = math.hypot(e, rise + drop)
    for sgn in (1, -1):
        rows = 9 if tiles else 1
        for i in range(rows):  # courses that lap over each other
            t0, t1 = i / rows, (i + 1) / rows
            lift = 0.05 if tiles else 0
            z0, z1 = sgn * e * (1 - t0), sgn * e * (1 - t1)
            y0, y1 = h - drop + (rise + drop) * t0, h - drop + (rise + drop) * t1
            quad = [(-r, y0 + lift, z0), (r, y0 + lift, z0), (r, y1, z1), (-r, y1, z1)]
            kit.poly(material, quad if sgn > 0 else quad[::-1])
            if tiles:
                edge = [(-r, y0, z0), (r, y0, z0), (r, y0 + lift, z0), (-r, y0 + lift, z0)]
                kit.poly(material, edge if sgn > 0 else edge[::-1])
        under = [(-r, h - drop - 0.14, sgn * e), (r, h - drop - 0.14, sgn * e), (r, h + rise - 0.14, 0), (-r, h + rise - 0.14, 0)]
        kit.poly("Frame", under[::-1] if sgn > 0 else under)
        kit.box("Frame", (2 * r, 0.20, 0.05), (0, h - drop - 0.04, sgn * e))
        # A gutter with its pipe.
        kit.rod("Pipe", (-r, h - drop + 0.02, sgn * (e + 0.08)), (r, h - drop + 0.02, sgn * (e + 0.08)), 0.065, None, 7)
        kit.rod("Pipe+", (r - 0.7, h - drop, sgn * (e + 0.04)), (w / 2 - 0.12, h - drop - 0.45, sgn * (d / 2 + 0.07)), 0.045, None, 6)
        kit.rod("Pipe", (w / 2 - 0.12, h - drop - 0.45, sgn * (d / 2 + 0.07)), (w / 2 - 0.12, 0, sgn * (d / 2 + 0.07)), 0.045, None, 6)
    kit.rod(material, (-r, h + rise + 0.03, 0), (r, h + rise + 0.03, 0), 0.10, None, 6)
    for sgn in (1, -1):
        gable = [(sgn * w / 2, h, d / 2), (sgn * w / 2, h, -d / 2), (sgn * w / 2, h + rise, 0)]
        kit.poly(wall, gable if sgn > 0 else gable[::-1])
        kit.rod("Frame", (sgn * (w / 2 - 0.02), h + rise * 0.45, 0), (sgn * (w / 2 + 0.05), h + rise * 0.45, 0), 0.32, None, 14)
        kit.rod("Glass", (sgn * (w / 2 - 0.02), h + rise * 0.45, 0), (sgn * (w / 2 + 0.06), h + rise * 0.45, 0), 0.25, None, 14)
        for z in (1, -1):
            a, b = (sgn * r, h - drop, z * e), (sgn * r, h + rise, 0)
            pts = [a, b, (b[0], b[1] - 0.24, b[2]), (a[0], a[1] - 0.24, a[2])]
            kit.poly("Frame", pts if z * sgn > 0 else pts[::-1])
            kit.poly("Frame", pts[::-1] if z * sgn > 0 else pts)
    return rise, slope


def house(name, w, d, levels, wall, cover, seed, garage=True, porch=True):
    rng = random.Random(seed)
    fh, h = 2.9, 2.9 * levels
    kit = Kit(name, [(w, h + 1.5, d, 0, (h + 1.5) / 2, 0)])
    for side in range(4):
        s = Wall(kit, w, d, side)
        for level in range(levels):
            y = level * fh
            n = max(2, round(s.length / 3.4))
            holes = []
            for i, (a, b) in enumerate(bays(s.length, n, 0.42)):
                door = side == 0 and level == 0 and i == n // 2
                holes.append((a + 0.22, b - 0.22, y + 0.30, y + 2.35) if door else (a, b, y + 0.95, y + 2.2))
            s.band(wall, y, y + fh, holes)
            for i, (a, b, low, high) in enumerate(holes):
                if side == 0 and level == 0 and i == n // 2:
                    s.reveal(wall, a, b, low, high, 0.14)
                    s.quad("Door", a, b, low, high, -0.14)
                    for v0, v1 in ((0.15, 0.85), (1.0, 1.85)):
                        s.slab("Door+", a + 0.13, b - 0.13, low + v0, low + v1, 0.02, -0.14)
                    s.slab("Frame", a - 0.12, a, low, high + 0.12, 0.05)
                    s.slab("Frame", b, b + 0.12, low, high + 0.12, 0.05)
                    s.slab("Frame", a, b, high, high + 0.12, 0.05)
                    s.kit.rod("Metal+", s.at(b - 0.14, low + 0.95, -0.12), s.at(b - 0.14, low + 0.95, -0.05), 0.03, None, 8)
                    door_u = (a + b) / 2
                else:
                    window(s, wall, a, b, low, high, rng, "Frame", 0.13, (2, 2), "Frame")
                    for p, q, r0, r1 in ((a - 0.10, a, low, high), (b, b + 0.10, low, high), (a - 0.10, b + 0.10, high, high + 0.10)):
                        s.slab("Frame", p, q, r0, r1, 0.04)
        s.slab("StoneDark", 0, s.length, 0, 0.30, 0.06, 0, "b")
        if wall == "Timber":  # overlapping boards
            for k in range(int(h / 0.24)):
                s.slab("Timber+", 0, s.length, 0.32 + k * 0.24, 0.335 + k * 0.24, 0.015, 0, "lr") if not (0.7 < (0.32 + k * 0.24) % fh < 2.4) else None
        for u in (0, s.length - 0.12):
            s.slab("Frame" if wall != "Brick" else "BrickDark", u, u + 0.12, 0.3, h, 0.03, 0, "tb")
    rise, _ = gable_roof(kit, w, d, h, cover, wall)
    chimney = (w * 0.28, -d * 0.12)
    kit.box("Brick", (0.7, rise + 1.0, 0.7), (chimney[0], h + rise * 0.75, chimney[1]), skip="y")
    kit.box("BrickDark", (0.84, 0.14, 0.84), (chimney[0], h + rise * 0.75 + (rise + 1) / 2, chimney[1]))
    kit.rod("Terracotta", (chimney[0], h + rise * 1.25 + 0.5, chimney[1]), (chimney[0], h + rise * 1.25 + 0.95, chimney[1]), 0.13, 0.11, 9)
    x = door_u - w / 2
    if porch:
        kit.box("Wood", (3.4, 0.14, 1.9), (x, 0.24, d / 2 + 0.95))
        for k in range(2):
            kit.box("Wood", (1.4, 0.10, 0.32), (x, 0.05 + k * 0.1, d / 2 + 2.22 - k * 0.28))
        for px in (x - 1.6, x + 1.6):
            kit.box("Frame", (0.12, 2.35, 0.12), (px, 1.48, d / 2 + 1.8))
            for k in range(9):
                if abs(px + (k + 1) * 0.0) >= 0:
                    kit.box("Frame+", (0.03, 0.75, 0.03), (px, 0.72, d / 2 + 0.15 + k * 0.19))
            kit.box("Frame", (0.06, 0.06, 1.8), (px, 1.12, d / 2 + 0.95))
        a = [(x - 1.95, 2.62, d / 2 + 2.15), (x + 1.95, 2.62, d / 2 + 2.15), (x + 1.95, 3.0, d / 2), (x - 1.95, 3.0, d / 2)]
        kit.poly(cover, a)
        kit.poly("Frame", [(p, q - 0.06, r) for p, q, r in a][::-1])
        kit.box("Frame", (3.9, 0.16, 0.06), (x, 2.58, d / 2 + 2.14))
        kit.box("Lamp", (0.14, 0.05, 0.14), (x, 2.56, d / 2 + 0.9))
    else:
        kit.box("Stone", (1.6, 0.28, 1.0), (x, 0.14, d / 2 + 0.5), skip="yz")
        kit.box("Frame", (1.9, 0.12, 0.9), (x, 2.6, d / 2 + 0.45))
    if garage:
        gx, gd = -w / 2 - 2.0, d * 0.75
        kit.box(wall, (4.0, 2.75, gd), (gx, 1.375, 0), skip="yX")
        kit.box("StoneDark", (4.3, 0.16, gd + 0.4), (gx, 2.82, 0))
        kit.box("Trim", (3.1, 2.25, 0.04), (gx, 1.12, gd / 2 + 0.0), skip="z")
        for i in range(4):
            kit.box("Frame", (2.95, 0.50, 0.06), (gx, 0.30 + i * 0.54, gd / 2 + 0.02), skip="z")
            for k in range(4):
                kit.box("Frame+", (0.60, 0.32, 0.03), (gx - 1.08 + k * 0.72, 0.30 + i * 0.54, gd / 2 + 0.06), skip="z")
        kit.colliders.append((4.0, 2.75, gd, gx, 1.375, 0))
    # Beds under the windows.
    for bx in (-w * 0.33, w * 0.36):
        if abs(bx - x) > 2.4:
            kit.box("Bark", (2.2, 0.12, 0.7), (bx, 0.05, d / 2 + 0.45), skip="y")
            for k in range(4):
                leafy(kit, (bx - 0.8 + k * 0.53, 0.32, d / 2 + 0.45), 0.36, rng, 34, "Leaves" if k % 2 else "LeavesLight")
                for _ in range(3):
                    p = (bx - 0.8 + k * 0.53 + rng.uniform(-0.25, 0.25), 0.6 + rng.uniform(-0.1, 0.1), d / 2 + 0.45 + rng.uniform(-0.2, 0.25))
                    kit.blob("Flower+", p, 0.05, rng.randrange(999), 0.2, 1, 1)


house("HouseA", 11, 8, 1, "Plaster", "RoofTile", 11)
house("HouseB", 9.5, 8.5, 2, "Brick", "RoofSlate", 12, porch=False)
house("HouseC", 13, 7.5, 1, "Timber", "RoofSlate", 13, garage=False)


def barn():
    w, d, h = 9.5, 14, 4.4
    kit = Kit("Barn", [(w, h + 2, d, 0, (h + 2) / 2, 0)])
    rise = 3.0
    for side in range(4):
        s = Wall(kit, w, d, side)
        n = int(s.length / 0.32)
        for i in range(n):  # upright boards, a gap here and there
            a, b = s.length * i / n, s.length * (i + 1) / n
            mid = (a + b) / 2
            top = h + (rise * (1 - abs(mid - s.length / 2) / (s.length / 2)) if side in (0, 2) else 0)
            s.slab("BarnRed", a + 0.012, b - 0.012, 0.12, top, 0.05 + 0.012 * (i % 2), 0, "tb")
        s.quad("Trim", 0, s.length, 0.1, h, 0)
        if side in (0, 2):
            s.poly("Trim", [(0, h, 0), (s.length, h, 0), (s.length / 2, h + rise, 0)])
            c = s.length / 2
            for sgn in (-1, 1):  # doors with a cross on them
                a, b = sorted((c, c + sgn * 1.8))
                s.slab("BarnRed", a + 0.03, b - 0.03, 0.15, 3.2, 0.08, 0.05)
                for p, q in ((0.15, 0.33), (3.02, 3.2), (1.6, 1.76)):
                    s.slab("Frame", a + 0.03, b - 0.03, p, q, 0.03, 0.13)
                for p, q in ((a + 0.03, a + 0.18), (b - 0.18, b - 0.03)):
                    s.slab("Frame", p, q, 0.15, 3.2, 0.03, 0.13)
                s.poly("Frame", [(a + 0.18, 0.33, 0.15), (a + 0.36, 0.33, 0.15), (b - 0.18, 1.6, 0.15), (b - 0.36, 1.6, 0.15)])
            s.slab("Frame", c - 0.7, c + 0.7, h + 0.1, h + 1.3, 0.04, 0.05)
            s.quad("Trim", c - 0.58, c + 0.58, h + 0.2, h + 1.2, 0.10)
    e = w / 2 + 0.4
    drop = 0.4 * rise / (w / 2)
    for sgn in (1, -1):
        n = 40
        for i in range(n):  # corrugated iron
            z0, z1 = -d / 2 - 0.4 + (d + 0.8) * i / n, -d / 2 - 0.4 + (d + 0.8) * (i + 1) / n
            a, b = 0.03 * (i % 2), 0.03 * ((i + 1) % 2)
            quad = [(sgn * e, h - drop + a + 0.05, z0), (sgn * e, h - drop + b + 0.05, z1), (0, h + rise + b + 0.05, z1), (0, h + rise + a + 0.05, z0)]
            kit.poly("RoofIron", quad[::-1] if sgn > 0 else quad)
            kit.poly("RoofIron", quad if sgn > 0 else quad[::-1]) if i in (0, n - 1) else None
    kit.rod("RoofIron", (0, h + rise + 0.08, -d / 2 - 0.4), (0, h + rise + 0.08, d / 2 + 0.4), 0.12, None, 7)


barn()


def water_tower():
    kit = Kit("WaterTower", [(3.2, 6, 3.2, 0, 3, 0)])
    for sx in (-1, 1):
        for sz in (-1, 1):
            kit.rod("Metal", (sx * 1.7, 0, sz * 1.7), (sx * 1.15, 8.2, sz * 1.15), 0.09, None, 7)
    for y0, y1 in ((0.3, 2.9), (2.9, 5.5), (5.5, 8.1)):
        a, b = 1.7 - 0.55 * y0 / 8.2, 1.7 - 0.55 * y1 / 8.2
        for k in range(4):
            c, s = math.cos(k * math.pi / 2), math.sin(k * math.pi / 2)
            t = lambda x, z, y: (x * c + z * s, y, -x * s + z * c)
            kit.rod("Metal", t(-a, a, y0), t(b, b, y1), 0.03, None, 5, False)
            kit.rod("Metal", t(a, a, y0), t(-b, b, y1), 0.03, None, 5, False)
            kit.rod("Metal", t(-b, b, y1), t(b, b, y1), 0.045, None, 5, False)
    kit.rod("White", (0, 8.3, 0), (0, 11.4, 0), 2.0, None, 22)
    kit.rod("White", (0, 11.4, 0), (0, 12.6, 0), 2.1, 0.15, 22)
    kit.rod("SignRed", (0, 9.6, 0), (0, 10.0, 0), 2.03, None, 22)
    kit.rod("Metal", (0, 0, 0), (0, 8.3, 0), 0.16, None, 8)
    for k in range(27):
        kit.box("Metal+", (0.36, 0.025, 0.03), (0, 0.4 + k * 0.4, 2.12))
    for x in (-0.18, 0.18):
        kit.rod("Metal", (x, 0.2, 2.12), (x, 11.2, 2.12), 0.02, None, 5)


water_tower()


def write_styles(path, places):
    with open(path, "w") as f:
        f.write("--!strict\n-- Written by tools/props.py. The size of each building in metres, and where on its front there is room for names:\n-- x, y, z, width and height, from its middle.\nreturn {\n")
        for name, (w, d, g, m, most) in STYLES.items():
            f.write(f"\t{name} = {{ width = {w:g}, depth = {d:g}, ground = {g:g}, middle = {m:g}, most = {most}, names = {{ ")
            f.write(", ".join("{ " + ", ".join(f"{v:.3g}" for v in spot) + " }" for spot in FASCIA.get(name, [])) + " } },\n")
        spots = ", ".join("{ " + ", ".join(f"{v:.3g}" for v in spot) + " }" for spot in FASCIA["Station"])
        f.write(f"\tStation = {{ width = 27, depth = 21, ground = 4, middle = 0, most = 0, names = {{ {spots} }} }},\n")
        for name, (w, d) in places.items():
            spots = ", ".join("{ " + ", ".join(f"{v:.3g}" for v in spot) + " }" for spot in FASCIA.get(name, []))
            f.write(f"\t{name} = {{ width = {w:g}, depth = {d:g}, ground = 0, middle = 0, most = 0, names = {{ {spots} }} }},\n")
        f.write("} :: { [string]: { width: number, depth: number, ground: number, middle: number, most: number, names: { { number } } } }\n")
