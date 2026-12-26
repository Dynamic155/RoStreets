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


def side_art():
    """Seen from the side as (z, y): colours in the order they are painted."""
    rng = random.Random(11)
    art = []
    # Dark sweeps from the back of the car down to the front wheel, with pink between them.
    art.append((DARK, blade(-2.14, 0.70, 0.95, 0.20, 0.33, 0.035)))
    art.append((PINK, blade(-2.10, 0.655, 0.78, 0.25, 0.105, 0.035)))
    art.append((LIGHT, blade(-1.75, 0.765, 0.30, 0.42, 0.040, 0.02)))
    art.append((DARK, blade(-1.10, 0.46, 1.10, 0.33, 0.060, 0.02)))
    art.append((PINK, blade(-0.72, 0.30, 0.90, 0.20, 0.060, 0.01)))
    art.append((LIGHT, blade(-0.35, 0.70, 0.62, 0.50, 0.026, 0.01)))
    art.append((DARK, blade(1.98, 0.30, 2.42, 0.42, 0.075)))
    art.append((PINK, blade(1.93, 0.25, 2.40, 0.335, 0.045)))
    for _ in range(26):  # splinters along the sweep
        t = rng.random()
        z = -1.9 + 3.0 * t
        y = 0.72 - 0.42 * t + rng.uniform(-0.14, 0.09)
        length = rng.uniform(0.06, 0.24)
        art.append((rng.choice([DARK, PINK, LIGHT]), blade(z, y, z + length, y - length * rng.uniform(0.18, 0.34), rng.uniform(0.010, 0.030))))
    flowers = [(-0.70, 0.40, 0.185, 0.3), (-0.98, 0.70, 0.110, 0.9), (-1.70, 0.66, 0.110, 0.1), (-0.36, 0.265, 0.115, 1.0), (0.34, 0.50, 0.105, 0.5),
               (0.62, 0.315, 0.070, 0.2), (-1.90, 0.50, 0.075, 0.7), (0.05, 0.36, 0.055, 0.4)]
    for z, y, r, turn in flowers:
        flower = translate(blossom(r, turn), z, y)
        art.append((PINK, translate(flower, 0.010, -0.010)))
        art.append((LIGHT, flower))
        art.append((PINK, translate(blossom(r * 0.36, turn + 0.63), z, y)))
        art.append((DARK, Point(z, y).buffer(r * 0.055)))
    for _ in range(20):  # loose petals
        t = rng.random()
        z, y = -1.7 + 2.9 * t, 0.72 - 0.32 * t + rng.uniform(-0.14, 0.10)
        art.append((rng.choice([LIGHT, LIGHT, PINK]), translate(rotate(petal(rng.uniform(0.025, 0.055)), rng.uniform(0, 360), origin=(0, 0)), z, y)))
    # Everything above the belt is the dark hardtop with its pillars.
    belt = [(0.83, 0.888), (0.5, 0.882), (-0.6, 0.889), (-1.0, 0.908), (-1.30, 0.930)]
    art.append((DARK, Polygon(belt + [(-1.30, 1.4), (0.95, 1.4), (0.95, 0.905)])))
    return art


def top_art():
    """Seen from above as (z, x)."""
    hood = Polygon([(0.80, -0.70), (0.86, -0.672), (1.52, -0.668), (1.66, -0.415), (1.70, -0.45), (1.70, -0.735), (1.965, -0.735), (2.01, -0.45), (2.085, -0.40),
                    (2.085, 0.40), (2.01, 0.45), (1.965, 0.735), (1.70, 0.735), (1.70, 0.45), (1.66, 0.415), (1.52, 0.668), (0.86, 0.672), (0.80, 0.70)]).buffer(0.004)
    roof = Polygon([(0.80, -0.715), (0.80, 0.715), (0.0, 0.70), (-0.90, 0.70), (-1.235, 0.60), (-1.235, -0.60), (-0.90, -0.70), (0.0, -0.70)])
    art = [(DARK, hood), (DARK, roof)]
    for side in (-1, 1):
        for z, x, r, turn in ((1.36, 0.50, 0.105, 0.4), (1.14, 0.56, 0.060, 1.0), (1.55, 0.35, 0.045, 0.2), (-1.60, 0.47, 0.095, 0.2), (-1.42, 0.55, 0.050, 0.8)):
            flower = translate(blossom(r, turn), z, side * x)
            art += [(PINK, translate(flower, -0.008, 0)), (LIGHT, flower), (PINK, translate(blossom(r * 0.36, turn + 0.63), z, side * x))]
        art.append((PINK, scale(blade(0.95, 0.60, 1.52, 0.40, 0.035), 1, side, origin=(0, 0))))
        art.append((LIGHT, scale(blade(1.02, 0.52, 1.46, 0.36, 0.014), 1, side, origin=(0, 0))))
    return art


