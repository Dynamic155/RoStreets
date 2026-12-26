"""Draws the coupe's wraps and writes them to src/shared/Wraps.

Run from the repo root:  python3 tools/livery.py [preview_folder]
Needs: pip install numpy shapely pillow

The picture has the same layout as Shared/Damage/Paintwork: the car seen from the left, the right, above, the front
and the back. For every pixel it stores how much of the paint shows through and which colour covers it, so the paint
itself can still be any colour. The covering colours are three inks, so a wrap can be printed in any colours too. Shapes are in metres in the car's frame: x right, y up, z forward.
"""
import base64
import math
import random
import sys

import numpy as np
from PIL import Image, ImageDraw
from shapely.affinity import rotate, scale, translate
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union

SIZE = 1024
# The same bounds as in src/client/CarBody.luau, here with z forward.
LOW, HIGH = (-1.04, 0.10, -2.21), (1.04, 1.30, 2.40)
DARK, PINK, LIGHT = (255, 0, 0), (0, 255, 0), (0, 0, 255)  # the first ink, the second, and a lighter second
A, B, C = DARK, PINK, LIGHT
SKIN = (0, 0, 0)  # what is none of the inks; only wraps that name a colour for it use it
SMOOTH = 4


def petal(length):
    """One petal pointing up, notched at the tip."""
    n = 14
    side = [(0.36 * length * math.sin(math.pi * (t / n) ** 0.85), length * t / n) for t in range(n)]
    tip = [(0.16 * length, length * 0.985), (0, length * 0.80)]
    right = side + tip
    return Polygon(right + [(-x, y) for x, y in reversed(right)]).buffer(0)


def blossom(radius, turn=0.0):
    petals = [rotate(translate(petal(radius * 0.93), 0, radius * 0.07), 72 * k + math.degrees(turn), origin=(0, 0)) for k in range(5)]
    return unary_union([p.buffer(-radius * 0.018) for p in petals])


def katakana(width, height):
    """The word "dorifuto" (drift) in four slanted, heavy letters, side by side."""
    t = height * 0.17

    def stroke(*points):
        return LineString(points).buffer(t / 2, cap_style=2, join_style=2)

    w, h = width, height
    letters = [
        [stroke((0.28 * w, 0), (0.28 * w, h)), stroke((0.28 * w, 0.62 * h), (0.86 * w, 0.36 * h)),
         stroke((0.58 * w, 0.98 * h), (0.70 * w, 0.76 * h)), stroke((0.84 * w, 1.04 * h), (0.96 * w, 0.82 * h))],
        [stroke((0.20 * w, 0.40 * h), (0.20 * w, h)), stroke((0.78 * w, h), (0.78 * w, 0.42 * h), (0.62 * w, 0.14 * h), (0.36 * w, 0.0))],
        [stroke((0.04 * w, 0.90 * h), (0.86 * w, 0.90 * h), (0.74 * w, 0.48 * h), (0.50 * w, 0.16 * h), (0.20 * w, 0.0))],
        [stroke((0.32 * w, 0), (0.32 * w, h)), stroke((0.32 * w, 0.62 * h), (0.90 * w, 0.34 * h))],
    ]
    out = []
    for i, strokes in enumerate(letters):
        shape = translate(unary_union(strokes), i * (w * 1.16), 0)
        # Lean, as if in a hurry.
        out.append(Polygon([(x + y * 0.22, y) for x, y in shape.exterior.coords]) if shape.geom_type == "Polygon"
                   else unary_union([Polygon([(x + y * 0.22, y) for x, y in g.exterior.coords]) for g in shape.geoms]))
    return out


def blade(z0, y0, z1, y1, thick, bow=0.0):
    """A slash that is thickest a third of the way along and runs out to points."""
    n = 24
    dz, dy = z1 - z0, y1 - y0
    length = math.hypot(dz, dy)
    nz, ny = -dy / length, dz / length
    upper, lower = [], []
    for i in range(n + 1):
        t = i / n
        body = (t ** 0.55) * ((1 - t) ** 0.9) * 1.75
        b = bow * math.sin(math.pi * t)
        z, y = z0 + dz * t + nz * b, y0 + dy * t + ny * b
        upper.append((z + nz * thick / 2 * body, y + ny * thick / 2 * body))
        lower.append((z - nz * thick / 2 * body, y - ny * thick / 2 * body))
    return Polygon(upper + lower[::-1]).buffer(0)


