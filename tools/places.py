"""The places along the way: what stands by the sea, on the mountain, at the docks and beside the highway.

All of it is made up. Like the buildings, everything stands on y = 0 with its front towards +z; tools/props.py writes
it down.
"""
import math
import random

import numpy as np

from city import FASCIA, Wall
from kit import Kit


def band(kit, material, wall, count, y0, y1, u0, u1, gap, out=-0.12, frame="Frame"):
    """A row of windows set into a wall."""
    w = (u1 - u0 - gap * (count + 1)) / count
    for i in range(count):
        a = u0 + gap + i * (w + gap)
        wall.quad(material, a, a + w, y0, y1, 0.012)
        for p, q, r, s in ((a - 0.06, a + w + 0.06, y0 - 0.08, y0), (a - 0.06, a + w + 0.06, y1, y1 + 0.06), (a - 0.06, a, y0, y1), (a + w, a + w + 0.06, y0, y1)):
            wall.slab(frame, p, q, r, s, 0.06)


def shell(kit, w, d, h, material, skip=()):
    walls = [Wall(kit, w, d, side) for side in range(4)]
    for i, one in enumerate(walls):
        if i not in skip:
            one.quad(material, 0, one.length, 0, h)
    return walls


def flat_roof(kit, w, d, h, rim, cover="Roofing", up=0.5):
    kit.poly(cover, [(-w / 2, h, d / 2), (w / 2, h, d / 2), (w / 2, h, -d / 2), (-w / 2, h, -d / 2)])
    for sx, sz, x, z in ((w + 0.3, 0.25, 0, d / 2), (w + 0.3, 0.25, 0, -d / 2), (0.25, d, w / 2, 0), (0.25, d, -w / 2, 0)):
        kit.box(rim, (sx, up + 0.25, sz), (x, h + up / 2 - 0.1, z))


def lot(kit, w, d, z, spaces=0, material="Plaza"):
    kit.poly(material, [(-w / 2, 0.02, z + d / 2), (w / 2, 0.02, z + d / 2), (w / 2, 0.02, z - d / 2), (-w / 2, 0.02, z - d / 2)])
    for i in range(spaces + 1):
        x = -w / 2 + 1 + (w - 2) * i / max(spaces, 1)
        kit.poly("White", [(x - 0.06, 0.035, z + d / 2 - 1.2), (x + 0.06, 0.035, z + d / 2 - 1.2), (x + 0.06, 0.035, z + d / 2 - 5.8), (x - 0.06, 0.035, z + d / 2 - 5.8)])


def diner():
    """A long bright box with rounded ends, stools at the window, and a sign on the roof that can be read from afar."""
    w, d, h = 17, 7.5, 3.3
    kit = Kit("Diner", [(w + 1, 4, d, 0, 2, -3.5), (0.5, 7, 0.5, 10.6, 3.5, 4.5)])
    lot(kit, 25, 15, 0.5, 8)
    r, n = d / 2, 10
    outline = [(w / 2 - r + r * math.sin(a), -3.5 + r * math.cos(a)) for a in np.linspace(0, math.pi, n + 1)]
    outline += [(-w / 2 + r + r * math.sin(a), -3.5 + r * math.cos(a)) for a in np.linspace(math.pi, 2 * math.pi, n + 1)]
    loop = list(zip(outline, outline[1:] + outline[:1]))

    def ring(material, y0, y1, grow=0.0):
        for (x0, z0), (x1, z1) in loop:
            def out(x, z):
                cx = max(-w / 2 + r, min(w / 2 - r, x))
                l = math.hypot(x - cx, z + 3.5) or 1
                return x + (x - cx) / l * grow, z + (z + 3.5) / l * grow
            a, b = out(x0, z0), out(x1, z1)
            kit.poly(material, [(a[0], y0, a[1]), (b[0], y0, b[1]), (b[0], y1, b[1]), (a[0], y1, a[1])])

    ring("White", 0, 0.95)
    ring("SignRed", 0.42, 0.58, 0.03)
    ring("SignRed", 0.70, 0.78, 0.03)
    ring("PaneClear", 0.95, 2.45)
    ring("White", 2.45, 3.05)
    ring("ShopLight", 3.05, 3.17, 0.06)
    ring("SignRed", 3.17, 3.45, 0.10)
    for y, grow, material in ((3.45, 0.10, "SignRed"), (2.44, 0.0, "ShopWall")):
        pts = [(x, y, z) for x, z in outline]
        kit.poly("White" if y > 3 else "ShopWall", pts if y > 3 else pts[::-1])
    kit.poly("ShopFloor", [(x, 0.05, z) for x, z in outline])
    for (x0, z0), (x1, z1) in loop[::2]:
        kit.rod("Metal", (x0, 0.95, z0), (x0, 2.45, z0), 0.035, None, 6, False)
    for i in range(9):  # posts along the long sides
        for z in (0.25, -7.25):
            kit.rod("Metal", (-4.6 + i * 1.15, 0.95, z), (-4.6 + i * 1.15, 2.45, z), 0.03, None, 6, False)
    kit.box("SignRed", (11, 1.0, 0.7), (0, 0.55, -3.2))
    kit.box("Frame", (11.2, 0.06, 0.9), (0, 1.08, -3.2))
    for i in range(9):
        x = -4.8 + i * 1.2
        kit.rod("Metal+", (x, 0.05, -2.2), (x, 0.7, -2.2), 0.04, None, 6, False)
        kit.rod("SignRed+", (x, 0.7, -2.2), (x, 0.82, -2.2), 0.2, None, 12)
        kit.rod("ShopLight", (x, 2.0, -3.2), (x, 2.16, -3.2), 0.14, 0.05, 10)
    for i in range(5):  # booths
        x = -4.6 + i * 2.3
        kit.box("GoodsB", (0.35, 1.0, 1.2), (x - 0.8, 0.55, -0.6))
        kit.box("GoodsB", (0.35, 1.0, 1.2), (x + 0.8, 0.55, -0.6))
        kit.box("Frame", (0.8, 0.05, 1.1), (x, 0.78, -0.6))
    kit.box("Door", (1.1, 2.2, 0.1), (0, 1.15, 0.30))
    kit.box("SignRed", (2.2, 0.16, 1.4), (0, 2.62, 0.9))
    # On the roof.
    for x in (-3.4, 0, 3.4):
        kit.rod("Metal", (x, 3.4, -2.2), (x, 4.2, -2.2), 0.06, None, 6)
        kit.rod("Metal", (x, 3.4, -3.6), (x, 4.6, -2.3), 0.04, None, 6)
    kit.box("SignRed", (9.4, 1.7, 0.22), (0, 5.0, -2.2))
    kit.box("ShopLight", (9.6, 0.10, 0.26), (0, 5.88, -2.2))
    kit.box("ShopLight", (9.6, 0.10, 0.26), (0, 4.12, -2.2))
    FASCIA["Diner"] = [(0, 5.0, -2.08, 8.8, 1.3)]
    # The arrow by the road.
    kit.rod("Metal", (10.6, 0, 4.5), (10.6, 7.6, 4.5), 0.12, None, 8)
    kit.box("SignRed", (0.24, 1.6, 2.6), (10.6, 6.6, 4.5))
    kit.poly("ShopLight", [(10.8, 5.6, 5.6), (10.8, 5.6, 3.4), (10.8, 4.6, 4.5)][::-1])
    kit.poly("ShopLight", [(10.4, 5.6, 5.6), (10.4, 5.6, 3.4), (10.4, 4.6, 4.5)])


