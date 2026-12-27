"""Models the pickup truck in Blender and writes one Luau module per mesh, into src/shared/TruckMesh.

Run from the repo root:  python3 tools/truck_model.py
Needs: pip install bpy numpy shapely scipy fonttools brotli

Everything is in the truck's own frame, in metres: x right, y up from the ground, z forward. An extended cab and a
short bed in the manner of the nineties, drawn by us and copied from nobody.
"""
import contextlib
import math
import sys

from shapely.affinity import rotate, scale, translate
from shapely.geometry import LineString, Point
from shapely.ops import unary_union

import shaping
from shaping import option
from shaping import *

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import borrow
from livery import blossom

FRONT_AXLE, REAR_AXLE = 1.80, -1.79
HALF_TRACK, WHEEL_RADIUS, TIRE_WIDTH = 0.81, 0.405, 0.285
WHEEL_Y = 0.435  # wheel centre above the truck's origin with the springs settled
GAP = 0.0045
borrow.take(globals(), "soft", "moved", "flipped", "split", "bar", "flat", "letters_mesh", "dial", "needle", "swept", "bent", "clamps", "cone_filter", "snail", "around", "loft")

# --- Lower body: from the nose to the back of the cab -------------------------------------------------
# Flat sides with one crease, a square shoulder and a hood that is higher in the middle.

NOSE, BACK, TAIL = 2.70, -0.95, -2.80
BED_FRONT = -0.985
top_center = curve((-1.0, 1.100), (0.9, 1.105), (1.3, 1.118), (2.0, 1.100), (2.45, 1.068), (2.70, 1.030))
top_edge = curve((-2.9, 1.095), (0.9, 1.092), (1.3, 1.082), (2.0, 1.058), (2.45, 1.026), (2.70, 0.990))
bottom = curve((-2.9, 0.470), (-2.0, 0.430), (-0.9, 0.400), (1.2, 0.400), (2.2, 0.430), (2.70, 0.470))
width = curve((-2.9, 0.950), (-2.3, 0.965), (-1.0, 0.968), (0.6, 0.970), (1.8, 0.968), (2.3, 0.955), (2.70, 0.925))
LEVELS = [0, 0.08, 0.36, 0.40, 0.72, 0.90, 1.0]
WIDE = [0.940, 0.968, 0.988, 1.0, 0.992, 0.972, 0.930]


def side_y(level, z, edge):
    low = bottom(z)
    return [low, low + 0.045, 0.715, 0.735, 0.915, edge - 0.028, edge][level]


def front_shape(a, b, c):
    z = (c + 1) / 2 * (NOSE - BACK) + BACK
    side = abs(a)
    level = min(range(7), key=lambda i: abs(LEVELS[i] - b))
    y = side_y(level, z, top_edge(z))
    if level == 6:
        y = top_center(z) + (top_edge(z) - top_center(z)) * side ** 3
        # Two long folds in the hood.
        y += 0.016 * math.exp(-((side - 0.52) / 0.10) ** 2) * np.interp(z, [1.0, 1.4, 2.6, 2.7], [0, 1, 0.6, 0])
    front = max(0.0, (z - 2.05) / (NOSE - 2.05)) ** 3
    z_out = z - front * (0.085 * side ** 5 + [0.05, 0.02, 0.0, 0.0, 0.0, 0.012, 0.050][level])
    return a * width(z) * WIDE[level], y, z_out


def hard(p, q, A, B, C):
    """Creases: the sill, the fold along the side, the shoulder and both ends."""
    if p[1] != q[1]:
        return 0.55 if p[0] in (0, A - 1) and p[2] in (0, C - 1) else 0.0
    along, across = p[2] != q[2], p[0] != q[0]
    if (along and p[0] in (0, A - 1)) or (across and p[2] in (0, C - 1)):
        return {0: 0.9, 2: 0.75, 3: 0.75, 5: 0.35, 6: 0.55}.get(p[1], 0.0)
    return 0.0


def stations(low, high, *zs):
    return [2 * (z - low) / (high - low) - 1 for z in zs]


front_outer = cage("front", 13, LEVELS, stations(BACK, NOSE, BACK, -0.93, -0.6, -0.1, 0.4, 0.85, 1.1, 1.45, 1.8, 2.15, 2.4, 2.58, 2.67, NOSE), front_shape, 2, hard)
remember(front_outer)


def bed_shape(a, b, c):
    z = (c + 1) / 2 * (BED_FRONT - TAIL) + TAIL
    side = abs(a)
    level = min(range(7), key=lambda i: abs(LEVELS[i] - b))
    y = side_y(level, z, 1.120)
    rear = max(0.0, (-2.45 - z) / (-2.45 - TAIL)) ** 3
    return a * width(z) * WIDE[level] * (1.004 if level < 6 else 1.03), y, z + rear * 0.035 * side ** 6


