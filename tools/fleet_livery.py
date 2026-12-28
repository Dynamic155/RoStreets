"""Draws the wraps of the cars from fleet.py and writes them to src/shared/Wraps. See livery.py for how one is stored.

Run from the repo root, after fleet.py:  python3 tools/fleet_livery.py [preview_folder] [car]
"""
import json

import livery
from livery import *
from lettering import whole, words


class Car:
    def __init__(self, name):
        self.name = name
        d = json.load(open(f"tools/.fleet/{name}.json"))
        r = lambda t: round(t, 3)
        self.low = (r(d["low"][0]), r(d["low"][1]), -r(d["high"][2]))
        self.high = (r(d["high"][0]), r(d["high"][1]), -r(d["low"][2]))
        self.nose, self.tail = d["nose"], (0.55 if d["is_cab"] else d["tail"])
        self.bottom, self.belt, self.roof = d["bottom"] if not d["is_cab"] else 0.36, d["belt"], d["roof"]
        self.front, self.rear = d["axles"]
        self.long = self.nose - self.tail
        self.hood = (d["hood"][2], d["hood"][3])
        self.half = d["hood"][0] or 0.8
        self.arch = d["wheel"] + 0.08


def turned(p, way, z, y):
    return translate(scale(p, -way, 1, origin=(0, 0)), z, y)


def on_end(shapes):
    return [(ink, rect(-1.4, y0, 1.4, y1)) for ink, y0, y1 in shapes]


def two_tone(c):
    h = c.belt - c.bottom
    line = c.bottom + h * 0.50
    side = [(A, rect(-9, 0, 9, line)), (B, rect(-9, line + 0.014, 9, line + 0.030))]
    end = on_end([(A, 0, line), (B, line + 0.014, line + 0.030)])
    return side, [], end, end


def stripes(c):
    top, end = [], []
    for s in (-1, 1):
        for ink, a, b in ((A, 0.060, 0.270), (B, 0.290, 0.308)):
            top.append((ink, Polygon([(-9, s * a), (9, s * a), (9, s * b), (-9, s * b)])))
            end.append((ink, Polygon([(s * a, 0), (s * b, 0), (s * b, 9), (s * a, 9)])))
    low = c.bottom + 0.075
    side = [(A, rect(-9, low, 9, low + 0.075)), (B, rect(-9, low + 0.092, 9, low + 0.104))]
    return side, top, end, end


def checkers(c, size=0.125):
    def field(z0, z1, y0, y1):
        out, col, z = [], 0, z0
        while z < z1:
            t = (z - z0) / (z1 - z0)
            half = size / 2 * (1 - t ** 1.3)
            for row in range(int((y1 - y0) / size) + 2):
                if (row + col) % 2 == 0:
                    a, b = z + size / 2, y0 + (row + 0.5) * size
                    out.append(rect(a - half, b - half, a + half, b + half))
            z, col = z + size, col + 1
        return [(A, unary_union(out))]
    mid = c.tail + c.long * 0.62
    side = field(c.tail - 0.05, mid, c.bottom, c.belt + 0.02) + [(B, rect(-9, c.bottom + 0.02, 9, c.bottom + 0.05))]
    back = [(A, unary_union([rect(-1.375 + k * size, r * size, -1.375 + (k + 1) * size, (r + 1) * size) for k in range(22) for r in range(int(c.belt / size) + 1) if (r + k) % 2 == 0]))]
    return side, field(c.tail - 0.05, c.tail + c.long * 0.35, -1.0, 1.0), [], back


def number(c, text, way, z, y, r, plate=C, ink=A):
    out = [(ink, Point(z, y).buffer(r)), (plate, Point(z, y).buffer(r * 0.90))]
    for letter in words(text, r * 1.05, "dela", 1.0, 0.02, 0.06):
        out += [(ink, turned(p, way, z, y)) for p in whole(letter)]
    return out


