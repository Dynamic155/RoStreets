"""Models the other cars in Blender from a few numbers each, and writes one Luau module per mesh.

Run from the repo root:  python3 tools/fleet.py hatch [preview_folder]
Which cars there are, and all that makes one different from another, is in tools/fleet_specs.py. Everything is in the
car's own frame, in metres: x right, y up from the ground, z forward. Rims, seats, dashboards and engines come from the
coupe and the pickup: the manifest says which mesh to take, how much bigger to make it and where to put it.
"""
import base64
import math
import os
import re
import struct
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from shapely.affinity import rotate, scale, translate
from shapely.geometry import LineString, Point
from shapely.ops import unary_union

import shaping
from shaping import option
from shaping import *
import borrow
from fleet_specs import SPECS

NAME = sys.argv[1] if len(sys.argv) > 1 else "hatch"
S = SPECS[NAME]
GAP = 0.0045


def careful(obj, cutter, operation):
    """A solver sometimes loses most of a shell. Then another one, or a cutter a hair aside, gets it right."""
    before = sum(p.area for p in obj.data.polygons)
    most = before * 1.1 + min(before, sum(p.area for p in cutter.data.polygons))
    original, best = obj.data, None
    for kind, touch, aside in (("MANIFOLD", False, 0), ("EXACT", False, 0), ("EXACT", True, 0), ("MANIFOLD", False, 0.0004), ("EXACT", True, 0.0004), ("EXACT", False, -0.0007)):
        obj.data = original.copy()
        if aside:
            cutter.data.transform(Matrix.Translation((aside, aside * 1.3, aside * 0.7)))
        shaping.apply(obj, "BOOLEAN", object=cutter, operation=operation, solver=kind, use_self=touch)
        after = sum(p.area for p in obj.data.polygons)
        if best is None or (operation == "DIFFERENCE" and best[0] < after < most) or (operation == "INTERSECT" and best[0] < after < before * 1.2):
            best = (after, obj.data)
        if (operation == "DIFFERENCE" and before * 0.4 < after < most) or (operation == "INTERSECT" and careful.least < after < before * 1.2):
            break
    obj.data = best[1]
    return obj


careful.least = 1e-7
shaping.boolean = careful


def inset(obj, by):
    """The same shape a little smaller, about its own middle. Unlike pushing in along the normals it never folds over."""
    points = [v.co for v in obj.data.vertices]
    for k in range(3):
        low, high = min(p[k] for p in points), max(p[k] for p in points)
        c, h = (low + high) / 2, (high - low) / 2
        for p in points:
            p[k] = c + (p[k] - c) * (1 - by[k] / h)
    return obj


def between(outer, inner, name):
    """A hollow shell: one closed skin inside the other."""
    inner.data.flip_normals()
    return join(name, outer, inner)
borrow.take(globals(), "soft", "moved", "flipped", "split", "bar", "flat", "swept", "bent")

NOSE, TAIL = S["nose"], S["tail"]
FRONT, REAR = S["axles"]
R, WHEEL_Y = S["wheel"], S["wheel_y"]
WELL = R + S.get("well_gap", 0.062)
BOTTOM = S["bottom"]
IS_CAB = S.get("cab", False)  # a lorry: the body ends behind the cab, and a frame goes on

# --- The lower body ---------------------------------------------------------------------------------------------------
top_center, top_edge, bottom, width = (curve(*S[k]) for k in ("top_center", "top_edge", "bottom_line", "width"))
LEVELS = [0, 0.08, 0.34, 0.40, 0.72, 0.90, 1.0]
WIDE = S.get("wide", [0.930, 0.962, 0.990, 1.0, 0.988, 0.965, 0.915])
FOLD = S.get("fold", (0.42, 0.46, 0.76))  # how high the fold along the side and the shoulder are, 0 to 1
NOSE_ROUND, NOSE_START, NOSE_RAKE = S.get("nose_round", (0.16, 0.55, [0.09, 0.05, 0.0, 0.0, 0.015, 0.05, 0.10]))
TAIL_ROUND, TAIL_START, TAIL_RAKE = S.get("tail_round", (0.10, 0.45, [0.08, 0.04, 0.0, 0.0, 0.01, 0.03, 0.07]))
BULGE = S.get("bulge", (0.0, 0.0))  # m the fenders stand out, front and rear


