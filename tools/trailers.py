"""Models the trailers and writes them to src/shared/TrailerMesh.

Run from the repo root, after fleet.py hatch:  python3 tools/trailers.py [preview_folder]
Metres. The middle is on the ground under the coupling; x right, y up, z ahead, so a trailer lies along -z. The sizes are
those in src/shared/Garage/Trailers.luau.
"""
import math
import random
import re
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import car_export
import shaping
from shaping import *
import borrow

borrow.take(globals(), "soft", "moved", "bar", "bent")
car_export.OUT = "src/shared/TrailerMesh"
RED = "TailLight"


def lamps(group, z, half, y):
    for s, side in ((1, "Right"), (-1, "Left")):
        keep(box("Tail", (0.16, 0.10, 0.03), (s * (half - 0.12), y, z), 0.008, 1), group, "TailLight")
        keep(box("Turn", (0.10, 0.10, 0.03), (s * (half - 0.27), y, z), 0.008, 1), group, "Indicator" + side)
    keep(box("Plate", (0.44, 0.115, 0.012), (0, y - 0.02, z), 0.003, 1), group, "Plate")


def drawbar(group, to, half, y=0.45):
    """Two rails that meet at the coupling, a jockey wheel and a chain."""
    for s in (-1, 1):
        keep(bar("Rail", [(s * 0.035, y - 0.045, -0.16), (s * half, y - 0.045, to)], 0.038), group, "Metal")
    keep(soft(box("Coupling", (0.10, 0.085, 0.26), (0, y + 0.012, -0.05)), 0.02, 2), group, "PlasticGloss")
    keep(join("Jockey", cylinder("p", 0.024, 0.12, 0.72, "y", (0.13, 0, -0.46), 12), cylinder("w", 0.085, -0.03, 0.03, "x", (0.13, 0.20, -0.46), 18, 0.01), box("h", (0.13, 0.015, 0.015), (0.18, 0.72, -0.46))), group, "Metal")


def fender(group, z, half, r, wide=0.24, material="PlasticGloss"):
    for s in (-1, 1):
        ring = [(z + (r + 0.07) * math.cos(t), r + (r + 0.07) * math.sin(t)) for t in np.linspace(0.05, math.pi - 0.05, 17)]
        inner = [(z + (r + 0.05) * math.cos(t), r + (r + 0.05) * math.sin(t)) for t in np.linspace(math.pi - 0.05, 0.05, 17)]
        keep(prism(Polygon(ring + inner), "x", *sorted((s * (half - wide), s * half)), "Fender"), group, material)


def wheel(group, radius, half, dual):
    """At the middle, its outside to +x."""
    rim = radius * (0.60 if dual else 0.62)
    for off in ((0, -0.36) if dual else (0,)):
        x0, x1 = off - half, off + half
        keep(lathe("Tire", [(rim, x0 + 0.015), (radius * 0.90, x0), (radius * 0.985, x0 + half * 0.25), (radius, x0 + half * 0.6), (radius, x1 - half * 0.6), (radius * 0.985, x1 - half * 0.25), (radius * 0.90, x1), (rim, x1 - 0.015)], "x", (0, 0, 0), 32, closed=True), group, "Rubber")
        for k in range(4):
            x = x0 + (x1 - x0) * (k + 1) / 5
            keep(lathe("Groove", [(radius + 0.0015, x - 0.005), (radius + 0.0015, x + 0.005)], "x", (0, 0, 0), 32), group, "Trim")
    keep(lathe("Rim", [(rim, half - 0.015), (rim * 0.94, half - 0.02), (rim * 0.88, half * (0.2 if dual else 0.5)), (rim * 0.45, half * (0.1 if dual else 0.7)), (rim * 0.42, half * (0.75 if dual else 0.85)), (0.0005, half * (0.8 if dual else 0.9))], "x", (0, 0, 0), 32), group, "Rim")
    keep(join("Bolts", *[cylinder("b", radius * 0.035, half * (0.1 if dual else 0.7), half * (0.25 if dual else 0.8), "x", (0, math.cos(a) * rim * 0.62, math.sin(a) * rim * 0.62), 6) for a in np.linspace(0, 2 * math.pi, 9 if dual else 6)[:-1]]), group, "Chrome")


