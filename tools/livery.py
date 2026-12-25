"""Draws the coupe's livery and writes src/shared/Livery.luau.

Run from the repo root:  python3 tools/livery.py [preview.png]
Needs: pip install numpy shapely pillow

The picture has the same layout as Shared/Damage/Paintwork: the car seen from the left, the right, above, the front
and the back. For every pixel it stores how much of the paint shows through and which colour covers it, so the paint
itself can still be any colour. Shapes are in metres in the car's frame: x right, y up, z forward.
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
DARK, PINK, LIGHT = (30, 28, 34), (226, 132, 176), (246, 190, 214)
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


def draw():
    """The covering colour with its opacity, SIZE x SIZE x 4."""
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
    for (u, v, w, h), place, art in zip(views, to_pixel, (side_art(), side_art(), top_art(), end_art(True), end_art(False))):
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


def write(art):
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
    exact = [(30, 28, 34), (226, 132, 176), (246, 190, 214)]
    palette = []
    for v in keepers:
        rgb = [int(v // 256 % 16) * 17, int(v // 16 % 16) * 17, int(v % 16) * 17]
        close = min(exact, key=lambda e: sum((a - b) ** 2 for a, b in zip(e, rgb)))
        if sum((a - b) ** 2 for a, b in zip(close, rgb)) < 700:
            rgb = list(close)
        palette += [round(int(v) // 4096 / 7 * 255), *rgb]
    data = bytearray()
    i = 0
    while i < len(flat):
        j = i
        while j < len(flat) and flat[j] == flat[i] and j - i < 65535:
            j += 1
        data += bytes([flat[i], (j - i) & 255, (j - i) >> 8]) if j - i > 254 else bytes([flat[i], j - i, 255]) if False else bytes([flat[i], (j - i) & 255, (j - i) >> 8])
        i = j
    text = base64.b64encode(bytes(data)).decode()
    chunks = [text[i:i + 190000] for i in range(0, len(text), 190000)]
    assert len(chunks) == 1, len(text)
    with open("src/shared/Livery.luau", "w") as f:
        f.write("--!strict\n-- Written by tools/livery.py. palette: opacity, red, green, blue for each shade. data: runs of a shade and a\n-- 16-bit length, in base64.\nreturn {\n")
        f.write(f"\tsize = {SIZE},\n\tpalette = {{ {', '.join(map(str, palette))} }},\n\tdata = \"{text}\",\n}}\n")
    print("livery", len(keepers), "shades", len(text) // 1024, "KB")
    return flat, np.array(palette).reshape(-1, 4)


def picture(base=(226, 222, 230)):
    art = draw()
    a = art[..., 3:4]
    return (art[..., :3] * a + np.array(base, np.float32) * (1 - a)).astype(np.uint8)


if __name__ == "__main__":
    write(draw())
    if len(sys.argv) > 1:
        Image.fromarray(picture()).save(sys.argv[1])
