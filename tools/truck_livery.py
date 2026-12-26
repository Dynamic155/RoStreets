"""Draws the pickup's wraps and writes them to src/shared/Wraps. See livery.py for how a wrap is stored.

Run from the repo root:  python3 tools/truck_livery.py [preview_folder]
"""
import livery
from livery import *

# The same bounds as in src/shared/Garage/Cars.luau, here with z forward.
LOW, HIGH = (-1.04, 0.36, -2.86), (1.04, 1.88, 2.76)
livery.LOW, livery.HIGH = LOW, HIGH
FLAT = lambda y0, y1, ink: (ink, rect(-1.2, y0, 1.2, y1))


def two_tone():
    """The way they left the factory: a second colour along the lower half, with a line on either side of it."""
    side = [(A, rect(-2.9, 0.30, 2.8, 0.668)), (B, rect(-2.9, 0.668, 2.8, 0.684)), (B, rect(-2.9, 0.700, 2.8, 0.707))]
    end = [FLAT(0.30, 0.668, A), FLAT(0.668, 0.684, B), FLAT(0.700, 0.707, B)]
    return side, [], end, end


def retro():
    """Three stripes that run level from the tail and turn up over the front wheel."""
    side = []
    for k, ink in enumerate((A, B, C)):
        y = 0.700 + k * 0.060
        line = [(-2.9, y), (-0.95 - k * 0.09, y), (-0.45 - k * 0.09, y + 0.40), (-0.35 - k * 0.09, 1.95)]
        side.append((ink, LineString(line).buffer(0.0225, cap_style=2, join_style=1)))
        side.append((ink, LineString([(2.8, y), (1.05 + k * 0.05, y), (0.62 + k * 0.05, y - 0.32), (0.5, 0.2)]).buffer(0.0225, cap_style=2, join_style=1)))
    top = [(ink, rect(1.08, x - 0.0225, 2.8, x + 0.0225)) for k, ink in enumerate((A, B, C)) for x in [0.06 * (k - 1)]]
    end = [FLAT(0.6775 + k * 0.06, 0.7225 + k * 0.06, ink) for k, ink in enumerate((A, B, C))]
    return side, top, [], end


def flames():
    """Licks from the nose back over the doors, one colour inside the other."""
    def lick(z, y, length, thick, rise, grow):
        """An S that starts broad and runs out to a hooked point."""
        n, up, down = 40, [], []
        for i in range(n + 1):
            t = i / n
            half = (thick / 2) * (1 - t) ** 0.75 * (0.75 + 0.5 * math.sin(math.pi * min(1, t * 1.5))) + grow * (1 - t ** 6)
            x = z - (length + grow * 2.5) * t
            m = y + rise * (3 * t * t - 2 * t ** 3) + 0.050 * math.sin(2 * math.pi * t * 1.15)
            up.append((x, m + half))
            down.append((x, m - half))
        return Polygon(up + down[::-1]).buffer(0)

    def licks(rows, grow, back):
        return unary_union([lick(*row, grow) for row in rows] + [back]).buffer(0.012).buffer(-0.012)

    rows = [(2.20, 1.00, 1.90, 0.13, 0.00), (2.20, 0.86, 3.05, 0.15, 0.12), (2.20, 0.71, 2.10, 0.14, 0.09), (2.20, 0.56, 2.70, 0.14, 0.03), (2.20, 0.44, 1.60, 0.12, 0.05)]
    side = [(ink, licks(rows, g, rect(2.02 - g, 0.30, 2.9, 1.2))) for ink, g in ((A, 0.030), (B, 0.010), (C, -0.030))]
    over = [(2.25, x, 0.98 - 0.30 * abs(x), 0.20, 0.06 * x) for x in (-0.80, -0.48, -0.16, 0.16, 0.48, 0.80)]
    top = [(ink, licks(over, g, rect(2.10 - g, -1.1, 2.9, 1.1))) for ink, g in ((A, 0.030), (B, 0.010), (C, -0.030))]
    return side, top, [(B, rect(-1.2, 0.3, 1.2, 1.2))], []


def camo():
    rng = random.Random(9)

    def blobs(w0, w1, h0, h1, share):
        out = []
        for ink, count, big in ((A, 30, 0.25), (B, 26, 0.20), (C, 18, 0.13)):
            shapes = []
            for _ in range(int(count * share)):
                z, y, turn, n = rng.uniform(w0, w1), rng.uniform(h0, h1), rng.uniform(0, 6.3), 11
                shapes.append(Polygon([(z + math.cos(turn + 2 * math.pi * k / n) * big * rng.uniform(0.55, 1.25) * 1.6, y + math.sin(turn + 2 * math.pi * k / n) * big * rng.uniform(0.45, 1.0) * 0.85) for k in range(n)]).buffer(0))
            out.append((ink, unary_union(shapes).buffer(0.04).buffer(-0.07).buffer(0.035)))
        return out
    return blobs(-2.8, 2.7, 0.4, 1.85, 1), blobs(-2.8, 2.7, -1, 1, 1), blobs(-1, 1, 0.4, 1.8, 0.45), blobs(-1, 1, 0.4, 1.8, 0.45)