def body_shape(a, b, c):
    z = (c + 1) / 2 * (NOSE - TAIL) + TAIL
    side = abs(a)
    level = min(range(7), key=lambda i: abs(LEVELS[i] - b))
    low, edge = bottom(z), top_edge(z)
    tall = edge - low
    y = [low, low + 0.045, low + tall * FOLD[0], low + tall * FOLD[1], low + tall * FOLD[2], edge - S.get("shoulder", 0.030), edge][level]
    if level == 6:
        y = top_center(z) + (edge - top_center(z)) * side ** S.get("crown", 3)
        for at, high, thick, z0, z1 in S.get("ridges", ()):  # folds in the hood
            y += high * math.exp(-((side - at) / thick) ** 2) * float(np.interp(z, [z0, z0 + 0.3, z1 - 0.3, z1], [0, 1, 1, 0]))
    half = width(z) * WIDE[level]
    swell = [0, 0.3, 0.8, 1, 1, 0.6, 0.2][level]
    half += swell * (BULGE[0] * math.exp(-((z - FRONT) / 0.42) ** 2) + BULGE[1] * math.exp(-((z - REAR) / 0.46) ** 2))
    front = max(0.0, (z - (NOSE - NOSE_START)) / NOSE_START) ** 3
    rear = max(0.0, ((TAIL + TAIL_START) - z) / TAIL_START) ** 3
    z -= front * (NOSE_ROUND * side ** 4 + NOSE_RAKE[level])
    z += rear * (TAIL_ROUND * side ** 5 + TAIL_RAKE[level])
    return a * half, y, z


def hard(p, q, A, B, C):
    if p[1] != q[1]:
        return S.get("corner", 0.35) if p[0] in (0, A - 1) and p[2] in (0, C - 1) else 0.0
    along, across = p[2] != q[2], p[0] != q[0]
    if (along and p[0] in (0, A - 1)) or (across and p[2] in (0, C - 1)):
        return S.get("creases", {0: 0.9, 2: 0.55, 3: 0.55, 5: 0.35, 6: 0.45}).get(p[1], 0.0)
    return 0.0


SKIN = 0.022
cuts = sorted(set(round(z, 3) for z in [TAIL, TAIL + 0.03, TAIL + 0.14, TAIL + 0.34, *np.arange(TAIL + 0.62, NOSE - 0.6, 0.34), NOSE - 0.52, NOSE - 0.28, NOSE - 0.12, NOSE - 0.03, NOSE]))
ROWS = [2 * (z - TAIL) / (NOSE - TAIL) - 1 for z in cuts]
outer = cage("body", 13, LEVELS, ROWS, body_shape, 2, hard)
remember(outer)
tree = references[0][0]


def on_body(x, y, way):
    hit = tree.ray_cast(Vector((x, y, 9 * way)), Vector((0, 0, -way)))[0]
    return hit.z if hit else (NOSE if way > 0 else TAIL)


def beside(y, z):
    hit = tree.ray_cast(Vector((3, y, z)), Vector((-1, 0, 0)))[0]
    return hit.x if hit else width(z)


def deck(x, z):
    hit = tree.ray_cast(Vector((x, 4, z)), Vector((0, -1, 0)))[0]
    return hit.y if hit else top_center(z)


# --- The cabin ----------------------------------------------------------------------------------------------------------
K = S["cabin"]
ROOF, BASE = K["roof"], K["base"]
FOOT_FRONT, FOOT_REAR, HEAD_FRONT, HEAD_REAR = K["front"], K["rear"], K["top_front"], K["top_rear"]
HALF_LOW, HALF_HIGH = K["half"], K["half_top"]
CURVE_FRONT, CURVE_REAR = K.get("curve", (0.13, 0.06))
BACK_POWER = K.get("back_power", 1.35)


def cabin_shape(a, b, c):
    side = abs(a)
    front = FOOT_FRONT + (HEAD_FRONT - FOOT_FRONT) * b ** K.get("front_power", 1.0)
    rear = FOOT_REAR + (HEAD_REAR - FOOT_REAR) * b ** BACK_POWER
    z = rear + (front - rear) * (c + 1) / 2
    z -= CURVE_FRONT * side ** 3 * max(0, c) ** 3 * (1 - 0.35 * b)
    z += CURVE_REAR * side ** 4 * max(0, -c) ** 3
    half = (HALF_LOW + (HALF_HIGH - HALF_LOW) * b ** 1.15) * (1 - K.get("taper", 0.05) * max(0, -c) ** 2 - 0.035 * max(0, c) ** 2)
    slope = K.get("slope", 0.0)  # how much lower the roof is at the back
    y = BASE + (ROOF - BASE) * b - 0.030 * side ** 3 * b - (0.016 * c * c + slope * max(0, -c) ** 1.6) * b
    return a * half, y, z


def cabin_crease(p, q, A, B, C):
    if p[1] == q[1] == B - 1 and (p[2] != q[2] and p[0] in (0, A - 1) or p[0] != q[0] and p[2] in (0, C - 1)):
        return K.get("crease", 0.35)
    if p[1] != q[1] and p[0] in (0, A - 1) and p[2] in (0, C - 1):
        return K.get("crease", 0.35)
    return 0.0


cabin_outer = cage("cabin", 9, [0, 0.3, 0.62, 0.88, 1.0], [-1, -0.93, -0.6, -0.3, 0, 0.3, 0.6, 0.9, 1], cabin_shape, 2, cabin_crease)
remember(cabin_outer)
cabin_tree = references[1][0]