def crate(at, size, turn=0.0):
    a = size
    made = [box("c", (a * 0.94, a * 0.94, a * 0.94), (0, a / 2, 0))]
    e = a * 0.10
    for x in (-1, 1):
        for z in (-1, 1):
            made.append(box("e", (e, a, e), (x * (a - e) / 2, a / 2, z * (a - e) / 2)))
        for y in (0, 1):
            made.append(box("e", (e, e, a), (x * (a - e) / 2, e / 2 + y * (a - e), 0)))
            made.append(box("e", (a, e, e), (0, e / 2 + y * (a - e), x * (a - e) / 2)))
    m = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Y")
    return [moved(p, m) for p in made]


# ---------------------------------------------------------------- Utility
G = "utility"
drawbar(G, -1.35, 0.62)
W, Z0, Z1, D = 0.80, -1.25, -4.0, 0.52
keep(box("Bed", (W * 2, 0.05, Z0 - Z1), (0, D, (Z0 + Z1) / 2)), G, "Metal")
keep(join("Planks", *[box("p", (W * 2 - 0.06, 0.02, 0.17), (0, D + 0.035, z)) for z in np.arange(Z1 + 0.12, Z0 - 0.05, 0.19)]), G, "Wood")
for s in (-1, 1):
    keep(box("Side", (0.045, 0.36, Z0 - Z1), (s * W, D + 0.20, (Z0 + Z1) / 2), 0.006, 1), G, "Paint")
    keep(join("Posts", *[box("p", (0.03, 0.38, 0.05), (s * (W + 0.03), D + 0.19, z)) for z in np.linspace(Z1 + 0.05, Z0 - 0.05, 5)]), G, "Metal")
for z in (Z0, Z1):
    keep(box("End", (W * 2 + 0.04, 0.36, 0.045), (0, D + 0.20, z), 0.006, 1), G, "Paint")
keep(cylinder("Axle", 0.035, -0.75, 0.75, "x", (0, 0.29, -2.65), 10), G, "Metal")
fender(G, -2.65, 0.98, 0.29, 0.17)
lamps(G, Z1 - 0.04, 0.80, 0.42)
rng = random.Random(3)
light, dark = [], []
for x, z, a, t in ((-0.40, -1.75, 0.62, 0.05), (0.34, -1.72, 0.55, -0.1), (-0.36, -2.50, 0.66, 0.02), (0.38, -2.44, 0.64, 0.12), (-0.38, -3.28, 0.58, -0.06), (0.36, -3.26, 0.68, 0.03)):
    made = crate((x, D + 0.045, z), a, t)
    light.append(made[0])
    dark += made[1:]
made = crate((0.02, D + 0.045 + 0.65, -2.5), 0.5, 0.35)
light.append(made[0])
dark += made[1:]
keep(join("Crates", *light), G, "Wood")
keep(join("Edges", *dark), G, "WoodDark")
keep(join("Straps", *[tube("s", [(-W - 0.02, D + 0.30, z), (-W + 0.05, D + 0.72, z), (0, D + (1.24 if abs(z + 2.5) < 0.2 else 0.76), z), (W - 0.05, D + 0.76, z), (W + 0.02, D + 0.30, z)], 0.014, 6) for z in (-1.75, -2.5, -3.3)]), G, "Accent")

# ---------------------------------------------------------------- Boat
G = "boat"
drawbar(G, -2.4, 0.50)
for s in (-1, 1):
    keep(box("Rail", (0.06, 0.10, 4.2), (s * 0.50, 0.42, -4.4)), G, "Metal")
    keep(join("Bunk", box("b", (0.10, 0.06, 3.2), (s * 0.42, 0.62, -4.5)), *[box("p", (0.05, 0.16, 0.05), (s * 0.45, 0.52, z)) for z in (-3.2, -4.5, -5.8)]), G, "Wood")