def barn_find():
    """Forty years behind a shed: rust along every edge, and one door off a different truck."""
    rng = random.Random(14)

    def patch(z, y, size, wide=1.6):
        n = 18
        return Polygon([(z + math.cos(2 * math.pi * k / n) * size * wide * rng.uniform(0.6, 1.3), y + math.sin(2 * math.pi * k / n) * size * rng.uniform(0.55, 1.25)) for k in range(n)]).buffer(0)

    def rust(spots):
        out = []
        for ink, share in ((B, 1.0), (A, 0.66)):
            out.append((ink, unary_union([patch(z, y, s * share * rng.uniform(0.85, 1.1)) for z, y, s in spots] + [Point(z + rng.gauss(0, s * 2), y + rng.gauss(0, s * 1.3)).buffer(rng.uniform(0.006, 0.020)) for z, y, s in spots for _ in range(5)])))
        return out

    spots = [(rng.uniform(-2.8, 2.6), 0.44 + rng.uniform(-0.04, 0.05), rng.uniform(0.05, 0.12)) for _ in range(26)]
    for axle in (1.80, -1.79):  # round the arches, where the salt sits
        spots += [(axle + 0.53 * math.cos(a), 0.45 + 0.53 * math.sin(a), rng.uniform(0.04, 0.085)) for a in np.linspace(0.1, math.pi - 0.1, 11)]
    spots += [(rng.uniform(-2.6, 2.5), rng.uniform(0.7, 1.08), rng.uniform(0.025, 0.06)) for _ in range(12)]
    door = Polygon([(0.978, 1.30), (0.978, 0.62), (0.90, 0.465), (-0.215, 0.465), (-0.238, 0.50), (-0.238, 1.30)])
    side = [(C, door)] + rust(spots)
    top = rust([(rng.uniform(1.15, 2.6), rng.uniform(-0.8, 0.8), rng.uniform(0.04, 0.12)) for _ in range(13)] + [(rng.uniform(-0.8, 0.4), rng.uniform(-0.6, 0.6), rng.uniform(0.05, 0.13)) for _ in range(8)])
    end = rust([(rng.uniform(-0.9, 0.9), rng.uniform(0.70, 1.05), rng.uniform(0.03, 0.07)) for _ in range(11)])
    return side, top, end, end


def desert():
    """A racer for the sand: a slab of colour, a number in a ring and what it says on the tailgate."""
    from lettering import whole, words

    def side(way):
        art = [(A, Polygon([(-2.9, 0.30), (-2.9, 1.15), (-1.55, 1.15), (-0.55, 0.30)])), (B, Polygon([(-1.42, 1.15), (-1.20, 1.15), (-0.20, 0.30), (-0.42, 0.30)])), (C, Polygon([(-1.10, 1.15), (-1.02, 1.15), (-0.02, 0.30), (-0.10, 0.30)]))]
        art += [(A, Polygon([(1.15, 0.62), (2.8, 0.74), (2.8, 0.60)])), (B, Polygon([(1.30, 0.80), (2.8, 0.83), (2.8, 0.775)]))]
        art += [(A, Point(0.40, 0.785).buffer(0.245)), (C, Point(0.40, 0.785).buffer(0.222))]
        for letter in words("86", 0.22, "dela", 1.0, 0.02, 0.06):
            art += [(A, translate(scale(p, -way, 1, origin=(0, 0)), 0.40, 0.790)) for p in whole(letter)]
        for letter in words("SEND IT", 0.150, "marker", 1.1, 0.02, 0.0):
            art += [(C, translate(scale(p, -way, 1, origin=(0, 0)), -2.02, 1.020)) for p in whole(letter) if True]
        return art

    top = [(A, Polygon([(1.05, -0.34), (2.8, -0.50), (2.8, 0.50), (1.05, 0.34)])), (B, Polygon([(1.05, 0.38), (2.8, 0.55), (2.8, 0.62), (1.05, 0.44)])), (B, Polygon([(1.05, -0.38), (2.8, -0.55), (2.8, -0.62), (1.05, -0.44)])), (A, rect(-0.86, -0.34, 0.45, 0.34))]
    top += [(C, translate(rotate(p, 90, origin=(0, 0)), 0.0 - 0.2, 0.0)) for letter in words("86", 0.42, "dela", 1.0, 0.02, 0.06) for p in whole(letter)]
    back = [(A, rect(-1.2, 0.30, 1.2, 1.15))] + [(C, translate(p, 0, 0.86)) for letter in words("EAT DUST", 0.135, "marker", 1.1, 0.02, 0.0) for p in whole(letter)]
    return side(1), top, [], back, side(-1)


