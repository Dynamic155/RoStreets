"""Parts that fit every car: toys on the roof, more wheels, tyre stripes, wings, flaps and stickers.

python3 tools/extras.py shared          what is the same on all of them, into src/shared/ExtraMesh
python3 tools/extras.py hatch           measures the finished meshes of one car, makes what has to fit its shape, and
                                        writes all of it at the end of that car's manifest
python3 tools/extras.py all [folder]    both, for every car, with pictures

Run it again after car_model.py, truck_model.py or fleet.py, since those write a new manifest. Metres, x right, y up,
z ahead. What there is to buy is in src/shared/Garage/Mods.luau."""
import base64
import json
import math
import os
import re
import subprocess
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
CARS = ("coupe", "truck", "hatch", "muscle", "super", "offroad", "van", "lorry", "cruiser", "neon", "kei", "wagon", "rally", "sedan", "roadster", "taxi")
MARK = "\t\t-- From here on: tools/extras.py\n"
NAME = sys.argv[1] if len(sys.argv) > 1 else "all"
if NAME == "all":
    for one in ("shared", *CARS):
        subprocess.run([sys.executable, __file__, one, *sys.argv[2:]], check=True)
    sys.exit()

import numpy as np
import shaping  # brings Blender in, which the next lines need
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from shapely.affinity import rotate, scale, translate
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union

import borrow
import car_export
import fleet_render
import lettering
import shaping
from shaping import add_mesh, apply, box, cage, copy, cut, cylinder, finished, fix_normals, join, keep, lathe, mirror, option, prism, rounded, tube

borrow.take(globals(), "soft", "moved", "lip_and_barrel", "center", "ledge", "around")
W = 0.1125  # half the coupe's tyre
SHARED = "ExtraMesh"


def write(folder, merged, clean):
    """Writes the meshes. Returns a manifest line for each."""
    os.makedirs(folder, exist_ok=True)
    if clean:
        for f in os.listdir(folder):
            os.remove(f"{folder}/{f}")
    lines = []
    for (group, material), triangles in sorted(merged.items()):
        group_, _, fitted = group.partition("#")
        chunks = [triangles[i:i + car_export.MAX_TRIANGLES] for i in range(0, len(triangles), car_export.MAX_TRIANGLES)]
        for n, chunk in enumerate(chunks):
            name = f"{group_}_{fitted.replace('.', '_')}_{material}" + (str(n + 1) if len(chunks) > 1 else "")
            data, corners, count = car_export.encode(chunk)
            text = base64.b64encode(bytes(data)).decode()
            assert len(text) < 195000, name
            open(f"{folder}/{name}.luau", "w").write(f'return "{text}"\n')
            lines.append((name, group_, material, fitted))
    return lines


def ball(center, radius, material=None, group="Top", levels=2, squash=None):
    r = radius if isinstance(radius, tuple) else (radius,) * 3
    def shape(a, b, c):
        v = np.array((a, b * 2 - 1, c))
        v = v / max(1e-6, math.sqrt(float((v * v).sum())))
        return tuple(np.array(center) + v * np.array(r) * 1.12)
    obj = cage("ball", 5, [0, 0.25, 0.5, 0.75, 1], [-1, -0.5, 0, 0.5, 1], shape, levels)
    return keep(obj, group, material) if material else obj


def star_shape(points, outer, inner, turn=0.0):
    return Polygon([((outer if k % 2 == 0 else inner) * math.sin(turn + math.pi * k / points), (outer if k % 2 == 0 else inner) * math.cos(turn + math.pi * k / points)) for k in range(points * 2)])


def heart_shape(size):
    t = np.linspace(0, 2 * math.pi, 41)[:-1]
    return Polygon([(size / 17 * 16 * math.sin(a) ** 3, size / 17 * (13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a))) for a in t]).buffer(0)


def paw_shape(size):
    pads = [scale(Point(0, 0).buffer(1), 0.50 * size, 0.40 * size, origin=(0, 0))]
    pads[0] = translate(pads[0], 0, -0.30 * size)
    for x, y in ((-0.62, 0.22), (-0.24, 0.56), (0.24, 0.56), (0.62, 0.22)):
        pads.append(translate(scale(Point(0, 0).buffer(1), 0.17 * size, 0.23 * size, origin=(0, 0)), x * size, y * size))
    return pads


# ---------------------------------------------------------------- The same on every car