def branch(points, thick, thin):
    """A twig that gets thinner towards its last point."""
    line, n = LineString(points), 40
    dots = [line.interpolate(i / n, normalized=True) for i in range(n + 1)]
    return unary_union([LineString([dots[i], dots[i + 1]]).buffer((thick + (thin - thick) * i / n) / 2) for i in range(n)])


def sprig(art, flowers, petals, rng):
    """Blossoms with a heart, and loose petals around them. Everything lies straight on the paint of the car."""
    for x, y, r, turn in flowers:
        flower = translate(blossom(r, turn), x, y)
        art.append((PINK, flower.buffer(r * 0.07)))
        art.append((LIGHT, flower))
        art.append((PINK, translate(blossom(r * 0.38, turn + 0.63), x, y)))
        art.append((DARK, Point(x, y).buffer(r * 0.07)))
    for x, y in petals:
        art.append((rng.choice([LIGHT, PINK, PINK]), translate(rotate(petal(rng.uniform(0.035, 0.065)), rng.uniform(0, 360), origin=(0, 0)), x, y)))


def side_art():
    """Seen from the side as (z, y): colours in the order they are painted."""
    rng = random.Random(11)
    art = []
    # Pink sweeps from the back of the car down to the front wheel.
    art.append((PINK, blade(-2.14, 0.70, 0.95, 0.20, 0.25, 0.035)))
    art.append((LIGHT, blade(-2.10, 0.655, 0.78, 0.26, 0.085, 0.035)))
    art.append((LIGHT, blade(-1.10, 0.47, 1.10, 0.33, 0.045, 0.02)))
    art.append((PINK, blade(-0.72, 0.30, 0.90, 0.20, 0.050, 0.01)))
    # The branch over them.
    art.append((DARK, branch([(-2.16, 0.79), (-1.75, 0.815), (-1.20, 0.800), (-0.85, 0.700), (-0.45, 0.640), (0.05, 0.560), (0.55, 0.520)], 0.034, 0.008)))
    art.append((DARK, branch([(-0.85, 0.700), (-0.66, 0.560), (-0.40, 0.470), (-0.10, 0.430)], 0.020, 0.006)))
    art.append((DARK, branch([(-0.45, 0.640), (-0.20, 0.700), (0.02, 0.725)], 0.014, 0.005)))
    art.append((DARK, branch([(0.05, 0.560), (0.28, 0.440), (0.48, 0.400)], 0.012, 0.005)))
    flowers = [(-0.70, 0.545, 0.150, 0.3), (-0.98, 0.770, 0.100, 0.9), (-1.72, 0.735, 0.105, 0.1), (-0.40, 0.690, 0.085, 1.0), (-0.12, 0.450, 0.105, 0.5), (0.05, 0.730, 0.060, 0.2),
               (0.18, 0.555, 0.080, 0.8), (0.50, 0.395, 0.065, 0.2), (0.58, 0.525, 0.050, 0.6), (-1.98, 0.640, 0.065, 0.7), (-0.42, 0.360, 0.060, 1.1)]
    petals = [(-1.5 + 3.4 * t + 0.0, 0.62 - 0.12 * t + rng.uniform(-0.20, 0.20)) for t in (rng.random() for _ in range(26))] + [(1.95, 0.52), (2.06, 0.44), (1.30, 0.80)]
    sprig(art, flowers, petals, rng)
    return art


def top_art():
    """Seen from above as (z, x)."""
    rng = random.Random(4)
    art = [(PINK, blade(0.84, 0.58, 2.06, -0.22, 0.16, 0.05)), (LIGHT, blade(0.92, 0.47, 1.96, -0.20, 0.055, 0.04))]
    art.append((DARK, branch([(0.83, 0.62), (1.10, 0.42), (1.38, 0.30), (1.66, 0.06), (1.92, -0.06)], 0.030, 0.008)))
    art.append((DARK, branch([(1.10, 0.42), (1.18, 0.20), (1.32, 0.06)], 0.016, 0.005)))
    art.append((DARK, branch([(-2.04, -0.60), (-1.82, -0.40), (-1.62, -0.10), (-1.52, 0.12)], 0.026, 0.007)))
    flowers = [(1.12, 0.42, 0.125, 0.3), (1.40, 0.27, 0.095, 0.9), (1.33, 0.05, 0.070, 0.2), (1.68, 0.05, 0.080, 0.6), (0.95, 0.24, 0.055, 0.4), (1.93, -0.08, 0.055, 1.0),
               (-1.84, -0.42, 0.110, 0.5), (-1.64, -0.13, 0.080, 0.1), (-1.90, -0.12, 0.050, 0.8)]
    petals = [(rng.uniform(0.95, 2.0), rng.uniform(-0.55, 0.45)) for _ in range(15)] + [(rng.uniform(-0.80, 0.0), rng.uniform(-0.45, 0.45)) for _ in range(7)] + [(rng.uniform(-2.0, -1.45), rng.uniform(-0.3, 0.6)) for _ in range(7)]
    sprig(art, flowers, petals, rng)
    return art