def motel():
    """Two floors of doors on a gallery, with a car space before each."""
    w, d, h = 30, 7.5, 2.9
    kit = Kit("Motel", [(w, 7, d, 0, 3.5, -4.5), (1, 8, 0.6, 15.5, 4, 4.5)])
    lot(kit, 34, 19, 0, 10)
    base = Kit("_m")
    walls = shell(base, w, d, h * 2 + 0.3, "Plaster")
    for floor in range(2):
        y = floor * (h + 0.15)
        for i in range(8):
            u = 0.6 + i * (w - 1.2) / 8
            walls[0].quad("Door", u + 0.25, u + 1.2, y + 0.05, y + 2.15, 0.03)
            walls[0].slab("Frame", u + 0.17, u + 1.28, y + 2.15, y + 2.24, 0.06)
            walls[0].quad("GlassLit", u + 1.6, u + 3.3, y + 0.85, y + 2.15, 0.02)
            walls[0].quad("Curtain", u + 1.6, u + 2.0, y + 0.85, y + 2.15, 0.028)
            walls[0].slab("Frame", u + 1.54, u + 3.36, y + 0.77, y + 0.85, 0.08)
            walls[0].slab("TileGreen", u + 1.5, u + 3.4, y + 0.1, y + 0.75, 0.03)
            walls[0].slab("ShopLight", u + 0.60, u + 0.84, y + 2.32, y + 2.48, 0.10)
        band(base, "GlassLit", walls[2], 8, y + 1.4, y + 2.1, 0, w, 1.6)
    flat_roof(base, w, d, h * 2 + 0.3, "TileGreen", up=0.3)
    for faces in base.faces.items():
        kit.faces.setdefault(faces[0], []).extend([[(np.array(co) + np.array([0, 0, -4.5]), n) for co, n in f] for f in faces[1]])
    from kit import props
    del props["_m"]
    front = -4.5 + d / 2
    kit.box("Concrete", (w, 0.16, 1.5), (0, h + 0.05, front + 0.75))
    kit.box("TileGreen", (w + 0.6, 0.18, 2.0), (0, h * 2 + 0.30, front + 0.9))
    for i in range(9):
        x = -w / 2 + 0.1 + (w - 0.2) * i / 8
        kit.rod("Frame", (x, 0, front + 1.4), (x, h * 2 + 0.25, front + 1.4), 0.06, None, 7, False)
    for y in (h + 0.55, h + 1.05):
        kit.rod("Frame", (-w / 2, y, front + 1.42), (w / 2, y, front + 1.42), 0.03, None, 6)
    for i in range(61):
        x = -w / 2 + w * i / 60
        kit.box("Frame+", (0.025, 0.9, 0.025), (x, h + 0.58, front + 1.42), skip="yY")
    for k in range(9):  # stairs at the end
        kit.box("Concrete", (0.30, 0.10, 1.1), (w / 2 + 0.2 + (8 - k) * 0.30, 0.3 + k * 0.33, front + 0.75))
    kit.box("SignRed", (0.5, 3.4, 2.4), (15.5, 6.4, 4.5))
    kit.box("ShopLight", (0.56, 0.12, 2.5), (15.5, 8.16, 4.5))
    kit.box("ShopLight", (0.56, 0.12, 2.5), (15.5, 4.64, 4.5))
    kit.rod("Metal", (15.5, 0, 4.5), (15.5, 4.8, 4.5), 0.16, None, 8)
    FASCIA["Motel"] = [(0, h * 2 + 0.75, front + 0.05, 9, 0.62)]
    kit.box("TileGreen", (10, 0.9, 0.16), (0, h * 2 + 0.78, front - 0.06))