def on_roof(x, z):
    hit = cabin_tree.ray_cast(Vector((x, 6, z)), Vector((0, -1, 0)))[0]
    return hit.y if hit else ROOF


def on_cabin(x, y, way):
    hit = cabin_tree.ray_cast(Vector((x, y, 9 * way)), Vector((0, 0, -way)))[0]
    return hit.z if hit else 0


def cabin_side(y, z):
    hit = cabin_tree.ray_cast(Vector((3, y, z)), Vector((-1, 0, 0)))[0]
    return hit.x if hit else HALF_HIGH


def inside(obj, by=0.014):
    """Only as much of something as fits under the skin."""
    return common(obj, inset(copy(outer, "core"), (by,) * 3), obj.name)


# --- Cut into panels ----------------------------------------------------------------------------------------------------
shell = between(outer, inset(cage("inside", 13, LEVELS, ROWS, body_shape, 1, hard), (SKIN, SKIN, SKIN)), "shell")
AXLES = [FRONT] if IS_CAB else [FRONT, REAR]
for z in AXLES:
    for side in (-1, 1):
        low, high = (S["inner"], 1.5) if side > 0 else (-1.5, -S["inner"])
        cut(shell, cylinder("well", WELL, low, high, "x", (0, WHEEL_Y + S.get("well_up", 0.012), z), 56))
cut(shell, prism(rounded([(-HALF_LOW + 0.05, FOOT_FRONT - 0.13), (HALF_LOW - 0.05, FOOT_FRONT - 0.13), (HALF_LOW - 0.05, FOOT_REAR + K.get('foot_in', 0.05)), (-HALF_LOW + 0.05, FOOT_REAR + K.get('foot_in', 0.05))], 0.05), "y", BASE - 0.10, ROOF + 1))
if S.get("open_floor", True):
    cut(shell, box("pan", (width(0) * 1.50, 0.26, (NOSE - TAIL) - 0.7), (0, BOTTOM, (NOSE + TAIL) / 2)))


def bend_normals(obj):
    return obj


HOOD = S.get("hood")  # x half at the back, at the front, z at the back, at the front
if not IS_CAB:
    hood_outline = rounded([(-HOOD[0], HOOD[2]), (HOOD[0], HOOD[2]), (HOOD[1], HOOD[3]), (-HOOD[1], HOOD[3])], 0.045)
    hood = split(shell, hood_outline, "y", S.get("hood_low", BOTTOM + 0.36), ROOF, "Hood")

DOOR = S["door"]
door_outline = rounded([(DOOR["front"], ROOF), (DOOR["front"], DOOR["knee"]), (DOOR["front"] - DOOR.get("cut", 0.08), DOOR["low"]), (DOOR["rear"] + DOOR.get("cut_rear", 0.03), DOOR["low"]), (DOOR["rear"], DOOR["low"] + DOOR.get("rise", 0.05)), (DOOR["rear"], ROOF)], 0.030)
door_right = split(shell, door_outline, "x", 0.45, 2, "DoorRight")
door_left = split(shell, door_outline, "x", -2, -0.45, "DoorLeft")

LID = S.get("lid")  # a lid over the boot: x half in front and behind, z in front and behind
GATE = S.get("gate")  # or a gate at the back: x half, y from and to
boot = None
if LID:
    lid_outline = rounded([(-LID[0], LID[2]), (LID[0], LID[2]), (LID[1], LID[3]), (-LID[1], LID[3])], 0.045)
    boot = split(shell, lid_outline, "y", S.get("lid_low", BOTTOM + 0.42), ROOF, "Boot")
    keep(boot, "Boot", "Paint")
elif GATE:
    gate_outline = rounded([(-GATE[0], GATE[1]), (GATE[0], GATE[1]), (GATE[0], ROOF + 1), (-GATE[0], ROOF + 1)], 0.03)
    keep(split(shell, gate_outline, "z", TAIL - 1, TAIL + S.get("gate_deep", 0.22), "Gate"), "Boot", "Paint")

FACE = 0.5 * (NOSE + FRONT)  # nothing of the face lies further back than this


def groove(points, side, low=None, high=None, wide=0.0045):
    """A seam that opens nothing, such as around a door that stays shut. points: z and y."""
    poly = LineString(points).buffer(wide, cap_style="flat", join_style="round")
    cut(shell, prism(poly, "x", *sorted((side * 0.45, side * 2))))


def lamp(points, name, has_sides=False, radius=0.010, way=1, glow=None, group="Body", deep=None):
    """A lamp let into the nose or the tail, on both sides. glow: a frame of another material around it."""
    poly = rounded(points, radius)
    limit = deep or (FACE if way > 0 else 0.5 * (TAIL + REAR))
    for side in ("Right", "Left"):
        p = poly if side == "Right" else flipped(poly)
        low, high = (limit, NOSE + 1) if way > 0 else (TAIL - 1, limit)
        source = shell
        careful.least = p.area * 1.4
        piece = split(source, p, "z", low, high, name + side, 0.002)
        careful.least = 1e-7
        if len(piece.data.polygons):
            keep(piece, group, name + side if has_sides else name)