def end_art(is_front):
    """Seen from the front or the back as (x, y)."""
    rng = random.Random(8)
    art = []
    height = 0.52 if is_front else 0.46
    sprig(art, [(-0.62, height, 0.060, 0.4), (0.66, height - 0.10, 0.075, 0.9)], [(side * rng.uniform(0.35, 0.8), rng.uniform(0.28, 0.60)) for side in (-1, 1) for _ in range(5)], rng)
    return art


def layout():
    """The areas of the picture, as Paintwork.new works them out."""
    z, x, y = HIGH[2] - LOW[2], HIGH[0] - LOW[0], HIGH[1] - LOW[1]
    s = min(SIZE / z, SIZE / (y * 3 + x), SIZE / (x * 2)) * 0.985
    long, wide, tall = int(z * s), int(x * s), int(y * s)
    return s, [(1, 1, long, tall), (1, tall + 3, long, tall), (1, tall * 2 + 5, long, wide), (1, tall * 2 + wide + 7, wide, tall), (wide + 3, tall * 2 + wide + 7, wide, tall)]


def rect(z0, y0, z1, y1):
    return Polygon([(z0, y0), (z1, y0), (z1, y1), (z0, y1)])


def twin_stripes():
    top = []
    for side in (-1, 1):
        top += [(A, rect(-2.3, side * 0.055, 2.45, side * 0.255)), (B, rect(-2.3, side * 0.275, 2.45, side * 0.292))]
    end = [(ink, Polygon([(y, -1) for y in ()] or [(q, p) for p, q in shape.exterior.coords])) for ink, shape in top]
    end = [(ink, Polygon([(min(x for x, _ in shape.exterior.coords), 0), (max(x for x, _ in shape.exterior.coords), 0), (max(x for x, _ in shape.exterior.coords), 1.4), (min(x for x, _ in shape.exterior.coords), 1.4)])) for ink, shape in end]
    side = [(A, rect(-2.3, 0.270, 2.45, 0.335)), (B, rect(-2.3, 0.350, 2.45, 0.361))]
    return side, top, end, end


def two_tone():
    # The lower half in the first ink, with a pinstripe along the join.
    line = [(-2.4, 0.560), (-1.2, 0.545), (0.4, 0.505), (1.5, 0.470), (2.5, 0.455)]
    low = Polygon(line + [(2.5, 0), (-2.4, 0)])
    pin = LineString([(z, y + 0.016) for z, y in line]).buffer(0.005, cap_style=2)
    side = [(A, low), (B, pin)]
    front = [(A, rect(-1.2, 0, 1.2, 0.455)), (B, rect(-1.2, 0.466, 1.2, 0.476))]
    back = [(A, rect(-1.2, 0, 1.2, 0.560)), (B, rect(-1.2, 0.571, 1.2, 0.581))]
    return side, [], front, back