def church():
    w, d, h, rise = 8.5, 15, 4.8, 4.2
    kit = Kit("Church", [(w, 8, d, 0, 4, -1), (3.6, 14, 3.6, 0, 7, 7.4)])
    walls = [Wall(kit, w, d, side) for side in range(4)]
    for i, s in enumerate(walls):
        n = int(h / 0.28)
        for k in range(n):  # weatherboards
            y = h * k / n
            s.poly("White", [(0, y, 0.05), (s.length, y, 0.05), (s.length, y + h / n, 0.0), (0, y + h / n, 0.0)])
        if i in (0, 2):
            s.poly("White", [(0, h, 0), (s.length, h, 0), (s.length / 2, h + rise, 0)])
        else:
            for k in range(4):
                u = 1.9 + k * 3.4
                s.quad("GlassBlue", u, u + 1.1, 1.3, 3.3, 0.07)
                s.poly("GlassBlue", [(u + 0.55 + 0.55 * math.cos(a), 3.3 + 0.8 * math.sin(a), 0.07) for a in np.linspace(0, math.pi, 9)])
                s.slab("Frame", u - 0.1, u + 1.2, 1.2, 1.3, 0.12)
                s.slab("Frame", u + 0.52, u + 0.58, 1.3, 4.0, 0.10)
    e = w / 2 + 0.45
    drop = 0.45 * rise / (w / 2)
    for s in (1, -1):
        quad = [(s * e, h - drop, -d / 2 - 0.4), (s * e, h - drop, d / 2 + 0.4), (0, h + rise, d / 2 + 0.4), (0, h + rise, -d / 2 - 0.4)]
        kit.poly("RoofSlate", quad[::-1] if s > 0 else quad)
        kit.poly("Frame", [(x, y - 0.14, z) for x, y, z in (quad if s > 0 else quad[::-1])])
    # The tower in front, moved a little into the nave.
    t = 3.4
    z = d / 2 - 0.2
    kit.box("White", (t, 11, t), (0, 5.5, z), skip="yY")
    kit.box("Frame", (t + 0.4, 0.25, t + 0.4), (0, 11, z))
    for a in range(4):
        c, s = math.cos(a * math.pi / 2), math.sin(a * math.pi / 2)
        p = lambda x, y, o: (x * c + o * s, y, z - x * s + o * c)
        kit.poly("Trim", [p(-0.6, 8.2, t / 2 + 0.02), p(0.6, 8.2, t / 2 + 0.02), p(0.6, 9.8, t / 2 + 0.02), p(-0.6, 9.8, t / 2 + 0.02)])
        for k in range(6):
            kit.poly("Frame", [p(-0.6, 8.25 + k * 0.26, t / 2 + 0.09), p(0.6, 8.25 + k * 0.26, t / 2 + 0.09), p(0.6, 8.40 + k * 0.26, t / 2 + 0.03), p(-0.6, 8.40 + k * 0.26, t / 2 + 0.03)])
        half = t / 2 + 0.25
        kit.poly("RoofSlate", [p(-half, 11.1, half), p(half, 11.1, half), (0, 18.2, z)])
    kit.box("Metal", (0.08, 1.3, 0.08), (0, 18.6, z))
    kit.box("Metal", (0.7, 0.08, 0.08), (0, 18.8, z))
    kit.box("Door", (1.6, 2.6, 0.1), (0, 1.35, z + t / 2 + 0.04))
    kit.poly("GlassBlue", [(0.8 * math.cos(a), 2.75 + 0.8 * math.sin(a), z + t / 2 + 0.05) for a in np.linspace(0, math.pi, 11)])
    for k in range(3):
        kit.box("Stone", (2.6 + 0.5 * k, 0.16, 0.5 + 0.35 * k), (0, 0.40 - 0.16 * k, z + t / 2 + 0.35 + 0.17 * k))


def lighthouse():
    kit = Kit("Lighthouse", [(6, 8, 6, 0, 4, 0)])
    kit.rod("Stone", (0, 0, 0), (0, 1.4, 0), 4.4, 4.1, 24)
    levels = [(1.4, 3.0, 3.00), (1.4 + 4.1, 2.62, 0), (9.6, 2.28, 0), (13.7, 1.98, 0), (17.8, 1.72, 0), (21.0, 1.55, 0)]
    for i in range(5):
        y0, r0 = levels[i][0], levels[i][1]
        y1, r1 = levels[i + 1][0], levels[i + 1][1]
        kit.rod("SignRed" if i % 2 else "White", (0, y0, 0), (0, y1, 0), r0, r1, 26, False)
    for k, y in enumerate((4.2, 8.0, 12.2, 16.2)):
        r = 3.0 - 1.45 * (y - 1.4) / 19.6 + 0.02
        a = k * 1.3
        kit.box("Trim", (0.6, 1.1, 0.12), (math.sin(a) * r, y, math.cos(a) * r), a)
        kit.box("Frame", (0.8, 0.10, 0.22), (math.sin(a) * r, y - 0.6, math.cos(a) * r), a)
    kit.box("Door", (1.1, 2.1, 0.2), (0, 2.45, 2.92))
    kit.rod("Trim", (0, 21.0, 0), (0, 21.25, 0), 2.35, 2.35, 26)
    for i in range(16):
        a = i * math.pi / 8
        kit.rod("Trim", (math.sin(a) * 2.25, 21.2, math.cos(a) * 2.25), (math.sin(a) * 2.25, 22.2, math.cos(a) * 2.25), 0.03, None, 5, False)
        b = a + math.pi / 8
        for y in (21.7, 22.2):
            kit.rod("Trim", (math.sin(a) * 2.25, y, math.cos(a) * 2.25), (math.sin(b) * 2.25, y, math.cos(b) * 2.25), 0.03, None, 5, False)
    kit.rod("PaneClear", (0, 21.25, 0), (0, 23.5, 0), 1.35, 1.35, 14, False)
    kit.rod("ShopLight", (0, 21.7, 0), (0, 23.0, 0), 0.6, 0.6, 14)
    for i in range(7):
        a = i * math.pi / 3.5
        kit.rod("Trim", (math.sin(a) * 1.38, 21.25, math.cos(a) * 1.38), (math.sin(a) * 1.38, 23.5, math.cos(a) * 1.38), 0.05, None, 5, False)
    kit.rod("SignRed", (0, 23.5, 0), (0, 25.0, 0), 1.75, 0.25, 20)
    kit.rod("Trim", (0, 25.0, 0), (0, 26.4, 0), 0.05, None, 6)