def rally(c):
    h = c.belt - c.bottom
    def side(way):
        art = [(A, Polygon([(-9, 0), (c.tail + 0.75, 0), (c.tail + 1.25, c.belt + 0.1), (-9, c.belt + 0.1)])), (B, Polygon([(c.tail + 0.82, 0), (c.tail + 0.98, 0), (c.tail + 1.48, c.belt + 0.1), (c.tail + 1.32, c.belt + 0.1)])), (C, Polygon([(c.tail + 1.05, 0), (c.tail + 1.11, 0), (c.tail + 1.61, c.belt + 0.1), (c.tail + 1.55, c.belt + 0.1)]))]
        art += [(B, rect(0.9, c.bottom + h * 0.62, 9, c.bottom + h * 0.72))]
        return art + number(c, "11", way, 0.22, c.bottom + h * 0.52, h * 0.31)
    top = [(A, Polygon([(c.hood[0], -0.34), (9, -0.30), (9, 0.30), (c.hood[0], 0.34)])), (B, Polygon([(c.hood[0], 0.38), (9, 0.34), (9, 0.40), (c.hood[0], 0.44)])), (B, Polygon([(c.hood[0], -0.38), (9, -0.34), (9, -0.40), (c.hood[0], -0.44)]))]
    top += [(C, translate(rotate(p, 90, origin=(0, 0)), -0.45, 0)) for l in words("11", 0.44, "dela", 1.0, 0.02, 0.06) for p in whole(l)]
    return side(1), top, [], on_end([(A, 0, c.belt)]), side(-1)


def hockey(c):
    """One stroke from the nose along the shoulder, that turns down behind the door."""
    y = c.belt - 0.115
    def band(w, d):
        return LineString([(9, y - 0.05 - d), (c.front, y - d), (c.rear + 0.95, y - d), (c.rear + 0.66 - d, c.bottom - 0.2)]).buffer(w, cap_style=2, join_style=1)
    side = [(A, band(0.052, 0)), (B, band(0.009, 0.085))]
    top = [(A, Polygon([(c.hood[0], s * 0.18), (9, s * 0.30), (9, s * 0.52), (c.hood[0], s * 0.50)])) for s in (-1, 1)]
    return side, top, [], [(A, rect(-1.2, c.belt - 0.28, 1.2, c.belt - 0.20)), (B, rect(-1.2, c.belt - 0.315, 1.2, c.belt - 0.30))]


def blades(c):
    """Cuts that all lean the same way."""
    h = c.belt - c.bottom
    side = [(A, Polygon([(-9, 0), (c.rear + 0.2, 0), (c.rear + 1.05, c.belt + 0.2), (-9, c.belt + 0.2)]))]
    for k, (ink, w) in enumerate(((B, 0.13), (A, 0.05), (C, 0.03))):
        z = c.rear + 0.32 + k * 0.21
        side.append((ink, Polygon([(z, 0), (z + w, 0), (z + w + 0.85, c.belt + 0.2), (z + 0.85, c.belt + 0.2)])))
    side += [(B, blade(0.15, c.bottom + h * 0.20, c.front - 0.45, c.bottom + h * 0.42, 0.09)), (A, blade(c.front + 0.05, c.bottom + h * 0.85, c.nose, c.bottom + h * 0.55, 0.07))]
    top = [(A, rect(-9, -2, c.tail + 1.1, 2)), (B, rect(c.tail + 1.14, -2, c.tail + 1.24, 2))]
    for s in (-1, 1):
        top += [(A, Polygon([(9, s * 0.05), (c.hood[0], s * 0.40), (9, s * 0.30)])), (B, Polygon([(9, s * 0.36), (c.hood[0] + 0.1, s * 0.47), (9, s * 0.44)]))]
    return side, top, [], on_end([(A, 0, 9)])


