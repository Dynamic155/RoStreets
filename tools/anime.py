"""The driver on the "Kaze" wrap: our own character, drawn from nothing but curves.

Shapes are (ink, polygon), painted in order. Up is up, x runs to the right as one looks at her; the chin is at 0, 0
and the head is one unit high. Inks: A dark, B the hair, C a light tint of it, D skin."""
import math

from shapely.affinity import rotate, scale, translate
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union

A, B, C, D = (255, 0, 0), (0, 255, 0), (0, 0, 255), (0, 0, 0)
LINE = 0.022


def curve(points, closed=True, steps=8):
    """A smooth line through these points. One with a third number is a sharp corner."""
    n = len(points)
    sharp = [len(p) > 2 for p in points]
    p = [(q[0], q[1]) for q in points]
    out = []
    for i in range(n if closed else n - 1):
        a, b = p[i], p[(i + 1) % n]
        before = a if sharp[i] or (not closed and i == 0) else p[(i - 1) % n]
        after = b if sharp[(i + 1) % n] or (not closed and i == n - 2) else p[(i + 2) % n]
        m0 = ((b[0] - before[0]) / 2, (b[1] - before[1]) / 2)
        m1 = ((after[0] - a[0]) / 2, (after[1] - a[1]) / 2)
        for k in range(steps):
            t = k / steps
            h = (2 * t ** 3 - 3 * t ** 2 + 1, t ** 3 - 2 * t ** 2 + t, -2 * t ** 3 + 3 * t ** 2, t ** 3 - t ** 2)
            out.append(tuple(h[0] * a[j] + h[1] * m0[j] + h[2] * b[j] + h[3] * m1[j] for j in (0, 1)))
    if not closed:
        out.append(p[-1])
    return out


def shape(points):
    return Polygon(curve(points)).buffer(0)


def stroke(points, thick, thin=None):
    """A pen line that starts thick and may run out thin."""
    line = LineString(curve(points, False))
    thin = thick if thin is None else thin
    n = 24
    dots = [line.interpolate(k / n, normalized=True) for k in range(n + 1)]
    return unary_union([LineString([dots[k], dots[k + 1]]).buffer((thick + (thin - thick) * k / n) / 2) for k in range(n)])


def lock(points, width, tip=0.0):
    """A strand of hair along these points, widest a third of the way and pointed at the end."""
    line = LineString(curve(points, False, 10))
    n, left, right = 36, [], []
    for k in range(n + 1):
        t = k / n
        q, r = line.interpolate(t, normalized=True), line.interpolate(min(1, t + 0.01), normalized=True)
        if t > 0.985:
            q, r = line.interpolate(t - 0.01, normalized=True), line.interpolate(t, normalized=True)
        dx, dy = r.x - q.x, r.y - q.y
        d = math.hypot(dx, dy) or 1
        w = width / 2 * (min(1, 0.55 + t * 1.6) if t < 0.3 else (1 - ((t - 0.3) / 0.7) ** 1.7)) + tip
        at = line.interpolate(t, normalized=True)
        left.append((at.x - dy / d * w, at.y + dx / d * w))
        right.append((at.x + dy / d * w, at.y - dx / d * w))
    return Polygon(left + right[::-1]).buffer(0)