def container(kit, material, x, y, z, long=12.2, fine=""):
    w, h = 2.44, 2.6
    kit.box(material, (long, h - 0.16, w - 0.12), (x, y + h / 2, z), skip="y")
    for sx in (-1, 1):
        for sz in (-1, 1):
            kit.box(material, (0.16, h, 0.16), (x + sx * (long / 2 - 0.07), y + h / 2, z + sz * (w / 2 - 0.08)))
    for sz in (-1, 1):
        for yy in (y + 0.08, y + h - 0.08):
            kit.box(material, (long, 0.16, 0.10), (x, yy, z + sz * (w / 2 - 0.05)))
        n = 18
        for i in range(n):  # the folds in its sides
            u = x - long / 2 + 0.4 + (long - 0.8) * (i + 0.5) / n
            kit.box(material, (0.26, h - 0.36, 0.05), (u, y + h / 2, z + sz * (w / 2 - 0.05)), skip="yY")
    for s in (-0.55, 0.55):  # doors
        kit.box("Frame+", (0.03, h - 0.4, 0.05), (x + long / 2 + 0.01, y + h / 2, z + s))


BOXES = ("BoxRed", "BoxBlue", "BoxGreen", "BoxOrange", "BoxGrey")


def containers():
    for name, seed, rows in (("ContainersA", 3, 3), ("ContainersB", 8, 2)):
        kit = Kit(name, [])
        rng = random.Random(seed)
        high = 0
        for row in range(rows):
            levels = rng.choice((2, 3, 3, 4)) if rows == 3 else rng.choice((1, 2))
            high = max(high, levels)
            for level in range(levels):
                container(kit, rng.choice(BOXES), rng.uniform(-0.08, 0.08), level * 2.6, (row - (rows - 1) / 2) * 2.7)
        kit.colliders.append((12.3, high * 2.6, rows * 2.7, 0, high * 1.3, 0))


def crane():
    """The kind that lifts containers off ships. Its boom reaches out over -z, where the water is."""
    kit = Kit("Crane", [(2.4, 6, 2.4, x, 3, z) for x in (-8, 8) for z in (-8, 9)])
    M = "SignBlue"
    for x in (-8, 8):
        for z in (-8, 9):
            kit.box("Trim", (4.2, 1.1, 1.3), (x, 0.75, z))
            for k in (-1.5, -0.5, 0.5, 1.5):
                kit.rod("Metal", (x + k, 0.38, z - 0.35), (x + k, 0.38, z + 0.35), 0.36, None, 12)
            kit.box(M, (1.3, 30, 1.3), (x, 16, z), skip="yY")
        kit.box(M, (1.1, 1.5, 17), (x, 12, 0.5))
        kit.rod(M, (x, 12.5, -7.4), (x, 29.5, 8.4), 0.45, None, 8)
        kit.box(M, (1.1, 1.5, 17), (x, 30.6, 0.5))
    for z in (-8, 9):
        kit.box(M, (17, 1.6, 1.2), (0, 30.6, z))
        kit.box(M, (17, 1.2, 1.0), (0, 14, z))
    for x in (-2.2, 2.2):  # the boom
        kit.box(M, (0.9, 1.9, 72), (x, 32.6, -14))
        kit.rod(M, (x, 33.5, -8), (x * 0.4, 50, -4), 0.40, None, 8)
        kit.rod(M, (x, 33.5, 9), (x * 0.4, 50, -4), 0.30, None, 8)
        kit.rod("Trim", (x * 0.4, 50, -4), (x, 33.4, -46), 0.16, None, 6)
        kit.rod("Trim", (x * 0.4, 50, -4), (x, 33.4, -26), 0.16, None, 6)
        kit.rod("Trim", (x * 0.4, 50, -4), (x, 33.4, 21), 0.14, None, 6)
    for i in range(12):
        kit.box(M, (4.4, 0.4, 0.4), (0, 31.8, -48 + i * 6))
    kit.box("White", (6, 4.2, 8.5), (0, 35.4, 13))
    kit.box("Trim", (4.4, 1.0, 3.4), (0, 31.2, -28))  # the trolley with what hangs from it
    kit.box("White", (2.2, 2.4, 2.4), (3.2, 29.6, -26))
    kit.box("GlassBlue", (2.24, 1.0, 1.6), (3.2, 29.6, -26.45))
    for x in (-1.6, 1.6):
        for z in (-29.2, -26.8):
            kit.rod("Trim", (x, 30.8, z), (x * 2.2, 17.2, z), 0.04, None, 5, False)
    kit.box("SignYellow", (12.2, 0.5, 2.2), (0, 17, -28))
    container(kit, "BoxOrange", 0, 14.0, -28)
    kit.rod("SignRed", (0, 50, -4), (0, 50.8, -4), 0.35, None, 10)