def street_slash():
    def shard(z, y, length, height, lean, cut=0.35):
        return Polygon([(z, y), (z + length, y + height * cut), (z + length * 0.72 + lean, y + height), (z + lean * 1.2, y + height * 0.80)])
    side = [
        (A, Polygon([(-2.4, 0.0), (-2.4, 0.95), (-1.30, 0.95), (-0.62, 0.10), (-0.70, 0.0)])),
        (B, Polygon([(-1.24, 0.95), (-1.06, 0.95), (-0.36, 0.08), (-0.56, 0.08)])),
        (A, Polygon([(-0.98, 0.95), (-0.92, 0.95), (-0.22, 0.08), (-0.29, 0.08)])),
        (B, shard(-2.25, 0.60, 0.85, 0.20, 0.10)), (C, shard(-2.05, 0.30, 0.62, 0.10, 0.06)),
        (A, Polygon([(0.05, 0.20), (1.02, 0.335), (0.10, 0.262)])), (B, Polygon([(0.30, 0.375), (1.05, 0.400), (0.20, 0.420)])),
    ]
    top = [(A, Polygon([(-2.4, -1.1), (-2.4, 1.1), (-1.30, 1.1), (-1.30, -1.1)])), (B, Polygon([(-1.26, -1.1), (-1.26, 1.1), (-1.17, 1.1), (-1.17, -1.1)]))]
    for s_ in (-1, 1):
        top += [(A, Polygon([(2.45, s_ * 0.10), (0.95, s_ * 0.46), (2.45, s_ * 0.36)])), (B, Polygon([(2.45, s_ * 0.42), (1.10, s_ * 0.52), (2.45, s_ * 0.50)]))]
    front = [(A, Polygon([(s_ * 0.10, 0.95), (s_ * 0.36, 0.95), (s_ * 0.36, 0.45), (s_ * 0.22, 0.45)])) for s_ in (-1, 1)]
    return side, top, front, [(A, rect(-1.2, 0, 1.2, 1.5))]


def checkers():
    def field(z_from, z_to, y_from, y_to, size, ink):
        # Squares that shrink towards the front.
        out, col = [], 0
        z = z_from
        while z < z_to:
            t = (z - z_from) / (z_to - z_from)
            rows = int((y_to - y_from) / size) + 2
            keep_ = 1 - t ** 1.2
            for row in range(rows):
                if (row + col) % 2 == 0:
                    half = size / 2 * keep_
                    cz, cy = z + size / 2, y_from + (row + 0.5) * size
                    out.append((ink, rect(cz - half, cy - half, cz + half, cy + half)))
            z += size
            col += 1
        return out
    side = field(-2.4, 0.9, 0.06, 0.95, 0.118, A) + [(B, rect(-2.3, 0.150, 2.45, 0.178))]
    top = field(-2.4, -0.2, -0.944, 0.944, 0.118, A)
    back = [(A, rect(-1.18 + c * 0.118, 0.06 + r_ * 0.118, -1.18 + (c + 1) * 0.118, 0.06 + (r_ + 1) * 0.118)) for c in range(20) for r_ in range(9) if (r_ + c) % 2 == 0]
    return side, top, [(B, rect(-1.2, 0.150, 1.2, 0.178))], back


def camo():
    rng = random.Random(5)

    def blobs(w0, w1, h0, h1):
        out = []
        for ink, count, big in ((A, 22, 0.20), (B, 20, 0.16), (C, 15, 0.10)):
            shapes = []
            for _ in range(count):
                z, y = rng.uniform(w0, w1), rng.uniform(h0, h1)
                turn, n = rng.uniform(0, 6.3), 11
                shapes.append(Polygon([(z + math.cos(turn + 2 * math.pi * k / n) * big * rng.uniform(0.55, 1.25) * 1.7, y + math.sin(turn + 2 * math.pi * k / n) * big * rng.uniform(0.45, 1.0) * 0.8) for k in range(n)]).buffer(0))
            out.append((ink, unary_union(shapes).buffer(0.035).buffer(-0.06).buffer(0.03)))
        return out
    return blobs(-2.3, 2.4, 0.1, 1.2), blobs(-2.3, 2.4, -1, 1), blobs(-1, 1, 0.1, 1), blobs(-1, 1, 0.1, 1)


def project_car():
    # Panels from three different donors, and filler that has not seen paint yet.
    door = Polygon([(0.70, 0.92), (0.705, 0.40), (0.655, 0.265), (-0.50, 0.265), (-0.60, 0.42), (-0.62, 0.92)])
    rng = random.Random(3)
    side = [(A, door)]
    for z, y, size in ((-1.62, 0.72, 0.15), (-0.95, 0.42, 0.11), (1.20, 0.78, 0.09)):
        side.append((B, Polygon([(z + math.cos(k * 0.5236) * size * rng.uniform(0.7, 1.35) * 1.25, y + math.sin(k * 0.5236) * size * rng.uniform(0.6, 1.1)) for k in range(12)]).buffer(0.012)))
    hood = Polygon([(0.80, -0.70), (0.86, -0.672), (1.52, -0.668), (1.66, -0.415), (2.085, -0.40), (2.085, 0.40), (1.66, 0.415), (1.52, 0.668), (0.86, 0.672), (0.80, 0.70)]).buffer(0.004)
    lid = Polygon([(1.70, 0.45), (1.70, 0.735), (1.965, 0.735), (2.01, 0.45)])
    return side, [(B, hood), (A, lid)], [], []