bed_outer = cage("bed", 9, LEVELS, stations(TAIL, BED_FRONT, TAIL, -2.77, -2.5, -2.15, -1.79, -1.4, -1.05, BED_FRONT), bed_shape, 2, hard)
remember(bed_outer)
front_tree, bed_tree = references[0][0], references[1][0]


def on_body(x, y, way):
    tree = front_tree if way > 0 else bed_tree
    return tree.ray_cast(Vector((x, y, 6 * way)), Vector((0, 0, -way)))[0].z


def beside(y, z):
    return (front_tree if z > -0.968 else bed_tree).ray_cast(Vector((2, y, z)), Vector((-1, 0, 0)))[0].x


# --- The cab ----------------------------------------------------------------------------------------

ROOF = 1.830
BASE_FRONT, BASE_REAR, TOP_FRONT, TOP_REAR = 1.10, -0.945, 0.47, -0.850


def cabin_shape(a, b, c):
    side = abs(a)
    front = BASE_FRONT + (TOP_FRONT - BASE_FRONT) * b
    rear = BASE_REAR + (TOP_REAR - BASE_REAR) * b ** 1.4
    t = (c + 1) / 2
    z = rear + (front - rear) * t
    z -= 0.135 * side ** 3 * max(0, c) ** 3 * (1 - 0.35 * b)
    z += 0.050 * side ** 4 * max(0, -c) ** 3
    half = 0.905 + (0.745 - 0.905) * b ** 1.15
    half *= 1 - 0.030 * max(0, -c) ** 2 - 0.040 * max(0, c) ** 2
    y = 1.02 + (ROOF - 1.02) * b - 0.030 * side ** 3 * b - 0.016 * c * c * b
    return a * half, y, z


def cabin_crease(p, q, A, B, C):
    if p[1] == q[1] == B - 1 and (p[2] != q[2] and p[0] in (0, A - 1) or p[0] != q[0] and p[2] in (0, C - 1)):
        return 0.45
    if p[1] != q[1] and p[0] in (0, A - 1) and p[2] in (0, C - 1):
        return 0.45
    return 0.0


cabin_outer = cage("cabin", 9, [0, 0.3, 0.62, 0.88, 1.0], [-1, -0.93, -0.6, -0.3, 0, 0.3, 0.6, 0.9, 1], cabin_shape, 2, cabin_crease)
remember(cabin_outer)

# --- Cut the shells into panels ----------------------------------------------------------------------

shell = apply(copy(front_outer, "shell"), "SOLIDIFY", thickness=0.018, offset=-1)
WELL = 0.485
for side in (-1, 1):
    low, high = (0.50, 1.3) if side > 0 else (-1.3, -0.50)
    cut(shell, cylinder("well", WELL, low, high, "x", (0, WHEEL_Y + 0.015, FRONT_AXLE), 64))
opening = rounded([(-0.855, 0.97), (0.855, 0.97), (0.860, -0.99), (-0.860, -0.99)], 0.05)
shaping.touching = True  # the thick skin folds into itself in the sharp corners
cut(shell, prism(opening, "y", 0.95, 1.4))

hood_outline = rounded([(-0.845, 1.085), (0.845, 1.085), (0.835, 2.595), (-0.835, 2.595)], 0.030)
hood = split(shell, hood_outline, "y", 0.97, 1.5, "Hood")
DOOR_FRONT, DOOR_REAR = 0.975, -0.235
door_outline = rounded([(DOOR_FRONT, 1.3), (DOOR_FRONT, 0.62), (DOOR_FRONT - 0.075, 0.468), (DOOR_REAR + 0.02, 0.468), (DOOR_REAR, 0.50), (DOOR_REAR, 1.3)], 0.030)
door_right = split(shell, door_outline, "x", 0.70, 1.3, "DoorRight")
door_left = split(shell, door_outline, "x", -1.3, -0.70, "DoorLeft")

# The face: a dark panel from fender to fender, one wide bar across it in the body's colour, square lamps in the corners.
face_z = on_body(0, 0.86, 1)


def lamp(poly, name, has_sides=False, low=2.30):
    for side in ("Right", "Left"):
        p = poly if side == "Right" else flipped(poly)
        piece = split(shell, p, "z", low, 2.9, name + side, 0.002)
        keep(piece, "Body", name + side if has_sides else name)