def ship():
    """A freighter alongside. It lies along x with its bow towards +x; y = 0 is the water."""
    L, B, H = 104, 17, 8.4
    kit = Kit("Ship", [])

    def half(t):  # share of the beam, t from the stern at 0 to the bow at 1
        return min(1, 0.72 + t * 3.2) * (1 if t < 0.76 else max(0.0, 1 - ((t - 0.76) / 0.24) ** 2.2))

    n = 40
    rows = [(-1.2, 0.86, 0.0, "HullRed"), (0.4, 0.95, 0.4, "HullRed"), (0.401, 0.95, 0.4, "HullBlack"), (H * 0.55, 1.0, 1.4, None), (H, 1.0, 3.2, None)]
    def point(t, row, s):
        y, w, rake, _ = rows[row]
        flare = 1.0 if t < 0.76 else 1 - (1 - w) * 1.5
        up = y + (1.8 * max(0, (t - 0.84) / 0.16) ** 1.5 if row == 4 else 0)
        return (-L / 2 + L * t + rake * max(0, (t - 0.5) / 0.5) ** 2, up, s * B / 2 * half(t) * w * flare)
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        for s in (-1, 1):
            for r, material in ((0, "HullRed"), (2, "HullBlack"), (3, "HullBlack")):
                quad = [point(t0, r, s), point(t1, r, s), point(t1, r + 1, s), point(t0, r + 1, s)]
                kit.poly(material, quad if s > 0 else quad[::-1])
        a, b, c, d = point(t0, 4, 1), point(t1, 4, 1), point(t1, 4, -1), point(t0, 4, -1)
        drop = lambda p: (p[0], p[1] - 0.9, p[2])
        kit.poly("Deck", [drop(a), drop(b), drop(c), drop(d)])
    for r, material in ((0, "HullRed"), (2, "HullBlack"), (3, "HullBlack")):
        kit.poly(material, [point(0, r, -1), point(0, r, 1), point(0, r + 1, 1), point(0, r + 1, -1)])
    # The bridge at the stern.
    x = -L / 2 + 10
    for i, (w, d, h) in enumerate(((13, 15, 3.0), (11, 14, 2.9), (10, 13, 2.9), (9.5, 13, 2.9), (8, 16.6, 2.8))):
        y = H - 0.6 + 2.95 * i
        kit.box("White", (w, h, d), (x, y + h / 2, 0), skip="y")
        for s in (-1, 1):
            if i == 4:
                kit.box("Trim", (w * 0.9, 1.1, 0.06), (x, y + 1.75, s * d / 2))
            else:
                for k in range(5):
                    kit.box("Trim", (0.7, 0.7, 0.06), (x - w * 0.36 + w * 0.18 * k, y + 1.7, s * d / 2))
        kit.box("Trim", (0.06, 1.1 if i == 4 else 0.7, d * 0.9), (x + w / 2, y + 1.75, 0))
    kit.box("SignBlue", (4.2, 6.5, 4.4), (x - 5.4, H + 14.6, 0))
    kit.box("White", (4.26, 1.4, 4.46), (x - 5.4, H + 15.8, 0))
    kit.rod("White", (x + 1, H + 14, 0), (x + 1, H + 22, 0), 0.25, 0.12, 8)
    kit.box("White", (0.2, 0.2, 5.0), (x + 1, H + 18.5, 0))
    kit.rod("White", (L / 2 - 6, H, 0), (L / 2 - 6, H + 8, 0), 0.22, 0.12, 8)
    # What it carries. Plain boxes: nobody comes near.
    rng = random.Random(5)
    for bay in range(5):
        bx = -L / 2 + 26 + bay * 13.2
        room = 6 if bay < 4 else 4
        for col in range(room):
            for level in range(rng.choice((2, 3, 3, 4)) if bay < 4 else 2):
                kit.box(rng.choice(BOXES), (12.2, 2.54, 2.40), (bx, H - 0.7 + 2.6 * level + 1.3, (col - (room - 1) / 2) * 2.5), skip="y")
        kit.box("SignYellow", (0.5, 6, 0.5), (bx + 6.6, H + 2, -7.4))
        kit.box("SignYellow", (0.5, 6, 0.5), (bx + 6.6, H + 2, 7.4))


def sailboat():
    kit = Kit("SailBoat", [])
    n = 14
    def hull(t, y, s):
        w = 1.35 * math.sin(math.pi * min(1, 0.22 + t * 0.78)) ** 0.7 * (0.55 + 0.45 * y)
        return (-4.5 + 9 * t + 0.6 * y * t, -0.3 + 1.35 * y, s * max(w, 0.02))
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        for s in (-1, 1):
            quad = [hull(t0, 0, s), hull(t1, 0, s), hull(t1, 1, s), hull(t0, 1, s)]
            kit.poly("White", quad if s > 0 else quad[::-1])
        kit.poly("Wood", [hull(t0, 0.98, 1), hull(t1, 0.98, 1), hull(t1, 0.98, -1), hull(t0, 0.98, -1)])
    kit.poly("White", [hull(0, 0, -1), hull(0, 0, 1), hull(0, 1, 1), hull(0, 1, -1)])
    kit.box("White", (2.6, 0.55, 1.4), (0.3, 1.25, 0))
    kit.rod("Frame", (0.8, 1, 0), (0.8, 11.5, 0), 0.07, 0.05, 7)
    kit.rod("Frame", (0.8, 1.9, 0), (-3.6, 2.1, 0), 0.05, None, 6)
    def sail(pts):
        kit.poly("Sail", pts)
        kit.poly("Sail", pts[::-1])
    sail([(0.7, 2.1, 0), (-3.5, 2.25, 0.35), (-1.6, 6.5, 0.45), (0.7, 11.3, 0)][::-1])
    sail([(1.0, 1.4, 0.4), (5.0, 1.15, 0), (0.95, 10.0, 0)])


