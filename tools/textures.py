"""Paints the marks on the road: cracks, potholes, oil, dirt. Writes them as Luau modules.

Run from the repo root:  python3 tools/textures.py [preview_folder]
Needs: pip install numpy scipy pillow

Each picture is 256 x 256 with one byte a pixel: 4 bits of cover and 4 bits of shade between two colours.
"""
import base64
import os
import sys

import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, zoom

OUT = "src/shared/RoadMarks"
N = 256
yy, xx = np.mgrid[0:N, 0:N] / (N - 1) * 2 - 1
pictures = {}


def noise(rng, cells, octaves=4):
    total, weight = np.zeros((N, N)), 0
    for o in range(octaves):
        c = cells * 2 ** o + 3
        layer = zoom(rng.random((c, c)), (N + 40) / c, order=3)[20:20 + N, 20:20 + N]
        total += layer * 0.5 ** o
        weight += 0.5 ** o
    total /= weight
    return (total - total.min()) / (total.max() - total.min())


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def fade(rng, wobble=0.35, inner=0.45, outer=0.92, sx=1.0, sy=1.0):
    """An uneven patch that dies out before the edge of the picture."""
    r = np.hypot(xx / sx, yy / sy) + (noise(rng, 3) - 0.5) * wobble
    edge = step(1.0, 0.86, np.maximum(abs(xx), abs(yy)))
    return step(outer, inner, r) * edge


def cracks(rng, points, width, jitter=0.05):
    """Edges between scattered cells, bent by noise."""
    p = rng.uniform(-1.15, 1.15, (points, 2))
    wx, wy = xx + (noise(rng, 6) - 0.5) * jitter * 4, yy + (noise(rng, 6) - 0.5) * jitter * 4
    d = np.sort(np.hypot(wx[..., None] - p[:, 0], wy[..., None] - p[:, 1]), axis=2)
    gap = d[..., 1] - d[..., 0]
    return step(width, width * 0.25, gap)


def save(name, cover, shade, dark, light):
    # A little dither hides the 16 steps.
    dither = np.random.default_rng(1).random((N, N)) - 0.5
    a = np.clip(np.round(np.clip(cover, 0, 1) * 15 + dither * (cover > 0.02) * (cover < 0.98)), 0, 15).astype(np.uint8)
    s = np.clip(np.round(np.clip(shade, 0, 1) * 15 + dither), 0, 15).astype(np.uint8)
    pictures[name] = (a, s, dark, light)


r = np.random.default_rng

# Pothole: broken asphalt edge, shadow on one side, gravel at the bottom.
g = r(1)
shape = np.hypot(xx / 0.72, yy / 0.62) + (noise(g, 4) - 0.5) * 0.55 + (noise(g, 14, 2) - 0.5) * 0.16
hole = step(0.86, 0.80, shape)
depth = gaussian_filter(hole, 9)
light = np.gradient(depth, axis=0) * -26 + np.gradient(depth, axis=1) * -16
gravel = noise(g, 40, 2)
shade = 0.26 + 0.34 * (gravel - 0.4) + light * 0.5
lip = step(1.08, 0.86, shape) * (1 - hole)
crumbs = (noise(g, 60, 1) > 0.80) * step(1.45, 0.9, shape)
around = cracks(g, 26, 0.035) * step(1.35, 0.85, shape) * (1 - hole)
cover = np.maximum.reduce([hole * 0.97, lip * 0.5, crumbs * 0.7 * (1 - hole), around * 0.8])
shade = np.where(hole > 0.5, shade, np.where(crumbs, 0.75, np.where(around > lip * 0.6, 0.05, 0.42)))
save("Pothole", cover * step(1.0, 0.9, np.maximum(abs(xx), abs(yy))), shade, (16, 15, 14), (150, 142, 132))

g = r(2)
save("Alligator", np.maximum(cracks(g, 90, 0.026) * 0.9, 0.16) * fade(g, 0.6, 0.5, 0.95), 0.15 + 0.3 * noise(g, 20, 2), (12, 12, 13), (96, 94, 92))

g = r(3)  # one long wandering crack with side branches
path = np.cumsum(g.normal(0, 0.05, 40))
path = np.interp(np.linspace(0, 39, N), np.arange(40), path - path.mean())
main = step(0.03, 0.008, abs(xx - path[:, None] + (noise(g, 20, 2) - 0.5) * 0.08))
save("Crack", np.maximum(main, cracks(g, 16, 0.022) * step(0.55, 0.1, abs(xx - path[:, None])) * 0.8) * step(1, 0.85, abs(yy)) * step(1, 0.9, abs(xx)), 0.1 * np.ones((N, N)), (10, 10, 11), (90, 90, 90))