def end_art(is_front):
    """Seen from the front or the back as (x, y)."""
    art = []
    for side in (-1, 1):
        if is_front:
            art.append((DARK, scale(blade(0.90, 0.46, 0.60, 0.18, 0.085), side, 1, origin=(0, 0))))
            art.append((PINK, scale(blade(0.92, 0.38, 0.62, 0.15, 0.040), side, 1, origin=(0, 0))))
        else:
            art.append((DARK, scale(blade(0.95, 0.62, 0.42, 0.36, 0.10), side, 1, origin=(0, 0))))
            art.append((PINK, scale(blade(0.95, 0.56, 0.46, 0.33, 0.042), side, 1, origin=(0, 0))))
            flower = translate(blossom(0.075, 0.4), side * 0.60, 0.50)
            art += [(LIGHT, flower), (PINK, translate(blossom(0.027, 1.0), side * 0.60, 0.50))]
    top = 0.905 if is_front else 0.925
    art.append((DARK, Polygon([(-1.2, top), (1.2, top), (1.2, 1.5), (-1.2, 1.5)])))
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
    # The lower half and the roof in the first ink, with a pinstripe along the join.
    line = [(-2.4, 0.560), (-1.2, 0.545), (0.4, 0.505), (1.5, 0.470), (2.5, 0.455)]
    low = Polygon(line + [(2.5, 0), (-2.4, 0)])
    pin = LineString([(z, y + 0.016) for z, y in line]).buffer(0.005, cap_style=2)
    roof = [(0.83, 0.888), (0.5, 0.882), (-0.6, 0.889), (-1.0, 0.908), (-1.30, 0.930), (-1.30, 1.4), (0.95, 1.4), (0.95, 0.905)]
    side = [(A, low), (B, pin), (A, Polygon(roof))]
    top = [(A, Polygon([(0.80, -0.715), (0.80, 0.715), (0.0, 0.70), (-0.90, 0.70), (-1.235, 0.60), (-1.235, -0.60), (-0.90, -0.70), (0.0, -0.70)]))]
    front = [(A, rect(-1.2, 0, 1.2, 0.455)), (B, rect(-1.2, 0.466, 1.2, 0.476)), (A, rect(-0.75, 0.905, 0.75, 1.5))]
    back = [(A, rect(-1.2, 0, 1.2, 0.560)), (B, rect(-1.2, 0.571, 1.2, 0.581)), (A, rect(-0.70, 0.925, 0.70, 1.5))]
    return side, top, front, back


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
        for ink, count, big in ((A, 17, 0.21), (B, 14, 0.16), (C, 10, 0.10)):
            shapes = []
            for _ in range(count):
                z, y = rng.uniform(w0, w1), rng.uniform(h0, h1)
                turn, n = rng.uniform(0, 6.3), 11
                shapes.append(Polygon([(z + math.cos(turn + 2 * math.pi * k / n) * big * rng.uniform(0.55, 1.25) * 1.7, y + math.sin(turn + 2 * math.pi * k / n) * big * rng.uniform(0.45, 1.0) * 0.8) for k in range(n)]).buffer(0))
            out.append((ink, unary_union(shapes)))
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


WRAPS = {
    "Stripes": twin_stripes, "TwoTone": two_tone, "Slash": street_slash, "Checkers": checkers, "Camo": camo, "Project": project_car,
    "Sakura": lambda: (side_art(), top_art(), end_art(True), end_art(False)),
}
# What each is printed in to begin with. The same as in src/shared/Garage/Catalog.luau.
INKS = {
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
    for (u, v, w, h), place, art in zip(views, to_pixel, (lambda q: (q[0], q[0], q[1], q[2], q[3]))(WRAPS[name]())):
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
        f.write(f"\tsize = {SIZE},\n\tpalette = {{ {', '.join(map(str, palette))} }},\n\tdata = \"{text}\",\n}}\n")
    print(name, len(keepers), "shades", len(text) // 1024, "KB")
    return flat, np.array(palette).reshape(-1, 4)


def picture(name=None, base=(206, 204, 198)):
    if not name:
        return np.full((SIZE, SIZE, 3), base, np.uint8)
    art = draw(name)
    first, second = (np.array(c, np.float32) for c in INKS[name])
    third = second + (255 - second) * 0.5
    share = art[..., :3] / np.maximum(art[..., :3].sum(-1, keepdims=True), 1e-3)
    color = share[..., :1] * first + share[..., 1:2] * second + share[..., 2:] * third
    a = art[..., 3:4]
    return (color * a + np.array(base, np.float32) * (1 - a)).astype(np.uint8)


if __name__ == "__main__":
    import os
    os.makedirs("src/shared/Wraps", exist_ok=True)
    for name in WRAPS:
        write(name, draw(name))
        if len(sys.argv) > 1:
            Image.fromarray(picture(name)).save(f"{sys.argv[1]}/wrap_{name}.png")