lamp(rounded([(0.600, 0.822), (0.845, 0.822), (0.845, 0.955), (0.600, 0.955)], 0.012), "Headlight")
lamp(rounded([(0.855, 0.822), (0.925, 0.822), (0.920, 0.955), (0.855, 0.955)], 0.008), "Indicator", True, 2.20)
lamp(rounded([(0.600, 0.742), (0.925, 0.742), (0.925, 0.806), (0.600, 0.806)], 0.010), "Indicator", True, 2.20)
grille = rounded([(-0.578, 0.735), (0.578, 0.735), (0.578, 0.962), (-0.578, 0.962)], 0.020)
cut(shell, prism(grille, "z", 2.4, 2.9))
frame = soft(prism(grille.buffer(0.010), "z", face_z - 0.030, face_z + 0.006, "Frame"), 0.005, 1)
cut(frame, prism(grille.buffer(-0.016), "z", 2.3, 2.95))
keep(frame, "Body", "Chrome")
keep(box("GrilleBack", (1.15, 0.23, 0.006), (0, 0.848, face_z - 0.075)), "Body", "Trim")
slats = [box("slat", (1.128, 0.011, 0.034), (0, y, face_z - 0.030), 0.003, 1) for y in (0.766, 0.788, 0.810, 0.888, 0.910, 0.932)]
slats += [box("post", (0.010, 0.200, 0.030), (x, 0.848, face_z - 0.036), 0.002, 1) for x in (-0.34, 0, 0.34)]
keep(join("Grille", *slats), "Body", "Plastic")
keep(box("GrilleBar", (1.130, 0.044, 0.030), (0, 0.849, face_z - 0.012), 0.010, 3), "Body", "Paint")
# Below the lamps the shell ends; the bumper stands in front of it.
cut(shell, prism(rounded([(-1.2, 0.2), (1.2, 0.2), (1.2, 0.700), (-1.2, 0.700)], 0.004), "z", 2.57, 3.0))
keep(box("Valance", (1.74, 0.20, 0.02), (0, 0.60, 2.565), 0.004, 1), "Body", "Trim")
# No floor pan: the frame and the shafts are there to be seen.
cut(shell, box("pan", (1.48, 0.24, 3.40), (0, 0.40, 0.74)))
keep(shell, "Body", "Paint", "Shell")
shaping.touching = False

# A blower needs a hole in the hood. What is on top decides which of the two hoods is on the truck.
HOLE = rounded([(-0.165, 1.27), (0.165, 1.27), (0.165, 1.80), (0.095, 2.03), (-0.095, 2.03), (-0.165, 1.80)], 0.03)
with option("panel.cut"):
    keep(cut(copy(hood, "HoodCut"), prism(HOLE, "y", 0.8, 1.5)), "Hood", "Paint")
    edge = prism(HOLE.buffer(0.013), "y", 0.8, 1.5, "HoodEdge")
    cut(edge, prism(HOLE, "y", 0.7, 1.6))
    keep(common(moved(copy(hood, "lifted"), Matrix.Translation((0, 0.005, 0))), edge, "HoodEdge"), "Hood", "PlasticGloss")
with option("panel.whole"):
    keep(hood, "Hood", "Paint")
keep(join("HoodFrame", *[box("r", (0.05, 0.022, 1.30), (x, 1.060, 1.84), 0.005, 1, rotate_x=0.045) for x in (-0.52, 0.52)]), "Hood", "Trim")

# --- Bumpers ------------------------------------------------------------------------------------------


def bumper(name, front, y0, y1, deep, half, wrap, material, z_of=None):
    """A pressed steel beam: flat in the middle, wrapped round the corners."""
    way = 1 if front > 0 else -1
    line = [(x, front - way * wrap * abs(x / half) ** 6) for x in np.linspace(-half, half, 41)]
    outline = Polygon(line + [(half - 0.01, front - way * (wrap + deep)), (-half + 0.01, front - way * (wrap + deep))])
    return soft(prism(outline.buffer(0), "y", y0, y1, name), 0.014, 3)


with option("face.stock"):
    keep(bumper("Bumper", 2.845, 0.530, 0.705, 0.17, 0.965, 0.115, "Chrome"), "Body", "Chrome")
    pad = bumper("Pad", 2.858, 0.634, 0.676, 0.10, 0.960, 0.115, "Plastic")
    keep(pad, "Body", "Plastic")
    keep(bumper("Air", 2.775, 0.400, 0.535, 0.16, 0.900, 0.120, "Plastic"), "Body", "Plastic")
    for side in (-1, 1):
        keep(tube("Hook", [(side * 0.40, 0.500, 2.70), (side * 0.40, 0.500, 2.85), (side * 0.40, 0.475, 2.885), (side * 0.40, 0.445, 2.870), (side * 0.40, 0.440, 2.82)], 0.013, 8), "Body", "Rubber")
    keep(box("PlateFront", (0.40, 0.110, 0.010), (0, 0.590, 2.858), 0.004, 1), "Body", "Plate")