keep(join("Ties", *[box("t", (1.0, 0.07, 0.06), (0, 0.41, z)) for z in (-2.6, -3.6, -4.55, -5.6, -6.45)], cylinder("a", 0.035, -0.95, 0.95, "x", (0, 0.32, -4.55), 10), box("w", (0.06, 0.75, 0.06), (0, 0.75, -1.35)), box("w2", (0.22, 0.10, 0.10), (0, 1.12, -1.40))), G, "Metal")
fender(G, -4.55, 1.17, 0.32, 0.22)
lamps(G, -6.55, 1.0, 0.44)


def hull(a, b, c):
    t = (c + 1) / 2  # 0 at the stern, 1 at the bow
    beam = 1.06 * (1 - max(0, (t - 0.45) / 0.55) ** 2.3 * 0.97)
    keel = 0.66 + 0.55 * max(0, (t - 0.5) / 0.5) ** 2.4
    top = 1.42 + 0.22 * t * t
    y = keel + (top - keel) * b
    w = beam * (0.10 + 0.90 * min(1, b * 1.9) ** 0.75) * (1 + 0.05 * b)
    return a * w, y + 0.22 * abs(a) * (1 - b) * 0.9, -6.85 + 5.45 * t + 0.35 * b * t


keep(cage("Hull", 9, [0, 0.25, 0.6, 1], np.linspace(-1, 1, 11), hull, 2), G, "BoatWhite")
keep(cage("Stripe", 9, [0.62, 0.80], np.linspace(-0.98, 0.985, 11), lambda a, b, c: tuple(Vector(hull(a, b, c)) + Vector((a * 0.012, 0, 0))), 2), G, "Paint")
keep(soft(box("Well", (1.55, 0.05, 2.7), (0, 1.47, -5.2)), 0.02, 1), G, "Carpet")
keep(join("Seats", *[soft(box("s", (0.55, 0.42, 0.5), (x, 1.62, z)), 0.05, 2) for x in (-0.42, 0.42) for z in (-4.5,)], *[soft(box("b", (0.55, 0.42, 0.12), (x, 1.92, -4.76)), 0.04, 2) for x in (-0.42, 0.42)], soft(box("bench", (1.5, 0.36, 0.45), (0, 1.60, -6.0)), 0.05, 2)), G, "Accent")
glass = Polygon([(-0.86, -4.05), (-0.62, -3.35), (0, -3.15), (0.62, -3.35), (0.86, -4.05), (0.83, -4.05), (0.60, -3.39), (0, -3.19), (-0.60, -3.39), (-0.83, -4.05)])
keep(prism(glass, "y", 1.55, 1.98, "Screen"), G, "Glass")
keep(cylinder("Wheel", 0.16, -0.012, 0.012, "z", (0.42, 1.78, -3.95), 20), G, "PlasticGloss")
keep(join("Motor", soft(box("m", (0.42, 0.55, 0.62), (0, 1.62, -7.05)), 0.10, 3)), G, "PlasticGloss")
keep(join("Leg", box("l", (0.14, 0.85, 0.24), (0, 1.0, -7.02), 0.03, 2), cylinder("p", 0.13, -7.22, -7.14, "z", (0, 0.66, 0), 3)), G, "Metal")