g = r(4)  # a repair: fresh, darker asphalt with a sealed edge
wob = (noise(g, 5, 2) - 0.5) * 0.05
q = np.maximum(abs(xx) / 0.86, abs(yy) / 0.80) + wob
inside = step(1.0, 0.985, q)
seal = step(0.045, 0.02, abs(q - 0.965))
save("Patch", np.maximum(inside * 0.62, seal * inside * 0.85), np.where(seal > 0.4, 0.12, 0.42 + 0.5 * (noise(g, 70, 2) - 0.45)), (14, 14, 15), (78, 78, 80))

g = r(5)
drops = np.zeros((N, N))
for _ in range(26):
    a, d, k = g.uniform(0, 6.28), g.uniform(0.2, 0.85), g.uniform(0.02, 0.07)
    drops = np.maximum(drops, step(k, k * 0.5, np.hypot(xx - np.cos(a) * d, yy - np.sin(a) * d)))
save("Oil", np.maximum(fade(g, 0.7, 0.25, 0.62) * 0.8, drops * 0.6), 0.12 + 0.25 * noise(g, 8), (8, 8, 10), (60, 56, 52))

g = r(6)
save("Dirt", fade(g, 0.9, 0.2, 0.95) * (0.35 + 0.65 * noise(g, 10)) * 0.9, noise(g, 24, 3), (74, 58, 42), (140, 118, 90))
g = r(7)
grain = (noise(g, 90, 1) > 0.62) * 1.0
save("Grit", fade(g, 0.8, 0.2, 0.95) * np.maximum(grain * 0.9, 0.18), 0.3 + 0.7 * noise(g, 100, 1), (88, 80, 70), (186, 176, 160))

g = r(8)
puddle = step(0.80, 0.70, np.hypot(xx, yy / 0.8) + (noise(g, 3, 3) - 0.5) * 0.7) * step(1, 0.9, np.maximum(abs(xx), abs(yy)))
damp = gaussian_filter(puddle, 10)
save("Puddle", np.maximum(puddle * 0.72, damp * 0.5), 0.15 + 0.35 * puddle * (0.5 + 0.5 * yy), (16, 18, 21), (92, 104, 118))

g = r(9)  # two tire tracks, fading out
tracks = np.maximum(step(0.13, 0.09, abs(xx - 0.55 - 0.12 * yy ** 2)), step(0.13, 0.09, abs(xx + 0.55 - 0.12 * yy ** 2)))
save("Skid", tracks * step(1, 0.3, abs(yy)) * (0.35 + 0.5 * noise(g, 30, 2)), 0.1 * np.ones((N, N)), (12, 12, 12), (60, 60, 60))

g = r(10)  # wet leaves pressed flat
cover, shade = np.zeros((N, N)), np.zeros((N, N))
mask = fade(g, 0.6, 0.35, 0.95)
for _ in range(420):
    cx, cy = g.uniform(-0.95, 0.95, 2)
    if g.random() > mask[int((cy + 1) / 2 * (N - 1)), int((cx + 1) / 2 * (N - 1))]:
        continue
    t, k = g.uniform(0, 6.28), g.uniform(0.035, 0.065)
    u = ((xx - cx) * np.cos(t) + (yy - cy) * np.sin(t)) / k
    w = (-(xx - cx) * np.sin(t) + (yy - cy) * np.cos(t)) / k
    one = step(1, 0.8, abs(w) / 0.55 + u * u)
    cover = np.maximum(cover, one)
    shade = np.where(one > 0.4, g.uniform(0.1, 1) * (1 - 0.35 * step(0.12, 0.04, abs(w))), shade)
save("WetLeaves", cover * 0.95, shade, (70, 38, 16), (196, 130, 44))

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        os.remove(os.path.join(OUT, f))
    names = []
    for name, (a, s, dark, light) in sorted(pictures.items()):
        text = base64.b64encode((a << 4 | s).tobytes()).decode()
        with open(f"{OUT}/{name}.luau", "w") as f:
            f.write(f"return {{\n\tsize = {N},\n\tdark = {{ {dark[0]}, {dark[1]}, {dark[2]} }},\n\tlight = {{ {light[0]}, {light[1]}, {light[2]} }},\n\tpixels = \"{text}\",\n}}\n")
        names.append(name)
    print(len(names), "pictures")
    if len(sys.argv) > 1:
        from PIL import Image
        sheet = Image.new("RGB", (N * 5, N * 2), (62, 62, 65))
        for i, name in enumerate(names):
            a, s, dark, light = pictures[name]
            t = (s / 15)[..., None]
            rgb = np.array(dark) * (1 - t) + np.array(light) * t
            im = Image.fromarray(np.dstack([rgb, a / 15 * 255]).astype(np.uint8), "RGBA")
            im.save(os.path.join(sys.argv[1], f"mark_{name}.png"))
            sheet.paste(im, (i % 5 * N, i // 5 * N), im)
        sheet.save(os.path.join(sys.argv[1], "marks.png"))