def warehouse():
    w, d, h, rise = 26, 20, 7.2, 2.2
    kit = Kit("Warehouse", [(w, h, d, 0, h / 2, 0)])
    for side in range(4):
        s = Wall(kit, w, d, side)
        s.slab("StoneDark", 0, s.length, 0, 0.7, 0.10, 0, "b")
        n = int(s.length / 0.55)
        for i in range(n):  # corrugated sheet
            a, b = s.length * i / n, s.length * (i + 1) / n
            m = (a + b) / 2
            tops = [h + (rise * (1 - abs(u - s.length / 2) / (s.length / 2)) if side in (0, 2) else 0) for u in (a, m, b)]
            s.poly("Sheet", [(a, 0.6, 0), (m, 0.6, 0.06), (m, tops[1], 0.06), (a, tops[0], 0)])
            s.poly("Sheet", [(m, 0.6, 0.06), (b, 0.6, 0), (b, tops[2], 0), (m, tops[1], 0.06)])
        if side == 0:
            for k in range(4):
                u = 2.0 + k * 5.8
                s.slab("Frame", u - 0.2, u + 4.2, 0, 4.4, 0.10)
                for j in range(9):
                    s.slab("Shutter", u, u + 4.0, 0.05 + j * 0.46, 0.05 + (j + 1) * 0.46 - 0.03, 0.05, 0.10)
                s.slab("RubberDark", u - 0.35, u - 0.2, 0.6, 1.5, 0.35)
                s.slab("RubberDark", u + 4.2, u + 4.35, 0.6, 1.5, 0.35)
                s.slab("ShopLight", u + 1.6, u + 2.4, 4.65, 4.80, 0.35)
                s.quad("Trim", u + 4.4, u + 5.4, 0.05, 2.2, 0.12) if k == 3 else None
        else:
            band(kit, "Glass", s, 6, 5.2, 6.2, 0.6, s.length - 0.6, 1.2)
    for s in (1, -1):
        quad = [(s * (w / 2 + 0.3), h - 0.05, -d / 2 - 0.3), (s * (w / 2 + 0.3), h - 0.05, d / 2 + 0.3), (0, h + rise, d / 2 + 0.3), (0, h + rise, -d / 2 - 0.3)]
        kit.poly("RoofIron", quad[::-1] if s > 0 else quad)
        for z in (-6, 0, 6):
            x0, x1 = s * 4, s * 9
            y = lambda x: h + rise * (1 - abs(x) / (w / 2)) + 0.06
            quad = [(x1, y(x1), z - 0.8), (x1, y(x1), z + 0.8), (x0, y(x0), z + 0.8), (x0, y(x0), z - 0.8)]
            kit.poly("GlassBlue", quad[::-1] if s > 0 else quad)
    for z in (-7, 1):
        kit.rod("Metal", (0, h + rise - 0.2, z), (0, h + rise + 0.8, z), 0.5, None, 12)
        kit.rod("Metal", (0, h + rise + 0.8, z), (0, h + rise + 1.1, z), 0.75, 0.1, 12)
    kit.box("SignBlue", (9, 1.3, 0.12), (0, 6.2, d / 2 + 0.12))
    FASCIA["Warehouse"] = [(0, 6.2, d / 2 + 0.19, 8.4, 0.95)]


def factory():
    """Brick, a roof like a saw, and two chimneys."""
    w, d, h = 32, 20, 6.8
    kit = Kit("Factory", [(w, h + 2, d, 0, (h + 2) / 2, 0), (3, 10, 3, -19, 5, -4)])
    for side in range(4):
        s = Wall(kit, w, d, side)
        n = 7 if side in (0, 2) else 4
        s.quad("Brick", 0, s.length, 0, h)
        s.slab("StoneDark", 0, s.length, 0, 0.5, 0.08, 0, "b")
        s.slab("Stone", 0, s.length, h - 0.25, h, 0.16)
        for i in range(n + 1):
            u = s.length * i / n
            s.slab("BrickDark", max(0, u - 0.3), min(s.length, u + 0.3), 0, h, 0.22, 0, "b")
        for i in range(n):
            a = s.length * i / n + 0.8
            b = s.length * (i + 1) / n - 0.8
            if side == 0 and i == 3:
                s.quad("Trim", a, b, 0, 4.2, 0.02)
                for k in range(8):
                    s.slab("Shutter", a, b, 0.05 + k * 0.5, 0.52 + k * 0.5, 0.05)
                continue
            s.quad("Glass", a, b, 1.5, 5.4, 0.02)
            s.slab("Stone", a - 0.1, b + 0.1, 1.35, 1.5, 0.12)
            for k in range(1, 5):
                s.slab("Trim+", a + (b - a) * k / 5 - 0.02, a + (b - a) * k / 5 + 0.02, 1.5, 5.4, 0.05, 0.02)
            for k in range(1, 6):
                s.slab("Trim+", a, b, 1.5 + 0.65 * k - 0.02, 1.5 + 0.65 * k + 0.02, 0.04, 0.02)
    teeth = 5
    for i in range(teeth):
        x0, x1 = -w / 2 + w * i / teeth, -w / 2 + w * (i + 1) / teeth
        kit.poly("Glass", [(x0, h, -d / 2), (x0, h, d / 2), (x0, h + 2.6, d / 2), (x0, h + 2.6, -d / 2)])
        kit.poly("RoofIron", [(x0, h + 2.6, d / 2), (x1, h, d / 2), (x1, h, -d / 2), (x0, h + 2.6, -d / 2)])
        for z in (-d / 2, d / 2):
            tri = [(x0, h, z), (x1, h, z), (x0, h + 2.6, z)]
            kit.poly("Brick", tri if z > 0 else tri[::-1])
    for x, z, top in ((-19, -4, 30), (-19, 3.5, 25)):
        kit.rod("Brick", (x, 0, z), (x, top, z), 1.5, 0.95, 18)
        kit.rod("BrickDark", (x, top - 1.6, z), (x, top - 0.6, z), 1.15, None, 18)
        for y in (top * 0.72, top * 0.80):
            kit.rod("White", (x, y, z), (x, y + 0.9, z), 1.5 - 0.55 * y / top + 0.03, None, 18, False)
    kit.box("Stone", (11, 1.4, 0.14), (0, 5.85, d / 2 + 0.24))
    FASCIA["Factory"] = [(0, 5.85, d / 2 + 0.33, 10.2, 1.0)]