keep(bumper("BumperRear", -2.960, 0.500, 0.665, 0.10, 0.945, 0.075, "Chrome"), "Body", "Chrome")
keep(box("StepPad", (1.50, 0.012, 0.11), (0, 0.668, -2.895), 0.004, 1), "Body", "Rubber")
keep(join("RearBrackets", *[box("b", (0.06, 0.09, 0.16), (side * 0.42, 0.58, -2.83), 0.006, 1) for side in (-1, 1)]), "Body", "Trim")
keep(box("PlateRear", (0.40, 0.110, 0.010), (0, 0.585, -2.966), 0.004, 1), "Body", "Plate")

# --- Bed ----------------------------------------------------------------------------------------------

BED_FLOOR, BED_HALF, BED_TOP = 0.760, 0.800, 1.125
bed = copy(bed_outer, "Bed")
cut(bed, box("inside", (BED_HALF * 2, 1.0, 1.735), (0, BED_FLOOR + 0.5, (BED_FRONT + TAIL) / 2 - 0.007)))
cut(bed, box("under", (1.72, 0.40, 1.72), (0, 0.52, (BED_FRONT + TAIL) / 2)))
for side in (-1, 1):
    low, high = (0.55, 1.3) if side > 0 else (-1.3, -0.55)
    cut(bed, cylinder("well", WELL, low, high, "x", (0, WHEEL_Y + 0.015, REAR_AXLE), 64))
gate_outline = rounded([(-0.755, 0.700), (0.755, 0.700), (0.755, 1.35), (-0.755, 1.35)], 0.012)
gate = split(bed, gate_outline, "z", -3.0, -2.730, "Gate")
keep(gate, "Boot", "Paint")
keep(box("GateInner", (1.42, 0.28, 0.010), (0, 0.925, -2.727), 0.004, 1), "Boot", "PlasticGloss")
keep(box("GateHandle", (0.185, 0.062, 0.012), (0, 1.010, on_body(0, 1.01, -1) - 0.003), 0.008, 2), "Boot", "Plastic")
keep(box("GatePull", (0.130, 0.024, 0.016), (0, 1.014, on_body(0, 1.01, -1) - 0.010), 0.006, 2), "Boot", "Chrome")


def tail_lamp(poly, name, has_sides=False):
    for side in ("Right", "Left"):
        p = poly if side == "Right" else flipped(poly)
        keep(split(bed, p, "z", -3.0, -2.55, name, 0.002), "Body", "Indicator" + side if has_sides else name)


tail_lamp(rounded([(0.795, 0.735), (0.985, 0.735), (0.985, 0.835), (0.795, 0.835)], 0.008), "Indicator", True)
tail_lamp(rounded([(0.795, 0.843), (0.985, 0.843), (0.985, 0.893), (0.795, 0.893)], 0.006), "ReverseLight")
tail_lamp(rounded([(0.795, 0.901), (0.985, 0.901), (0.985, 1.062), (0.795, 1.062)], 0.008), "TailLight")
keep(bed, "Body", "Paint", "Bed")
floor = [box("floor", (BED_HALF * 2, 0.016, 1.74), (0, BED_FLOOR - 0.002, (BED_FRONT + TAIL) / 2))]
floor += [box("rib", (0.055, 0.010, 1.72), (x, BED_FLOOR + 0.010, (BED_FRONT + TAIL) / 2), 0.004, 1) for x in np.linspace(-0.70, 0.70, 11)]
keep(join("BedFloor", *floor), "Body", "PlasticGloss")
wells = []
for side in (-1, 1):  # the arches stand up through the floor
    arch = Polygon([(REAR_AXLE + 0.50 * math.cos(t), max(BED_FLOOR - 0.03, WHEEL_Y + 0.020 + 0.50 * math.sin(t))) for t in np.linspace(0, math.pi, 25)]).buffer(0)
    wells.append(soft(prism(arch, "x", *sorted((side * 0.605, side * 0.815)), "arch"), 0.02, 2))
keep(join("BedArches", *wells), "Body", "PlasticGloss")
keep(join("BedLiner", *[box("l", (0.008, 0.355, 1.735), (side * (BED_HALF - 0.004), 0.940, (BED_FRONT + TAIL) / 2 - 0.007)) for side in (-1, 1)], box("l", (BED_HALF * 2, 0.355, 0.008), (0, 0.940, BED_FRONT - 0.032))), "Body", "PlasticGloss")
keep(join("Rails", *[box("rail", (0.062, 0.012, 1.74), (side * 0.880, 1.127, (BED_FRONT + TAIL) / 2 + 0.01), 0.005, 1) for side in (-1, 1)]), "Body", "Plastic")

# --- Trim along the sides --------------------------------------------------------------------------------