def heroine(hair_reach=1.0):
    """hair_reach: how far the hair flies, 1 for about two and a half heads."""
    art = []

    def put(ink, what, outline=LINE):
        if outline:
            art.append((A, what.buffer(outline)))
        art.append((ink, what))

    # --- Hair behind: long strands in the wind.
    f = hair_reach
    back = [
        lock([(0.10, 0.95), (0.70, 1.16), (1.45 * f, 1.10), (2.30 * f, 1.32), (2.95 * f, 1.18)], 0.44),
        lock([(0.15, 0.40), (0.75, 0.22), (1.35 * f, 0.16), (2.00 * f, -0.10), (2.55 * f, -0.02)], 0.40),
        lock([(0.15, 0.70), (0.85, 0.80), (1.60 * f, 0.66), (2.45 * f, 0.80), (3.20 * f, 0.58)], 0.58),
        lock([(0.15, 0.55), (0.80, 0.50), (1.50 * f, 0.38), (2.20 * f, 0.36), (2.80 * f, 0.14)], 0.46),
    ]
    mass = unary_union(back + [shape([(-0.42, 0.55), (-0.36, 0.98), (0.02, 1.18), (0.46, 1.10), (0.66, 0.72), (0.56, 0.25), (0.30, 0.02), (-0.20, 0.10)])])
    put(B, mass)
    for pts, w in (([(0.55, 0.98), (1.15, 1.10), (1.85 * f, 1.12), (2.50 * f, 1.24)], 0.070), ([(0.62, 0.72), (1.25, 0.78), (1.95 * f, 0.68), (2.70 * f, 0.72)], 0.095), ([(0.60, 0.40), (1.15, 0.36), (1.75 * f, 0.28), (2.25 * f, 0.22)], 0.060)):
        art.append((C, lock(pts, w).intersection(mass)))
    for pts in ([(0.50, 0.86), (1.05, 0.94), (1.75 * f, 0.90), (2.35 * f, 0.99)], [(0.55, 0.55), (1.10, 0.60), (1.75 * f, 0.50), (2.45 * f, 0.55)], [(0.50, 0.28), (0.95, 0.28), (1.50 * f, 0.18), (2.10 * f, 0.08)]):
        art.append((A, stroke(pts, 0.026, 0.004).intersection(mass)))

    # --- Neck, jacket and collar.
    put(D, shape([(-0.10, 0.16, 1), (0.20, 0.16, 1), (0.22, -0.22, 1), (0.05, -0.36, 1), (-0.14, -0.22, 1)]))
    art.append((B, shape([(-0.09, 0.05, 1), (0.21, 0.13, 1), (0.21, -0.03), (0.02, -0.09, 1)])))
    put(A, shape([(-0.16, -0.16, 1), (-0.42, -0.30), (-0.70, -0.52), (-0.80, -0.95, 1), (0.95, -0.95, 1), (0.86, -0.50), (0.55, -0.26), (0.27, -0.12, 1), (0.05, -0.42, 1)]))
    put(C, shape([(-0.17, -0.06, 1), (-0.31, -0.20), (-0.25, -0.44, 1), (0.02, -0.56, 1), (0.03, -0.40, 1)]), 0.016)
    put(C, shape([(0.26, -0.02, 1), (0.42, -0.17), (0.32, -0.42, 1), (0.05, -0.56, 1), (0.05, -0.40, 1)]), 0.016)
    art.append((B, shape([(-0.44, -0.36, 1), (-0.66, -0.54), (-0.74, -0.80, 1), (-0.64, -0.80, 1), (-0.56, -0.58), (-0.36, -0.42, 1)])))
    art.append((B, shape([(0.56, -0.32, 1), (0.78, -0.50), (0.87, -0.80, 1), (0.77, -0.80, 1), (0.68, -0.54), (0.48, -0.37, 1)])))
    art.append((C, stroke([(0.04, -0.58), (0.05, -0.95)], 0.022)))

    # --- Ear and face, turned a little to the left.
    put(D, shape([(0.36, 0.44), (0.46, 0.48), (0.47, 0.34), (0.38, 0.22)]), 0.018)
    face = shape([(-0.075, 0.0), (-0.22, 0.085), (-0.345, 0.24), (-0.385, 0.42), (-0.39, 0.62), (-0.20, 0.90), (0.20, 0.92), (0.385, 0.64), (0.375, 0.38), (0.27, 0.17), (0.07, 0.03)])
    put(D, face)
    # The shade the hair throws on the forehead.
    art.append((B, shape([(-0.37, 0.70, 1), (-0.355, 0.57, 1), (-0.20, 0.625), (-0.05, 0.565, 1), (0.10, 0.625), (0.25, 0.545, 1), (0.37, 0.60, 1), (0.34, 0.80, 1)]).intersection(face)))

    def eye(x, w, side):
        """x: its middle. w: how wide. side: -1 the far one, 1 the near one."""
        y, h = 0.375, 0.245
        white = shape([(x - w * 0.50, y + 0.02), (x - w * 0.30, y + h * 0.47), (x + w * 0.10, y + h * 0.52), (x + w * 0.50, y + h * 0.22), (x + w * 0.36, y - h * 0.38), (x - w * 0.10, y - h * 0.47), (x - w * 0.42, y - h * 0.30)])
        art.append((C, white))
        cx = x - 0.012
        iris = scale(Point(cx, y - 0.002).buffer(0.5, 24), w * 0.74, h * 0.94).intersection(white)
        art.append((A, iris))
        art.append((B, scale(Point(cx, y - 0.032).buffer(0.5, 24), w * 0.60, h * 0.66).intersection(white)))
        art.append((A, scale(Point(cx, y + 0.012).buffer(0.5, 24), w * 0.32, h * 0.44)))
        art.append((C, scale(Point(cx, y - 0.082).buffer(0.5, 20), w * 0.34, h * 0.16).intersection(white)))
        art.append((D, scale(Point(cx - w * 0.17, y + h * 0.23).buffer(0.5, 20), w * 0.27, h * 0.26)))
        art.append((D, Point(cx + w * 0.19, y - h * 0.14).buffer(w * 0.055)))
        # Lashes: heavy above, with a flick outwards.
        out = side
        top = [(x - w * 0.53, y + 0.028), (x - w * 0.31, y + h * 0.49), (x + w * 0.10, y + h * 0.55), (x + w * 0.52, y + h * 0.24)]
        art.append((A, stroke(top if out > 0 else top[::-1], 0.022, 0.046)))
        tip = top[-1] if out > 0 else top[0]
        art.append((A, Polygon([(tip[0] - out * 0.045, tip[1] + 0.035), (tip[0] + out * 0.058, tip[1] + 0.052), (tip[0] - out * 0.004, tip[1] - 0.030)])))
        art.append((A, stroke([(x - w * 0.26, y - h * 0.47), (x + w * 0.20, y - h * 0.47)], 0.014)))
        art.append((A, stroke([(x - w * 0.38, y + h * 0.80), (x + w * 0.05, y + h * 0.93), (x + w * 0.46, y + h * 0.74)][:: out], 0.024, 0.008)))

    eye(-0.225, 0.205, -1)
    eye(0.140, 0.245, 1)
    # Nose, mouth and a little colour in the cheeks.
    art.append((A, stroke([(-0.080, 0.232), (-0.098, 0.205), (-0.074, 0.198)], 0.013, 0.006)))
    mouth = shape([(-0.150, 0.146, 1), (-0.060, 0.128), (0.045, 0.156, 1), (0.018, 0.088), (-0.045, 0.060), (-0.112, 0.090)])
    put(A, mouth, 0.007)
    art.append((B, shape([(-0.105, 0.090), (-0.045, 0.104), (0.012, 0.094), (-0.045, 0.066)]).intersection(mouth)))
    art.append((D, shape([(-0.135, 0.143, 1), (-0.055, 0.128), (0.030, 0.150, 1), (0.018, 0.130), (-0.055, 0.110), (-0.120, 0.122)]).intersection(mouth)))
    for x, w in ((-0.285, 0.095), (0.235, 0.130)):
        art.append((B, unary_union([rotate(LineString([(x + k * w * 0.32, 0.212), (x + k * w * 0.32, 0.246)]), -24).buffer(0.0065) for k in (-1, 0, 1)])))

    # --- Hair in front.
    put(B, lock([(-0.36, 0.84), (-0.475, 0.45), (-0.44, 0.18), (-0.36, -0.10)], 0.13), 0.018)
    put(B, lock([(0.42, 0.84), (0.52, 0.45), (0.50, 0.15), (0.68, -0.16)], 0.17), 0.018)
    fringe = shape([
        (-0.445, 0.40, 1), (-0.475, 0.68), (-0.40, 0.98), (-0.12, 1.17), (0.24, 1.15), (0.49, 0.95), (0.55, 0.62), (0.47, 0.34, 1), (0.42, 0.56), (0.355, 0.72, 1), (0.325, 0.60), (0.255, 0.500, 1), (0.235, 0.66), (0.185, 0.745, 1),
        (0.120, 0.62), (0.020, 0.505, 1), (0.020, 0.655), (-0.025, 0.745, 1), (-0.085, 0.63), (-0.170, 0.535, 1), (-0.160, 0.66), (-0.205, 0.755, 1), (-0.285, 0.665), (-0.335, 0.545, 1), (-0.345, 0.66), (-0.375, 0.74, 1), (-0.415, 0.58)])
    put(B, fringe)
    # A shine across the top, and a strand that does as it likes.
    art.append((C, shape([(-0.375, 0.80, 1), (-0.27, 0.885), (-0.20, 0.835, 1), (-0.13, 0.930), (-0.03, 0.860, 1), (0.05, 0.945), (0.16, 0.860, 1), (0.25, 0.915), (0.33, 0.820, 1), (0.43, 0.835, 1), (0.30, 1.000), (0.02, 1.030), (-0.25, 0.975)])))
    put(B, lock([(0.02, 1.12), (0.00, 1.34), (0.20, 1.50), (0.44, 1.44)], 0.085), 0.016)
    # Goggles, pushed up.
    band = shape([(-0.45, 0.88, 1), (-0.22, 1.075), (0.10, 1.135), (0.38, 1.050), (0.53, 0.86, 1), (0.555, 0.94, 1), (0.40, 1.135), (0.10, 1.225), (-0.25, 1.160), (-0.475, 0.97, 1)])
    put(A, band, 0.006)
    for x, y, w, turn in ((-0.185, 1.115, 0.285, 22), (0.185, 1.155, 0.310, -8)):
        ring = rotate(scale(Point(x, y).buffer(0.5, 28), w, 0.215), turn)
        glass = rotate(scale(Point(x, y).buffer(0.5, 28), w * 0.76, 0.150), turn)
        put(A, ring, 0.012)
        art.append((C, ring.buffer(-0.010)))
        art.append((A, glass.buffer(0.010)))
        art.append((B, glass))
        art.append((D, rotate(Polygon([(x - w * 0.20, y - 0.055), (x - w * 0.07, y - 0.055), (x + w * 0.09, y + 0.065), (x - w * 0.04, y + 0.065)]), turn).intersection(glass)))
    return art


if __name__ == "__main__":
    import sys

    from PIL import Image, ImageDraw
    S, W, H = 300, 1300, 860
    inks = {A: (30, 28, 34), B: (226, 74, 128), C: (247, 186, 208), D: (255, 226, 208)}
    im = Image.new("RGB", (W * 2, H * 2), (225, 224, 220))
    pen = ImageDraw.Draw(im)
    for ink, g in heroine():
        for p in getattr(g, "geoms", [g]):
            if not p.is_empty:
                pen.polygon([((x + 0.95) * S * 2, (1.65 - y) * S * 2) for x, y in p.exterior.coords], fill=inks[ink])
    im.resize((W, H), Image.LANCZOS).save(sys.argv[1])
