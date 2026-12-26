"""Models the buildings, trees, street furniture and debris, and writes them as Luau modules.

Run from the repo root:  python3 tools/props.py
Needs: pip install numpy bpy

Metres, y up. Everything stands on y = 0 at x = z = 0; +z faces the road.
Buildings are in tools/city.py, trees in tools/plants.py, the sights in tools/places.py.
"""
import base64
import math
import os
import random

import numpy as np

import city  # noqa: F401  they register what they build
import places  # noqa: F401
import plants
from kit import Kit, encode, merged, props, shade

OUT = "src/shared/PropMesh"
# Too small or too thin to need soft shading.
FLAT = {"LeavesA", "LeavesB", "Grit", "Rubble", "Litter", "GrassTuft", "Manhole", "Drain", "Branch", "TreeRound", "TreeWide", "TreeSmall", "TreeBloom", "Pine", "PineTall", "Bush", "RockA", "RockB", "SeaRock", "Ship", "SailBoat", "Stadium", "WindTurbine", "Crane", "TunnelLight", "TunnelFan"}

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
    plants.clump(planter, (x, 0.74, 0), 0.42, random.Random(90 + i), 60, 0.2, ("Leaves", "LeavesLight"), 0.85)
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


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        os.remove(os.path.join(OUT, f))
    total, size = 0, 0
    lines = ["--!strict\n-- Written by tools/props.py. Colliders are {sx, sy, sz, x, y, z} in metres.\nreturn {\n"]
    for name, kit in props.items():
        chunks = {}
        count = 0
        light = shade(kit, floor=not name.endswith(("Middle", "Roof"))) if name not in FLAT else None
        for material, tris in merged(kit).items():
            data, n = encode(tris, light)
            count += n
            chunks[material] = base64.b64encode(data).decode()
        body = "return {\n" + "".join(f'\t["{m}"] = "{t}",\n' for m, t in sorted(chunks.items())) + "}\n"
        assert len(body) < 195000, (name, len(body))
        with open(f"{OUT}/{name}.luau", "w") as f:
            f.write(body)
        total += count
        size += len(body)
        boxes = ", ".join("{ " + ", ".join(f"{v:g}" for v in c) + " }" for c in kit.colliders)
        lines.append(f"\t{name} = {{ {boxes} }},\n" if boxes else f"\t{name} = {{}},\n")
        print(f"{name:16} {count:6} triangles  {len(chunks)} materials")
    city.write_styles("src/shared/Road/Buildings.luau", places.PLACES)
    lines.append("} :: { [string]: { { number } } }\n")
    with open(f"{OUT}/Manifest.luau", "w") as f:
        f.writelines(lines)
    print("total", total, "triangles,", size // 1024, "KB")