for z in (FRONT_AXLE, REAR_AXLE):
    for side in (-1, 1):
        rows, steps = [(WELL - 0.006, -0.050), (WELL - 0.006, 0.008), (WELL + 0.006, 0.014), (WELL + 0.024, 0.009), (WELL + 0.032, -0.004)], 44
        verts, faces = [], []
        for k in range(steps + 1):
            t = math.radians(-6 + 192 * k / steps)
            c, s_ = math.cos(t), math.sin(t)
            for r, out in rows:
                probe = max(r, WELL + 0.008)
                y1, z1 = min(WHEEL_Y + 0.015 + probe * s_, 1.05), z + probe * c
                verts.append((side * (beside(max(y1, 0.45), z1) + out), WHEEL_Y + 0.015 + r * s_, z + r * c))
        n = len(rows)
        lip = add_mesh("ArchLip", verts, [(k * n + i, k * n + i + 1, (k + 1) * n + i + 1, (k + 1) * n + i) for k in range(steps) for i in range(n - 1)])
        if sum(p.normal.x * side for p in lip.data.polygons) < 0:
            lip.data.flip_normals()
        with option("arches.stock"):
            keep(lip, "Body", "Chrome")
liners = []
for z in (FRONT_AXLE, REAR_AXLE):
    for side in (-1, 1):
        ring = [(0.490, 0.86), (0.490, 0.52), (0.06, 0.50), (0.06, 0.52), (0.480, 0.53), (0.480, 0.86)]
        liner = lathe("liner", [(r, d * side) for r, d in ring], "x", (0, WHEEL_Y + 0.015, z), 40, closed=True)
        liners.append(cut(liner, box("c", (3, 1, 2), (0, -0.10, z))))
keep(join("Liners", *liners), "Body", "Trim")
for side in (-1, 1):  # a rub strip along the fold
    for low, high, group in ((-0.915, DOOR_REAR - 0.008, "Body"), (DOOR_REAR + 0.008, DOOR_FRONT - 0.008, "DoorRight" if side > 0 else "DoorLeft"), (DOOR_FRONT + 0.008, 1.285, "Body"), (-1.275, -1.0, "Body"), (-2.74, -2.32, "Body")):
        strip = soft(box("Strip", (0.018, 0.034, high - low), (side * (beside(0.655, (low + high) / 2) + 0.004), 0.655, (low + high) / 2)), 0.005, 1)
        keep(strip, group, "Plastic")
# The frame, the tank and the cross members under it all.
rails = [box("rail", (0.07, 0.13, 5.0), (side * 0.40, 0.455, -0.12), 0.008, 1) for side in (-1, 1)]
rails += [box("cross", (0.80, 0.07, 0.10), (0, 0.44, z), 0.008, 1) for z in (2.25, 0.85, -0.6, -2.45)]
rails.append(soft(box("tank", (0.28, 0.22, 0.90), (-0.59, 0.42, -0.45)), 0.03, 2))
keep(join("Frame", *rails), "Body", "Trim")

# --- Glass and roof ----------------------------------------------------------------------------------------


def without_floor(obj):
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.y < -0.5 or f.calc_center_median().y < 1.050], context="FACES")
    bm.to_mesh(obj.data)
    bm.free()
    return obj


shaping.touching = True
cabin = apply(without_floor(copy(cabin_outer, "cabin_shell")), "SOLIDIFY", thickness=0.032, offset=-1)
glass_solid = copy(cabin, "glass_solid")
for v in glass_solid.data.vertices:
    v.co -= v.normal * 0.007
thin = without_floor(copy(cabin_outer, "glass_thin"))
for v in thin.data.vertices:
    v.co -= v.normal * 0.007
thin = apply(thin, "SOLIDIFY", thickness=0.005, offset=-1)
borrow.take(globals(), "pane", "door_top")

windscreen = rounded([(-0.790, 1.120), (0.790, 1.120), (0.660, 1.762), (-0.660, 1.762)], 0.045)
rear_window = rounded([(-0.660, 1.180), (0.660, 1.180), (0.590, 1.690), (-0.590, 1.690)], 0.040)
side_window = rounded([(0.830, 1.128), (0.395, 1.728), (-0.180, 1.738), (-0.180, 1.128)], 0.030)
quarter = rounded([(-0.285, 1.128), (-0.285, 1.738), (-0.745, 1.725), (-0.790, 1.128)], 0.030)
pane(windscreen, "z", 0.30, 1.6, "Windscreen", "Body", 0.030)
pane(rear_window, "z", -1.4, -0.70, "RearWindow", "Body", 0.024)
for side, group in ((1, "DoorRight"), (-1, "DoorLeft")):
    low, high = (0.55, 1.3) if side > 0 else (-1.3, -0.55)
    top = door_top(side_window, low, high, 0.034, group)
    pane(side_window, "x", low, high, "SideGlass", group, 0.018, top)
    keep(top, group, "Paint")
    pane(quarter, "x", low, high, "Quarter", "Body", 0.018)