for args in S["lamps_front"]:
    lamp(way=1, **args)
for args in S["lamps_rear"]:
    lamp(way=-1, **args)


def opening(points, way=1, radius=0.02, slats=6, frame=None, material="Plastic", lean=0.0, posts=0, deep=0.06):
    """A hole in the nose or the tail with something dark behind it, slats across it and maybe a frame."""
    poly = rounded(points, radius)
    x0, y0, x1, y1 = poly.bounds
    limit = FACE if way > 0 else 0.5 * (TAIL + REAR)
    cut(shell, prism(poly, "z", *((limit, NOSE + 1) if way > 0 else (TAIL - 1, limit))))
    line = np.linspace(x0, x1, 9)

    def sheet(name, back, low, high, thick, clip):
        """A strip that follows the face of the car."""
        verts, faces = [], []
        for x in np.linspace(x0 - 0.01, x1 + 0.01, 25):
            z = on_body(x, (y0 + y1) / 2, way) - way * back
            verts += [(x, low, z), (x, high, z), (x, high, z - way * thick), (x, low, z - way * thick)]
        for i in range(24):
            for k in range(4):
                j = (k + 1) % 4
                faces.append((i * 4 + k, i * 4 + j, i * 4 + 4 + j, i * 4 + 4 + k))
        faces += [(0, 1, 2, 3), (96, 97, 98, 99)]
        piece = fix_normals(add_mesh(name, verts, faces))
        return common(piece, prism(poly.buffer(clip), "z", -9, 9), name)

    keep(sheet("OpeningBack", deep + 0.02, y0 - 0.02, y1 + 0.02, 0.006, 0.012), "Body", "Trim")
    bars = [sheet("slat", 0.012, y - 0.0055, y + 0.0055, 0.03, -0.001) for y in np.linspace(y0, y1, slats + 2)[1:-1]]
    bars += [box("post", (0.010, y1 - y0, 0.022), (x, (y0 + y1) / 2, on_body(x, (y0 + y1) / 2, way) - way * 0.030)) for x in (np.linspace(x0, x1, posts + 2)[1:-1] if posts else ())]
    if bars:
        keep(join("Slats", *bars), "Body", material)
    if frame:
        ring = prism(poly.buffer(0.011), "z", -9, 9, "ring")
        cut(ring, prism(poly.buffer(-0.010), "z", -10, 10))
        band = sheet("Frame", -0.006, y0 - 0.03, y1 + 0.03, 0.03, 0.03)
        keep(common(band, ring, "Frame"), "Body", frame)


for args in S.get("openings", ()):
    opening(**args)
for args in S.get("panels", ()):  # a part of the shell in another material, such as a black bumper
    poly = rounded(args["points"], args.get("radius", 0.01))
    way = args.get("way", 1)
    limit = (FACE if way > 0 else 0.5 * (TAIL + REAR))
    piece = split(shell, poly, "z", *((limit, NOSE + 1) if way > 0 else (TAIL - 1, limit)), "Panel", 0.0015)
    keep(piece, "Body", args["material"])
if S.get("extra_cut"):
    S["extra_cut"](globals())
keep(shell, "Body", "Paint", "Shell")

HOLE = S.get("hole")  # what a blower comes out of, in the hood
if not IS_CAB:
    with option("panel.cut"):
        hole = rounded([(-HOLE[0], HOLE[1]), (HOLE[0], HOLE[1]), (HOLE[0], HOLE[2]), (-HOLE[0], HOLE[2])], 0.03)
        whole = boot if S.get("mid") else hood
        group = "Boot" if S.get("mid") else "Hood"
        keep(cut(copy(whole, "HoodCut"), prism(hole, "y", 0, 3)), group, "Paint")
        edge = prism(hole.buffer(0.013), "y", 0, 3, "edge")
        cut(edge, prism(hole, "y", -1, 4))
        keep(common(moved(copy(whole, "lifted"), Matrix.Translation((0, 0.005, 0))), edge, "HoodEdge"), group, "PlasticGloss")
    if S.get("mid"):
        # The engine is behind, so it is the lid at the back that has the hole.
        for i, (obj, g, m) in enumerate(shaping.parts):
            if obj is boot and g == "Boot":
                shaping.parts[i] = (obj, "Boot#panel.whole", m)
        keep(hood, "Hood", "Paint")
    else:
        with option("panel.whole"):
            keep(hood, "Hood", "Paint")
    def rib(x):
        line = np.linspace(HOOD[2] + 0.06, HOOD[3] - 0.10, 9)
        ys = [min(deck(x - 0.03, z), deck(x + 0.03, z)) for z in line]
        return prism(Polygon([(z, y - 0.028) for z, y in zip(line, ys)] + [(z, y - 0.046) for z, y in zip(line[::-1], ys[::-1])]), "x", x - 0.022, x + 0.022, "rib")

    keep(join("HoodFrame", *[rib(x) for x in (-HOOD[1] * 0.55, HOOD[1] * 0.55)]), "Hood", "Trim")
    # What lies under the lids.
    keep(join("Bay", *[inside(p) for p in (box("tray", (HOOD[0] * 1.5, 0.02, HOOD[3] - HOOD[2]), (0, BOTTOM + 0.10, (HOOD[2] + HOOD[3]) / 2)), *[box("wall", (0.02, 0.42, HOOD[3] - HOOD[2]), (s * (HOOD[1] - 0.10), BOTTOM + 0.32, (HOOD[2] + HOOD[3]) / 2)) for s in (-1, 1)])]), "Body", "Trim")