def royal():
    """Rows of fans that thin out towards the front, between two fine lines."""
    def arc(x, y, r, thick, start=6, end=174):
        points = [(x + r * math.cos(math.radians(a)), y + r * math.sin(math.radians(a))) for a in np.linspace(start, end, 22)]
        return LineString(points).buffer(thick / 2, cap_style=2)

    def fans(rows, ink_at):
        out = []
        for x, y, r in rows:
            t = ink_at(x)
            if t <= 0.05:
                continue
            out += [(B, arc(x, y, r * share, 0.0085 * (0.45 + 0.55 * t))) for share in (0.96, 0.70, 0.44)[: 1 + round(2 * t)]]
        return out

    side_rows = [(-2.10 + 0.24 * k + 0.12 * (row % 2), 0.245 + 0.108 * row, 0.120) for row in range(4) for k in range(15)]
    side = fans(side_rows, lambda z: min(1.0, (0.95 - z) / 1.9))
    line = [(-2.2, 0.735), (-1.2, 0.715), (0.2, 0.665), (1.4, 0.615), (2.4, 0.570)]
    side += [(B, LineString(line).buffer(0.0085, cap_style=2)), (A, LineString([(z, y + 0.022) for z, y in line]).buffer(0.0045, cap_style=2))]
    # On the hood one tall fan, open to the front.
    top = [(B, LineString([(0.86 + r * math.cos(a), r * 0.72 * math.sin(a)) for a in np.linspace(-1.35, 1.35, 40)]).buffer(0.006 + 0.004 * (k % 2), cap_style=2)) for k, r in enumerate((0.20, 0.27, 0.46, 0.53, 0.76, 0.83, 1.08))]
    top += [(A, LineString([(0.88 + 0.22 * math.cos(a), 0.16 * math.sin(a)), (0.88 + 1.02 * math.cos(a), 0.735 * math.sin(a))]).buffer(0.004, cap_style=2)) for a in np.linspace(-1.05, 1.05, 9)]
    top += [(B, rect(-2.1, side_ * 0.60 - 0.007, -1.40, side_ * 0.60 + 0.007)) for side_ in (-1, 1)]
    back = [(B, rect(-1.2, 0.728, 1.2, 0.744))]
    return side, top, [], back


