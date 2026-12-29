"""Draws the shapes and icons of the menus into one small picture and writes it to src/shared/Interface/Atlas.luau.
python3 tools/ui_atlas.py [preview folder]
Everything is white; the menus colour it. Needs: pip install pillow numpy lz4."""
import base64, math, os, sys
import lz4.block
import numpy as np
from PIL import Image, ImageDraw

S = 6  # drawn this many times larger, then shrunk, for smooth edges
W, H = 1024, 512
sheet = Image.new("L", (W, H), 0)
at, shelf = {}, [0, 0, 0]


def put(name, image):
    w, h = image.size
    if shelf[0] + w > W:
        shelf[0], shelf[1], shelf[2] = 0, shelf[1] + shelf[2] + 2, 0
    x, y = shelf[0], shelf[1]
    assert y + h <= H, "the sheet is full"
    sheet.paste(image, (x, y))
    shelf[0] += w + 2
    shelf[2] = max(shelf[2], h)
    at[name] = (x, y, w, h)


def canvas(w, h):
    image = Image.new("L", (w * S, h * S), 0)
    return image, ImageDraw.Draw(image)


def shrink(image):
    return image.resize((image.width // S, image.height // S), Image.LANCZOS)


def ends(name, w, h, points, line):
    """A slanted end: filled, and as a line along its slope."""
    image, d = canvas(w, h)
    d.polygon([(x * S, y * S) for x, y in points], fill=255)
    put(name, shrink(image))
    if line:
        image, d = canvas(w, h)
        (x0, y0), (x1, y1) = line
        k, t = math.hypot(x1 - x0, y1 - y0), THICK[name] / 2
        nx, ny = (y1 - y0) / k * t, -(x1 - x0) / k * t
        ex, ey = (x1 - x0) / k * 9, (y1 - y0) / k * 9
        x0, y0, x1, y1 = x0 + abs(nx) * LINE_IN[name] - ex, y0 - ey, x1 + abs(nx) * LINE_IN[name] + ex, y1 + ey
        d.polygon([((x0 + nx) * S, (y0 + ny) * S), ((x1 + nx) * S, (y1 + ny) * S), ((x1 - nx) * S, (y1 - ny) * S), ((x0 - nx) * S, (y0 - ny) * S)], fill=255)
        put(name + "Line", shrink(image))


# --- The ends of slanted things: a bit less than a third of the height wide. And corners cut off, for panels.
T, LEAN = 144, 42
THICK = {"slantLeft": 7, "slantRight": 7, "cutTop": 5, "cutLow": 5}
LINE_IN = {"slantLeft": 1, "slantRight": -1, "cutTop": 1, "cutLow": -1}
ends("slantLeft", LEAN, T, [(LEAN, 0), (LEAN, T), (0, T)], ((LEAN, 0), (0, T)))
ends("slantRight", LEAN, T, [(0, 0), (LEAN, 0), (0, T)], ((LEAN, 0), (0, T)))
ends("cutTop", 40, 40, [(40, 0), (40, 40), (0, 40)], ((40, 0), (0, 40)))
ends("cutLow", 40, 40, [(0, 0), (40, 0), (0, 40)], ((40, 0), (0, 40)))
image, d = canvas(40, 96)
d.polygon([(28 * S, 0), (40 * S, 0), (12 * S, 96 * S), (0, 96 * S)], fill=255)
put("slash", shrink(image))
# Speed lines behind the name of the game.
ends("streak", 160, 16, [(16, 0), (160, 4), (10, 15), (4, 15)], None)
for name, line in (("key", None), ("keyLine", 3.4)):
    image, d = canvas(56, 56)
    d.rounded_rectangle((0, 0, 56 * S - 1, 56 * S - 1), 11 * S, fill=255)
    if line:
        k = int(line * S)
        d.rounded_rectangle((k, k, 56 * S - 1 - k, 56 * S - 1 - k), int((11 - line) * S), fill=0)
    put(name, shrink(image))
image, d = canvas(48, 48)
d.ellipse((0, 0, 48 * S - 1, 48 * S - 1), fill=255)
put("disc", shrink(image))


# --- Icons, on a field of 64 by 64.
def icon(name):
    def wrap(draw):
        image, d = canvas(64, 64)

        class Pen:
            def poly(self, *pts, off=False):
                d.polygon([(x * S, y * S) for x, y in pts], fill=0 if off else 255)

            def disc(self, x, y, r, off=False):
                d.ellipse(((x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S), fill=0 if off else 255)

            def oval(self, x, y, rx, ry, off=False):
                d.ellipse(((x - rx) * S, (y - ry) * S, (x + rx) * S, (y + ry) * S), fill=0 if off else 255)

            def ring(self, x, y, r, w):
                self.disc(x, y, r)
                self.disc(x, y, r - w, True)

            def box(self, x0, y0, x1, y1, r=0, off=False):
                d.rounded_rectangle((x0 * S, y0 * S, x1 * S, y1 * S), r * S, fill=0 if off else 255)

            def line(self, *pts, w=6, off=False):
                q = [(x * S, y * S) for x, y in pts]
                d.line(q, fill=0 if off else 255, width=int(w * S), joint="curve")
                for x, y in (q[0], q[-1]):
                    d.ellipse((x - w * S / 2, y - w * S / 2, x + w * S / 2, y + w * S / 2), fill=0 if off else 255)

            def arc(self, x, y, r, a, b, w):
                d.arc(((x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S), a, b, fill=255, width=int(w * S))

        draw(Pen())
        put(name, shrink(image))
    return wrap


def star(cx, cy, r, inner=0.42):
    return [(cx + math.sin(i * math.pi / 5) * (r if i % 2 == 0 else r * inner), cy - math.cos(i * math.pi / 5) * (r if i % 2 == 0 else r * inner)) for i in range(10)]


@icon("gear")
def _(p):
    for i in range(8):
        a = i * math.pi / 4
        ca, sa = math.cos(a), math.sin(a)
        q = [(-7, -30), (7, -30), (9, -18), (-9, -18)]
        p.poly(*[(32 + x * ca - y * sa, 32 + x * sa + y * ca) for x, y in q])
    p.disc(32, 32, 22)
    p.disc(32, 32, 9.5, True)


@icon("lock")
def _(p):
    p.arc(32, 25, 15, 180, 360, 6)
    p.box(17, 24, 23, 34); p.box(41, 24, 47, 34)
    p.box(11, 30, 53, 58, 4)
    p.disc(32, 42, 4.5, True); p.box(30, 42, 34, 51, 1, True)


@icon("star")
def _(p):
    p.poly(*star(32, 34, 29))


@icon("starLine")
def _(p):
    p.poly(*star(32, 34, 29)); p.poly(*star(32, 34, 20.5), off=True)


@icon("check")
def _(p):
    p.line((13, 33), (27, 47), (52, 18), w=8.5)


@icon("right")
def _(p):
    p.line((23, 11), (44, 32), (23, 53), w=8)


@icon("left")
def _(p):
    p.line((41, 11), (20, 32), (41, 53), w=8)


@icon("arrow")
def _(p):
    p.line((8, 32), (54, 32), w=7); p.line((36, 13), (55, 32), (36, 51), w=7)


@icon("down")
def _(p):
    p.line((11, 14), (32, 33), (53, 14), w=7); p.line((11, 33), (32, 52), (53, 33), w=7)


@icon("enter")
def _(p):
    p.line((52, 14), (52, 38), (14, 38), w=6.5); p.line((26, 24), (12, 38), (26, 52), w=6.5)


@icon("person")
def _(p):
    p.disc(32, 19, 13); p.box(10, 36, 54, 72, 18); p.box(0, 60, 64, 64, 0, True)


@icon("people")
def _(p):
    p.disc(45, 21, 9); p.box(30, 34, 62, 70, 14)
    p.disc(23, 19, 15, True); p.box(1, 31, 45, 70, 18, True)
    p.disc(23, 19, 11.5); p.box(4, 34, 42, 70, 16)
    p.box(0, 58, 64, 64, 0, True)


@icon("crown")
def _(p):
    p.poly((6, 18), (20, 32), (32, 10), (44, 32), (58, 18), (53, 48), (11, 48)); p.box(11, 51, 53, 57, 1)


@icon("pin")
def _(p):
    p.disc(32, 24, 19); p.poly((15, 32), (49, 32), (32, 60)); p.disc(32, 24, 7.5, True)


@icon("coins")
def _(p):
    for x, y0, n in ((41, 52, 4), (21, 54, 2)):
        for i in range(n):
            y = y0 - i * 10
            p.oval(x, y, 17.5, 7.5, True); p.box(x - 17.5, y - 5, x + 17.5, y, 0, True)
            p.oval(x, y, 15.5, 5.6); p.box(x - 15.5, y - 5, x + 15.5, y); p.oval(x, y - 5, 15.5, 5.6)
            p.oval(x, y - 5, 11, 3, True); p.oval(x, y - 4.2, 9, 2.2)


@icon("parcel")
def _(p):
    p.poly((32, 5), (57, 18), (57, 46), (32, 59), (7, 46), (7, 18))
    p.line((7, 19), (32, 32), (57, 19), w=3.4, off=True); p.line((32, 32), (32, 60), w=3.4, off=True); p.line((20, 11.5), (45, 25), w=3, off=True)


@icon("clock")
def _(p):
    p.box(27, 2, 37, 9, 1); p.ring(32, 36, 25, 6); p.line((32, 36), (32, 21), w=5.5); p.line((32, 36), (42, 41), w=5.5)


@icon("endless")
def _(p):
    # A lying eight.
    pts = []
    for i in range(121):
        a = i * math.tau / 120
        k = 1 + math.sin(a) ** 2
        pts.append((32 + 27 * math.cos(a) / k, 32 + 36 * math.sin(a) * math.cos(a) / k))
    for x, y in pts:
        p.disc(x, y, 3.8)
    p.line(*pts, w=7.4)


@icon("lanes")
def _(p):
    p.poly((22, 6), (42, 6), (62, 58), (2, 58))
    for a, b in ((9, 17), (23, 34), (41, 55)):
        w0, w1 = 1 + a * 0.045, 1 + b * 0.045
        p.poly((32 - w0, a), (32 + w0, a), (32 + w1, b), (32 - w1, b), off=True)


@icon("police")
def _(p):
    p.box(8, 48, 56, 57, 2); p.poly((15, 45), (18, 24), (24, 18), (40, 18), (46, 24), (49, 45)); p.line((32, 26), (32, 37), w=5, off=True)
    p.line((32, 5), (32, 11), w=5); p.line((9, 13), (14, 18), w=5); p.line((55, 13), (50, 18), w=5)


@icon("trophy")
def _(p):
    p.ring(14, 19, 10, 5); p.ring(50, 19, 10, 5); p.poly((14, 6), (50, 6), (47, 28), (38, 38), (26, 38), (17, 28)); p.box(28, 36, 36, 50); p.box(17, 49, 47, 57, 2)


@icon("calendar")
def _(p):
    p.box(6, 11, 58, 58, 4); p.box(12, 26, 52, 52, 1, True); p.box(17, 4, 23, 16, 2); p.box(41, 4, 47, 16, 2); p.line((22, 39), (29, 46), (42, 32), w=5)


@icon("bug")
def _(p):
    p.oval(32, 37, 16, 20); p.disc(32, 15, 9)
    for y, e in ((27, 20), (38, 38), (49, 57)):
        p.line((18, y), (6, e), w=4.5); p.line((46, y), (58, e), w=4.5)
    p.line((32, 24), (32, 56), w=3.4, off=True)


@icon("book")
def _(p):
    p.poly((4, 11), (24, 11), (32, 17), (32, 56), (24, 51), (4, 51)); p.poly((60, 11), (40, 11), (32, 17), (32, 56), (40, 51), (60, 51)); p.line((32, 18), (32, 58), w=3, off=True)
    for y in (22, 31, 40):
        p.line((10, y), (24, y + 1), w=2.6, off=True); p.line((40, y + 1), (54, y), w=2.6, off=True)


@icon("signal")
def _(p):
    p.disc(32, 50, 6); p.arc(32, 50, 21, 222, 318, 6.5); p.arc(32, 50, 36, 222, 318, 6.5)


@icon("paint")
def _(p):
    p.box(8, 8, 46, 26, 4); p.line((46, 17), (56, 17), (56, 34), (32, 34), (32, 40), w=4.6); p.box(26, 40, 38, 60, 3)


@icon("wraps")
def _(p):
    p.box(6, 12, 58, 52, 3)
    for x in range(-40, 80, 16):
        p.poly((x + 40, 12), (x + 48, 12), (x + 8, 52), (x, 52), off=True)


@icon("wheels")
def _(p):
    p.ring(32, 32, 28, 6.5); p.disc(32, 32, 7)
    for i in range(5):
        a = i * math.tau / 5 - math.pi / 2
        p.line((32, 32), (32 + math.cos(a) * 21, 32 + math.sin(a) * 21), w=6)


def bumper(p, up):
    p.poly((4, 26), (12, 20), (52, 20), (60, 26), (60, 44), (52, 48), (12, 48), (4, 44))
    p.box(20, 33, 44, 43, 2, True)
    if up:
        p.disc(12, 31, 3.6, True); p.disc(52, 31, 3.6, True)
    else:
        p.box(8, 26, 17, 32, 1, True); p.box(47, 26, 56, 32, 1, True)


@icon("front")
def _(p):
    bumper(p, True)


@icon("rear")
def _(p):
    bumper(p, False); p.line((8, 13), (56, 13), w=5); p.box(16, 13, 20, 22); p.box(44, 13, 48, 22)


def car(p, y=0):
    p.poly((3, 40 + y), (5, 31 + y), (19, 28 + y), (27, 18 + y), (45, 18 + y), (53, 29 + y), (61, 32 + y), (61, 42 + y), (3, 42 + y))
    p.poly((24, 28 + y), (30, 21.5 + y), (35, 21.5 + y), (35, 28 + y), off=True); p.poly((38, 28 + y), (38, 21.5 + y), (43, 21.5 + y), (48, 28 + y), off=True)
    for x in (16, 48):
        p.disc(x, 42 + y, 8.5, True); p.disc(x, 42 + y, 6.3)


@icon("sides")
def _(p):
    car(p)


@icon("car")
def _(p):
    car(p)


@icon("cabin")
def _(p):
    p.disc(23, 9, 7); p.poly((14, 18), (30, 18), (36, 40), (18, 42)); p.poly((17, 40), (52, 37), (55, 47), (20, 52)); p.box(22, 53, 52, 58, 1)


@icon("engine")
def _(p):
    p.poly((12, 24), (20, 24), (20, 18), (44, 18), (44, 24), (50, 28), (50, 34), (55, 34), (55, 28), (61, 28), (61, 50), (55, 50), (55, 44), (50, 44), (50, 52), (24, 52), (16, 44), (12, 44))
    p.box(3, 26, 8, 44, 1); p.box(7, 32, 13, 38); p.box(24, 9, 42, 14, 1); p.box(30, 12, 36, 20)


@icon("nitro")
def _(p):
    p.box(18, 20, 46, 61, 9); p.box(27, 9, 37, 21); p.box(23, 4, 41, 10, 2); p.poly((35, 27), (24, 43), (31, 43), (28, 55), (40, 38), (33, 38), off=True)


@icon("toys")
def _(p):
    p.disc(25, 20, 14); p.poly((38, 17), (55, 21), (38, 27)); p.poly((6, 36), (18, 32), (40, 35), (58, 28), (56, 46), (44, 56), (20, 56), (9, 48)); p.disc(28, 17, 2.8, True); p.arc(34, 42, 10, 20, 160, 3)


@icon("lights")
def _(p):
    p.poly((30, 12), (40, 12), (54, 22), (54, 42), (40, 52), (30, 52)); p.oval(30, 32, 9, 20)
    for y in (16, 27, 38, 49):
        p.line((4, y + 1), (15, y), w=4.6)


@icon("bed")
def _(p):
    p.poly((3, 40), (3, 24), (32, 24), (32, 14), (46, 14), (54, 26), (61, 28), (61, 42), (3, 42)); p.poly((36, 25), (36, 18), (44, 18), (49, 25), off=True)
    for x in (15, 49):
        p.disc(x, 43, 8.5, True); p.disc(x, 43, 6.3)
    p.box(8, 12, 18, 22, 1); p.box(20, 15, 28, 22, 1)


@icon("chassis")
def _(p):
    for x in (14, 50):
        p.box(x - 7, 6, x + 7, 24, 2); p.box(x - 7, 40, x + 7, 58, 2)
    p.box(14, 12, 50, 18); p.box(14, 46, 50, 52); p.box(28, 14, 36, 50)


@icon("tow")
def _(p):
    p.arc(32, 36, 18, -30, 190, 7); p.box(28, 8, 36, 36); p.disc(32, 12, 8); p.disc(32, 12, 3.4, True)


@icon("tuning")
def _(p):
    for x, y in ((14, 42), (32, 20), (50, 36)):
        p.line((x, 8), (x, 56), w=5); p.disc(x, y, 9); p.disc(x, y, 3.6, True)


@icon("shop")
def _(p):
    p.line((4, 10), (13, 10), (21, 40), (50, 40), w=5.5); p.poly((14, 16), (59, 16), (52, 35), (19, 35)); p.disc(25, 52, 5.5); p.disc(46, 52, 5.5)


@icon("plate")
def _(p):
    p.box(3, 18, 61, 46, 4); p.box(7, 22, 57, 42, 2, True)
    for x in (13, 24, 40, 51):
        p.box(x - 3, 27, x + 3, 37, 1)


@icon("glow")
def _(p):
    car(p, -8)
    for x in (12, 25, 39, 52):
        p.line((x, 47), (x + (x - 32) * 0.14, 57), w=4)


@icon("garage")
def _(p):
    p.poly((32, 5), (62, 22), (62, 29), (32, 13), (2, 29), (2, 22)); p.box(6, 24, 12, 58); p.box(52, 24, 58, 58)
    p.poly((20, 40), (24, 30), (40, 30), (44, 40), (48, 43), (48, 54), (16, 54), (16, 43)); p.poly((24.5, 39), (27, 33.5), (37, 33.5), (39.5, 39), off=True)
    p.box(18, 52, 24, 59, 1); p.box(40, 52, 46, 59, 1); p.disc(21, 46, 2.4, True); p.disc(43, 46, 2.4, True)


@icon("search")
def _(p):
    p.ring(27, 27, 20, 6.5); p.line((42, 42), (56, 56), w=8)


@icon("cross")
def _(p):
    p.line((14, 14), (50, 50), w=7.5); p.line((50, 14), (14, 50), w=7.5)


# A strip of chequered flag that leans with everything else.
image, d = canvas(150, 44)
for row in range(2):
    for k in range(6):
        if (k + row) % 2 == 0:
            x, y = k * 23 + (1 - row) * 6.5 + 1, row * 22
            d.polygon([((x + 6.5) * S, y * S), ((x + 29.5) * S, y * S), ((x + 23) * S, (y + 22) * S), (x * S, (y + 22) * S)], fill=255)
put("checkers", shrink(image))


def main():
    alpha = np.array(sheet)
    used = shelf[1] + shelf[2]
    tall = min(H, (used + 3) // 4 * 4)
    alpha = alpha[:tall]
    data = lz4.block.compress(alpha.tobytes(), mode="high_compression", compression=12, store_size=False)
    os.makedirs("src/shared/Interface", exist_ok=True)
    with open("src/shared/Interface/Atlas.luau", "w") as f:
        f.write("-- Written by tools/ui_atlas.py: the shapes and icons of the menus, how solid each pixel is.\n")
        f.write("-- at: left, top, width, height.\n")
        f.write(f"return {{ wide = {W}, tall = {tall}, at = {{\n")
        for name, v in at.items():
            f.write(f"\t{name} = {{ {', '.join(map(str, v))} }},\n")
        f.write(f'}}, data = "{base64.b64encode(data).decode()}" }}\n')
    print(len(at), "pictures,", tall, "px high,", len(data) // 1024, "KB")
    if len(sys.argv) > 1:
        out = sys.argv[1]
        os.makedirs(out, exist_ok=True)
        white = Image.merge("RGBA", [Image.new("L", (W, tall), 255)] * 3 + [Image.fromarray(alpha)])
        for name, v in at.items():
            white.crop((v[0], v[1], v[0] + v[2], v[1] + v[3])).save(f"{out}/{name}.png")
        Image.fromarray(alpha).save(f"{out}/_sheet.png")


main()