def tanks():
    kit = Kit("Tanks", [(8.4, 8, 8.4, -5.2, 4, -1), (6.4, 6, 6.4, 4.4, 3, -3), (6.4, 6, 6.4, 5.6, 3, 4.2)])
    kit.poly("Plaza", [(-11, 0.02, 9), (11, 0.02, 9), (11, 0.02, -8), (-11, 0.02, -8)])
    for x, z, r, h in ((-5.2, -1, 4.2, 9.5), (4.4, -3, 3.2, 7.2), (5.6, 4.2, 3.2, 7.2)):
        kit.rod("White", (x, 0, z), (x, h, z), r, None, 28)
        kit.rod("White", (x, h, z), (x, h + 0.9, z), r, 0.3, 28)
        kit.rod("SignBlue", (x, h - 1.7, z), (x, h - 0.9, z), r + 0.02, None, 28, False)
        for y in (h * 0.25, h * 0.5, h * 0.75):
            kit.rod("Pipe", (x, y, z), (x, y + 0.08, z), r + 0.04, None, 28, False)
        for k in range(int(h / 0.55)):  # stairs that wind round it
            a = k * 0.13 + 0.4
            kit.box("Metal+", (0.9, 0.06, 0.34), (x + math.sin(a) * (r + 0.45), 0.4 + k * 0.55, z + math.cos(a) * (r + 0.45)), a + math.pi / 2)
        for k in range(24):
            a, b = k * math.pi / 12, (k + 1) * math.pi / 12
            kit.rod("Metal", (x + math.sin(a) * r, h + 0.95, z + math.cos(a) * r), (x + math.sin(b) * r, h + 0.95, z + math.cos(b) * r), 0.03, None, 5, False)
            kit.rod("Metal", (x + math.sin(a) * r, h, z + math.cos(a) * r), (x + math.sin(a) * r, h + 0.95, z + math.cos(a) * r), 0.025, None, 5, False)
    for y, z in ((0.7, 7.4), (1.1, 7.4), (0.7, 7.9)):
        kit.rod("SignYellow", (-10, y, z), (10, y, z), 0.14, None, 9)
    for x in (-9, -3, 3, 9):
        kit.box("Metal", (0.14, 1.3, 0.9), (x, 0.65, 7.65))


def stadium():
    """A bowl of seats under a ring of roof, with four masts of lights."""
    kit = Kit("Stadium", [])
    n = 44
    A, B = 62, 48

    def at(k, grow, y):
        a = 2 * math.pi * k / n
        c, s = math.cos(a), math.sin(a)
        p = 2.6  # between an ellipse and a box
        l = (abs(c) ** p + abs(s) ** p) ** (-1 / p)
        return ((A + grow) * l * c, y, (B + grow) * l * s)

    def ring(material, g0, y0, g1, y1, which=lambda k: True):
        for k in range(n):
            if which(k):
                kit.poly(material, [at(k + 1, g0, y0), at(k, g0, y0), at(k, g1, y1), at(k + 1, g1, y1)])

    ring("Concrete", 0, 0, 1.5, 6)
    ring("Glass", 1.5, 6, 2.2, 9.5)
    ring("Concrete", 2.2, 9.5, 4.0, 12)
    ring("SignBlue", 4.0, 12, 4.2, 14.5)
    ring("White", 4.2, 14.5, 5.0, 22)
    ring("Frame", 5.0, 22, -15, 25.5)  # the roof
    for k in range(n):  # its underside and what is seen of the seats
        kit.poly("Frame", [at(k, -15, 25.3), at(k + 1, -15, 25.3), at(k + 1, 4.8, 21.8), at(k, 4.8, 21.8)])
        kit.poly("SignRed" if k % 4 < 2 else "White", [at(k, 2, 16), at(k + 1, 2, 16), at(k + 1, -20, 2), at(k, -20, 2)])
        a, b = np.array(at(k, 0.1, 0)), np.array(at(k, 4.6, 14))
        kit.rod("White", a, b, 0.55, 0.45, 6, False)
        kit.rod("White", b, at(k, 5.4, 23.0), 0.4, 0.3, 6, False)
    kit.poly("Pitch", [at(k, -20, 1.0) for k in range(n, 0, -1)])
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * (A - 4), sz * (B - 2)
            kit.rod("Metal", (x, 0, z), (x, 39, z), 0.9, 0.5, 9)
            t = math.atan2(-x, -z)
            kit.box("Trim", (10, 6, 0.7), (x, 41, z), t)
            for i in range(5):
                for j in range(3):
                    u, v = (i - 2) * 1.9, (j - 1) * 1.8
                    kit.box("ShopLight", (1.3, 1.2, 0.1), (x + u * math.cos(t) + 0.42 * math.sin(t), 41 + v, z - u * math.sin(t) + 0.42 * math.cos(t)), t)
    kit.box("SignBlue", (26, 5, 0.8), (0, 18, B + 5.6))
    FASCIA["Stadium"] = [(0, 18, B + 6.06, 24, 3.6)]
    for x in (-9, 0, 9):
        kit.box("Trim", (5, 4.4, 0.5), (x, 2.2, B + 1.1))