def kaze():
    """An itasha: a girl in goggles on the doors and the hood, her hair blowing along the car. The words on the right
    side of the car are turned round, because the picture is."""
    import anime
    from lettering import whole, words
    rng = random.Random(21)

    def spark(z, y, r):
        return Polygon([(z + r * f * math.cos(k * math.pi / 4), y + r * f * 1.25 * math.sin(k * math.pi / 4)) for k in range(8) for f in [1 if k % 2 == 0 else 0.24]])

    def side(way):
        art = []
        # Air: broad sweeps under her, thin lines ahead of her.
        art.append((C, blade(1.16, 0.25, -2.14, 0.47, 0.34, -0.02)))
        art.append((B, blade(1.12, 0.215, -2.10, 0.36, 0.16, -0.02)))
        for z0, z1, y, thick in ((0.75, 2.25, 0.640, 0.020), (0.62, 1.95, 0.740, 0.014), (0.80, 2.32, 0.560, 0.010), (0.70, 1.50, 0.800, 0.009)):
            art.append((B, blade(z0, y + 0.02, z1, y - 0.05, thick)))
        s = 0.375
        frame = Polygon([(-2.3, 0.245), (0.70, 0.245), (0.70, 0.900), (-2.3, 0.900)])
        for ink, g in anime.heroine(1.42):
            art.append((ink, Polygon()) if g.is_empty else (ink, translate(scale(g, -s, s, origin=(0, 0)), 0.20, 0.405).intersection(frame)))
        # Her name, low behind the door.
        for ink, grow in ((A, 0.012), (SKIN, 0.0)):
            for letter in words("KAZE", 0.088, "dela", 1.15, 0.03, 0.22):
                for p in whole(letter.buffer(grow, join_style=2) if grow else letter):
                    art.append((ink, translate(scale(p, -way, 1, origin=(0, 0)), -0.545, 0.305)))
        for z, y, r in ((0.80, 0.86, 0.045), (1.04, 0.69, 0.030), (0.62, 0.62, 0.026), (-1.98, 0.62, 0.050), (-2.08, 0.74, 0.026), (1.98, 0.50, 0.032), (-0.70, 0.44, 0.022)):
            art += [(A, spark(z, y, r * 1.45)), (SKIN, spark(z, y, r))]
        return art

    top = []
    s, hood = 0.76, Polygon([(0.84, -0.80), (2.12, -0.80), (2.12, 0.80), (0.84, 0.80)])
    for z0, x0, z1, x1, t in ((0.86, 0.70, 2.10, 0.30, 0.10), (0.86, -0.70, 2.10, -0.36, 0.10), (0.86, 0.50, 1.7, 0.40, 0.04)):
        top.append((B, blade(z0, x0, z1, x1, t)))
    for ink, g in anime.heroine(1.0):
        if not g.is_empty:
            # Seen by whoever stands in front of the car.
            points = lambda p: Polygon([(1.995 - y * s, -(x - 0.05) * s) for x, y in p.exterior.coords]).buffer(0)
            top.append((ink, unary_union([points(p) for p in getattr(g, "geoms", [g])]).intersection(hood)))
    for z, x, r in ((-1.72, 0.42, 0.075), (-1.86, 0.28, 0.040), (-1.60, 0.24, 0.028), (0.98, 0.62, 0.05)):
        top += [(A, spark(z, x, r * 1.35)), (B, spark(z, x, r))]
    for ink, grow in ((A, 0.010), (B, 0.0)):
        for letter in words("カゼ", 0.20, "dela", 1.0, 0.03, 0.12):
            for p in whole(letter.buffer(grow, join_style=2) if grow else letter):
                # On the boot, for whoever follows.
                top.append((ink, Polygon([(-1.70 + y, x - 0.20) for x, y in p.exterior.coords])))
    front = [(B, spark(-0.62, 0.40, 0.05)), (B, spark(0.68, 0.46, 0.035))]
    back = [(B, spark(0.70, 0.40, 0.045)), (B, spark(-0.60, 0.34, 0.03))]
    return side(1), top, front, back, side(-1)


WRAPS = {
    "Kaze": kaze,
    "Royal": royal,
    "Stripes": twin_stripes, "TwoTone": two_tone, "Slash": street_slash, "Checkers": checkers, "Camo": camo, "Project": project_car,
    "Sakura": lambda: (side_art(), top_art(), end_art(True), end_art(False)),
}
# What each is printed in to begin with. The same as in src/shared/Garage/Catalog.luau.
SKINS = {"Kaze": (255, 226, 208)}
INKS = {
    "Kaze": ((28, 26, 32), (226, 74, 128)),
    "Royal": ((28, 28, 30), (204, 160, 72)),
    "Stripes": ((28, 28, 30), (196, 44, 36)), "TwoTone": ((28, 28, 30), (214, 206, 188)), "Slash": ((28, 28, 30), (214, 62, 40)), "Checkers": ((28, 28, 30), (214, 62, 40)),
    "Camo": ((58, 62, 48), (104, 98, 72)), "Project": ((52, 88, 120), (128, 126, 122)), "Sakura": ((30, 28, 34), (226, 132, 176)),
}