if LID and not S.get("mid"):
    middle, long = (LID[2] + LID[3]) / 2, abs(LID[2] - LID[3])
    keep(join("BootTub", box("floor", (LID[0] * 1.7, 0.02, long), (0, BOTTOM + 0.18, middle)), *[box("wall", (0.02, 0.40, long), (s * LID[0] * 0.86, BOTTOM + 0.36, middle)) for s in (-1, 1)], box("end", (LID[0] * 1.7, 0.45, 0.02), (0, BOTTOM + 0.36, LID[2] + 0.01))), "Body", "Carpet")

# --- Glass and roof -------------------------------------------------------------------------------------------------------


def cabin_skin(outside, inside, name):
    """The cabin's shell from so far under its surface to so far, open at the bottom."""
    solid = inset(copy(cabin_outer, name), (outside,) * 3)
    hollow = inset(copy(cabin_outer, "hollow"), (inside,) * 3)
    for v in hollow.data.vertices:  # through the floor
        if v.co.y < BASE + inside + 0.004:
            v.co.y = BASE - 0.05
    return cut(solid, hollow)


cabin = cabin_skin(0, 0.034, "cabin_shell")
glass_solid = cabin_skin(0.008, 0.034, "glass_solid")
thin = cabin_skin(0.008, 0.014, "glass_thin")
frame = cabin  # what the panes are cut from
if S.get("open"):  # no roof: only the frame of the windscreen stays
    line_ = [(FOOT_FRONT + (HEAD_FRONT - FOOT_FRONT) * (y - BASE) / (ROOF - BASE) - back, y) for y, back in zip((BASE - 0.12, ROOF + 0.05), S["open"])]
    cut(cabin, prism(Polygon([line_[0], line_[1], (TAIL - 1, ROOF + 0.05), (TAIL - 1, BASE - 0.12)]), "x", -2, 2))
gate_frame = None
if GATE:
    top = K.get("gate_top", ROOF - 0.075)
    poly = rounded([(-GATE[0], BASE - 0.2), (GATE[0], BASE - 0.2), (GATE[2] if len(GATE) > 3 else GATE[0] * 0.90, top), (-(GATE[2] if len(GATE) > 3 else GATE[0] * 0.90), top)], 0.03)
    gate_frame = split(cabin, poly, "z", TAIL - 1, S["gate_from"], "GateFrame")


def pane(poly, axis, low, high, name, group, seal=0.020, of=None):
    solid = of or cabin
    cut(solid, prism(poly, axis, low, high))
    ring = common(glass_solid, prism(poly.buffer(0.002), axis, low, high), name + "Seal")
    cut(ring, prism(poly.buffer(-seal), axis, low, high))
    keep(ring, "Body" if of is None else group, "Rubber")
    keep(common(thin, prism(poly.buffer(-seal + 0.004), axis, low, high), name), group, "Glass")


def half_at(y):
    b = max(0, (y - BASE) / (ROOF - BASE))
    return HALF_LOW + (HALF_HIGH - HALF_LOW) * b ** 1.15


def front_at(y):
    b = max(0, (y - BASE) / (ROOF - BASE))
    return FOOT_FRONT + (HEAD_FRONT - FOOT_FRONT) * b ** K.get("front_power", 1.0)


def rear_at(y):
    b = max(0, (y - BASE) / (ROOF - BASE))
    return FOOT_REAR + (HEAD_REAR - FOOT_REAR) * b ** BACK_POWER