# ---------------------------------------------------------------- Box
G = "box"
drawbar(G, -1.5, 0.75)
Z0, Z1, W, Y0, Y1 = -1.40, -5.65, 1.08, 0.50, 2.62
nose = Polygon([(-W, Z1), (W, Z1), (W, Z0 - 0.35), (0.55, Z0 + 0.12), (-0.55, Z0 + 0.12), (-W, Z0 - 0.35)])
keep(soft(prism(nose, "y", Y0, Y1, "Shell"), 0.03, 2), G, "Paint")
keep(join("Trims", *[box("t", (0.05, 0.05, Z0 - Z1 - 0.40), (s * (W - 0.005), y, (Z0 - 0.35 + Z1) / 2)) for s in (-1, 1) for y in (Y0 + 0.03, Y1 - 0.03)], *[box("t", (0.06, Y1 - Y0, 0.06), (s * (W - 0.01), (Y0 + Y1) / 2, z)) for s in (-1, 1) for z in (Z1 + 0.02, Z0 - 0.38)]), G, "Metal")
keep(join("Rivets", *[box("r", (0.012, 0.03, 0.03), (s * (W + 0.002), y, z)) for s in (-1, 1) for y in (Y0 + 0.12, Y1 - 0.12) for z in np.arange(Z1 + 0.2, Z0 - 0.4, 0.22)]), G, "Metal")
for x in (-0.53, 0.53):  # doors at the back
    keep(box("Door", (1.0, 1.92, 0.04), (x, Y0 + 1.06, Z1 - 0.01), 0.01, 1), G, "Paint")
keep(join("DoorBars", *[cylinder("b", 0.018, Y0 + 0.10, Y1 - 0.10, "y", (x, 0, Z1 - 0.055), 8) for x in (-0.12, 0.12, -0.80, 0.80)], *[box("h", (0.10, 0.05, 0.05), (x, Y0 + 0.85, Z1 - 0.07)) for x in (-0.12, 0.12)]), G, "Chrome")
keep(box("SideDoor", (0.02, 1.75, 0.80), (W + 0.012, Y0 + 0.98, -2.25), 0.01, 1), G, "Paint")
keep(box("Under", (W * 1.9, 0.10, 4.0), (0, Y0 - 0.05, -3.6)), G, "Trim")
for s in (-1, 1):
    keep(prism(Polygon([(-2.88, 0.36), (-2.95, 0.72), (-3.20, 0.76), (-4.30, 0.76), (-4.55, 0.72), (-4.62, 0.36), (-4.55, 0.36), (-4.48, 0.69), (-3.02, 0.69), (-2.95, 0.36)]), "x", *sorted((s * 0.90, s * 1.20)), "Fender"), G, "PlasticGloss")
lamps(G, Z1 - 0.05, W, 0.42)
keep(join("Markers", *[box("m", (0.10, 0.04, 0.03), (x, Y1 - 0.05, Z1 - 0.05)) for x in (-0.8, 0, 0.8)]), G, "TailLight")

# ---------------------------------------------------------------- Carrier, with a car that has seen better days
G = "carrier"
drawbar(G, -1.9, 0.72)
Z0, Z1 = -1.80, -6.45
for s in (-1, 1):
    keep(box("Track", (0.52, 0.07, Z0 - Z1), (s * 0.76, 0.60, (Z0 + Z1) / 2), 0.01, 1), G, "Metal")
    keep(box("Lip", (0.05, 0.14, Z0 - Z1), (s * 1.02, 0.63, (Z0 + Z1) / 2), 0.008, 1), G, "Paint")
    keep(join("Ramp", box("r", (0.42, 0.05, 1.35), (s * 0.76, 1.22, Z1 + 0.06), rotate_x=1.35), *[box("k", (0.42, 0.03, 0.04), (s * 0.76, 0.75 + k * 0.17, Z1 - 0.03 + 0.03 * k)) for k in range(7)]), G, "Metal")
    keep(prism(Polygon([(-3.50, 0.36), (-3.56, 0.72), (-3.80, 0.76), (-4.90, 0.76), (-5.14, 0.72), (-5.20, 0.36), (-5.13, 0.36), (-5.07, 0.69), (-3.63, 0.69), (-3.57, 0.36)]), "x", *sorted((s * 1.03, s * 1.17)), "Fender"), G, "PlasticGloss")
keep(join("Ties", *[box("t", (2.04, 0.08, 0.10), (0, 0.53, z)) for z in np.linspace(Z0 - 0.05, Z1 + 0.05, 7)], box("post", (0.12, 0.5, 0.14), (0, 0.85, Z0 + 0.02)), cylinder("winch", 0.09, -0.10, 0.10, "x", (0, 1.12, Z0 + 0.02), 14)), G, "Metal")
keep(tube("Rope", [(0, 1.12, Z0), (0, 0.98, Z0 - 0.4), (0, 0.92, Z0 - 0.62)], 0.012, 6), G, "Accent")
lamps(G, Z1 - 0.02, 1.02, 0.46)