keep(cabin, "Body", "Paint", "Roof")
shaping.touching = False
cowl = prism(rounded([(-0.80, 0.985), (0.80, 0.985), (0.80, 1.100), (-0.80, 1.100)], 0.01), "y", 1.082, 1.094, "Cowl")
keep(cowl, "Body", "Plastic")
for x in (0.62, 0.04):
    keep(tube("Arm", [(x, 1.110, 1.060), (x - 0.20, 1.150, 1.055), (x - 0.42, 1.185, 1.025)], 0.006, 6), "Body", "Plastic")
    keep(tube("Blade", [(x - 0.04, 1.135, 1.062), (x - 0.26, 1.168, 1.052), (x - 0.52, 1.205, 1.000)], 0.007, 5), "Body", "Rubber")

# --- Doors ----------------------------------------------------------------------------------------------------

for side, door, group in ((1, door_right, "DoorRight"), (-1, door_left, "DoorLeft")):
    keep(door, group, "Paint")
    made = []

    def put(obj, material):
        made.append((obj, material))

    card = rounded([(DOOR_FRONT - 0.03, 1.080), (DOOR_FRONT - 0.03, 0.64), (DOOR_FRONT - 0.10, 0.50), (DOOR_REAR + 0.04, 0.50), (DOOR_REAR + 0.02, 1.080)], 0.04)
    put(soft(prism(card, "x", 0.868, 0.905, "Card")), "Interior")
    put(soft(box("Ledge", (0.070, 0.036, 1.13), (0.880, 1.085, 0.37), 0.012, 3), 0.004, 1), "Interior")
    put(soft(prism(rounded([(0.74, 1.02), (0.70, 0.84), (-0.14, 0.84), (-0.14, 1.02)], 0.03), "x", 0.856, 0.872, "Insert"), 0.006), "SeatAccent")
    put(soft(prism(rounded([(0.62, 0.79), (0.58, 0.85), (0.0, 0.835), (-0.05, 0.79), (0.0, 0.755), (0.55, 0.755)], 0.015), "x", 0.790, 0.872, "Armrest"), 0.012, 3), "Interior")
    put(box("Pull", (0.012, 0.018, 0.090), (0.853, 0.945, 0.62), 0.005, 2), "Chrome")
    put(cylinder("Crank", 0.022, 0.840, 0.870, "x", (0, 0.720, 0.33), 18, 0.004), "Plastic")
    put(tube("CrankArm", [(0.842, 0.720, 0.33), (0.838, 0.690, 0.235)], 0.008, 8), "Chrome")
    put(lathe("Speaker", [(0.082, 0.870), (0.082, 0.855), (0.074, 0.850), (0.070, 0.858), (0.070, 0.870)], "x", (0, 0.625, 0.78), 28, closed=True), "PlasticGloss")
    put(cylinder("Cone", 0.070, 0.854, 0.868, "x", (0, 0.625, 0.78), 28), "Trim")
    out = beside(0.960, -0.13)
    put(box("HandleCup", (0.006, 0.062, 0.165), (out + 0.0005, 0.975, -0.135), 0.0025, 1), "Plastic")
    put(box("Handle", (0.018, 0.024, 0.140), (out + 0.008, 0.980, -0.135), 0.007, 2), "Chrome")
    put(cage("Mirror", 5, [0, 0.5, 1], [-1, -0.4, 0.3, 1], lambda a, b, c: (1.105 + a * 0.115 * (1 - 0.12 * max(0, c)), 1.215 + (b - 0.5) * 0.170 * (1 - 0.18 * max(0, c)), 0.785 + c * 0.055), 2), "Plastic")
    put(box("MirrorGlass", (0.180, 0.128, 0.004), (1.105, 1.215, 0.7285), 0.001, 1), "Chrome")
    put(box("MirrorArm", (0.150, 0.036, 0.050), (0.945, 1.165, 0.800), 0.010, 2), "Plastic")
    for obj, material in made:
        keep(obj if side > 0 else mirror(obj, obj.name), group, material)

# --- Inside -----------------------------------------------------------------------------------------------------

keep(join("Tub", *[
    box("floor", (1.72, 0.03, 2.02), (0, 0.545, 0.06)), box("firewall", (1.72, 0.52, 0.03), (0, 0.82, 1.075)), box("back", (1.66, 0.62, 0.03), (0, 0.86, -0.905)),
    *[box("sill", (0.10, 0.10, 1.90), (side * 0.875, 0.590, 0.05), 0.02, 2) for side in (-1, 1)], *[box("mat", (0.46, 0.012, 0.52), (side * 0.40, 0.566, 0.62), 0.005, 1) for side in (-1, 1)],
    soft(box("hump", (0.34, 0.12, 1.10), (0, 0.61, 0.52)), 0.05, 3)]), "Body", "Carpet")