def lowrider():
    """Fine lines in leaf, looped by hand, for those with the pass."""
    def scroll(z, y, r, way, turns=1.55, n=46):
        points = [(z + way * r * (1 - 0.80 * t) * math.cos(turns * 2 * math.pi * t), y + r * (1 - 0.80 * t) * math.sin(turns * 2 * math.pi * t)) for t in np.linspace(0, 1, n)]
        return LineString(points)

    def line(shape, thick, ink=B):
        return (ink, shape.buffer(thick * 0.85, cap_style=1, join_style=1))

    side = [line(LineString([(-2.8, 1.045), (2.6, 1.012)]), 0.007), line(LineString([(-2.8, 1.026), (2.6, 0.993)]), 0.003, C)]
    side += [line(LineString([(-1.27, 0.690), (1.27, 0.690)]), 0.006), line(LineString([(-1.27, 0.500), (1.27, 0.500)]), 0.006)]
    for z in (-1.02, -0.52, 0.02, 0.52, 1.02):
        for way in (-1, 1):
            side += [line(scroll(z + way * 0.095, 0.595, 0.072, way), 0.0062), line(LineString([(z + way * 0.167, 0.595), (z + way * 0.215, 0.640), (z + way * 0.250, 0.595)]), 0.005, C)]
        side.append((C, Polygon([(z, 0.655), (z + 0.018, 0.595), (z, 0.535), (z - 0.018, 0.595)])))
    for z, k in ((-2.45, 1), (2.42, -1)):
        side += [line(scroll(z, 0.86, 0.085, k), 0.0065), line(scroll(z + k * 0.20, 0.86, 0.055, k), 0.0055, C)]
    top = []
    for w in (-1, 1):
        for k in range(4):
            r = 0.16 + 0.125 * k
            top.append(line(LineString([(1.20 + 1.36 * t, w * (0.05 + r * math.sin(math.pi * t) ** 0.8)) for t in np.linspace(0.02, 0.98, 40)]), 0.008 if k % 2 else 0.005, B if k % 2 else C))
        top += [line(scroll(1.55, w * 0.10, 0.062, w), 0.006), line(scroll(2.10, w * 0.12, 0.075, w), 0.006), line(LineString([(-0.75, w * 0.52), (0.30, w * 0.52)]), 0.008)]
    top.append((B, Polygon([(1.30, 0), (1.85, 0.030), (2.45, 0), (1.85, -0.030)])))
    back = [line(scroll(x, 0.93, 0.085, 1 if x > 0 else -1), 0.0065) for x in (-0.42, 0.42)] + [line(scroll(x, 0.93, 0.055, 1 if x > 0 else -1), 0.0055, C) for x in (-0.24, 0.24)] + [(B, Polygon([(0, 1.03), (0.022, 0.93), (0, 0.83), (-0.022, 0.93)]))]
    back += [line(LineString([(-0.72, y), (0.72, y)]), 0.006) for y in (0.755, 1.075)]
    return side, top, [], back


TRUCK = {"TruckTwoTone": two_tone, "TruckRetro": retro, "TruckFlames": flames, "TruckCamo": camo, "TruckBarn": barn_find, "TruckDesert": desert, "TruckLowrider": lowrider}
WRAPS.update(TRUCK)
# The same as in src/shared/Garage/Catalog.luau.
INKS.update({
    "TruckTwoTone": ((138, 138, 134), (178, 26, 26)), "TruckRetro": ((150, 68, 32), (226, 102, 22)), "TruckFlames": ((178, 26, 26), (236, 184, 28)), "TruckCamo": ((58, 62, 48), (104, 98, 72)),
    "TruckBarn": ((92, 48, 30), (150, 88, 52)), "TruckDesert": ((28, 28, 30), (226, 102, 22)), "TruckLowrider": ((28, 28, 30), (204, 160, 72)),
})

if __name__ == "__main__":
    for name in TRUCK:
        write(name, draw(name))
        if len(sys.argv) > 1:
            Image.fromarray(picture(name)).save(f"{sys.argv[1]}/wrap_{name}.png")