# ---------------------------------------------------------------- For the lorry


def chassis(group, back, front=1.0, legs=-3.1, axle=-8.1, deck=1.25):
    for s in (-1, 1):
        keep(box("Beam", (0.14, 0.34, front - back - 0.2), (s * 0.45, deck - 0.24, (front + back) / 2)), group, "Trim")
        keep(join("Leg", box("l", (0.13, 0.62, 0.13), (s * 0.78, deck - 0.40, legs)), box("f", (0.28, 0.03, 0.28), (s * 0.78, deck - 0.72, legs))), group, "Metal")
        keep(join("Guard", *[box("g", (0.04, 0.12, abs(axle) - 1.9 - abs(legs)), (s * 1.18, y, (legs - 0.4 + axle + 1.9) / 2)) for y in (0.62, 0.88)], *[box("p", (0.05, 0.62, 0.06), (s * 1.15, 0.86, z)) for z in np.linspace(legs - 0.5, axle + 2.0, 3)]), group, "Metal")
        for z in (axle - 1.25, axle, axle + 1.25):
            ring = [(z + 0.56 * math.cos(t), 0.5 + 0.56 * math.sin(t)) for t in np.linspace(0.5, math.pi - 0.5, 11)]
            inner = [(z + 0.54 * math.cos(t), 0.5 + 0.54 * math.sin(t)) for t in np.linspace(math.pi - 0.5, 0.5, 11)]
            keep(prism(Polygon(ring + inner), "x", *sorted((s * 0.62, s * 1.22)), "Fender"), group, "PlasticGloss")
        keep(box("Flap", (0.60, 0.45, 0.015), (s * 0.90, 0.48, axle - 1.95)), group, "Rubber")
    keep(join("Cross", *[box("c", (0.9, 0.16, 0.10), (0, deck - 0.24, z)) for z in np.arange(back + 0.6, front - 0.5, 1.3)], *[cylinder("a", 0.07, -1.0, 1.0, "x", (0, 0.5, z), 12) for z in (axle - 1.25, axle, axle + 1.25)], cylinder("pin", 0.045, deck - 0.52, deck - 0.36, "y", (0, 0, 0), 12), box("plate", (1.0, 0.03, 1.2), (0, deck - 0.40, 0))), group, "Metal")
    keep(box("Bumper", (2.36, 0.14, 0.10), (0, 0.58, back + 0.02), 0.01, 1), group, "PlasticGloss")
    lamps(group, back - 0.05, 1.18, 0.60)
    for s in (-1, 1):
        keep(join("Marks", *[box("m", (0.03, 0.06, 0.12), (s * 1.24, deck - 0.06, z)) for z in np.linspace(front - 0.8, back + 0.8, 5)]), group, "Marker")


G = "flat"
chassis(G, -11.55)
keep(box("Deck", (2.44, 0.07, 12.6), (0, 1.215, -5.27)), G, "Metal")
L0, L1, Y = 0.96, -11.24, 1.26
keep(box("Container", (2.34, 2.46, L0 - L1 - 0.1), (0, Y + 1.30, (L0 + L1) / 2)), G, "Paint")
ribs = []
for s in (-1, 1):
    ribs += [box("r", (0.05, 2.24, 0.16), (s * 1.18, Y + 1.30, z)) for z in np.arange(L1 + 0.35, L0 - 0.2, 0.30)]