def shared():
    # On the roof. Every one stands on 0, 0, 0; ears come one at a time, so that they can stand as far apart as the roof is wide.
    def ear(tall, wide, lean, inner):
        def shape(grow, push):
            def f(a, b, c):
                w = wide * grow * (1 - b ** 1.7) * (0.92 + 0.08 * b)
                return a * w + lean * b, b * tall * grow - 0.02, c * 0.055 * grow * (1 - 0.75 * b) + push * (1 - 0.6 * b)
            return f
        keep(cage("Ear", 5, [0, 0.35, 0.7, 1], [-1, 0, 1], shape(1, 0), 2), "Top", "Plush")
        keep(cage("Inner", 5, [0, 0.35, 0.7, 1], [-1, 0, 1], shape(0.72, 0.024), 2), "Top", inner)
    with option("topper.ears"):
        ear(0.30, 0.15, 0.02, "Pink")
    with option("topper.bunny"):
        for front, grow, material in ((0, 1, "Plush"), (0.026, 0.72, "Pink")):
            keep(cage("Bunny", 5, [0, 0.2, 0.5, 0.8, 1], [-1, 0, 1], lambda a, b, c: (a * 0.095 * grow * (0.55 + 1.35 * b - 1.75 * b ** 3) + 0.07 * b * b, b * 0.62 * (0.93 if grow < 1 else 1) - 0.02, c * 0.045 * grow + front - 0.10 * b * b), 2), "Top", material)
    with option("topper.horns"):
        horn = cage("Horn", 5, [0, 0.25, 0.5, 0.75, 1], [-1, 0, 1], lambda a, b, c: (0.11 * math.sin(b * 2.1) + a * 0.062 * (1 - b) ** 0.7 * 1.1, 0.30 * b - 0.02, 0.05 * b * b + c * 0.062 * (1 - b) ** 0.7 * 1.1), 2)
        keep(horn, "Top", "Red")
    for obj, group, material in list(shaping.parts):  # so far everything comes in pairs
        shaping.parts.append((mirror(obj, "Left"), group.replace("Top#", "TopLeft#"), material))
    with option("topper.halo"):
        n, ring = 48, []
        points = [(0.24 * math.cos(2 * math.pi * k / n), 0.34, 0.24 * math.sin(2 * math.pi * k / n)) for k in range(n + 1)]
        keep(tube("Halo", points, 0.020, 10), "Top", "Glow")
        keep(tube("Post", [(0, -0.01, -0.24), (0, 0.18, -0.27), (0, 0.33, -0.24)], 0.007, 6), "Top", "Chrome")
        keep(cylinder("Foot", 0.045, -0.015, 0.010, "y", (0, 0, -0.24), 24, 0.003), "Top", "PlasticGloss")
    with option("topper.bow"):
        for s in (-1, 1):
            keep(cage("Loop", 7, [0, 0.5, 1], [-1, 0, 1], lambda a, b, c: (s * (0.035 + (a + 1) / 2 * 0.27), 0.165 + (b - 0.5) * (0.075 + 0.20 * math.sin((a + 1) / 2 * math.pi * 0.72)), c * (0.028 + 0.050 * math.sin((a + 1) / 2 * math.pi * 0.85))), 2), "Top", "Pink")
            keep(cage("End", 5, [0, 1], [-1, 0, 1], lambda a, b, c: (s * (0.03 + 0.16 * b + a * (0.026 + 0.03 * b)), 0.150 - 0.150 * b, 0.030 + 0.030 * b + c * 0.010), 1), "Top", "Pink")
        ball((0, 0.165, 0.012), (0.050, 0.056, 0.052), "Pink")
    with option("topper.duck"):
        ball((0, 0.125, -0.02), (0.185, 0.135, 0.225), "Yellow")
        ball((0, 0.330, 0.105), (0.118, 0.115, 0.118), "Yellow")
        keep(cage("Tail", 5, [0, 1], [-1, 0, 1], lambda a, b, c: (a * 0.070 * (1 - 0.6 * b), 0.13 + 0.13 * b, -0.19 - 0.10 * b + c * 0.045 * (1 - 0.7 * b)), 2), "Top", "Yellow")
        keep(cage("Beak", 5, [0, 1], [-1, 0, 1], lambda a, b, c: (a * 0.058 * (1 - 0.35 * max(0, c)), 0.295 + b * 0.030, 0.235 + c * 0.052), 2), "Top", "Orange")
        for s in (-1, 1):
            ball((s * 0.060, 0.365, 0.196), 0.017, "Trim", levels=1)
            ball((s * 0.182, 0.150, -0.045), (0.026, 0.062, 0.115), "Yellow")
    with option("topper.mushroom"):
        keep(lathe("Stem", [(0.0005, -0.02), (0.085, -0.02), (0.070, 0.06), (0.062, 0.16), (0.0005, 0.17)], "y", (0, 0, 0), 28), "Top", "White")
        keep(lathe("Cap", [(0.0005, 0.330), (0.09, 0.318), (0.17, 0.270), (0.215, 0.195), (0.222, 0.150), (0.200, 0.132), (0.06, 0.142), (0.0005, 0.145)], "y", (0, 0, 0), 40), "Top", "Red")
        for a, up, r in ((0.3, 0.25, 0.030), (1.5, 0.21, 0.036), (2.6, 0.27, 0.026), (3.7, 0.22, 0.034), (4.9, 0.26, 0.030), (5.8, 0.19, 0.028)):
            reach = 0.221 * math.sqrt(max(0.05, 1 - ((up - 0.13) / 0.20) ** 2)) - 0.004
            ball((reach * math.sin(a), up, reach * math.cos(a)), r, "White", levels=1)
        ball((0, 0.328, 0), (0.040, 0.012, 0.040), "White", levels=1)
    with option("topper.sign"):  # the odd-job company's own
        keep(soft(box("Foot", (0.50, 0.030, 0.16), (0, 0.005, 0)), 0.008, 2), "Top", "PlasticGloss")
        keep(cage("Lamp", 7, [0, 1], [-1, 0, 1], lambda a, b, c: (a * 0.235 * (1 - 0.06 * b), 0.018 + 0.155 * b, c * 0.060 * (1 - 0.45 * b)), 1), "Top", "Screen2")
        for way in (-1, 1):
            letters = [p for w, up in (("NIGHT", 0.122), ("SHIFT", 0.066)) for l in lettering.words(w, 0.042, "dela", 1.15, 0.05) for p in lettering.whole(translate(l, 0, up))]
            pieces = [prism(p.simplify(0.0006), "z", -0.002, 0.002, "l") for p in letters]
            text = join("Letters", *pieces)
            for v in text.data.vertices:
                if way > 0:  # seen from ahead, x runs to the left
                    v.co.x = -v.co.x
                v.co.z = v.co.z * (1 if way > 0 else 1) + way * (0.0605 * (1 - 0.45 * (v.co.y - 0.018) / 0.155))
            keep(fix_normals(text), "Top", "Trim")
    with option("topper.crown"):
        keep(lathe("Band", [(0.180, -0.01), (0.196, 0.0), (0.200, 0.060), (0.190, 0.066), (0.180, 0.060)], "y", (0, 0, 0), 48, closed=True), "Top", "Gold")
        spikes = []
        for k in range(8):
            a = 2 * math.pi * k / 8
            spike = prism(Polygon([(-0.070, 0.045), (0.070, 0.045), (0.0, 0.200)]), "z", 0.180, 0.192, "s")
            spikes.append(moved(spike, Matrix.Rotation(a, 4, "Y")))
            ball((0.188 * math.sin(a), 0.210, 0.188 * math.cos(a)), 0.020, "Red" if k % 2 else "Chrome", levels=1)
        keep(join("Spikes", *spikes), "Top", "Gold")
        keep(lathe("Cushion", [(0.0005, 0.120), (0.10, 0.105), (0.176, 0.045), (0.176, 0.01), (0.0005, 0.01)], "y", (0, 0, 0), 32), "Top", "Red")

    # An aerial, with something on the end of it.
    def aerial(tall, lean=0.10):
        keep(cylinder("Foot", 0.018, -0.012, 0.016, "y", (0, 0, 0), 16, 0.003), "Aerial", "PlasticGloss")
        line = [(0, tall * t, -lean * t * t) for t in np.linspace(0, 1, 9)]
        keep(tube("Rod", line, 0.0042, 6), "Aerial", "PlasticGloss")
        return line[-1]
    with option("antenna.ball"):
        x, y, z = aerial(0.62)
        ball((x, y + 0.03, z), 0.036, "Orange", "Aerial")
    with option("antenna.star"):
        x, y, z = aerial(0.66)
        keep(soft(prism(translate(star_shape(5, 0.066, 0.031), 0, y + 0.045), "z", z - 0.011, z + 0.011, "Star"), 0.004, 2), "Aerial", "Yellow")
    with option("antenna.heart"):
        x, y, z = aerial(0.66)
        keep(soft(prism(translate(heart_shape(0.056), 0, y + 0.048), "z", z - 0.013, z + 0.013, "Heart"), 0.005, 2), "Aerial", "Red")
    with option("antenna.flag"):
        x, y, z = aerial(0.95, 0.06)
        def cloth(a, b, c):
            t = (c + 1) / 2
            return 0.022 * math.sin(t * 6.0) * t + a * 0.002, y - 0.115 + (b - 0.5) * 0.19 * (1 - 0.86 * t) + 0.085, z - 0.004 - t * 0.42
        keep(cage("Flag", 3, [0, 1], np.linspace(-1, 1, 11), cloth, 1), "Aerial", "Accent")
    with option("antenna.fox"):
        x, y, z = aerial(0.72, 0.12)
        def tail(part):
            lo, hi = part
            def f(a, b, c):
                t = lo + (hi - lo) * b
                r = 0.062 * math.sin(min(1, 0.10 + t * 1.05) * math.pi) ** 0.75
                k = 1 / max(1, math.hypot(a, c))
                return a * k * r * 1.15 + 0.02 * math.sin(t * 4), y - 0.02 - 0.40 * t, z - 0.02 - 0.16 * t * t + c * k * r * 1.15
            return f
        keep(cage("Tail", 5, np.linspace(0, 1, 7), [-1, 0, 1], tail((0, 0.74)), 2), "Aerial", "Orange")
        keep(cage("Tip", 5, np.linspace(0, 1, 5), [-1, 0, 1], tail((0.73, 1.0)), 2), "Aerial", "White")

    # On the boot.
    with option("tail.cat"):
        line = [(0.10 * math.sin(t * 5.2) * t, 0.02 + 0.60 * t, -0.10 * math.sin(t * math.pi)) for t in np.linspace(0, 1, 25)]
        keep(tube("Tail", line, 0.036, 14), "Tail", "Plush")
        ball(line[-1], 0.0365, "Pink", "Tail")
        keep(cylinder("Foot", 0.055, -0.015, 0.030, "y", (0, 0, 0), 24, 0.008), "Tail", "Plush")
    with option("tail.devil"):
        line = [(0.16 * math.sin(t * 3.6), 0.02 + 0.50 * t, -0.16 * math.sin(t * 2.6)) for t in np.linspace(0, 1, 21)]
        keep(tube("Tail", line, 0.020, 12), "Tail", "Red")
        x, y, z = line[-1]
        keep(soft(prism(Polygon([(x, y - 0.03), (x - 0.075, y - 0.010), (x, y + 0.135), (x + 0.075, y - 0.010)]), "z", z - 0.014, z + 0.014, "Spade"), 0.005, 2), "Tail", "Red")
        keep(cylinder("Foot", 0.040, -0.015, 0.024, "y", (0, 0, 0), 24, 0.006), "Tail", "Red")
    with option("tail.key"):  # wind it up
        keep(cylinder("Shaft", 0.022, -0.015, 0.215, "y", (0, 0, 0), 20, 0.003), "Tail", "Chrome")
        for s in (-1, 1):
            ring = [(s * 0.115 + 0.082 * math.cos(a), 0.265 + 0.066 * math.sin(a), 0) for a in np.linspace(0, 2 * math.pi, 33)]
            keep(tube("Bow", ring, 0.020, 10), "Tail", "Chrome")
        keep(soft(box("Middle", (0.09, 0.05, 0.036), (0, 0.235, 0)), 0.010, 2), "Tail", "Chrome")

    # On the nose.
    with option("mascot.cat"):
        for c, r in (((0, 0.052, -0.018), (0.034, 0.055, 0.046)), ((0, 0.126, 0.014), (0.035, 0.031, 0.031))):
            ball(c, r, "Chrome", "Mascot")
        for s in (-1, 1):
            keep(prism(Polygon([(s * 0.006, 0.146), (s * 0.032, 0.140), (s * 0.026, 0.184)]), "z", 0.004, 0.018, "ear"), "Mascot", "Chrome")
        keep(tube("tail", [(0, 0.018, -0.060), (0, 0.036, -0.090), (0, 0.078, -0.098), (0, 0.106, -0.082)], 0.0085, 8), "Mascot", "Chrome")
        keep(cylinder("foot", 0.042, -0.012, 0.007, "y", (0, 0, -0.012), 24, 0.002), "Mascot", "Chrome")
    with option("mascot.longhorn"):
        for s in (-1, 1):
            keep(cage("Horn", 7, [0, 0.5, 1], [-1, 0, 1], lambda a, b, c: (s * (0.03 + 0.46 * (a + 1) / 2), 0.045 + 0.17 * max(0, ((a + 1) / 2 - 0.35)) ** 1.5 * 1.9 + (b - 0.5) * 0.074 * (1 - 0.86 * (a + 1) / 2), c * 0.037 * (1 - 0.86 * (a + 1) / 2) + 0.03 * (a + 1) / 2), 2), "Mascot", "White")
        ball((0, 0.045, 0), (0.060, 0.046, 0.046), "Plastic", "Mascot")
        keep(cylinder("foot", 0.050, -0.015, 0.012, "y", (0, 0, 0), 24, 0.003), "Mascot", "Plastic")
    with option("mascot.rocket"):
        keep(lathe("Hull", [(0.0005, 0.180), (0.014, 0.150), (0.028, 0.090), (0.033, 0.020), (0.030, -0.060), (0.020, -0.110), (0.0005, -0.112)], "z", (0, 0.070, 0), 24), "Mascot", "Chrome")
        for a in (90, 210, 330):
            fin = prism(Polygon([(-0.110, 0.020), (-0.020, 0.028), (-0.090, 0.075), (-0.140, 0.075)]), "x", -0.003, 0.003, "fin")
            keep(moved(moved(fin, Matrix.Rotation(math.radians(a - 90), 4, "Z")), Matrix.Translation((0, 0.070, 0))), "Mascot", "Red")
        keep(box("Stand", (0.012, 0.055, 0.050), (0, 0.018, 0), 0.003, 1), "Mascot", "Chrome")

    # On the dashboard, where the dog would sit. They look at the driver, that is backwards.
    def eyes(x, y, z, r, group="Dash"):
        for s in (-1, 1):
            ball((s * x, y, z), r, "Trim", group, 1)
    with option("plush.ghost"):
        keep(lathe("Ghost", [(0.0005, 0.118), (0.022, 0.113), (0.036, 0.096), (0.041, 0.070), (0.042, 0.022), (0.046, 0.004), (0.036, 0.008), (0.0005, 0.008)], "y", (0, 0, 0), 32), "Dash", "Plush")
        eyes(0.014, 0.078, -0.0375, 0.0055)
        for s in (-1, 1):
            ball((s * 0.044, 0.056, -0.008), (0.013, 0.008, 0.009), "Plush", "Dash", 1)
            ball((s * 0.024, 0.066, -0.0345), (0.006, 0.0035, 0.002), "Pink", "Dash", 1)
    with option("plush.frog"):
        ball((0, 0.036, 0), (0.052, 0.036, 0.046), "Green", "Dash")
        for s in (-1, 1):
            ball((s * 0.026, 0.073, -0.010), 0.0165, "Green", "Dash", 1)
            ball((s * 0.026, 0.076, -0.023), 0.0085, "Trim", "Dash", 1)
            ball((s * 0.043, 0.010, -0.030), (0.018, 0.010, 0.022), "Green", "Dash", 1)
            ball((s * 0.032, 0.046, -0.037), (0.007, 0.004, 0.002), "Pink", "Dash", 1)
        keep(tube("Smile", [(x, 0.037 + 6 * x * x, -0.0465 + 9 * x * x) for x in np.linspace(-0.022, 0.022, 9)], 0.0016, 5), "Dash", "Trim")
    with option("plush.bee"):
        for k in range(5):
            z0 = 0.050 - 0.020 * k
            r = 0.038 * math.sqrt(max(0.10, 1 - ((z0 - 0.010) / 0.056) ** 2))
            keep(lathe("Band", [(0.0005, -0.011), (r * 0.93, -0.011), (r, 0), (r * 0.93, 0.011), (0.0005, 0.011)], "z", (0, 0.044, z0), 26), "Dash", "Yellow" if k % 2 == 0 else "Trim")
        for s in (-1, 1):
            ball((s * 0.034, 0.090, 0.008), (0.026, 0.005, 0.017), "White", "Dash", 1)
            ball((s * 0.015, 0.052, -0.0465), 0.006, "Trim", "Dash", 1)
            keep(tube("Feeler", [(s * 0.008, 0.072, -0.030), (s * 0.014, 0.094, -0.040), (s * 0.022, 0.100, -0.048)], 0.0014, 5), "Dash", "Trim")
    with option("plush.octo"):
        ball((0, 0.066, 0.004), (0.040, 0.042, 0.038), "Purple", "Dash")
        for k in range(8):
            a = 2 * math.pi * (k + 0.5) / 8
            line = [(math.sin(a) * r, y, math.cos(a) * r) for r, y in ((0.024, 0.036), (0.040, 0.018), (0.054, 0.009), (0.063, 0.014))]
            keep(tube("Arm", line, 0.0095, 8), "Dash", "Purple")
            ball(line[-1], 0.0095, "Purple", "Dash", 1)
        eyes(0.015, 0.062, -0.0335, 0.006)

    # Hung from the mirror. 0 is where the thread is tied.
    def thread(long):
        keep(tube("Thread", [(0, 0.03, 0), (0, -long, 0)], 0.0016, 5), "Charm", "White")
    with option("charm.dice"):
        for s, long in ((-1, 0.085), (1, 0.115)):
            keep(tube("Thread", [(0, 0.03, 0), (s * 0.020, -long, 0)], 0.0014, 5), "Charm", "White")
            turn = Matrix.Translation((s * 0.024, -long - 0.022, 0)) @ Matrix.Rotation(s * 0.5, 4, "Y") @ Matrix.Rotation(0.25 * s, 4, "Z")
            keep(moved(soft(box("Die", (0.042, 0.042, 0.042), (0, 0, 0)), 0.006, 2), turn), "Charm", "Plush")
            dots = []
            for axis, spots in (("z", ((0, 0),)), ("z-", ((-1, -1), (1, 1), (-1, 1), (1, -1))), ("x", ((-1, -1), (1, 1))), ("x-", ((-1, -1), (0, 0), (1, 1)))):
                for u, v in spots:
                    at = {"z": (u * 0.010, v * 0.010, 0.0212), "z-": (u * 0.010, v * 0.010, -0.0212), "x": (0.0212, u * 0.010, v * 0.010), "x-": (-0.0212, u * 0.010, v * 0.010)}[axis]
                    flat_ = (0.0042, 0.0042, 0.0012) if axis[0] == "z" else (0.0012, 0.0042, 0.0042)
                    dots.append(ball(at, flat_, levels=1))
            keep(moved(join("Dots", *dots), turn), "Charm", "Trim")
    with option("charm.star"):
        thread(0.10)
        keep(soft(prism(translate(star_shape(5, 0.036, 0.017), 0, -0.130), "z", -0.006, 0.006, "Star"), 0.0025, 1), "Charm", "Yellow")
        keep(soft(prism(translate(star_shape(5, 0.018, 0.0085), 0, -0.075), "z", -0.004, 0.004, "Small"), 0.0015, 1), "Charm", "Pink")
    with option("charm.paw"):
        thread(0.10)
        keep(soft(cylinder("Disc", 0.034, -0.005, 0.005, "z", (0, -0.133, 0), 32), 0.002, 1), "Charm", "Pink")
        for way in (-1, 1):
            keep(join("Pads", *[prism(translate(p, 0, -0.133), "z", *sorted((way * 0.0045, way * 0.0068)), "p") for p in paw_shape(0.030)]), "Charm", "White")

    # Wheels, made for the coupe's tyre.
    def cover(face, holes, dome=0.012, material="Rim"):
        obj = lathe("cover", [(0.024, face + dome), (0.090, face + dome + 0.002), (0.150, face + dome * 0.8), (0.207, face - 0.001), (0.207, face - 0.008), (0.150, face + dome * 0.8 - 0.008), (0.090, face + dome - 0.006), (0.024, face + dome - 0.008)], "x", (0, 0, 0), 60, closed=True)
        return cut(obj, *holes) if holes else obj

    def hole(shape, face, k, n, up, turn=0.0):
        return moved(prism(translate(shape, 0, up), "x", face - 0.05, face + 0.06, "hole"), Matrix.Rotation(turn + 2 * math.pi * k / n, 4, "X"))
    def disc_back(face):
        return cylinder("Back", 0.205, face - 0.030, face - 0.024, "x", (0, 0, 0), 48)
    with option("wheels.heart"):
        face, barrel = lip_and_barrel(0.030, "Chrome")
        keep(join("Rim", barrel, cover(face, [hole(scale(heart_shape(0.038), 1, 1), face, k, 6, 0.142) for k in range(6)]), center(face + 0.010), ledge(face)), "Wheel", "Rim")
        keep(disc_back(face), "Wheel", "Accent")
    with option("wheels.paw"):
        face, barrel = lip_and_barrel(0.030, "Chrome")
        holes = [hole(p, face, k, 5, 0.143) for k in range(5) for p in paw_shape(0.052)]
        keep(join("Rim", barrel, cover(face, holes), center(face + 0.010), ledge(face)), "Wheel", "Rim")
        keep(disc_back(face), "Wheel", "Accent")
    with option("wheels.star"):
        face, barrel = lip_and_barrel(0.046, "Chrome")
        shape = star_shape(5, 0.232, 0.098).intersection(Point(0, 0).buffer(0.207)).buffer(-0.006).buffer(0.006)
        inside_ = scale(shape, 0.60, 0.60, origin=(0, 0))
        piece = soft(prism(shape, "x", face - 0.024, face + 0.004, "Star"), 0.004, 1)
        cut(piece, *[moved(prism(Polygon([(-0.012, 0.085), (0.012, 0.085), (0.0, 0.172)]).buffer(0.003), "x", face - 0.1, face + 0.1, "slot"), Matrix.Rotation(2 * math.pi * k / 5, 4, "X")) for k in range(5)])
        keep(join("Rim", barrel, piece, center(face), ledge(face)), "Wheel", "Rim")
    with option("wheels.wire"):
        face, barrel = lip_and_barrel(0.040, "Chrome")
        wires = []
        for k in range(36):
            a = 2 * math.pi * k / 36
            b = a + (0.42 if k % 2 else -0.42)
            deep = 0.012 if k % 4 < 2 else 0.040
            wires.append(tube("w", [(face - deep + 0.012, 0.040 * math.cos(b), 0.040 * math.sin(b)), (face - deep * 0.7 - 0.004, 0.209 * math.cos(a), 0.209 * math.sin(a))], 0.0024, 5))
        keep(join("Wires", *wires), "Wheel", "Chrome")
        keep(join("Rim", barrel, ledge(face)), "Wheel", "Rim")
        keep(lathe("Hub", [(0.0005, face + 0.034), (0.020, face + 0.030), (0.030, face + 0.014), (0.046, face + 0.004), (0.046, face - 0.050), (0.0005, face - 0.050)], "x", (0, 0, 0), 28), "Wheel", "Chrome")
        for a in (0, 2 * math.pi / 3, 4 * math.pi / 3):
            keep(moved(box("Ear", (0.012, 0.062, 0.016), (face + 0.022, 0.030, 0), 0.004, 1), Matrix.Rotation(a, 4, "X")), "Wheel", "Chrome")
    with option("wheels.moon"):
        face, barrel = lip_and_barrel(0.022, "Chrome")
        keep(lathe("Moon", [(0.0005, face + 0.030), (0.080, face + 0.026), (0.150, face + 0.014), (0.206, face - 0.004), (0.206, face - 0.010), (0.0005, face - 0.010)], "x", (0, 0, 0), 60), "Wheel", "Chrome")
        keep(join("Rim", barrel, ledge(face)), "Wheel", "Rim")
    with option("wheels.blade"):
        face, barrel = lip_and_barrel(0.066, "Chrome")
        edge_ = [(-0.050 + 0.125 * t ** 1.3, 0.040 + 0.168 * t) for t in np.linspace(0, 1, 9)]
        blade_ = Polygon([(x - 0.017 - 0.010 * i / 8, y) for i, (x, y) in enumerate(edge_)] + [(x + 0.012, y) for i, (x, y) in reversed(list(enumerate(edge_)))]).buffer(0)
        keep(join("Rim", barrel, *around("s", blade_, 7, face, 0.030, 0.030), center(face), ledge(face)), "Wheel", "Rim")
        keep(join("Edges", *[moved(prism(LineString([(x - 0.012, y) for x, y in edge_[2:]]).buffer(0.0028), "x", face + 0.001, face + 0.006, "e"), Matrix.Rotation(2 * math.pi * k / 7, 4, "X")) for k in range(7)]), "Wheel", "Accent")

    # On the side of the tyre, for the coupe's and for the pickup's.
    for kind, rows in (("A", ((0.272, 0.1125), (0.312, 0.1165), (0.336, 0.1005))), ("B", ((0.276, 0.1385), (0.306, 0.1485), (0.345, 0.1460)))):
        def wall(r):
            return float(np.interp(r, [p[0] for p in rows], [p[1] for p in rows]))

        def band(low, high, material, up=0.0016):
            verts, faces, n, steps = [], [], 72, [low, (low + high) / 2, high]
            for k in range(n):
                a = 2 * math.pi * k / n
                verts += [(wall(r) + up, r * math.cos(a), r * math.sin(a)) for r in steps]
            for k in range(n):
                j = (k + 1) % n
                faces += [(k * 3 + i, j * 3 + i, j * 3 + i + 1, k * 3 + i + 1) for i in range(2)]
            obj = add_mesh("Band", verts, faces)
            if sum(p.normal.x for p in obj.data.polygons) < 0:
                obj.data.flip_normals()
            keep(obj, "Wheel" + kind, material)
        lo, hi = (0.277, 0.309) if kind == "A" else (0.281, 0.322)
        with option("tires.white"):
            band(lo, hi, "White")
        with option("tires.red"):
            band(lo + 0.010, lo + 0.018, "Red")
        with option("tires.pink"):
            band(lo + 0.004, lo + 0.022, "Pink")
        with option("tires.glow"):
            band(lo + 0.006, lo + 0.018, "Glow")
        with option("tires.letters"):
            tall, mid = 0.026 if kind == "A" else 0.032, (lo + hi) / 2 + 0.002
            pieces = []
            for start in (0, math.pi):
                run = lettering.words("SLIPSTREAM", tall, "dela", 1.12, 0.10)
                for l in run:
                    x = l.centroid.x
                    turn = start - x / mid
                    for p in lettering.whole(translate(l, -x, mid)):
                        q = prism(p.simplify(0.0005), "x", wall(mid) - 0.002, wall(mid) + 0.0022, "l")
                        pieces.append(moved(q, Matrix.Rotation(-turn, 4, "X")))
            obj = fix_normals(join("Letters", *pieces))
            keep(obj, "Wheel" + kind, "White")
    lines = write(f"src/shared/{SHARED}", finished(), True)
    print("shared", len(lines), "meshes")
    json.dump(lines, open("tools/.fleet/extras.json", "w"))