def turbine():
    kit = Kit("WindTurbine", [(3, 6, 3, 0, 3, 0)])
    kit.rod("White", (0, 0, 0), (0, 0.5, 0), 2.4, 2.4, 20)
    kit.rod("White", (0, 0.5, 0), (0, 52, 0), 1.7, 0.95, 18)
    kit.box("White", (2.6, 2.6, 7.5), (0, 53, 0.6))
    kit.rod("White", (0, 53, 4.3), (0, 53, 5.9), 1.35, 0.35, 16)
    for k in range(3):
        a = 0.5 + k * 2 * math.pi / 3
        d = np.array([math.sin(a), math.cos(a), 0])
        u = np.array([math.cos(a), -math.sin(a), 0])
        c = np.array([0, 53, 5.0])
        spine = [(0.5, 0.5, 0.35), (4.5, 1.35, 0.28), (13, 0.85, 0.16), (25, 0.18, 0.05)]
        for (r0, w0, t0), (r1, w1, t1) in zip(spine, spine[1:]):
            p = lambda r, w, t: [c + d * r - u * w * 0.35 + np.array([0, 0, t]), c + d * r + u * w * 0.65, c + d * r - u * w * 0.35 - np.array([0, 0, t])]
            a0, a1 = p(r0, w0, t0), p(r1, w1, t1)
            for i in range(3):
                j = (i + 1) % 3
                quad = [a0[i], a0[j], a1[j], a1[i]]
                m = sum(quad) / 4 - c - d * (r0 + r1) / 2
                nn = np.cross(quad[1] - quad[0], quad[2] - quad[0])
                kit.poly("White", quad if nn @ m > 0 else quad[::-1])


def ferris():
    kit = Kit("FerrisWheel", [(9, 5, 8, 0, 2.5, 0)])
    R, H = 14, 17.5
    for z in (-2.6, 2.6):
        for s in (-1, 1):
            kit.rod("White", (s * 6.5, 0, z * 1.5), (0, H, z * 0.55), 0.32, 0.24, 9)
        for r in (R, R * 0.62):
            for k in range(32):
                a, b = k * math.pi / 16, (k + 1) * math.pi / 16
                kit.rod("SignRed" if r == R else "White", (math.sin(a) * r, H + math.cos(a) * r, z * 0.5), (math.sin(b) * r, H + math.cos(b) * r, z * 0.5), 0.12, None, 6, False)
        for k in range(16):
            a = k * math.pi / 8
            kit.rod("White", (0, H, z * 0.5), (math.sin(a) * R, H + math.cos(a) * R, z * 0.5), 0.06, None, 5, False)
            kit.rod("ShopLight", (math.sin(a) * R * 0.97, H + math.cos(a) * R * 0.97, z * 0.56), (math.sin(a) * R * 0.97, H + math.cos(a) * R * 0.97, z * 0.60), 0.22, None, 8)
    kit.rod("Trim", (0, H, -2), (0, H, 2), 0.55, None, 14)
    for k in range(16):
        a = k * math.pi / 8
        x, y = math.sin(a) * R, H + math.cos(a) * R
        kit.rod("Trim", (x, y, -1.4), (x, y, 1.4), 0.08, None, 6)
        color = ("GoodsA", "GoodsB", "GoodsC", "White")[k % 4]
        kit.box(color, (1.7, 0.9, 1.7), (x, y - 1.75, 0))
        kit.box(color, (1.8, 0.14, 1.8), (x, y - 0.35, 0))
        for sx in (-0.75, 0.75):
            for sz in (-0.75, 0.75):
                kit.box("Frame", (0.08, 1.0, 0.08), (x + sx, y - 0.85, sz), skip="yY")
    kit.box("Wood", (13, 0.6, 9), (0, 0.3, 0))
    kit.box("SignRed", (2.6, 2.6, 2.2), (8.6, 1.3, 2.8))
    kit.box("White", (3.0, 0.3, 2.6), (8.6, 2.75, 2.8))


def rocks():
    for name, seed, parts in (("RockA", 4, ((0, 0.9, 0, 1.7), (1.5, 0.5, 0.4, 0.9), (-1.2, 0.35, 0.9, 0.7))), ("RockB", 9, ((0, 1.7, 0, 2.7), (-2.1, 0.8, 0.5, 1.4), (1.9, 0.5, -0.7, 1.1), (0.8, 0.4, 2.0, 0.7)))):
        kit = Kit(name, [])
        for i, (x, y, z, r) in enumerate(parts):
            kit.blob("Boulder", (x, y * 0.7, z), r, seed + i, 0.34, 0.75, 2)
    kit = Kit("SeaRock", [])  # stands in the water, with a lighthouse on it sometimes
    for i, (x, y, z, r) in enumerate(((0, 0, 0, 11), (8, -1, 3, 6), (-8, -1.5, -3, 7), (2, -1, -8, 5), (-3, -1, 8, 5.5))):
        kit.blob("Boulder", (x, y - 0.6, z), r, 31 + i, 0.20, 0.42, 3)


def tunnel_light():
    kit = Kit("TunnelLight", [])
    kit.box("Metal", (0.5, 0.10, 2.4), (0, 0.05, 0))
    kit.box("AlwaysLit", (0.36, 0.05, 2.2), (0, -0.02, 0))
    kit = Kit("TunnelFan", [])
    kit.rod("Metal", (-0.05, 0, -1.6), (-0.05, 0, 1.6), 0.55, None, 18)
    kit.rod("Trim", (-0.05, 0, 1.6), (-0.05, 0, 1.63), 0.46, None, 18)
    for z in (-1.0, 1.0):
        kit.rod("Trim", (0, 0.5, z), (0, 0.95, z), 0.05, None, 6)


def bollard():
    kit = Kit("Bollard", [(0.6, 0.8, 0.6, 0, 0.4, 0)])
    kit.rod("Trim", (0, 0, 0), (0, 0.55, 0), 0.24, 0.20, 12)
    kit.rod("Trim", (0, 0.55, 0), (0, 0.75, 0), 0.36, 0.32, 12)


for make in (diner, motel, church, lighthouse, containers, crane, ship, sailboat, warehouse, factory, tanks, stadium, turbine, ferris, rocks, tunnel_light, bollard):
    make()
PLACES = {"Tanks": (22, 17), "ContainersA": (14, 9), "Diner": (25, 15), "Motel": (37, 19), "Warehouse": (26, 20), "Factory": (32, 20), "Stadium": (134, 106)}