SILL, TOP = K["sill"], K.get("top", ROOF - 0.085)  # the windows' lower and upper edge
PILLAR = K.get("pillar", 0.075)
low_front, low_rear = K.get("sill_front", SILL), K.get("sill_rear", SILL)
pane(rounded([(-half_at(low_front) + PILLAR, low_front), (half_at(low_front) - PILLAR, low_front), (half_at(TOP) - PILLAR, TOP), (-half_at(TOP) + PILLAR, TOP)], 0.045), "z", HEAD_FRONT - (0.06 if S.get("open") else 0.35), FOOT_FRONT + 0.5, "Windscreen", "Body", 0.024)
if K.get("rear_window", True) and not S.get("open"):
    rear_top = K.get("rear_top", TOP - 0.02)
    back_half = lambda y: half_at(y) * (1 - K.get("taper", 0.05)) - PILLAR - (0.03 if GATE else 0)
    pane(rounded([(-back_half(low_rear), low_rear), (back_half(low_rear), low_rear), (back_half(rear_top), rear_top), (-back_half(rear_top), rear_top)], 0.045), "z", TAIL - 1, K.get("rear_reach", max(HEAD_REAR + 0.25, FOOT_REAR + 0.1)), "RearWindow", "Boot" if GATE else "Body", 0.022, gate_frame)
# The side windows: in the door, then behind it.
A_PILLAR = K.get("a_pillar", 0.19)
post = DOOR["rear"]


def side_poly(z0, z1, cut_front, cut_rear):
    """Between two z, cut off by the slope of the windscreen or of the back."""
    points = [(z1, SILL)] if not cut_front else [(front_at(SILL) - A_PILLAR, SILL)]
    points += [(front_at(TOP) - A_PILLAR * 0.75, TOP)] if cut_front else [(z1, TOP)]
    points += [(rear_at(TOP) + K.get("c_pillar", 0.16), TOP)] if cut_rear else [(z0, TOP)]
    points += [(rear_at(SILL) + K.get("c_pillar", 0.16) * K.get("c_low", 1.0), SILL + K.get("kick", 0.0))] if cut_rear else [(z0, SILL)]
    return rounded(points, 0.030)


windows = [(side_poly(post + 0.045, 0, True, False), "SideGlass", True)]
if S.get("open"):
    windows = []
ends = K.get("posts", [])  # further pillars behind the door
before = post - 0.045
for z in ends:
    windows.append((side_poly(z + 0.035, before, False, False), "Rear", False))
    before = z - 0.035
if K.get("quarter", True) and not S.get("open"):
    windows.append((side_poly(0, before, False, True), "Quarter", False))
for side, group in ((1, "DoorRight"), (-1, "DoorLeft")):
    low, high = (0.30, 2) if side > 0 else (-2, -0.30)
    for poly, name, in_door in windows:
        frame_ = None
        if in_door:
            # The frame round it comes along when the door opens.
            ahead_ = front_at(SILL) - A_PILLAR + 0.038
            line = [(ahead_, BASE - 0.3), (ahead_, SILL), (front_at(TOP + 0.030) - A_PILLAR * 0.75 + 0.014, TOP + 0.030), (post, TOP + 0.030), (post, BASE - 0.3)]
            # Only the outermost part, or the cut would run on through the roof over the windscreen.
            edge_ = cabin_side(TOP + 0.02, (post + HEAD_FRONT) / 2) - 0.048
            frame_ = split(cabin, Polygon(line), "x", *((edge_, 2) if side > 0 else (-2, -edge_)), "DoorTop", 0.0025)
        pane(poly, "x", low, high, name, group if in_door else "Body", 0.016, frame_)
        if in_door:
            keep(frame_, group, "PlasticGloss" if K.get("black", False) else "Paint")
if K.get("black", False):  # pillars and roof in black, as the fast ones have
    keep(cabin, "Body", "PlasticGloss", "Roof")
else:
    keep(cabin, "Body", "Paint", "Roof")
if gate_frame:
    keep(gate_frame, "Boot", "Paint", "GateFrame")
cowl_z = FOOT_FRONT + 0.02
if not IS_CAB:
    verts, faces = [], []
    line = np.linspace(-HOOD[0], HOOD[0], 17)
    for x in line:
        z1 = HOOD[2] - 0.004
        z0 = min(z1 - 0.03, on_cabin(x * 0.97, max(BASE + 0.02, deck(x, z1 - 0.05) + 0.01), 1) - 0.02)
        verts += [(x, deck(x, z1) + 0.0035, z1), (x, deck(x, z0) + 0.0045, z0)]
    keep(fix_normals(add_mesh("Cowl", verts, [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(16)])), "Body", "Plastic")
    bpy_cowl = shaping.parts[-1][0]
    if sum(p.normal.y for p in bpy_cowl.data.polygons) < 0:
        bpy_cowl.data.flip_normals()
    # A black strip where the windscreen stands on the body, from one pillar to the other.
    verts = []
    reach_ = half_at(low_front) - PILLAR + 0.035
    for x in np.linspace(-reach_, reach_, 41):
        y1 = low_front + 0.010
        z = on_cabin(x, y1, 1)
        for _ in range(6):
            z = on_cabin(x, max(deck(x, z + 0.02) + 0.004, BASE + 0.03), 1)
        y0 = max(deck(x, z + 0.02) + 0.004, BASE + 0.03)
        ya = max(y1, y0 + 0.004)
        verts += [(x, ya, on_cabin(x, ya, 1) - 0.004), (x, ya, on_cabin(x, ya, 1) + 0.006), (x, y0 + 0.004, z + 0.010), (x, y0 - 0.004, z + 0.045)]
    strip_ = add_mesh("Scuttle", verts, [(i * 4 + k, i * 4 + k + 1, i * 4 + k + 5, i * 4 + k + 4) for i in range(40) for k in range(3)])
    if sum(p.normal.y + p.normal.z for p in strip_.data.polygons) < 0:
        strip_.data.flip_normals()
    keep(strip_, "Body", "Plastic")