ribs += [box("r", (0.16, 2.24, 0.05), (x, Y + 1.30, L0 - 0.03)) for x in np.arange(-0.9, 0.95, 0.3)]
ribs += [box("e", (0.15, 2.60, 0.15), (s * 1.16, Y + 1.30, z)) for s in (-1, 1) for z in (L0 - 0.075, L1 + 0.075)]
ribs += [box("e", (0.10, 0.14, L0 - L1), (s * 1.18, y, (L0 + L1) / 2)) for s in (-1, 1) for y in (Y + 0.07, Y + 2.53)]
ribs += [box("e", (2.4, 0.14, 0.10), (0, y, z)) for y in (Y + 0.07, Y + 2.53) for z in (L0 - 0.05, L1 + 0.05)]
keep(join("Ribs", *ribs), G, "Paint")
keep(join("Locks", *[cylinder("b", 0.022, Y + 0.12, Y + 2.48, "y", (x, 0, L1 - 0.03), 8) for x in (-0.85, -0.25, 0.25, 0.85)], *[box("h", (0.24, 0.05, 0.04), (x, Y + 1.05, L1 - 0.05)) for x in (-0.72, -0.13, 0.13, 0.72)]), G, "Chrome")

G = "semibox"
chassis(G, -11.95, 1.1, axle=-8.2)
keep(soft(box("Box", (2.55, 2.72, 13.1), (0, 2.60, -5.40)), 0.03, 2), G, "Paint")
edges = [box("e", (0.05, 0.12, 13.1), (s * 1.27, y, -5.40)) for s in (-1, 1) for y in (1.28, 3.92)]
edges += [box("e", (0.10, 2.72, 0.10), (s * 1.24, 2.60, z)) for s in (-1, 1) for z in (1.12, -11.92)]
keep(join("Edges", *edges), G, "Chrome")
keep(join("Doors", *[cylinder("b", 0.022, 1.3, 3.9, "y", (x, 0, -11.99), 8) for x in (-0.9, -0.25, 0.25, 0.9)], box("line", (0.02, 2.6, 0.02), (0, 2.6, -11.955))), G, "Metal")
keep(soft(box("Cooler", (1.9, 1.7, 0.42), (0, 2.75, 1.32)), 0.05, 2), G, "PlasticGloss")
keep(join("Fan", cylinder("f", 0.45, 1.52, 1.545, "z", (0, 2.85, 0), 24)), G, "Metal")
for s in (-1, 1):
    keep(box("Stripe", (0.012, 0.34, 11.4), (s * 1.278, 2.05, -5.40)), G, "Accent")
    keep(box("Stripe2", (0.012, 0.10, 11.4), (s * 1.278, 2.36, -5.40)), G, "Trim")

G = "tank"
chassis(G, -10.85, 0.9, axle=-7.6, deck=1.20)


def drum(a, b, c):
    z = -4.95 + c * 5.7
    end = max(0, abs(c) - 0.93) / 0.07
    r = 1 - 0.55 * end ** 2.2
    t = (a + 1) * math.pi
    return 1.20 * r * math.sin(t), 2.28 + 1.06 * r * math.cos(t), z


verts, faces, n, m = [], [], 40, 26
stops = np.concatenate([np.linspace(-1, -0.93, 7), np.linspace(-0.93, 0.93, 12)[1:-1], np.linspace(0.93, 1, 7)])
for c in stops:
    verts += [drum(-1 + 2 * k / n, 0, c) for k in range(n)]
for i in range(len(stops) - 1):
    for k in range(n):
        j = (k + 1) % n
        faces.append((i * n + k, i * n + j, (i + 1) * n + j, (i + 1) * n + k))
faces += [tuple(range(n)), tuple(range((len(stops) - 1) * n, len(stops) * n))]
keep(fix_normals(add_mesh("Tank", verts, faces)), G, "Chrome")
for z in np.linspace(-9.6, -0.3, 6):
    keep(join("Hoop", *[tube("h", [(1.215 * math.sin(t), 2.28 + 1.075 * math.cos(t), z) for t in np.linspace(0, 2 * math.pi, 41)], 0.028, 6)]), G, "Metal")