def safari(c):
    """Broad stripes, like something that hides in tall grass."""
    rng = random.Random(6)
    def field(z0, z1, y0, y1, lean):
        out, z = [], z0
        while z < z1:
            n, pts, w = 9, [], rng.uniform(0.045, 0.10)
            for i in range(n):
                t = i / (n - 1)
                pts.append((z + lean * t + 0.05 * math.sin(t * 5 + z * 3), y0 + (y1 - y0) * t))
            start = rng.choice([0, 0, 1, 2])
            stop = n - rng.choice([0, 0, 1, 3])
            if stop - start > 2:
                line = pts[start:stop]
                m = len(line)
                up = [(a - w * math.sin(math.pi * (i + 0.6) / (m + 0.2)), b) for i, (a, b) in enumerate(line)]
                down = [(a + w * math.sin(math.pi * (i + 0.6) / (m + 0.2)), b) for i, (a, b) in enumerate(line)]
                out.append(Polygon(up + down[::-1]).buffer(0))
            z += rng.uniform(0.20, 0.30)
        return [(A, unary_union(out))]
    return field(c.tail - 0.1, c.nose, c.bottom, c.roof, 0.22), field(c.tail, c.nose, -0.85, -0.02, 0.15) + field(c.tail, c.nose, 0.02, 0.85, -0.15), [], field(-0.9, 0.9, c.bottom, c.belt, 0.1)


def rim(shape, w):
    """Along the edge of something, in pieces, since shapes with a hole in them come out filled."""
    p = list(shape.exterior.coords)
    return [(C, LineString(p[i:i + 2]).buffer(w)) for i in range(len(p) - 1)]


def panelled(c):
    """Boards along the sides, as on the family cars of long ago."""
    lo, hi = c.bottom + 0.16, c.belt - 0.09
    frame = rect(c.tail + 0.02, lo, c.nose - 0.62, hi).buffer(-0.03).buffer(0.03)
    side = [(B, frame)]
    rng = random.Random(2)
    n = 5
    for k in range(1, n):
        y = lo + (hi - lo) * k / n
        side.append((A, rect(c.tail, y - 0.004, c.nose - 0.62, y + 0.004).intersection(frame)))
    for _ in range(46):  # grain
        z, y, l = rng.uniform(c.tail, c.nose - 0.9), rng.uniform(lo + 0.02, hi - 0.02), rng.uniform(0.15, 0.6)
        side.append((A, LineString([(z, y), (z + l * 0.5, y + rng.uniform(-0.01, 0.01)), (z + l, y)]).buffer(0.0022).intersection(frame)))
    side += rim(frame, 0.017)
    back = rect(-0.70, lo, 0.70, hi)
    art = [(B, back)] + [(A, rect(-0.70, lo + (hi - lo) * k / n - 0.004, 0.70, lo + (hi - lo) * k / n + 0.004)) for k in range(1, n)] + rim(back, 0.017)
    return side, [], [], art


def haul(c):
    """A long haul firm that does not exist."""
    def side(way):
        art = [(A, Polygon([(-9, 0), (9, 0), (9, 1.02), (1.9, 1.16), (0.5, 1.30), (-9, 1.30)])), (B, Polygon([(-9, 1.33), (0.5, 1.33), (1.9, 1.19), (9, 1.05), (9, 1.10), (1.9, 1.25), (0.5, 1.39), (-9, 1.39)]))]
        art += [(C, Polygon([(-9, 1.42), (0.5, 1.42), (1.9, 1.28), (9, 1.13), (9, 1.145), (1.9, 1.297), (0.5, 1.437), (-9, 1.437)]))]
        for l in words("SST HAULAGE", 0.115, "marker", 1.05, 0.02, 0.0):
            art += [(A, turned(p, way, 1.52, 2.86)) for p in whole(l)]
        return art
    front = on_end([(A, 0, 1.30), (B, 1.33, 1.39), (C, 1.42, 1.437)])
    for l in words("SLIPSTREAM", 0.17, "marker", 1.05, 0.02, 0.0):
        front += [(A, translate(scale(p, -1, 1, origin=(0, 0)), 0, 2.86)) for p in whole(l)]
    return side(1), [], front, on_end([(A, 0, 1.30), (B, 1.33, 1.39)]), side(-1)