for x in S.get("wipers", (0.60, 0.03)):
    y0 = low_front
    points = []
    for t, up in ((0.0, 0.015), (0.24, 0.045), (0.50, 0.075)):
        points.append((x - t, y0 + up, on_cabin(x - t, y0 + up, 1) + 0.010))
    keep(tube("Wiper", points, 0.007, 5), "Body", "Rubber")

# --- Doors -------------------------------------------------------------------------------------------------------------------
LEDGE = min(SILL, top_edge((DOOR['front'] + DOOR['rear']) / 2)) - 0.035
for side, door, group in ((1, door_right, "DoorRight"), (-1, door_left, "DoorLeft")):
    keep(door, group, "Paint")
    made = []

    def put(obj, material):
        made.append((obj, material))

    f, r_, low = DOOR["front"] - 0.05, DOOR["rear"] + 0.04, DOOR["low"] + 0.05
    inner = min(beside(low + 0.22, (f + r_) / 2), beside(LEDGE - 0.05, (f + r_) / 2)) - S.get("card_in", 0.075)
    put(soft(prism(rounded([(f, LEDGE), (f, low + 0.14), (f - 0.07, low), (r_, low), (r_, LEDGE)], 0.03), "x", inner, inner + 0.035, "Card")), "Interior")
    put(soft(box("Ledge", (0.060, 0.034, f - r_), (inner + 0.012, LEDGE + 0.004, (f + r_) / 2), 0.012, 3), 0.004, 1), "Interior")
    tall = LEDGE - low
    put(soft(prism(rounded([(f - 0.14, low + tall * 0.86), (f - 0.18, low + tall * 0.52), (r_ + 0.06, low + tall * 0.52), (r_ + 0.06, low + tall * 0.86)], 0.03), "x", inner - 0.010, inner + 0.004, "Insert"), 0.005), "SeatAccent")
    put(soft(box("Armrest", (0.070, 0.055, (f - r_) * 0.52), (inner - 0.030, low + tall * 0.44, r_ + (f - r_) * 0.42)), 0.016, 3), "Interior")
    put(box("Pull", (0.012, 0.018, 0.090), (inner - 0.014, low + tall * 0.74, f - 0.28), 0.005, 2), "Chrome")
    put(lathe("Speaker", [(0.078, inner + 0.002), (0.078, inner - 0.012), (0.070, inner - 0.016), (0.066, inner - 0.006), (0.066, inner + 0.002)], "x", (0, low + tall * 0.24, f - 0.20), 24, closed=True), "PlasticGloss")
    put(cylinder("Cone", 0.066, inner - 0.008, inner + 0.004, "x", (0, low + tall * 0.24, f - 0.20), 24), "Trim")
    hy, hz = LEDGE - S.get("handle", 0.10), DOOR["rear"] + 0.13
    out = beside(hy, hz)
    put(box("HandleCup", (0.006, 0.050, 0.150), (out + 0.0005, hy, hz), 0.0025, 1), "Plastic")
    put(soft(box("Handle", (0.018, 0.020, 0.135), (out + 0.008, hy + 0.004, hz)), 0.006, 2), S.get("handle_material", "Paint"))
    mx, my, mz = half_at(SILL) + S.get("mirror", 0.115), SILL + S.get("mirror_up", 0.085), front_at(SILL + 0.06) - A_PILLAR - S.get("mirror_back", 0.06)
    big = S.get("mirror_size", 1.0)
    put(cage("Mirror", 5, [0, 0.5, 1], [-1, -0.4, 0.3, 1], lambda a, b, c: (mx + a * 0.105 * (1 - 0.14 * max(0, c)), my + (b - 0.5) * 0.135 * big * (1 - 0.18 * max(0, c)), mz + c * 0.055), 2), S.get("mirror_material", "Paint"))
    put(box("MirrorGlass", (0.165, 0.098 * big, 0.004), (mx, my, mz - 0.0565), 0.001, 1), "Chrome")
    put(box("MirrorArm", (0.150, 0.030, 0.045), (mx - 0.10, my - 0.058 * big, mz + 0.010), 0.010, 2), "Plastic")
    for obj, material in made:
        keep(obj if side > 0 else mirror(obj, obj.name), group, material)