keep(prism(Polygon([(1.02, 1.95), (1.225, 2.05), (1.225, 2.5), (1.12, 2.72), (1.11, 2.72), (1.212, 2.5), (1.212, 2.05), (1.0, 1.95)]), "z", -9.2, -0.7, "Band"), G, "Paint")
keep(prism(Polygon([(-1.02, 1.95), (-1.225, 2.05), (-1.225, 2.5), (-1.12, 2.72), (-1.11, 2.72), (-1.212, 2.5), (-1.212, 2.05), (-1.0, 1.95)]), "z", -9.2, -0.7, "Band"), G, "Paint")
keep(join("Walk", box("w", (0.50, 0.03, 8.8), (0, 3.36, -4.95)), *[cylinder("m", 0.24, 3.34, 3.50, "y", (0, 0, z), 20) for z in (-8.2, -5.0, -1.8)], *[bar("r", [(-0.36, 3.36, z), (-0.36, 3.86, z)], 0.016) for z in np.linspace(-9.2, -0.7, 6)], bar("rail", [(-0.36, 3.86, -9.2), (-0.36, 3.86, -0.7)], 0.02)), G, "Metal")
keep(join("Ladder", *[bar("l", [(x, 1.2, -10.80), (x, 3.4, -10.35)], 0.020) for x in (-0.22, 0.22)], *[box("s", (0.44, 0.03, 0.03), (0, 1.35 + k * 0.30, -10.77 + k * 0.061)) for k in range(7)]), G, "Metal")
keep(join("Valves", *[cylinder("v", 0.075, 0.0, 0.30, "x", (0.95, 1.05, z), 14) for z in (-4.6, -5.0, -5.4)], box("cab", (0.4, 0.45, 1.5), (1.0, 1.10, -5.0), 0.02, 1)), G, "Metal")
for s in (-1, 1):  # what it says about what is inside
    keep(prism(Polygon([(-6.0, 2.0), (-5.72, 2.28), (-6.0, 2.56), (-6.28, 2.28)]), "x", *sorted((s * 1.215, s * 1.235)), "Diamond"), G, "Marker")

wheel("WheelSmall", 0.30, 0.095, False)
wheel("WheelBig", 0.50, 0.150, True)

if __name__ == "__main__":
    merged = finished({"Paint": 1.0})
    car_export.run(merged, {"utility": (0, 0, 0)}, None, "trailers.py")
    # On the carrier stands a hatch without an engine.
    lines = []
    for line in open("src/shared/HatchMesh/Manifest.luau"):
        m = re.search(r'name = "([^"]+)", group = "([^"]+)", material = "([^"]+)"(?:, option = "([^"]+)")?', line)
        if m and "from =" not in line and m[4] in (None, "panel.whole") and m[2] in ("Body", "Hood", "Boot", "DoorLeft", "DoorRight") and m[3] in ("Paint", "Glass", "Rubber", "Trim", "Headlight", "TailLight", "Plastic", "PlasticGloss", "Accent", "Interior", "Seat"):
            lines.append(f'\t\t{{ name = "Old_{m[1]}", group = "carrier", material = "{ {"Paint": "Rust", "Accent": "Rust", "Headlight": "Metal", "TailLight": "Rust"}.get(m[3], m[3]) }", from = "HatchMesh", mesh = "{m[1]}", move = vector.create(0, 0.45, -4.15) }},\n')
    for line in open("src/shared/CarMesh/Manifest.luau"):
        m = re.search(r'name = "(Wheel_[^"]+)", group = "Wheel", material = "([^"]+)"(?:, option = "([^"]+)")?', line)
        if m and m[3] in (None, "wheels.steel"):
            for x, z, turned in ((0.735, 1.28, False), (0.735, -1.25, False), (-0.735, 1.28, True), (-0.735, -1.25, True)):
                lines.append(f'\t\t{{ name = "Old_{m[1]}", group = "carrier", material = "{m[2]}", from = "CarMesh", mesh = "{m[1]}", size = vector.create(0.9, 0.92, 0.92), move = vector.create({x}, {0.35 + 0.45}, {z - 4.15}){", turned = true" if turned else ""} }},\n')
    path = "src/shared/TrailerMesh/Manifest.luau"
    text = open(path).read().replace("\t},\n\tpivots", "".join(lines) + "\t},\n\tpivots", 1)
    open(path, "w").write(text)