def draw(name):
    """The covering inks with their opacity, SIZE x SIZE x 4."""
    s, views = layout()
    k = SMOOTH
    out = np.zeros((SIZE, SIZE, 4), np.float32)
    # In the picture the nose is on the left of the side views and of the top view.
    to_pixel = [
        lambda z, y: ((HIGH[2] - z) * s, (HIGH[1] - y) * s),
        lambda z, y: ((HIGH[2] - z) * s, (HIGH[1] - y) * s),
        lambda z, x: ((HIGH[2] - z) * s, (x - LOW[0]) * s),
        lambda x, y: ((x - LOW[0]) * s, (HIGH[1] - y) * s),
        lambda x, y: ((x - LOW[0]) * s, (HIGH[1] - y) * s),
    ]
    for (u, v, w, h), place, art in zip(views, to_pixel, (lambda q: (q[0], q[4] if len(q) > 4 else q[0], q[1], q[2], q[3]))(WRAPS[name]())):
        color = np.zeros((h, w, 3), np.float32)
        cover = np.zeros((h, w), np.float32)
        for rgb, shape in art:
            mask = Image.new("L", (w * k, h * k), 0)
            pen = ImageDraw.Draw(mask)
            for poly in (shape.geoms if hasattr(shape, "geoms") else [shape]):
                if poly.is_empty:
                    continue
                pen.polygon([(px * k, py * k) for px, py in (place(a, b) for a, b in poly.exterior.coords)], fill=255)
            a = np.asarray(mask.resize((w, h), Image.BOX), np.float32) / 255
            total = a + cover * (1 - a)
            safe = np.maximum(total, 1e-6)[..., None]
            color = (np.array(rgb, np.float32) * a[..., None] + color * (cover * (1 - a))[..., None]) / safe
            cover = total
        out[v:v + h, u:u + w, :3] = color
        out[v:v + h, u:u + w, 3] = cover
    return out


def write(name, art):
    # Few enough shades for one byte each, then runs of the same byte.
    level = np.round(art[..., 3] * 7).astype(int)
    shade = np.round(art[..., :3] / 255 * 15).astype(int)
    shade[level == 0] = 0
    code = level * 4096 + shade[..., 0] * 256 + shade[..., 1] * 16 + shade[..., 2]
    values, counts = np.unique(code, return_counts=True)
    keepers = values[np.argsort(-counts)][:255]
    if 0 not in keepers:
        keepers[-1] = 0

    def split(v):
        return np.stack([v // 4096 * 2.2, v // 256 % 16, v // 16 % 16, v % 16], -1).astype(np.float32)

    nearest = {int(v): int(np.argmin(((split(keepers) - split(np.array([v]))) ** 2).sum(-1))) for v in values}
    flat = np.vectorize(nearest.get)(code).ravel()
    palette = []
    for v in keepers:
        palette += [round(int(v) // 4096 / 7 * 255), int(v // 256 % 16) * 17, int(v // 16 % 16) * 17, int(v % 16) * 17]
    data = bytearray()
    i = 0
    while i < len(flat):
        j = i
        while j < len(flat) and flat[j] == flat[i] and j - i < 65535:
            j += 1
        data += bytes([flat[i], (j - i) & 255, (j - i) >> 8])
        i = j
    text = base64.b64encode(bytes(data)).decode()
    chunks = [text[i:i + 190000] for i in range(0, len(text), 190000)]
    assert len(chunks) == 1, len(text)
    with open(f"src/shared/Wraps/{name}.luau", "w") as f:
        f.write("--!strict\n-- Written by tools/livery.py. palette: opacity and how much of each\n-- of the three inks, for each shade. data: runs of a shade and a\n-- 16-bit length, in base64.\nreturn {\n")
        skin = f"\tskin = {{ {', '.join(map(str, SKINS[name]))} }}, -- for what is none of the inks\n" if name in SKINS else ""
        f.write(f"\tsize = {SIZE},\n{skin}\tpalette = {{ {', '.join(map(str, palette))} }},\n\tdata = \"{text}\",\n}}\n")
    print(name, len(keepers), "shades", len(text) // 1024, "KB")
    return flat, np.array(palette).reshape(-1, 4)


def picture(name=None, base=(206, 204, 198)):
    if not name:
        return np.full((SIZE, SIZE, 3), base, np.uint8)
    art = draw(name)
    first, second = (np.array(c, np.float32) for c in INKS[name])
    third = second + (255 - second) * 0.5
    share = art[..., :3] / np.maximum(art[..., :3].sum(-1, keepdims=True), 255 if name in SKINS else 1e-3)
    color = share[..., :1] * first + share[..., 1:2] * second + share[..., 2:] * third
    if name in SKINS:
        color += np.clip(1 - share.sum(-1, keepdims=True), 0, 1) * np.array(SKINS[name], np.float32)
    a = art[..., 3:4]
    return (color * a + np.array(base, np.float32) * (1 - a)).astype(np.uint8)


if __name__ == "__main__":
    import os
    os.makedirs("src/shared/Wraps", exist_ok=True)
    for name in WRAPS:
        write(name, draw(name))
        if len(sys.argv) > 1:
            Image.fromarray(picture(name)).save(f"{sys.argv[1]}/wrap_{name}.png")