# --- Trim ------------------------------------------------------------------------------------------------------------------------
liners = []
for z in AXLES:
    for side in (-1, 1):
        deep = S["inner"]
        ring = [(WELL + 0.004, beside(WHEEL_Y + 0.2, z) - 0.05), (WELL + 0.004, deep + 0.02), (0.06, deep), (0.06, deep + 0.02), (WELL - 0.006, deep + 0.03), (WELL - 0.006, beside(WHEEL_Y + 0.2, z) - 0.05)]
        liner = lathe("liner", [(r, d * side) for r, d in ring], "x", (0, WHEEL_Y + S.get("well_up", 0.012), z), 36, closed=True)
        liners.append(cut(liner, box("c", (4, 1, 2), (0, BOTTOM - 0.5, z))))
keep(join("Liners", *[inside(p, 0.010) for p in liners]), "Body", "Trim")


def arch(rows, steps, name):
    """A band round every wheel arch. rows: distance from the wheel's middle, and out of the body."""
    out = []
    for z in AXLES:
        for side in (-1, 1):
            verts = []
            for k in range(steps + 1):
                t = math.radians(-4 + 188 * k / steps)
                c, s_ = math.cos(t), math.sin(t)
                fade = min(1, k / 5, (steps - k) / 5) ** 0.5
                for r, o in rows:
                    probe = max(r, WELL + 0.008)
                    yy = WHEEL_Y + S.get("well_up", 0.012)
                    y1, z1 = min(yy + probe * s_, top_edge(z) - 0.04), z + probe * c
                    verts.append((side * (beside(max(y1, BOTTOM + 0.06), z1) + (o * (0.35 + 0.65 * fade) if o > 0.012 else o)), min(yy + r * s_, top_edge(z) - 0.02), z + r * c))
            n = len(rows)
            piece = add_mesh(name, verts, [(k * n + i, k * n + i + 1, (k + 1) * n + i + 1, (k + 1) * n + i) for k in range(steps) for i in range(n - 1)])
            if sum(p.normal.x * side for p in piece.data.polygons) < 0:
                piece.data.flip_normals()
            out.append(piece)
    return join(name, *out)


if S.get("arch_trim"):
    keep(arch([(WELL - 0.006, -0.05), (WELL - 0.006, 0.010), (WELL + 0.010, 0.018), (WELL + S["arch_trim"], 0.012), (WELL + S["arch_trim"] + 0.006, -0.004)], 36, "ArchTrim"), "Body", "Plastic")
if not IS_CAB:
    plate = S["plate"]
    keep(box("PlateRear", (0.44, 0.115, 0.010), (0, plate[1], on_body(0, plate[1], -1) - 0.006), 0.004, 1), "Body", "Plate")
    keep(box("PlateFront", (0.36, 0.080, 0.010), (0, plate[0], on_body(0, plate[0], 1) + 0.006), 0.004, 1), "Body#plate.front", "Plate", "PlateFront")
if S.get("back_seat"):
    y, z, half, *heads = S["back_seat"]
    keep(join("BackSeat", soft(box("c", (half * 2, 0.15, 0.46), (0, y, z)), 0.04, 3), soft(box("b", (half * 2, 0.56, 0.12), (0, y + 0.33, z - 0.27), rotate_x=-0.18), 0.04, 3), *[soft(box("h", (0.24, 0.15, 0.08), (x, y + 0.69, z - 0.34)), 0.03, 2) for x in ((-half * 0.6, half * 0.6) if not heads else ())]), "Body", "Seat")
if S.get("floor", True) and not IS_CAB:
    y = S.get("floor_y", BOTTOM + 0.06)
    z0, z1 = FOOT_FRONT - 0.10, (S["gate_from"] - 0.55 if GATE else FOOT_REAR + 0.05)
    keep(join("Floor", box("f", (HALF_LOW * 1.86, 0.02, z0 - (TAIL + 0.10 if GATE else z1)), (0, y, (z0 + (TAIL + 0.10 if GATE else z1)) / 2)), box("w", (HALF_LOW * 1.86, BASE - y - 0.02, 0.02), (0, (BASE + y) / 2, z0)), *([] if GATE else [box("b", (HALF_LOW * 1.80, BASE - y, 0.02), (0, (BASE + y) / 2, z1))])), "Body", "Carpet")
if not IS_CAB:
    keep(join("Kicks", *[box("kick", (0.02, LEDGE - S.get("floor_y", BOTTOM), FOOT_FRONT - 0.09 - DOOR["front"] + 0.06), (s * min(HALF_LOW * 0.95, beside(BOTTOM + 0.15, DOOR["front"]) - 0.06), (LEDGE + S.get("floor_y", BOTTOM)) / 2, (FOOT_FRONT - 0.09 + DOOR["front"] - 0.06) / 2)) for s in (-1, 1)]), "Body", "Carpet")
if S.get("more"):
    S["more"](globals())

exec(compile(open(__file__.rsplit("/", 1)[0] + "/fleet_parts.py").read(), "fleet_parts.py", "exec"))