# ---------------------------------------------------------------- Made to measure

FOLDERS = {"coupe": "CarMesh"}
NOTES = {  # what cannot be measured. wheels: which tyre it has. off: shelves it does not have
    "coupe": dict(axles=(1.51, -1.26), radius=0.35, off=()),
    "truck": dict(axles=(1.79, -1.79), radius=0.405, off=("spoiler", "canards", "skirts", "diffuser", "tail")),
    "lorry": dict(off=("spoiler", "canards", "skirts", "diffuser", "tail", "sticker", "mascot", "flaps", "lashes")),
    "offroad": dict(off=("canards", "skirts", "diffuser")),
    "roadster": dict(off=("topper",)),
    "rally": dict(off=("flaps",), low_tail=0.33),
}


def run(name, picture=None):
    folder = FOLDERS.get(name, name.capitalize() + "Mesh")
    path = f"src/shared/{folder}/Manifest.luau"
    text = open(path).read()
    if MARK in text:  # from last time
        a, b = text.index(MARK), text.index("\t},\n\tpivots")
        for m in re.finditer(r'name = "([^"]+)"([^\n]*)', text[a:b]):
            if "from =" not in m[2]:
                os.remove(f"src/shared/{folder}/{m[1]}.luau")
        text = text[:a] + text[b:]
        open(path, "w").write(text)
    notes = NOTES.get(name, {})
    off = notes.get("off", ())
    data = json.load(open(f"tools/.fleet/{name}.json")) if os.path.exists(f"tools/.fleet/{name}.json") else {}
    axles, radius = notes.get("axles") or data["axles"], notes.get("radius") or data["wheel"]

    # The car as it stands there, without anything bolted on.
    basic = {"bumper.front", "panel.whole", "face.stock", "arches.stock", "diffuser.stock"}
    verts, tris, kinds, groups = [], [], [], []
    lamps = {}
    rubber = None
    for m in re.finditer(r'\{ name = "([^"]+)", group = "([^"]+)", material = "([^"]+)"([^\n]*)\}', text):
        fitted = re.search(r'option = "([^"]+)"', m[4])
        if m[1] == "Wheel_Rubber":
            rubber = m[4]
        if "from =" in m[4] or (fitted and fitted[1] not in basic) or m[2] not in ("Body", "Hood", "Boot", "DoorLeft", "DoorRight", "PopLeft", "PopRight"):
            continue
        points, normals, faces = fleet_render.decode(folder, m[1])
        if m[3] == "Headlight" and not fitted:
            lamps.setdefault(m[2], []).extend((Vector((p[0], p[1], -p[2])), Vector((n[0], n[1], -n[2]))) for p, n in zip(points, normals))
        base = len(verts)
        verts += [(p[0], p[1], -p[2]) for p in points]
        for a, b, c in faces:
            tris.append((base + a, base + c, base + b))
            kinds.append(m[3])
            groups.append(m[2])
    tree = BVHTree.FromPolygons(verts, tris)
    low, high = np.min(verts, 0), np.max(verts, 0)

    def ray(at, way):
        hit, normal, i, _ = tree.ray_cast(Vector(at), Vector(way))
        return (hit, normal, kinds[i], groups[i]) if hit else (None, None, None, None)
    down = lambda x, z, y=5: ray((x, y, z), (0, -1, 0))
    top = lambda x, z: (down(x, z)[0] or Vector((x, float(low[1]), z))).y
    end = lambda x, y, way: (ray((x, y, 9 * way), (0, 0, -way))[0] or Vector((x, y, float(high[2] if way > 0 else low[2])))).z
    side = lambda y, z: (ray((3, y, z), (-1, 0, 0))[0] or Vector((float(high[0]) * 0.9, y, z))).x
    has = lambda group: f'group = "{group}"' in text

    # The roof: where it is highest along the middle, and as far each way as it stays nearly that high.
    zs = np.arange(low[2] + 0.1, high[2] - 0.1, 0.02)
    tops = np.array([top(0, z) for z in zs])
    roof = float(tops.max())
    flat_ = zs[tops > roof - 0.035]
    roof_rear, roof_front = float(flat_.min()), float(flat_.max())
    middle = roof_rear + (roof_front - roof_rear) * 0.62
    half = 0.0
    for x in np.arange(0.05, 1.3, 0.01):
        if top(x, middle) < roof - 0.075:
            break
        half = float(x)
    is_gate = name in ("hatch", "van", "offroad", "kei", "wagon", "rally")  # no lid at the back: things go on the roof's edge
    print(f"{name}: roof {roof:.2f} from {roof_rear:.2f} to {roof_front:.2f}, half {half:.2f}, {'gate' if is_gate else 'lid'}")
    lines = []

    def lend(options, moves, group, only=None, size=(1, 1, 1), tag=""):
        """Entries for shared meshes. moves: one for each copy; a mirrored copy is turned round."""
        for mesh, own, material, fitted in json.load(open("tools/.fleet/extras.json")):
            if own not in options or (only and not fitted.startswith(only)):
                continue
            for i, move in enumerate(moves):
                turned = len(move) > 3 and move[3]
                lines.append(f'\t\t{{ name = "Extra{i or ""}_{mesh}", group = "{group}", material = "{material}", option = "{fitted}", from = "{SHARED}", mesh = "{mesh}"'
                             + (f", size = vector.create({size[0]:.4g}, {size[1]:.4g}, {size[2]:.4g})" if tuple(size) != (1, 1, 1) else "")
                             + (f", move = vector.create({move[0]:.4g}, {move[1]:.4g}, {move[2]:.4g})" if any(move[:3]) else "") + (", turned = true" if turned else "") + " },\n")

    # --- Toys ---
    ze = roof_front - 0.10 if roof_front - roof_rear > 0.3 else middle
    pair = ("topper.ears", "topper.bunny", "topper.horns")
    for one in pair if "topper" not in off else ():
        x = half * (0.72 if one != "topper.bunny" else 0.42)
        lend(("Top",), [(x, top(x, ze), ze)], "Body", one)
        lend(("TopLeft",), [(-x, top(x, ze), ze)], "Body", one)
    for one in ("topper.halo", "topper.bow", "topper.duck", "topper.mushroom", "topper.sign", "topper.crown") if "topper" not in off else ():
        z = middle if one != "topper.sign" else max(middle, roof_front - 0.30)
        lend(("Top",), [(0, min(top(sx, z + d) for sx in (-0.12, 0, 0.12) for d in (-0.08, 0.08)) + 0.004, z)], "Body", one)
    za = roof_rear + 0.06 if name != "lorry" else roof_rear + 0.2
    xa = min(half * 0.80, 0.42)
    if name == "roadster":  # on the deck behind the seats
        xa, za = 0.60, -1.02
    lend(("Aerial",), [(xa, top(xa, za), za)], "Body")
    if name == "coupe":
        dash = None
        for size in (1.0, 0.85, 0.7):
            for x0 in (0.0, -0.10, -0.20, -0.30):
                for z in np.arange(0.95, 0.35, -0.01):  # wherever there is a flat bit of dashboard under the glass
                    spots = [(x0 + x, z + d) for x in (-0.045 * size, 0.045 * size) for d in (-0.045 * size, 0.045 * size)]
                    points = [inside_top(*q) for q in spots]
                    if None in points or max(points) - min(points) > 0.016 or max(points) < 0.75:
                        continue
                    if not dash and max(points) + 0.11 * size < min(top(*q) for q in spots) - 0.035:
                        dash = (x0, max(points), float(z), size)
        assert dash, "no room on the dashboard"
        print("dash", dash)
    elif name == "truck":
        dash = (0.0, 1.150, 0.79, 1.0)
    else:
        y, z = data["dog"]
        size = float(re.search(r'plush\.dog".*?size = vector.create\(([\d.]+)', text)[1]) if re.search(r'plush\.dog"[^\n]*size = ', text) else 1.0
        dash = (0.0, y, z, size)
    lend(("Dash",), [(dash[0], dash[1], dash[2])], "Body", size=(dash[3],) * 3)
    wheel_z = {"coupe": 0.30, "truck": 0.49}.get(name) or -data["wheelAt"][2]
    zc = wheel_z + 0.02
    lend(("Charm",), [(0, top(0, zc) - 0.075, zc)], "Body")
    if "mascot" not in off:
        # On the last of the hood that lies flat.
        z = next(z for z in np.arange(high[2] - 0.05, 0, -0.01) if (lambda h: h[0] and h[1].y > 0.90 and h[3] == "Hood")(down(0, z))) - 0.09
        lend(("Mascot",), [(0, top(0, z), z)], "Hood")
    lid = None
    if not is_gate and name not in ("truck", "lorry"):
        z = next(z for z in np.arange(low[2] + 0.01, 0, 0.01) if (lambda h: h[0] and h[1].y > 0.80 and h[3] == "Boot")(down(0, z)))
        lid = z
    if "tail" not in off:
        if is_gate:
            z = roof_rear + 0.05
            lend(("Tail",), [(0, top(0, z), z)], "Body")
        else:
            lend(("Tail",), [(0, top(0, lid + 0.12), lid + 0.12)], "Boot")

    # --- Wheels ---
    grown = re.search(r"size = vector.create\(([\d.]+), ([\d.]+)", rubber or "")
    size = (float(grown[1]), float(grown[2]), float(grown[2])) if grown else (1, 1, 1)
    is_truck = name == "truck" or 'from = "TruckMesh"' in (rubber or "")
    lend(("Wheel",), [(0.030 * size[0] if is_truck else 0, 0, 0)], "Wheel", size=size)
    lend(("WheelB" if is_truck else "WheelA",), [(0, 0, 0)], "Wheel", size=size)

    # --- What follows the shape of the car ---
    back = "Boot"
    bottom = float(min(v[1] for v in verts if abs(v[2]) < 0.4))
    if "spoiler" not in off:
        if is_gate:
            edge = roof_rear + 0.02
            span, lift = half * 0.95, 0.09
            if name == "offroad":
                span = half * 0.9
        else:
            edge = lid + 0.03
            span, lift = 0.0, 0.17
            for x in np.arange(0.05, 1.1, 0.01):
                hit = down(x, edge + 0.03)
                if not hit[0] or hit[3] != "Boot" or hit[1].y < 0.6:
                    break
                span = float(x)
            span *= 0.96
        ground = lambda x: top(min(max(x, -span), span), edge + 0.03)
        wide = min(max(abs(side(0.62, axles[1])), span) * 0.98, 0.95)

        def plank(label, y0, z0, chord, reach, material, thick=0.022, kick=0.035):
            keep(cage(label, 9, [0, 1], [-1, -0.5, 0, 0.6, 1], lambda a, b, c: (a * reach, y0 + b * thick * (1 - 0.6 * abs(c)) + kick * max(0, -c) ** 1.5 - 0.010 * (1 - c * c), z0 + c * chord / 2), 2), back, material)

        def feet(y0, z0, chord, x):
            made = []
            for s in (-1, 1):
                yb = ground(s * x)
                made.append(soft(prism(Polygon([(edge + 0.10, yb - 0.014), (edge - 0.02, yb - 0.014), (z0 - chord * 0.16, y0 + 0.008), (z0 + chord * 0.24, y0 + 0.008)]), "x", s * x - 0.007, s * x + 0.007, "Foot"), 0.002, 1))
            keep(join("Feet", *made), back, "PlasticGloss")
        with option("spoiler.double"):  # one wing over another
            base = max(ground(0), ground(span * 0.6))
            y1, y2, z0 = base + lift + 0.04, base + lift + 0.19, edge - 0.07
            plank("Lower", y1, z0 + 0.03, 0.22, span * 1.02, "Paint")
            plank("Upper", y2, z0 - 0.03, 0.17, span * 1.02, "Paint")
            keep(join("Plates", *[prism(rounded([(z0 + 0.15, y1 - 0.05), (z0 + 0.12, y2 + 0.01), (z0 + 0.02, y2 + 0.055), (z0 - 0.16, y2 + 0.065), (z0 - 0.12, y1 - 0.05)], 0.015), "x", *sorted((s * span * 1.02, s * (span * 1.02 + 0.010))), "p") for s in (-1, 1)]), back, "Accent")
            feet(y1, z0 + 0.03, 0.22, span * 0.62)
        with option("spoiler.drag"):  # for quarter miles
            base = max(ground(0), ground(span * 0.6))
            y0, z0 = base + lift + (0.22 if not is_gate else 0.14), edge - 0.20
            plank("Drag", y0, z0, 0.36, wide * 0.92, "PlasticGloss", 0.020, 0.075)
            keep(join("Plates", *[prism(rounded([(z0 + 0.24, y0 - 0.13), (z0 + 0.24, y0 + 0.03), (z0 - 0.05, y0 + 0.12), (z0 - 0.24, y0 + 0.17), (z0 - 0.24, y0 - 0.10)], 0.02), "x", *sorted((s * wide * 0.92, s * (wide * 0.92 + 0.010))), "p") for s in (-1, 1)]), back, "Paint")
            made = []
            for s in (-1, 1):
                for x, z1 in ((0.18, z0 + 0.12), (0.18, z0 - 0.10)):
                    made.append(tube("strut", [(s * x, ground(s * x) - 0.012, edge + 0.07 if z1 > z0 else edge), (s * x, y0 + 0.004, z1)], 0.010, 10))
            keep(join("Struts", *made), back, "Chrome")
        with option("spoiler.swoop"):  # one bent piece from side to side
            def arch_(a, b, c):
                x = a * span * 1.0
                rise = (1 - abs(a) ** 5) * (lift + 0.02)
                t = (c + 1) / 2
                foot_ = abs(a) ** 6
                return x, ground(x) - 0.014 + rise + b * (0.026 + 0.02 * foot_) + 0.022 * (1 - t) ** 2, edge + 0.03 - (0.075 + 0.05 * (1 - foot_)) + (c * (0.080 + 0.035 * foot_))
            obj = cage("Swoop", 17, [0, 1], [-1, -0.4, 0.4, 1], arch_, 2)
            keep(obj, back, "Paint")
        with option("spoiler.fins"):  # one tall and two small
            made = []
            for x, k in ((0, 1.0), (-span * 0.72, 0.62), (span * 0.72, 0.62)):
                yb = ground(x) - 0.014
                made.append(soft(prism(Polygon([(edge + 0.36 * k, yb), (edge + 0.10 * k, yb + 0.17 * k), (edge - 0.09 * k, yb + 0.21 * k), (edge - 0.10 * k, yb + 0.185 * k), (edge - 0.01, yb)]), "x", x - 0.007, x + 0.007, "Fin"), 0.003, 1))
            keep(join("Fins", *made), back, "PlasticGloss")
    if "canards" not in off:
        def dive(ys):
            made = []
            for s in (-1, 1):
                for y in ys:
                    z1 = end(side(y, axles[0] + radius + 0.12) * 0.70, y, 1) - 0.03
                    z0 = axles[0] + radius + 0.11
                    if z1 - z0 < 0.14:
                        z1 = z0 + 0.14
                    line = [(side(y, z), z) for z in np.linspace(z0, z1, 9)]
                    poly = Polygon([(x - 0.03, z) for x, z in line] + [(x + 0.085 * math.sin(math.pi * (0.10 + 0.55 * i / 8)), z) for i, (x, z) in reversed(list(enumerate(line)))]).buffer(0)
                    piece = soft(prism(poly, "y", y, y + 0.008, "Dive"), 0.002, 1)
                    for v in piece.data.vertices:  # the back edge kicks up
                        t = (z1 - v.co.z) / (z1 - z0)
                        v.co.y += 0.055 * t * t
                    piece.data.update()
                    made.append(piece if s > 0 else mirror(piece, "Dive"))
            keep(join("Dives", *made), "Body", "PlasticGloss")
        with option("canards.one"):
            dive([bottom + 0.20])
        with option("canards.two"):
            dive([bottom + 0.15, bottom + 0.26])
    z_front, z_rear = axles[0] - radius - 0.10, axles[1] + radius + 0.10
    if "skirts" not in off:
        with option("skirts.race"):  # a blade with teeth
            y = bottom + 0.09
            line = [(side(y, z) + 0.055, z) for z in np.linspace(z_rear, z_front, 15)]
            blade = soft(prism(Polygon(line + [(x - 0.19, z) for x, z in line[::-1]]).buffer(0), "y", bottom - 0.050, bottom - 0.034, "Blade"), 0.004, 1)
            fins = []
            for z in np.linspace(z_rear + 0.06, z_rear + 0.34, 3):
                x = side(y, z)
                fins.append(soft(prism(Polygon([(z + 0.13, bottom - 0.040), (z - 0.04, bottom - 0.040), (z - 0.055, bottom + 0.075), (z - 0.015, bottom + 0.075)]), "x", x + 0.034, x + 0.042, "Fin"), 0.002, 1))
            right = join("Right", blade, *fins)
            keep(join("RaceSkirts", right, mirror(right, "Left")), "Body", "PlasticGloss")
    if "diffuser" not in off:
        with option("diffuser.glow"):  # with a light in every channel
            y = notes.get("low_tail") or min(v[1] for v in verts if v[2] < low[2] + 0.25 and abs(v[0]) < 0.4) + 0.05
            zt = min(end(x, y + 0.05, -1) for x in (-0.3, 0, 0.3))
            tray = prism(Polygon([(zt - 0.055, y + 0.075), (zt - 0.055, y + 0.058), (zt + 0.40, y - 0.055), (zt + 0.40, y - 0.040)]), "x", -0.50, 0.50, "tray")
            fins = [prism(Polygon([(zt - 0.075, y + 0.075), (zt - 0.085, y - 0.055), (zt + 0.38, y - 0.075), (zt + 0.38, y - 0.045)]), "x", x - 0.005, x + 0.005, "fin") for x in np.linspace(-0.48, 0.48, 5)]
            keep(join("GlowTray", tray, *fins), "Body", "PlasticGloss")
            keep(join("GlowTubes", *[tube("t", [(x, y + 0.050 + 0.0, zt - 0.045), (x, y - 0.018, zt + 0.22)], 0.007, 8) for x in np.linspace(-0.36, 0.36, 4)]), "Body", "Glow")
    if "flaps" not in off:
        with option("flaps.rally"):
            made = []
            for z in axles:
                zf = z - radius - 0.055
                x1 = side(0.30 + (0.18 if radius > 0.38 else 0), z - radius - 0.20) - 0.012
                y1 = max(radius * 0.92, bottom + 0.08)
                for s in (-1, 1):
                    flap = soft(prism(rounded([(x1 - 0.235, 0.085), (x1, 0.085), (x1, y1), (x1 - 0.235, y1)], 0.02), "z", zf - 0.006, zf, "Flap"), 0.002, 1)
                    for v in flap.data.vertices:
                        v.co.z -= 0.045 * max(0, 1 - (v.co.y - 0.085) / (y1 - 0.085))
                    made.append(flap if s > 0 else mirror(flap, "Flap"))
            keep(join("Flaps", *made), "Body", "Accent")

    # --- Lashes, along the upper edge of every lamp ---
    if "lashes" not in off:
        def lashes(long, count, curl):
            for group, points in lamps.items():
                for s in (-1, 1):
                    own = [(p, n) for p, n in points if p.x * s > 0.02 and p.y < roof - 0.15]
                    if not own:
                        continue
                    outer = max(abs(p.x) for p, _ in own)
                    own = [(p, n) for p, n in own if abs(p.x) > outer - 0.30]
                    # Where the glass looks. The lamps of the coupe lie on their backs until they are switched on.
                    n = sum((n for _, n in own if n.z > 0.2 or n.y > 0.5), Vector())
                    n = Vector((0, n.y, n.z)).normalized() if group.startswith("Pop") else Vector((0, 0, 1))
                    up = Vector((0, n.z, -n.y))
                    lo, hi = min(p.x * s for p, _ in own), max(p.x * s for p, _ in own)
                    made = []
                    for t in np.linspace(0.12, 0.98, count):
                        x = lo + (hi - lo) * t
                        near = sorted(own, key=lambda q: abs(q[0].x * s - x))[:14]
                        tip = max(near, key=lambda q: q[0].dot(up))[0]
                        root = Vector((x * s, 0, 0)) + up * tip.dot(up) + n * max(q[0].dot(n) for q in near)
                        reach = long * (0.70 + 0.45 * t)
                        fan = s * (t - 0.35) * 0.9
                        line = [root - n * 0.012] + [root + n * reach * (0.75 * k) + up * reach * (0.15 * k + curl * k * k) + Vector((1, 0, 0)) * fan * reach * k for k in (0.25, 0.5, 0.75, 1.0)]
                        for i in range(4):
                            made.append(tube("l", [line[i], line[i + 1]], 0.0062 * (1 - i * 0.22), 6))
                    keep(join("Lashes", *made), group, "Trim")
        with option("lashes.short"):
            lashes(0.075, 5, 0.75)
        with option("lashes.long"):
            lashes(0.135, 7, 0.95)

    # --- Words on the back ---
    if "sticker" not in off:
        def spot(w, h):
            """The place on the back that is smooth paint all over, looks most straight back and is off to one side."""
            best = None
            for y in np.arange(0.36, 1.12, 0.02):
                for x in np.arange(-0.62, 0.63, 0.04):
                    hits = [ray((x + a * w / 2, y + b * h / 2, -9), (0, 0, 1)) for a in np.linspace(-1, 1, 7) for b in np.linspace(-1, 1, 5)]
                    if any(q[0] is None or q[2] != "Paint" or q[1].z > -0.55 for q in hits):
                        continue
                    if len({q[3] for q in hits}) > 1:
                        continue
                    depth = [q[0].z for q in hits]
                    cost = (max(depth) - min(depth)) * 4 + abs(abs(x) - 0.40) + (0 if x < 0 else 0.03) + abs(y - 0.72) * 0.6
                    if best is None or cost < best[0]:
                        best = (cost, x, y, hits[17][3])
            return best
        for label, rows, paper, ink in STICKERS:
            found = None
            for tall in (0.085, 0.070, 0.058, 0.048, 0.040):
                letters = []
                for i, row in enumerate(rows):
                    h = tall * (0.62 if len(rows) == 1 else 0.36)
                    y = 0 if len(rows) == 1 else (0.22 - 0.44 * i) * tall
                    letters += [translate(l, 0, y) for l in lettering.words(row, h, "dela", 1.0, 0.05)]
                x0, _, x1, _ = unary_union(letters).bounds
                w, h = x1 - x0 + tall * 0.45, tall
                found = spot(w, h)
                if found:
                    break
            assert found, (name, label)
            _, x, y, group = found
            skin = lambda px, py: end(px, py, -1)
            with option(label):
                n = 24
                verts_, faces_ = [], []
                for i in range(n + 1):
                    for j in range(5):
                        px, py = x + w * (i / n - 0.5), y + h * (j / 4 - 0.5)
                        verts_.append((px, py, skin(px, py) - 0.0022))
                for i in range(n):
                    for j in range(4):
                        a = i * 5 + j
                        faces_.append((a, a + 1, a + 6, a + 5))
                sheet = add_mesh("Sticker", verts_, faces_)
                if sum(p.normal.z for p in sheet.data.polygons) > 0:
                    sheet.data.flip_normals()
                keep(sheet, group, paper)
                pieces = []
                for l in letters:
                    for p in lettering.whole(l):
                        pieces.append(prism(translate(p.simplify(0.0004), x, y), "z", -0.0012, 0.0012, "l"))
                words_ = join("Words", *pieces)
                for v in words_.data.vertices:
                    v.co.z += skin(v.co.x, v.co.y) - 0.0030
                keep(fix_normals(words_), group, ink)

    made = write(f"src/shared/{folder}", finished(), False)
    for mesh, group, material, fitted in made:
        lines.append(f'\t\t{{ name = "{mesh}", group = "{group}", material = "{material}", option = "{fitted}" }},\n')
    text = open(path).read()
    open(path, "w").write(text.replace("\t},\n\tpivots", MARK + "".join(lines) + "\t},\n\tpivots", 1))
    print(f"{name}: {len(made)} made to measure, {len(lines) - len(made)} shared")


STICKERS = (
    ("sticker.boost", ("BABY ON BOOST",), "Yellow", "Trim"),
    ("sticker.honk", ("HONK IF PARTS", "FALL OFF"), "White", "Red"),
    ("sticker.cat", ("MY CAT PAID", "FOR THIS CAR"), "Pink", "Trim"),
    ("sticker.slow", ("SLOW IS A", "SPEED TOO"), "Trim", "White"),
    ("sticker.draft", ("DRAFT ME",), "Red", "White"),
)


def inside_top(x, z):
    """How high the coupe's dashboard is there."""
    if not hasattr(inside_top, "tree"):
        verts, tris = [], []
        for part in ("Body_Interior", "Body_InteriorMid"):
            points, _, faces = fleet_render.decode("CarMesh", part)
            base = len(verts)
            verts += [(p[0], p[1], -p[2]) for p in points]
            tris += [tuple(base + i for i in f) for f in faces]
        inside_top.tree = BVHTree.FromPolygons(verts, tris)
    hit = inside_top.tree.ray_cast(Vector((x, 1.02, z)), Vector((0, -1, 0)))[0]
    return hit.y if hit else None


if NAME == "shared":
    shared()
else:
    run(NAME)