UP = 0.050  # the dashboard stands above the sills
before = len(shaping.parts)
top_pad = rounded([(1.10, 1.090), (0.72, 1.098), (0.640, 1.075), (0.632, 1.035), (0.660, 1.005), (1.06, 1.000)], 0.016)
face = rounded([(1.02, 1.012), (0.668, 1.012), (0.656, 0.860), (0.680, 0.830), (1.02, 0.820)], 0.012)
lower = rounded([(1.02, 0.835), (0.700, 0.836), (0.690, 0.790), (0.745, 0.700), (0.830, 0.660), (1.02, 0.660)], 0.016)
keep(loft("DashTop", top_pad, 0.860), "Body", "Interior")
keep(loft("DashFace", face, 0.850, bevel=0.006), "Body", "InteriorMid")
keep(loft("DashLower", lower, 0.850), "Body", "Interior")
borrow.take(globals(), "vent")
for x in (-0.78, 0.78):
    vent(x, 0.950, 0.655, 0.120, 0.080)
for x in (-0.075, 0.075):
    vent(x, 0.965, 0.655, 0.130, 0.062, 0.0, 4)
# A plain nineties middle: a radio with buttons and three knobs for the heater.
keep(box("Unit", (0.230, 0.070, 0.012), (0, 0.890, 0.654), 0.004, 2), "Body", "PlasticGloss")
keep(box("Screen", (0.110, 0.026, 0.004), (0, 0.902, 0.6465), 0.002, 1), "Body", "Screen")
keep(join("Buttons", *[box("b", (0.018, 0.010, 0.006), (-0.055 + k * 0.022, 0.872, 0.646), 0.002, 1) for k in range(6)]), "Body", "InteriorMid")
for x in (-0.092, 0.092):
    keep(lathe("Knob", [(0.001, -0.022), (0.012, -0.022), (0.014, -0.019), (0.015, 0.0)], "z", (x, 0.890, 0.650), 18), "Body", "Plastic")
keep(box("Heater", (0.230, 0.050, 0.010), (0, 0.800, 0.688), 0.004, 2), "Body", "PlasticGloss")
for x in (-0.075, 0, 0.075):
    keep(lathe("Ring", [(0.0205, -0.0045), (0.0205, -0.008), (0.0175, -0.008), (0.0175, -0.0045)], "z", (x, 0.800, 0.688), 24, closed=True), "Body", "Glow")
    keep(lathe("Dial", [(0.001, -0.026), (0.0135, -0.026), (0.0155, -0.023), (0.0165, -0.004)], "z", (x, 0.800, 0.688), 20), "Body", "Plastic")
for side in (-1, 1):
    keep(box("Glovebox", (0.40, 0.120, 0.012), (side * 0.42, 0.752, 0.706), 0.006, 2, rotate_x=-0.45), "Body", "InteriorMid")
    keep(box("Strip", (0.40, 0.006, 0.010), (side * 0.42, 0.664, 0.80), 0.002, 1), "Body", "Glow")
for obj, _, _ in shaping.parts[before:]:
    obj.data.transform(Matrix.Translation((0, UP, 0)))
keep(box("MirrorInside", (0.250, 0.066, 0.022), (0, 1.660, 0.560), 0.010, 3, rotate_x=0.12), "Body", "Plastic")
keep(box("MirrorFace", (0.232, 0.052, 0.003), (0, 1.6585, 0.548), 0.001, 1, rotate_x=0.12), "Body", "Chrome")
keep(tube("MirrorStalk", [(0, 1.670, 0.572), (0, 1.735, 0.560)], 0.007, 8), "Body", "Plastic")
for side in (-1, 1):
    keep(box("Visor", (0.44, 0.012, 0.130), (side * 0.32, 1.748, 0.360), 0.005, 2, rotate_x=0.05), "Body", "InteriorMid")
# The column shift.
keep(box("Console", (0.260, 0.150, 0.480), (0, 0.660, 0.100), 0.025, 3), "Body", "Interior")
for z in (0.22, 0.10):
    keep(lathe("CupHolder", [(0.042, 0), (0.042, 0.007), (0.035, 0.007), (0.035, 0)], "y", (0, 0.735, z), 22, closed=True), "Body", "PlasticGloss")

LIFT = Matrix.Translation((0, 0.270, 0.190))  # from the coupe's dashboard to this one
SEAT_LIFT = Matrix.Translation((0, 0.375, 0.190))


def lifted(run, rename=None, matrix=SEAT_LIFT):
    """Runs something that models parts for the coupe, and carries what it made over."""
    before = len(shaping.parts)
    run()
    for i in range(before, len(shaping.parts)):
        obj, group, material = shaping.parts[i]
        obj.data.transform(matrix)
        if rename:
            group = rename(group)
        shaping.parts[i] = (obj, group, material)