def gold(c):
    """Fine lines in leaf, for those with the pass."""
    def line(points, w, ink=B):
        return (ink, LineString(points).buffer(w, cap_style=2, join_style=1))
    y = c.belt - 0.075
    side = [line([(-9, y), (9, y - 0.03)], 0.006), line([(-9, y - 0.028), (9, y - 0.058)], 0.0025, C)]
    y0, y1 = c.bottom + 0.10, c.bottom + 0.10 + (c.belt - c.bottom) * 0.42
    z0, z1 = c.rear + c.arch + 0.05, c.front - c.arch - 0.05
    if z0 > z1 or c.name == "lorry":
        z0, z1 = c.tail + 0.05, c.front - c.arch - 0.05
        z0 = min(z0, z1 - 0.3)
    n = max(3, round((z1 - z0) / 0.22))
    for k in range(n):
        z = z0 + (z1 - z0) * (k + 0.5) / n
        w = (z1 - z0) / n / 2
        side += [line([(z - w, y0), (z, y1), (z + w, y0)], 0.006), line([(z - w * 0.6, y0), (z, y0 + (y1 - y0) * 0.62), (z + w * 0.6, y0)], 0.0045), line([(z - w * 0.28, y0), (z, y0 + (y1 - y0) * 0.30), (z + w * 0.28, y0)], 0.003, C)]
    side += [line([(z0, y0), (z1, y0)], 0.006)]
    top = []
    middle = (c.hood[0] + c.hood[1]) / 2 if c.hood[1] else c.nose - 0.9
    for k in range(9):
        r = 0.10 + 0.085 * k
        top.append(line([(middle - 0.55 + r * 1.25 * math.cos(a), r * 0.78 * math.sin(a)) for a in np.linspace(-1.2, 1.2, 30)], 0.006 if k % 3 else 0.010, B if k % 2 == 0 else C))
    end = [(B, rect(-1.4, y - 0.006, 1.4, y + 0.006))]
    return side, top, end, end


DARK_, RED, CREAM = (28, 28, 30), (196, 44, 36), (214, 206, 188)
LIST = {  # car: name of the wrap, what draws it, its two inks. The names and inks are the same as in Garage/FleetBooks.luau
    "hatch": [("HatchTwoTone", two_tone, DARK_, (226, 102, 22)), ("HatchStripes", stripes, DARK_, RED), ("HatchCheckers", checkers, DARK_, (236, 184, 28)), ("HatchRally", rally, (28, 72, 160), (236, 184, 28)), ("HatchGold", gold, DARK_, (204, 160, 72))],
    "muscle": [("MuscleTwoTone", two_tone, CREAM, DARK_), ("MuscleStripes", stripes, (208, 206, 200), (178, 26, 26)), ("MuscleHockey", hockey, DARK_, (226, 102, 22)), ("MuscleCheckers", checkers, DARK_, RED), ("MuscleGold", gold, DARK_, (204, 160, 72))],
    "super": [("SuperTwoTone", two_tone, DARK_, (104, 164, 206)), ("SuperStripes", stripes, DARK_, (214, 62, 40)), ("SuperBlades", blades, DARK_, (226, 74, 128)), ("SuperRally", rally, DARK_, (142, 184, 40)), ("SuperGold", gold, DARK_, (204, 160, 72))],
    "offroad": [("OffroadTwoTone", two_tone, CREAM, DARK_), ("OffroadSafari", safari, DARK_, DARK_), ("OffroadRally", rally, (150, 68, 32), (236, 184, 28)), ("OffroadStripes", stripes, DARK_, (226, 102, 22)), ("OffroadGold", gold, DARK_, (204, 160, 72))],
    "van": [("VanTwoTone", two_tone, (62, 63, 66), CREAM), ("VanPanelled", panelled, (92, 48, 30), (150, 92, 52)), ("VanStripes", stripes, DARK_, RED), ("VanCheckers", checkers, DARK_, (236, 184, 28)), ("VanGold", gold, DARK_, (204, 160, 72))],
    "lorry": [("LorryTwoTone", two_tone, CREAM, DARK_), ("LorryHaul", haul, (26, 32, 66), (226, 102, 22)), ("LorryCheckers", checkers, DARK_, RED), ("LorryStripes", stripes, DARK_, RED), ("LorryGold", gold, DARK_, (204, 160, 72))],
    "cruiser": [("CruiserTwoTone", two_tone, CREAM, DARK_), ("CruiserHockey", hockey, (204, 160, 72), CREAM), ("CruiserStripes", stripes, DARK_, (204, 160, 72)), ("CruiserPanelled", panelled, (92, 48, 30), (150, 92, 52)), ("CruiserGold", gold, DARK_, (204, 160, 72))],
    "neon": [("NeonBlades", blades, (60, 220, 230), (226, 74, 128)), ("NeonTwoTone", two_tone, DARK_, (92, 48, 130)), ("NeonStripes", stripes, DARK_, (60, 220, 230)), ("NeonRally", rally, DARK_, (142, 184, 40)), ("NeonGold", gold, DARK_, (204, 160, 72))],
    "kei": [("KeiTwoTone", two_tone, (214, 206, 188), (150, 92, 52)), ("KeiPanelled", panelled, (92, 48, 30), (150, 92, 52)), ("KeiStripes", stripes, (226, 74, 128), (214, 206, 188)), ("KeiCheckers", checkers, (28, 28, 30), (226, 74, 128)), ("KeiGold", gold, DARK_, (204, 160, 72))],
    "wagon": [("WagonTwoTone", two_tone, (28, 28, 30), (204, 160, 72)), ("WagonPanelled", panelled, (92, 48, 30), (150, 92, 52)), ("WagonStripes", stripes, (208, 206, 200), (28, 28, 30)), ("WagonHockey", hockey, (28, 28, 30), (226, 102, 22)), ("WagonGold", gold, DARK_, (204, 160, 72))],
    "rally": [("RallyRally", rally, (236, 184, 28), (214, 206, 188)), ("RallyTwoTone", two_tone, (214, 206, 188), (196, 44, 36)), ("RallyBlades", blades, (28, 28, 30), (236, 184, 28)), ("RallyStripes", stripes, (208, 206, 200), (178, 26, 26)), ("RallyGold", gold, DARK_, (204, 160, 72))],
    "sedan": [("SedanTwoTone", two_tone, (28, 28, 30), (196, 44, 36)), ("SedanBlades", blades, (28, 28, 30), (226, 74, 128)), ("SedanHockey", hockey, (28, 28, 30), (104, 164, 206)), ("SedanStripes", stripes, (28, 28, 30), (196, 44, 36)), ("SedanGold", gold, DARK_, (204, 160, 72))],
    "roadster": [("RoadsterTwoTone", two_tone, (214, 206, 188), (28, 28, 30)), ("RoadsterStripes", stripes, (208, 206, 200), (214, 206, 188)), ("RoadsterRally", rally, (28, 28, 30), (214, 206, 188)), ("RoadsterBlades", blades, (28, 28, 30), (226, 102, 22)), ("RoadsterGold", gold, DARK_, (204, 160, 72))],
    "taxi": [("TaxiTwoTone", two_tone, (28, 28, 30), (214, 206, 188)), ("TaxiStripes", stripes, (28, 28, 30), (196, 44, 36)), ("TaxiHockey", hockey, (28, 28, 30), (214, 206, 188)), ("TaxiPanelled", panelled, (92, 48, 30), (150, 92, 52)), ("TaxiGold", gold, DARK_, (204, 160, 72))],
}

if __name__ == "__main__":
    only = sys.argv[2] if len(sys.argv) > 2 else None
    for name, wraps in LIST.items():
        if only and name != only:
            continue
        c = Car(name)
        livery.LOW, livery.HIGH = c.low, c.high
        for title, art, a, b in wraps:
            WRAPS[title], INKS[title] = (lambda f=art: f(c)), (a, b)
            write(title, draw(title))
            if len(sys.argv) > 1:
                Image.fromarray(picture(title)).save(f"{sys.argv[1]}/wrap_{title}.png")