# --- What belongs to the driver: the coupe's instruments, pedals, column and wheel ----------------------------------
before = len(shaping.parts)
borrow.stretch(globals(), "def hood_shape(a, b, c):", "# --- Engine bay and boot")
for i in range(before, len(shaping.parts)):
    if shaping.parts[i][1] == "Driver":
        shaping.parts[i][0].data.transform(LIFT)

# --- Seats -------------------------------------------------------------------------------------------------------------


def bench(x):
    """A wide soft seat with a pleated middle."""
    def cushion(a, b, c):
        return x + a * 0.310, 0.640 + b * (0.150 + 0.018 * (1 - a * a)) + 0.022 * c * b, 0.010 + c * 0.265

    def back(a, b, c):
        lean = 0.155 * b
        return x + a * (0.305 - 0.025 * b ** 3), 0.750 + b * 0.580, -0.215 - lean + (0.075 + 0.014 * (1 - a * a) if c > 0 else -0.045)

    def head(a, b, c):
        return x + a * 0.130, 1.355 + b * 0.165, -0.375 + c * 0.040 - 0.020 * b

    keep(cage("Cushion", 7, [0, 0.5, 1], [-1, -0.5, 0.3, 0.8, 1], cushion, 1), "Body", "Seat")
    keep(cage("Back", 7, [0, 0.12, 0.5, 0.88, 1], [-1, 1], back, 2), "Body", "Seat")
    keep(cage("Head", 5, [0, 0.5, 1], [-1, 1], head, 2), "Body", "Seat")
    pleats = []
    for k in range(-3, 4):
        pleats.append(soft(box("p", (0.046, 0.026, 0.40), (x + k * 0.052, 0.808, 0.030), 0.0, 1), 0.010, 2))
        slab = box("q", (0.046, 0.40, 0.024), (0, 0, 0))
        pleats.append(soft(moved(slab, Matrix.Translation((x + k * 0.052, 1.045, -0.218)) @ Matrix.Rotation(-0.270, 4, "X")), 0.010, 2))
    keep(join("Pleats", *pleats), "Body", "SeatAccent")
    keep(join("HeadPosts", *[tube("t", [(x + s * 0.05, 1.300, -0.360), (x + s * 0.05, 1.370, -0.372)], 0.006, 6) for s in (-1, 1)]), "Body", "Chrome")


with option("seats.bench"):
    for x in (-0.40, 0.40):
        bench(x)
    keep(soft(box("MiddleSeat", (0.16, 0.12, 0.44), (0, 0.800, -0.02)), 0.03, 3), "Body", "Seat")
borrow.take(globals(), "seat")


def buckets():
    seat(0.40)
    seat(-0.40)


def bucket_group(group):
    return group.replace("#harness.race", "#belts.race") if "#" in group else group + "#seats.bucket"


lifted(buckets, bucket_group)
keep(join("BackSeat", soft(box("c", (1.40, 0.13, 0.30), (0, 0.80, -0.72)), 0.03, 3), soft(box("b", (1.40, 0.42, 0.09), (0, 1.02, -0.845)), 0.03, 3)), "Body", "Seat")

# Somebody for the dashboard: a small dog that nods.
with option("plush.dog"):
    x, y, z = -0.02, 1.146, 0.800
    keep(cage("Dog", 5, [0, 0.5, 1], [-1, 0, 1], lambda a, b, c: (x + a * 0.026, y + b * 0.040, z + c * 0.040), 1), "Body", "Plush")
    keep(cage("DogHead", 5, [0, 0.5, 1], [-1, 0, 1], lambda a, b, c: (x + a * 0.026 * (1 - 0.15 * (c < 0)), y + 0.044 + b * 0.044, z - 0.030 + c * 0.028), 1), "Body", "Plush")
    keep(join("DogEars", *[soft(box("e", (0.010, 0.036, 0.022), (x + s * 0.029, y + 0.062, z - 0.026)), 0.004, 1) for s in (-1, 1)]), "Body", "Seat")
    keep(join("DogFace", *[box("e", (0.007, 0.008, 0.004), (x + s * 0.011, y + 0.070, z - 0.0585), 0.002, 1) for s in (-1, 1)], box("n", (0.011, 0.008, 0.008), (x, y + 0.057, z - 0.062), 0.003, 1)), "Body", "Trim")
    keep(lathe("DogCollar", [(0.022, 0), (0.0245, 0.003), (0.022, 0.007)], "y", (x, y + 0.038, z - 0.022), 16, closed=True), "Body", "Accent")

sys.path.insert(0, __file__.rsplit("/", 1)[0])
exec(compile(open(__file__.rsplit("/", 1)[0] + "/truck_parts.py").read(), "truck_parts.py", "exec"))
