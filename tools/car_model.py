"""Models the coupe in Blender and writes one Luau module per mesh.

Run from the repo root:  python3 tools/car_model.py [preview_folder]
Needs: pip install bpy numpy shapely scipy

Everything is in the car's own frame, in metres: x right, y up from the ground, z forward.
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

FRONT_AXLE, REAR_AXLE = 1.51, -1.26
HALF_TRACK, WHEEL_RADIUS, TIRE_WIDTH = 0.74, 0.35, 0.225
WHEEL_Y = 0.38  # wheel centre above the car's origin with the springs settled
GAP = 0.004  # half of a panel gap

# --- Lower body --------------------------------------------------------------
# Lines run along the whole car: the sill, a lower crease, the shoulder and the top edge. They carry on round the
# bumpers, so the light breaks along clear edges instead of rolling over a soap bar.

NOSE, TAIL = 2.33, -2.13
top_center = curve((-2.13, 0.885), (-2.0, 0.925), (-1.75, 0.925), (-1.2, 0.93), (-0.6, 0.925), (0.85, 0.925), (1.3, 0.878), (1.75, 0.800), (2.05, 0.725), (2.20, 0.678), (2.33, 0.625))
top_edge = curve((-2.13, 0.855), (-2.0, 0.89), (-1.26, 0.905), (-0.6, 0.875), (0.5, 0.868), (1.0, 0.872), (1.51, 0.845), (1.85, 0.770), (2.1, 0.700), (2.33, 0.615))
shoulder = curve((-2.13, 0.605), (-1.9, 0.655), (-1.26, 0.725), (-0.5, 0.715), (0.6, 0.700), (1.51, 0.690), (1.95, 0.635), (2.33, 0.565))
crease = curve((-2.13, 0.385), (-1.6, 0.40), (-0.5, 0.405), (0.8, 0.395), (1.6, 0.385), (2.33, 0.365))
bottom = curve((-2.13, 0.27), (-1.9, 0.215), (-1.2, 0.18), (1.4, 0.17), (1.95, 0.17), (2.33, 0.185))
width = curve((-2.13, 0.795), (-1.85, 0.855), (-1.26, 0.888), (-0.65, 0.853), (0.05, 0.842), (0.8, 0.854), (1.51, 0.888), (1.95, 0.862), (2.33, 0.80))
B_LEVELS = [0, 0.10, 0.28, 0.50, 0.72, 0.87, 1.0]
B_WIDE = [0.925, 0.958, 0.985, 0.974, 1.0, 0.982, 0.905]


def body_shape(a, b, c):
    z = (c + 1) / 2 * (NOSE - TAIL) + TAIL
    side = abs(a)
    level = min(range(len(B_LEVELS)), key=lambda i: abs(B_LEVELS[i] - b))
    low, cr, sh, edge = bottom(z), crease(z), shoulder(z), top_edge(z)
    y = [low + 0.02 * side ** 4, low + 0.055, cr, (cr + sh) / 2, sh, sh + (edge - sh) * 0.62, 0][level]
    if level == 6:
        # Wings rise to a crisp edge beside a flatter hood.
        y = top_center(z) + (edge - top_center(z)) * side ** 2.6
        y += 0.022 * math.exp(-((side - 0.76) / 0.13) ** 2) * math.exp(-((z - 1.42) / 0.45) ** 2)
    x = a * width(z) * B_WIDE[level]
    # A blunt nose with round corners in plan, leaning back above the bumper line.
    front = max(0.0, (z - 1.15) / (NOSE - 1.15)) ** 2.4
    rear = max(0.0, (-1.25 - z) / (-1.25 - TAIL)) ** 2.4
    lean_front = [0.050, 0.012, 0.0, 0.0, 0.004, 0.060, 0.120][level]
    lean_rear = [0.120, 0.070, 0.0, 0.004, 0.012, 0.050, 0.060][level]
    z_out = z - front * (0.215 * side ** 4 + lean_front) + rear * (0.17 * side ** 3.4 + lean_rear)
    return x, y, z_out


c_stations = [2 * (z - TAIL) / (NOSE - TAIL) - 1 for z in
              (-2.13, -2.10, -2.0, -1.78, -1.5, -1.26, -1.0, -0.7, -0.35, 0.05, 0.45, 0.8, 1.05, 1.3, 1.51, 1.72, 1.95, 2.13, 2.27, 2.33)]


def body_crease(p, q, A, B, C):
    along = p[2] != q[2]
    across = p[0] != q[0]
    if p[1] != q[1]:
        return 0.0
    if (along and p[0] in (0, A - 1)) or (across and p[2] in (0, C - 1)):
        return {0: 0.8, 2: 0.6, 4: 0.8, 6: 0.5}.get(p[1], 0.0)
    return 0.0


body_outer = cage("body", 11, B_LEVELS, c_stations, body_shape, 2, body_crease)
remember(body_outer)
body_tree = references[0][0]


def on_body(x, y, way):
    """Where the outer surface is at x, y: the front for way 1, the back for way -1."""
    hit = body_tree.ray_cast(Vector((x, y, 4 * way)), Vector((0, 0, -way)))
    return hit[0].z


def beside(y, z):
    """Half the width of the body at a height and place along it."""
    return body_tree.ray_cast(Vector((2, y, z)), Vector((-1, 0, 0)))[0].x


# --- Cabin -------------------------------------------------------------------
# A short hardtop: a raked screen, a flat roof and thick rear pillars.

ROOF = 1.275
BASE_FRONT, BASE_REAR, TOP_FRONT, TOP_REAR = 0.93, -1.24, 0.17, -0.62


def cabin_shape(a, b, c):
    side = abs(a)
    front = BASE_FRONT + (TOP_FRONT - BASE_FRONT) * b
    rear = BASE_REAR + (TOP_REAR - BASE_REAR) * b ** 0.85
    t = (c + 1) / 2
    z = rear + (front - rear) * t
    z -= 0.15 * side ** 2.8 * max(0, c) ** 3 * (1 - 0.30 * b)
    z += 0.13 * side ** 2.4 * max(0, -c) ** 3
    half = 0.750 + (0.575 - 0.750) * b ** 1.2
    half *= 1 - 0.07 * max(0, -c) ** 2 - 0.045 * max(0, c) ** 2
    y = 0.80 + (ROOF - 0.80) * b - 0.022 * side ** 3 * b - 0.018 * c * c * b
    return a * half, y, z


def cabin_crease(p, q, A, B, C):
    # The gutter along the roof and the edges of the screen.
    if p[1] == q[1] == B - 1 and (p[2] != q[2] and p[0] in (0, A - 1) or p[0] != q[0] and p[2] in (0, C - 1)):
        return 0.38
    if p[1] != q[1] and p[0] in (0, A - 1) and p[2] == C - 1:
        return 0.42
    return 0.0


cabin_outer = cage("cabin", 9, [0, 0.3, 0.62, 0.88, 1.0], [-1, -0.9, -0.6, -0.3, 0, 0.3, 0.6, 0.9, 1], cabin_shape, 2, cabin_crease)
remember(cabin_outer)

# --- Cut the shell into panels -------------------------------------------------

shell = apply(copy(body_outer, "shell"), "SOLIDIFY", thickness=0.022, offset=-1)
WELL = 0.388
for z in (FRONT_AXLE, REAR_AXLE):
    for side in (-1, 1):
        low, high = (0.50, 1.1) if side > 0 else (-1.1, -0.50)
        cut(shell, cylinder("well", WELL, low, high, "x", (0, WHEEL_Y + 0.005, z), 56))

# Everything under the glass is open to the interior.
opening = rounded([(-0.680, 0.82), (0.680, 0.82), (0.680, -0.80), (0.60, -1.12), (-0.60, -1.12), (-0.680, -0.80)], 0.06)
cut(shell, prism(opening, "y", 0.70, 1.2))


def flipped(poly):
    return Polygon([(-x, y) for x, y in poly.exterior.coords])


def split(solid, poly, axis, low, high, name, gap=None):
    """Takes a panel out of the solid and leaves an even gap around it."""
    gap = GAP if gap is None else gap
    panel = common(solid, prism(poly.buffer(-gap), axis, low, high), name)
    cut(solid, prism(poly.buffer(gap), axis, low, high))
    return panel


hood_outline = rounded([(-0.672, 0.845), (0.672, 0.845), (0.668, 1.52), (0.415, 1.66), (0.405, 2.085), (-0.405, 2.085), (-0.415, 1.66), (-0.668, 1.52)], 0.028)
hood = split(shell, hood_outline, "y", 0.60, 1.2, "Hood")
boot_outline = rounded([(-0.625, -1.33), (0.625, -1.33), (0.645, -2.4), (-0.645, -2.4)], 0.035)
boot = split(shell, boot_outline, "y", 0.795, 1.2, "Boot")

DOOR_FRONT, DOOR_REAR = 0.70, -0.60
door_outline = rounded([(DOOR_FRONT, 1.0), (DOOR_FRONT + 0.005, 0.40), (DOOR_FRONT - 0.045, 0.265), (DOOR_REAR + 0.10, 0.265), (DOOR_REAR, 0.42), (DOOR_REAR - 0.02, 1.0)], 0.045)
door_right = split(shell, door_outline, "x", 0.60, 1.2, "DoorRight")
door_left = split(shell, door_outline, "x", -1.2, -0.60, "DoorLeft")

lid_outline = rounded([(0.450, 1.70), (0.735, 1.70), (0.735, 1.965), (0.450, 2.01)], 0.022)
lid_right = split(shell, lid_outline, "y", 0.60, 1.0, "LidRight")
lid_left = split(shell, flipped(lid_outline), "y", 0.60, 1.0, "LidLeft")


def lamps(poly, axis, low, high, name, has_sides=False):
    """A lamp on each side, set in a dark surround."""
    for side in ("Right", "Left"):
        p = poly if side == "Right" or axis == "x" else flipped(poly)
        lo, hi = (low, high) if side == "Right" or axis != "x" else (-high, -low)
        ring = split(shell, p.buffer(0.007), axis, lo, hi, "Bezel" + side, 0.0012)
        keep(split(ring, p, axis, lo, hi, name + side, 0.0012), "Body", "Indicator" + side if has_sides else name)
        keep(ring, "Body", "Plastic")


# The tail: a dark panel from side to side with the lamps in it.


def tail_lamp(poly, name, has_sides=False):
    for side in ("Right", "Left"):
        p = poly if side == "Right" else flipped(poly)
        keep(split(shell, p, "z", -2.4, -1.80, name, 0.0015), "Body", "Indicator" + side if has_sides else name)


tail_lamp(rounded([(0.385, 0.672), (0.500, 0.672), (0.500, 0.776), (0.385, 0.776)], 0.014), "TailLight")
tail_lamp(rounded([(0.508, 0.672), (0.650, 0.672), (0.650, 0.776), (0.508, 0.776)], 0.014), "TailLight")
tail_lamp(rounded([(0.659, 0.672), (0.790, 0.672), (0.780, 0.776), (0.659, 0.776)], 0.014), "Indicator", True)
tail_lamp(rounded([(0.290, 0.682), (0.375, 0.682), (0.375, 0.766), (0.290, 0.766)], 0.012), "ReverseLight")
tail_panel = rounded([(-0.815, 0.655), (0.815, 0.655), (0.800, 0.792), (-0.800, 0.792)], 0.03)
keep(split(shell, tail_panel, "z", -2.4, -1.80, "Garnish", 0.002), "Body", "PlasticGloss")

# The front bumper: slim lamps, a wide mouth, a duct on each side and small markers on the corners.
# All of it is one cover that comes off for a push bar.
with option("bumper.front"):
    lamps(rounded([(0.375, 0.478), (0.665, 0.478), (0.655, 0.532), (0.375, 0.532)], 0.014), "z", 1.90, 2.5, "IndicatorFront", True)
    lamps(rounded([(1.93, 0.505), (2.055, 0.500), (2.055, 0.540), (1.93, 0.545)], 0.010), "x", 0.50, 1.2, "Marker", True)
    mouth = rounded([(-0.345, 0.235), (0.345, 0.235), (0.315, 0.405), (-0.315, 0.405)], 0.022)
    duct = rounded([(0.425, 0.245), (0.655, 0.255), (0.665, 0.385), (0.415, 0.405)], 0.020)
    for poly, low in ((mouth, 1.9), (duct, 1.7), (flipped(duct), 1.7)):
        # A lip that leads the air in, then the hole.
        lip_ring = split(shell, poly.buffer(0.012), "z", low, 2.6, "Lip", 0.0)
        cut(lip_ring, prism(poly, "z", low, 2.6))
        for v in lip_ring.data.vertices:
            v.co.z -= 0.006
        keep(lip_ring, "Body", "Paint")
        x0, _, x1, _ = poly.bounds
        middle = (x0 + x1) / 2
        depth = on_body(middle, 0.33, 1)
        tunnel = prism(poly.buffer(0.010), "z", depth - 0.17, depth - 0.02 - 0.05 * (abs(middle) > 0.1), "tunnel")
        cut(tunnel, prism(poly.buffer(0.001), "z", depth - 0.155, depth + 0.3))
        keep(tunnel, "Body", "Trim")
        # The mesh inside: thin slanted bars.
        bars = []
        for k in range(-14, 15):
            line = LineString([(middle + k * 0.045 - 0.10, 0.20), (middle + k * 0.045 + 0.10, 0.44)]).buffer(0.0035, cap_style=2).intersection(poly.buffer(0.004))
            other = LineString([(middle + k * 0.045 + 0.10, 0.20), (middle + k * 0.045 - 0.10, 0.44)]).buffer(0.0035, cap_style=2).intersection(poly.buffer(0.004))
            for piece in (line, other):
                if piece.geom_type == "Polygon" and piece.area > 1e-5:
                    bars.append(prism(piece, "z", depth - 0.125, depth - 0.118, "bar"))
        keep(join("Grille", *bars), "Body", "Plastic")
# A recess for the rear plate, and the cut below the bumper for the diffuser.
plate_z = on_body(0, 0.50, -1)
cut(shell, prism(rounded([(-0.255, 0.425), (0.255, 0.425), (0.240, 0.575), (-0.240, 0.575)], 0.02), "z", -2.6, plate_z + 0.012))
cut(shell, prism(rounded([(-0.50, 0.10), (0.50, 0.10), (0.42, 0.335), (-0.42, 0.335)], 0.02), "z", -2.6, -1.95))
keep(box("PlateBack", (0.52, 0.16, 0.01), (0, 0.50, plate_z + 0.024)), "Body", "Trim")
# The cover ends at the wheel arches and below the nose panel.
SEAM = 0.585
with option("bumper.front"):
    # Sliced along the seam and sorted by hand, because the solver loses this one.
    import bmesh

    def sliced(obj, is_cover):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        level = SEAM - (0.0022 if is_cover else 0.0)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 1.80), plane_no=(0, 0, 1))
        ahead = [f for f in bm.faces if f.calc_center_median().z > 1.80]
        around = {e for f in ahead for e in f.edges} | {v for f in ahead for v in f.verts}
        bmesh.ops.bisect_plane(bm, geom=ahead + list(around), plane_co=(0, level, 0), plane_no=(0, 1, 0))
        middle = [(f, f.calc_center_median()) for f in bm.faces]
        bmesh.ops.delete(bm, geom=[f for f, c in middle if (c.z > 1.80 and c.y < level) != is_cover], context="FACES")
        bm.to_mesh(obj.data)
        bm.free()
        return obj

    cover = sliced(copy(shell, "Cover"), True)
    sliced(shell, False)
    keep(cover, "Body", "Paint")
    # A dark chin under it, so that it does not end in a plain white edge.
    chin = [(x, on_body(x, 0.215, 1)) for x in np.linspace(-0.74, 0.74, 31)]
    under = Polygon([(x * 1.004, z + 0.007) for x, z in chin] + [(0.80, 1.90), (-0.80, 1.90)]).buffer(0)
    keep(apply(prism(under, "y", 0.172, 0.206, "Chin"), "BEVEL", width=0.006, segments=2, limit_method="ANGLE"), "Body", "Plastic")
# No floor pan: the shafts and bars are there to be seen. A strip stays at either end for the light tubes.
cut(shell, box("pan", (1.10, 0.20, 3.10), (0, 0.13, 0.06)))
keep(shell, "Body", "Paint", "Shell")

# --- Body kit ---------------------------------------------------------------------

# Lips round the wheel arches, laid on the body: each point takes the width the body has just outside the opening.
for z in (FRONT_AXLE, REAR_AXLE):
    for side in (-1, 1):
        rows, steps = [(WELL - 0.005, -0.040), (WELL - 0.005, 0.006), (WELL + 0.004, 0.011), (WELL + 0.018, 0.007), (WELL + 0.026, -0.004)], 44
        verts, faces = [], []
        for k in range(steps + 1):
            t = math.radians(-27 + 234 * k / steps)
            c, s_ = math.cos(t), math.sin(t)
            for r, out in rows:
                probe = max(r, WELL + 0.007)
                y1, z1 = WHEEL_Y + 0.005 + probe * s_, z + probe * c
                verts.append((side * (beside(max(y1, 0.21), z1) + out), WHEEL_Y + 0.005 + r * s_, z + r * c))
        n = len(rows)
        # In front of the front wheels it belongs to the bumper.
        first = 11 if z == FRONT_AXLE else 0
        for low, high, fitting in ((first, steps, None), (0, first, "bumper.front")):
            faces = [(k * n + i, k * n + i + 1, (k + 1) * n + i + 1, (k + 1) * n + i) for k in range(low, high) for i in range(n - 1)]
            if not faces:
                continue
            lip = add_mesh("ArchLip", verts, faces)
            if sum(p.normal.x * side for p in lip.data.polygons) < 0:
                lip.data.flip_normals()
            with option(fitting) if fitting else contextlib.nullcontext():
                keep(lip, "Body", "Paint")

# The splitter: a flat blade that follows the nose, with little fences at its ends.
with option("splitter.race"):
    nose_line = [(x, on_body(x, 0.22, 1)) for x in np.linspace(-0.70, 0.70, 29)]
    blade = Polygon([(x * 1.03, z + 0.050) for x, z in nose_line] + [(0.80, 1.80), (-0.80, 1.80)]).buffer(0)
    keep(apply(prism(blade, "y", 0.128, 0.146, "Splitter"), "BEVEL", width=0.005, segments=2, limit_method="ANGLE"), "Body", "PlasticGloss")
    inner_blade = Polygon([(x * 0.99, z + 0.012) for x, z in nose_line] + [(0.76, 1.85), (-0.76, 1.85)]).buffer(0)
    keep(prism(inner_blade, "y", 0.140, 0.205, "SplitterRiser"), "Body", "Plastic")
    for side in (-1, 1):
        fence = rounded([(2.05, 0.146), (1.82, 0.146), (1.82, 0.235), (1.90, 0.235)], 0.012)
        lo, hi = sorted((side * 0.800, side * 0.812))
        keep(prism(fence, "x", lo, hi, "Fence"), "Body", "PlasticGloss")

# Side skirts with a kick up before the rear wheel.
with option("skirts.street"):
    for side in (-1, 1):
        skirt = rounded([(1.10, 0.125), (1.12, 0.215), (0.95, 0.250), (-0.55, 0.262), (-0.80, 0.330), (-0.855, 0.310), (-0.845, 0.125)], 0.010)
        obj = apply(prism(skirt, "x", 0.760, 0.868, "Skirt"), "BEVEL", width=0.012, segments=2, limit_method="ANGLE")
        for v in obj.data.vertices:  # lean the face in towards the top
            if v.co.x > 0.80:
                v.co.x += 0.012 - 0.16 * max(0, v.co.y - 0.19)
        keep(obj if side > 0 else mirror(obj, "SkirtLeft"), "Body", "Paint")
        foot = apply(prism(rounded([(1.10, 0.108), (1.12, 0.130), (-0.84, 0.130), (-0.86, 0.108)], 0.004), "x", 0.740, 0.900, "Foot"), "BEVEL", width=0.004, segments=1, limit_method="ANGLE")
        keep(foot if side > 0 else mirror(foot, "FootLeft"), "Body", "PlasticGloss")

# The diffuser: a sloping tray with fins.
with option("diffuser.race"):
    tray = add_mesh("tray", [(x, y, z) for x in (-0.47, 0.47) for y, z in ((0.155, -1.62), (0.300, -2.115), (0.318, -2.115), (0.175, -1.62))],
                    [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)])
    fins = [prism(Polygon([(-1.66, 0.165), (-2.125, 0.290), (-2.135, 0.175), (-1.80, 0.130)]), "x", x - 0.004, x + 0.004, "fin") for x in (-0.30, -0.10, 0.10)]
    keep(join("Diffuser", fix_normals(tray), *fins), "Body", "PlasticGloss")
pipes = []
for x in (0.235, 0.345):
    pipes.append(lathe("e", [(0.046, 0), (0.049, 0.012), (0.046, 0.024), (0.046, 0.20), (0.041, 0.20), (0.041, 0.008)], "z", (x, 0.232, -2.175), 28, closed=True))
    with option("exhaust.stock"):
        keep(cylinder("soot", 0.0415, 0, 0.004, "z", (x, 0.232, -2.10), 24), "Body", "Trim")
with option("exhaust.stock"):
    keep(join("Exhaust", *pipes), "Body", "Chrome")

# --- Glass and roof --------------------------------------------------------------


def without_floor(obj):
    """The cabin is open below. Cutting it from a closed body would leave the inside filled."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.y < -0.5 or f.calc_center_median().y < 0.835], context="FACES")
    bm.to_mesh(obj.data)
    bm.free()
    return obj


shaping.touching = True
cabin = apply(without_floor(copy(cabin_outer, "cabin_shell")), "SOLIDIFY", thickness=0.030, offset=-1)
glass_solid = copy(cabin, "glass_solid")
for v in glass_solid.data.vertices:  # set the glass a little into its frame
    v.co -= v.normal * 0.007
thin = without_floor(copy(cabin_outer, "glass_thin"))
for v in thin.data.vertices:
    v.co -= v.normal * 0.007
thin = apply(thin, "SOLIDIFY", thickness=0.005, offset=-1)
sticker = without_floor(copy(cabin_outer, "sticker"))
for v in sticker.data.vertices:
    v.co -= v.normal * 0.0052
sticker = apply(sticker, "SOLIDIFY", thickness=0.0016, offset=-1)

windscreen = rounded([(-0.625, 0.905), (0.625, 0.905), (0.480, 1.205), (-0.480, 1.205)], 0.035)
rear_window = rounded([(-0.485, 0.955), (0.485, 0.955), (0.385, 1.185), (-0.385, 1.185)], 0.045)
side_window = rounded([(0.575, 0.895), (0.085, 1.198), (-0.500, 1.205), (-0.565, 0.895)], 0.022)
quarter = rounded([(-0.675, 0.945), (-0.655, 1.118), (-0.690, 1.110), (-0.825, 0.945)], 0.012)


def door_top(window, low, high, wide, group):
    """The frame round a door's window comes along when the door opens. wide: of the frame, m."""
    x0, y0, x1, y1 = window.bounds
    around = window.buffer(wide, join_style="mitre", mitre_limit=1.5)
    foot = Polygon([(around.bounds[0], y0 - 0.3), (around.bounds[2], y0 - 0.3), (around.bounds[2], y0), (around.bounds[0], y0)])
    return split(cabin, unary_union([around, foot]), "x", low, high, group + "Top", 0.0025)


def pane(poly, axis, low, high, name, group, seal=0.022, of=None):
    """A window: a hole in the frame, a rubber seal round its edge and the glass inside that."""
    cut(of or cabin, prism(poly, axis, low, high))
    ring = common(glass_solid, prism(poly.buffer(0.002), axis, low, high), name + "Seal")
    cut(ring, prism(poly.buffer(-seal), axis, low, high))
    keep(ring, group if of else "Body", "Rubber")
    keep(common(thin, prism(poly.buffer(-seal + 0.004), axis, low, high), name), group, "Glass")


pane(windscreen, "z", 0.10, 1.5, "Windscreen", "Body", 0.030)
pane(rear_window, "z", -2.2, -0.56, "RearWindow", "Body", 0.026)
for side, group in ((1, "DoorRight"), (-1, "DoorLeft")):
    low, high = (0.45, 1.2) if side > 0 else (-1.2, -0.45)
    top = door_top(side_window, low, high, 0.024, group)
    pane(side_window, "x", low, high, "SideGlass", group, 0.018, top)
    keep(top, group, "Paint")
    pane(quarter, "x", low, high, "Quarter", "Body", 0.014)
    # The black corner that carries the mirror.
    sail = rounded([(0.560, 0.902), (0.360, 0.902), (0.400, 0.998)], 0.006)
    keep(common(glass_solid, prism(sail, "x", low, high), "Sail"), group, "Plastic")
    # A bright line where the glass meets the door.
    belt = [(side * (beside(top_edge(z) - 0.012, z) * 0.985 - 0.036), top_edge(z) + 0.006, z) for z in np.linspace(0.62, -0.58, 13)]
    keep(tube("Belt", belt, 0.0075, 6), group, "Rubber")
keep(cabin, "Body", "Paint", "Roof")

# Panels of the hardtop: the seam where it meets the windscreen frame.
seam = common(sticker, prism(rounded([(-0.70, 0.093), (0.70, 0.093), (0.70, 0.100), (-0.70, 0.100)], 0.001), "y", 1.1, 1.4), "Seam")
for v in seam.data.vertices:
    v.co += v.normal * 0.0058
keep(seam, "Body", "Trim")

# Banners across the top of the windscreen: a dark strip with film on it.
sys.path.insert(0, __file__.rsplit("/", 1)[0])
from lettering import whole, words
from livery import blossom

BANNER_LOW, BANNER_HIGH = 1.092, 1.177  # as seen from the front, up to the rubber round the glass
BANNER_Y = 1.1335
RAKE = 1.75  # the glass leans back, so letters are drawn this much too wide for their height


def banner(name, shapes, solid=True):
    with option(name):
        strip = Polygon([(-0.60, BANNER_LOW), (0.60, BANNER_LOW), (0.60, 1.3), (-0.60, 1.3)]).intersection(windscreen.buffer(-0.028))
        if solid:
            keep(common(copy(sticker, "Banner"), prism(strip, "z", 0.10, 1.5), "Banner"), "Body", "Banner")
        layer = copy(sticker, "print")
        for v in layer.data.vertices:
            v.co += v.normal * 0.0012
        inside, letters = strip.buffer(-0.006), []
        for shape_ in shapes:
            for poly in whole(shape_):
                assert inside.contains(poly), f"{name}: something is printed past the edge of the strip"
                # Seen from the front, so x runs the other way.
                letters.append(common(copy(layer, "ink"), prism(flipped(poly), "z", 0.10, 1.5), "Letter"))
        if letters:
            keep(join("Letters", *letters), "Body", "Film")


def printed(text, height=0.052, face="dela", wide=1.0, lean=0.12, x=0.0):
    return [translate(p, x, BANNER_Y) for p in words(text, height, face, RAKE * wide, 0.03, lean)]


def both(shape_, x):
    return [translate(scale(shape_, RAKE, 1, origin=(0, 0)), side * x, BANNER_Y) for side in (-1, 1)]


star = Polygon([(0.0, 0.026), (0.0045, 0.0065), (0.021, 0.0), (0.0045, -0.0065), (0.0, -0.026), (-0.0045, -0.0065), (-0.021, 0.0), (-0.0045, 0.0065)])
bolt = Polygon([(0.004, 0.026), (-0.016, -0.004), (-0.002, -0.004), (-0.006, -0.026), (0.016, 0.006), (0.002, 0.006)])
banner("banner.drift", printed("ドリフト", 0.054) + both(blossom(0.021, 0.2), 0.335))
banner("banner.slip", printed("SLIPSTREAM", 0.044, "marker", 1.05, 0.0))
banner("banner.touge", printed("峠", 0.058, lean=0.0, x=-0.360) + printed("TOUGE", 0.040, wide=0.9) + printed("峠", 0.058, lean=0.0, x=0.360))
banner("banner.night", printed("NIGHT RUN", 0.038, wide=0.95) + both(star, 0.415))
banner("banner.send", printed("FULL SEND", 0.044, "marker", 1.05, 0.0) + both(bolt, 0.390))
banner("banner.checker", [Polygon([(x, y), (x + 0.050, y), (x + 0.050, y + 0.0235), (x, y + 0.0235)]) for row, y in enumerate((1.0990, 1.1225, 1.1460)) for x in -0.45 + 0.050 * (row % 2) + 0.100 * np.arange(9)])
banner("banner.tint", [])

shaping.touching = False

# --- Doors -------------------------------------------------------------------------


def soft(obj, width=0.008, segments=2):
    return apply(obj, "BEVEL", width=width, segments=segments, limit_method="ANGLE")


def moved(obj, matrix):
    obj.data.transform(matrix)
    return obj


for side, door, group in ((1, door_right, "DoorRight"), (-1, door_left, "DoorLeft")):
    keep(door, group, "Paint")
    made = []

    def put(obj, material):
        made.append((obj, material))

    card = rounded([(DOOR_FRONT - 0.02, 0.862), (DOOR_FRONT - 0.03, 0.42), (DOOR_FRONT - 0.08, 0.295), (DOOR_REAR + 0.13, 0.295), (DOOR_REAR + 0.02, 0.44), (DOOR_REAR + 0.02, 0.862)], 0.05)
    put(soft(prism(card, "x", 0.742, 0.778, "Card")), "Interior")
    put(soft(box("Ledge", (0.075, 0.040, 1.22), (0.745, 0.862, 0.045), 0.014, 3), 0.004, 1), "Interior")
    insert = rounded([(0.50, 0.80), (0.42, 0.63), (-0.50, 0.63), (-0.54, 0.80)], 0.035)
    put(soft(prism(insert, "x", 0.728, 0.745, "Insert"), 0.006), "SeatAccent")
    rest = rounded([(0.40, 0.575), (0.34, 0.640), (0.05, 0.622), (-0.46, 0.605), (-0.50, 0.565), (-0.20, 0.545), (0.20, 0.535)], 0.015)
    put(soft(prism(rest, "x", 0.668, 0.745, "Armrest"), 0.012, 3), "Interior")
    put(box("Switches", (0.045, 0.006, 0.15), (0.700, 0.630, 0.20), 0.002, 1), "PlasticGloss")
    put(join("SwitchKeys", *[box("k", (0.014, 0.007, 0.022), (0.700 + dx, 0.634, 0.20 + dz), 0.002, 1, 0.12) for dx in (-0.010, 0.010) for dz in (-0.045, -0.015, 0.015)]), "Interior")
    put(soft(prism(rounded([(0.46, 0.44), (0.42, 0.33), (-0.28, 0.33), (-0.30, 0.42)], 0.02), "x", 0.690, 0.745, "Pocket"), 0.010), "Interior")
    put(lathe("Speaker", [(0.072, 0.742), (0.072, 0.728), (0.064, 0.724), (0.060, 0.730), (0.060, 0.742)], "x", (0, 0.480, 0.53), 28, closed=True), "PlasticGloss")
    put(cylinder("Cone", 0.060, 0.727, 0.740, "x", (0, 0.480, 0.53), 28), "Trim")
    put(box("Cup", (0.012, 0.050, 0.115), (0.736, 0.735, 0.40), 0.008, 2), "Trim")
    put(box("Pull", (0.012, 0.016, 0.085), (0.727, 0.738, 0.405), 0.005, 2), "Chrome")
    put(tube("Stitch", [(0.7435, 0.812, 0.52), (0.7435, 0.812, -0.55)], 0.0018, 5), "Decal")
    out = beside(0.735, -0.44)
    put(box("HandleCup", (0.006, 0.050, 0.155), (out + 0.0005, 0.752, -0.44), 0.0025, 1), "Chrome")
    put(box("HandleHole", (0.005, 0.034, 0.135), (out + 0.0018, 0.752, -0.44), 0.002, 1), "Trim")
    put(box("Handle", (0.016, 0.020, 0.128), (out + 0.007, 0.756, -0.44), 0.006, 2), "Chrome")
    # Mirror: a rounded pod on an arm from the black corner of the window.
    put(cage("Mirror", 5, [0, 0.5, 1], [-1, -0.4, 0.3, 1], lambda a, b, c: (
        0.925 + a * 0.095 * (1 - 0.20 * max(0, c)), 0.966 + (b - 0.5) * 0.106 * (1 - 0.35 * max(0, c)) + 0.006 * a, 0.49 + c * 0.070 - 0.035 * a), 2), "Paint")
    put(box("Arm", (0.150, 0.030, 0.050), (0.775, 0.920, 0.485), 0.012), "Plastic")
    put(box("MirrorGlass", (0.142, 0.074, 0.004), (0.925, 0.966, 0.4185), 0.001, 1), "Chrome")
    for obj, material in made:
        keep(obj if side > 0 else mirror(obj, obj.name), group, material)

# --- Hood, boot, wing and pop-up lamps ------------------------------------------------

# A blower needs a hole, with a rubber edge. What is on top decides which of the two hoods is on the car.
HOLE = rounded([(-0.150, 0.985), (0.150, 0.985), (0.150, 1.560), (0.095, 1.700), (-0.095, 1.700), (-0.150, 1.560)], 0.03)
with option("panel.cut"):
    keep(cut(copy(hood, "HoodCut"), prism(HOLE, "y", 0.5, 1.2)), "Hood", "Paint")
    edge = prism(HOLE.buffer(0.012), "y", 0.5, 1.2, "HoodEdge")
    cut(edge, prism(HOLE, "y", 0.4, 1.3))
    keep(common(moved(copy(hood, "lifted"), Matrix.Translation((0, 0.005, 0))), edge, "HoodEdge"), "Hood", "PlasticGloss")
with option("panel.whole"):
    keep(hood, "Hood", "Paint")
    keep(box("HoodRib", (0.045, 0.02, 1.00), (0, 0.795, 1.36), 0.005, 1, rotate_x=0.135), "Hood", "Trim")
keep(join("HoodFrame", *[box("r", (0.045, 0.02, 1.00), (x, 0.795, 1.36), 0.005, 1, rotate_x=0.135) for x in (-0.34, 0.34)]), "Hood", "Trim")
# Two slim vents in the hood.
with option("hood.vents"):
    for side in (-1, 1):
        for k in range(4):
            z = 1.16 + k * 0.040
            y = top_center(z) + 0.004
            keep(box("Louvre", (0.17, 0.004, 0.022), (side * 0.27, y - 0.002, z), 0.001, 1, rotate_x=0.30), "Hood", "Plastic")
keep(boot, "Boot", "Paint")


def deck(x, z):
    """How high the back of the car is there."""
    return body_tree.ray_cast(Vector((x, 2, z)), Vector((0, -1, 0)))[0].y


with option("spoiler.street"):
    # The feet stand on the flat of the boot lid, well before it rolls over the edge.
    def wing(a, b, c):
        s = abs(a)
        chord = 0.088 * (1 - 0.18 * s ** 6)
        z = -1.925 + c * chord + 0.020 * s ** 4
        camber = 0.026 * max(0, -c) ** 1.4
        return a * 0.640, 1.052 + b * 0.020 * (1 - 0.6 * abs(c)) + camber - 0.010 * s ** 8, z

    keep(cage("Wing", 13, [0, 1], [-1, -0.5, 0, 0.6, 1], wing, 2), "Boot", "PlasticGloss")
    for side in (-1, 1):
        x0 = side * 0.44
        front, rear = deck(x0, -1.845), deck(x0, -1.945)
        leg = rounded([(-1.845, front - 0.010), (-1.945, rear - 0.010), (-1.985, 1.060), (-1.895, 1.060)], 0.008)
        keep(soft(prism(leg, "x", x0 - 0.011, x0 + 0.011, "Leg"), 0.004, 1), "Boot", "PlasticGloss")
        foot = [(x, deck(x, z) + up, z) for up in (-0.004, 0.006) for x, z in ((x0 - 0.030, -1.830), (x0 + 0.030, -1.830), (x0 + 0.030, -1.960), (x0 - 0.030, -1.960))]
        keep(fix_normals(add_mesh("Foot", foot, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)])), "Boot", "PlasticGloss")
    keep(box("StopLamp", (0.24, 0.009, 0.008), (0, 1.0745, -2.012), 0.003, 1), "Boot", "TailLight")

POP_ANGLE = 38
POP_PIVOT = (0.755, 1.715)  # y, z
for side, lid, group in ((1, lid_right, "PopRight"), (-1, lid_left, "PopLeft")):
    keep(lid, group, "Paint")
    # Placed where the lamp faces the road, then folded down with the lid.
    pivot = Matrix.Translation((0, *POP_PIVOT))
    fold = pivot @ Matrix.Rotation(math.radians(POP_ANGLE), 4, "X") @ pivot.inverted()
    # A wedge that fills the space under the raised lid.
    pod = soft(prism(Polygon([(1.725, 0.742), (1.76, 0.690), (1.902, 0.690), (1.902, 0.832)]), "x", 0.466, 0.720, "PodRight"), 0.006)
    cut(pod, box("mouth", (0.226, 0.108, 0.06), (0.593, 0.757, 1.905), 0.010, 2))
    ring = box("BezelRight", (0.222, 0.104, 0.008), (0.593, 0.757, 1.878), 0.012, 3)
    lens = box("LensRight", (0.202, 0.086, 0.016), (0.593, 0.757, 1.884), 0.012, 3)
    ribs = join("RibsRight", *[box("rib", (0.0016, 0.084, 0.003), (0.593 + k * 0.022, 0.757, 1.8925)) for k in range(-4, 5)])
    for obj, material in ((pod, "PlasticGloss"), (ring, "Chrome"), (lens, "Headlight"), (ribs, "Headlight")):
        moved(obj, fold)
        keep(obj if side > 0 else mirror(obj, obj.name.replace("Right", "Left")), group, material)

# --- Trim ---------------------------------------------------------------------------

keep(box("PlateRear", (0.44, 0.115, 0.010), (0, 0.50, plate_z + 0.012), 0.004, 1), "Body", "Plate")
front_z = on_body(0, 0.455, 1)
with option("bumper.front"):
    keep(box("PlateFront", (0.36, 0.080, 0.010), (0, 0.462, front_z + 0.010), 0.004, 1), "Body", "Plate")
for x in (0.50, 0.02):  # wipers: an arm and a blade each, lying on the glass
    pts = [(x, 0.920, 0.865), (x - 0.18, 0.948, 0.845), (x - 0.36, 0.972, 0.800)]
    keep(tube("Arm", pts, 0.0055, 6), "Body", "Plastic")
    keep(tube("Blade", [(x - 0.06, 0.940, 0.862), (x - 0.24, 0.962, 0.832), (x - 0.42, 0.984, 0.770)], 0.0065, 5), "Body", "Rubber")
cowl = prism(rounded([(-0.64, 0.845), (0.64, 0.845), (0.60, 0.925), (-0.60, 0.925)], 0.01), "y", 0.900, 0.908, "Cowl")
keep(cowl, "Body", "Plastic")
liners = []
for z in (FRONT_AXLE, REAR_AXLE):
    for side in (-1, 1):
        ring = [(0.392, 0.75), (0.392, 0.52), (0.05, 0.50), (0.05, 0.52), (0.384, 0.53), (0.384, 0.75)]
        liner = lathe("liner", [(r, d * side) for r, d in ring], "x", (0, WHEEL_Y + 0.005, z), 40, closed=True)
        liners.append(cut(liner, box("c", (3, 1, 2), (0, -0.17, z))))
keep(join("Liners", *liners), "Body", "Trim")

# --- Interior -----------------------------------------------------------------------

keep(join("Tub", *[
    box("floor", (1.44, 0.03, 1.75), (0, 0.235, -0.10)),
    box("firewall", (1.44, 0.62, 0.03), (0, 0.55, 0.80)),
    box("bulkhead", (1.40, 0.62, 0.03), (0, 0.55, -0.80), rotate_x=-0.10),
    box("shelf", (1.30, 0.025, 0.42), (0, 0.868, -0.985), 0.008),
    *[box("sill", (0.10, 0.12, 1.36), (side * 0.72, 0.265, 0.05), 0.02, 2) for side in (-1, 1)],
    *[box("mat", (0.42, 0.012, 0.52), (side * 0.36, 0.255, 0.32), 0.005, 1) for side in (-1, 1)],
]), "Body", "Carpet")


def loft(name, outline, half, sag=0.0, steps=9, bevel=0.010):
    """An outline seen from the side, run across the car, with its middle set back towards the nose."""
    obj = prism(outline, "x", -half, half, name)
    soft(obj, bevel, 3)
    return obj


# The dashboard: a padded top, a face that curves under, and a separate lower half.
top_pad = rounded([(0.86, 0.872), (0.52, 0.880), (0.452, 0.862), (0.442, 0.828), (0.470, 0.800), (0.84, 0.790)], 0.014)
face = rounded([(0.80, 0.805), (0.478, 0.806), (0.468, 0.690), (0.488, 0.665), (0.80, 0.650)], 0.010)
lower = rounded([(0.80, 0.660), (0.500, 0.664), (0.488, 0.630), (0.530, 0.535), (0.600, 0.500), (0.80, 0.500)], 0.016)
keep(loft("DashTop", top_pad, 0.715), "Body", "Interior")
keep(loft("DashFace", face, 0.705, bevel=0.006), "Body", "InteriorMid")
keep(loft("DashLower", lower, 0.705), "Body", "Interior")
keep(tube("DashStitch", [(-0.69, 0.8685, 0.4530), (0.69, 0.8685, 0.4530)], 0.0018, 5), "Body", "Decal")


def vent(x, y, z, w, h, tilt=0.0, fins_across=5):
    """An air vent: a frame, a dark throat, slats and a little thumb wheel."""
    m = Matrix.Translation((x, y, z)) @ Matrix.Rotation(tilt, 4, "X")
    frame = box("frame", (w, h, 0.016), (0, 0, 0), 0.006, 2)
    cut(frame, box("hole", (w - 0.016, h - 0.016, 0.05), (0, 0, 0)))
    keep(moved(frame, m), "Body", "PlasticGloss")
    keep(moved(box("throat", (w - 0.014, h - 0.014, 0.004), (0, 0, 0.007)), m), "Body", "Trim")
    slats = [box("slat", (w - 0.016, 0.0025, 0.012), (0, (k - (fins_across - 1) / 2) * (h - 0.018) / fins_across, 0), 0, rotate_x=0.35) for k in range(fins_across)]
    keep(moved(join("Slats", *slats, box("fin", (0.012, 0.010, 0.010), (0, 0, -0.008), 0.003, 1)), m), "Body", "Plastic")


for side in (-1, 1):
    vent(side * 0.612, 0.748, 0.466, 0.130, 0.082)
# The glovebox, on whichever side has no wheel in front of it.
for side in (-1, 1):
    lid = box("Glovebox", (0.36, 0.105, 0.012), (side * 0.37, 0.600, 0.497), 0.006, 2, rotate_x=-0.38)
    keep(lid, "Body", "InteriorMid")
    keep(box("Latch", (0.075, 0.018, 0.012), (side * 0.37, 0.622, 0.482), 0.005, 2, rotate_x=-0.38), "Body", "PlasticGloss")

# The centre: vents, screen, buttons and knobs on a sloping panel that runs down into the console.
stack = rounded([(0.80, 0.815), (0.440, 0.815), (0.430, 0.800), (0.372, 0.545), (0.330, 0.490), (0.260, 0.468), (-0.520, 0.448), (-0.545, 0.430), (-0.545, 0.240), (0.80, 0.240)], 0.012)
keep(loft("Stack", stack, 0.128, bevel=0.010), "Body", "Interior")
TILT = -math.atan2(0.058, 0.255)


def panel(y, out=0.0):
    """A frame on the sloping panel, at a height."""
    z = 0.430 - (0.800 - y) * 0.058 / 0.255
    return Matrix.Translation((0, y, z - out)) @ Matrix.Rotation(-TILT, 4, "X")


for side in (-1, 1):
    vent(side * 0.060, 0.766, 0.418, 0.108, 0.052, -TILT, 4)
keep(moved(box("Unit", (0.216, 0.108, 0.010), (0, 0, 0), 0.005, 2), panel(0.678, 0.002)), "Body", "PlasticGloss")
keep(moved(box("Screen", (0.150, 0.080, 0.004), (-0.022, 0, -0.005), 0.002, 1), panel(0.678, 0.003)), "Body", "Screen")
# A cat on the screen, for company.
cat_face = unary_union([Point(0, 0).buffer(0.021), Polygon([(-0.020, 0.004), (-0.018, 0.030), (-0.003, 0.018)]), Polygon([(0.020, 0.004), (0.018, 0.030), (0.003, 0.018)])])
for eye in (-0.008, 0.008):
    cat_face = cat_face.difference(LineString([(eye - 0.004, 0.0), (eye, 0.004), (eye + 0.004, 0.0)]).buffer(0.0013))
cat_face = cat_face.difference(LineString([(-0.005, -0.007), (0, -0.0095), (0.005, -0.007)]).buffer(0.0011))


def flat(poly, low, high, name):
    """An outline with holes in it as a thin plate facing the driver."""
    piece = prism(Polygon(poly.exterior), "z", low, high, name)
    for hole in poly.interiors:
        cut(piece, prism(Polygon(hole), "z", low - 1, high + 1))
    return piece


keep(moved(flat(translate(cat_face, -0.022, -0.004), -0.0085, -0.0070, "ScreenCat"), panel(0.678, 0.003)), "Body", "Glow")
stars = [translate(blossom(0.009, k), x - 0.022, y) for k, (x, y) in enumerate(((-0.055, 0.022), (0.052, 0.018), (-0.046, -0.024), (0.056, -0.020)))]
keep(moved(join("ScreenPetals", *[flat(Polygon(s.exterior), -0.0085, -0.0070, "p") for s in stars]), panel(0.678, 0.003)), "Body", "Glow")
keep(moved(join("Buttons", *[box("b", (0.020, 0.011, 0.006), (0.080, -0.036 + k * 0.018, -0.006), 0.002, 1) for k in range(3)]), panel(0.678, 0.002)), "Body", "InteriorMid")
keep(moved(lathe("Volume", [(0.001, -0.022), (0.013, -0.022), (0.014, -0.019), (0.014, -0.004)], "z", (0.080, 0.030, 0), 20), panel(0.678, 0.002)), "Body", "Chrome")
keep(moved(box("Climate", (0.216, 0.056, 0.008), (0, 0, 0), 0.004, 2), panel(0.584, 0.002)), "Body", "PlasticGloss")
for x in (-0.072, 0, 0.072):
    keep(moved(lathe("Ring", [(0.0215, -0.0045), (0.0215, -0.008), (0.0185, -0.008), (0.0185, -0.0045)], "z", (x, 0, 0), 24, closed=True), panel(0.584, 0.002)), "Body", "Glow")
    knob = lathe("Knob", [(0.001, -0.026), (0.0145, -0.026), (0.0165, -0.023), (0.0175, -0.004)], "z", (x, 0, 0), 20)
    keep(moved(join("KnobMark", box("m", (0.0022, 0.012, 0.002), (x, 0.008, -0.0265))), panel(0.584, 0.002)), "Body", "Glow")
    keep(moved(knob, panel(0.584, 0.002)), "Body", "Plastic")

# The console: shifter in its boot, handbrake, cup holders and an armrest.
keep(box("ShiftPlate", (0.150, 0.008, 0.190), (0, 0.472, 0.130), 0.003, 1, rotate_x=0.026), "Body", "PlasticGloss")
folds = [(0.062, 0.0), (0.056, 0.012), (0.058, 0.018), (0.046, 0.032), (0.048, 0.038), (0.034, 0.054), (0.035, 0.060), (0.018, 0.078), (0.010, 0.084)]
keep(lathe("ShiftBoot", folds, "y", (0, 0.474, 0.130), 20), "Body", "InteriorMid")
keep(lathe("ShiftRing", [(0.066, 0), (0.066, 0.006), (0.060, 0.008), (0.060, 0)], "y", (0, 0.473, 0.130), 24, closed=True), "Body", "Chrome")
keep(tube("Lever", [(0, 0.545, 0.130), (0, 0.620, 0.122)], 0.0075, 10), "Body", "Chrome")
keep(lathe("ShiftKnob", [(0.001, 0.070), (0.015, 0.068), (0.0205, 0.058), (0.0205, 0.040), (0.0145, 0.012), (0.012, 0.0)], "y", (0, 0.612, 0.122), 20), "Body", "Chrome")
keep(tube("Handbrake", [(0.055, 0.470, -0.250), (0.055, 0.505, -0.130), (0.055, 0.560, 0.010)], 0.0125, 10), "Body", "InteriorMid")
keep(tube("HandbrakeButton", [(0.055, 0.558, 0.006), (0.055, 0.572, 0.040)], 0.0100, 10), "Body", "Chrome")
keep(lathe("BrakeBoot", [(0.030, 0), (0.026, 0.016), (0.016, 0.030)], "y", (0.055, 0.458, -0.235), 14), "Body", "InteriorMid")
for z in (-0.055, -0.150):
    keep(lathe("CupHolder", [(0.038, 0), (0.038, 0.007), (0.032, 0.007), (0.032, 0)], "y", (-0.050, 0.458, z), 22, closed=True), "Body", "PlasticGloss")
    keep(cylinder("CupFloor", 0.032, 0, 0.003, "y", (-0.050, 0.457, z), 22), "Body", "Trim")
keep(box("ArmRest", (0.165, 0.065, 0.240), (0, 0.488, -0.410), 0.022, 3), "Body", "Interior")
keep(tube("ArmStitch", [(-0.060, 0.5215, -0.300), (-0.060, 0.5215, -0.520)], 0.0018, 5), "Body", "Decal")
keep(tube("ArmStitch", [(0.060, 0.5215, -0.300), (0.060, 0.5215, -0.520)], 0.0018, 5), "Body", "Decal")

# Light strips under the dash.
for side in (-1, 1):
    keep(box("Strip", (0.34, 0.006, 0.010), (side * 0.36, 0.506, 0.600), 0.002, 1), "Body", "Glow")

# Three extra dials in pods on top of the dash.


def letters_mesh(text, size, name="Text"):
    """Flat text, centred, that reads correctly for someone who looks along +z."""
    data = bpy.data.curves.new(name, "FONT")
    data.body, data.size, data.align_x, data.align_y = text, size, "CENTER", "CENTER"
    data.resolution_u = 2
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    # Its face must point at the driver, along -z.
    verts = [(v.co.x, v.co.y, 0) for v in mesh.vertices]
    faces = []
    for p in mesh.polygons:
        ids = list(p.vertices)
        faces.append(ids if p.normal.z < 0 else ids[::-1])
    return add_mesh(name, verts, faces)


def dial(x, y, z, radius, tilt, group, count, longs, labels=None, sweep=270, red=0, turn=0.0):
    """A round instrument facing the driver: rim, face, marks and numbers."""
    m = Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Y") @ Matrix.Rotation(tilt, 4, "X")
    keep(moved(lathe("Rim", [(radius * 1.10, 0.004), (radius * 1.10, -0.007), (radius * 1.02, -0.009), (radius, -0.004), (radius, 0.004)], "z", (0, 0, 0), 36, closed=True), m), group, "Chrome")
    keep(moved(cylinder("Face", radius, 0, 0.003, "z", (0, 0, 0), 36), m), group, "Gauge")
    marks, hot = [], []
    for k in range(count + 1):
        a = math.radians(-sweep / 2 + sweep * k / count)
        long = k % longs == 0
        r0, r1 = radius * (0.78 if long else 0.86), radius * 0.95
        w = radius * (0.030 if long else 0.016)
        mark = add_mesh("mark", [(s * w, r, -0.0008) for r in (r0, r1) for s in (-1, 1)], [(0, 1, 3, 2)])
        if mark.data.polygons[0].normal.z > 0:
            mark.data.flip_normals()
        moved(mark, Matrix.Rotation(-a, 4, "Z"))
        (hot if count - k < red else marks).append(mark)
    for k, label in enumerate(labels or []):
        a = math.radians(-sweep / 2 + sweep * k / (len(labels) - 1))
        marks.append(moved(letters_mesh(label, radius * 0.24), Matrix.Translation((math.sin(a) * radius * 0.60, math.cos(a) * radius * 0.60, -0.0008))))
    keep(moved(join("Marks", *marks), m), group, "GaugeMark")
    if hot:
        keep(moved(join("Red", *hot), m), group, "Glow")
    keep(moved(lathe("Cap", [(radius * 0.13, -0.001), (radius * 0.12, -0.006), (0.0005, -0.006)], "z", (0, 0, 0), 16), m), group, "Plastic")
    return m


def needle(radius, name="Needle"):
    obj = add_mesh(name, [(-radius * 0.035, -radius * 0.18, -0.0045), (radius * 0.035, -radius * 0.18, -0.0045), (radius * 0.012, radius * 0.86, -0.0045), (-radius * 0.012, radius * 0.86, -0.0045)], [(0, 1, 2, 3)])
    if obj.data.polygons[0].normal.z > 0:
        obj.data.flip_normals()
    return obj


for k, x in enumerate((-0.100, 0, 0.100)):
    pod = lathe("Pod", [(0.0005, 0.050), (0.026, 0.044), (0.034, 0.020), (0.0345, -0.004), (0.031, -0.006), (0.0305, 0.006)], "z", (x, 0.918, 0.545), 24)
    keep(pod, "Body", "Plastic")
    keep(box("Foot", (0.030, 0.030, 0.040), (x, 0.888, 0.560), 0.006, 1), "Body", "Plastic")
    m = dial(x, 0.918, 0.545, 0.0275, 0.0, "Body", 12, 3)
    keep(moved(needle(0.0275), m @ Matrix.Rotation((0.9, -0.5, 0.2)[k], 4, "Z")), "Body", "Glow")

# Seats: one-piece racing buckets with bolsters, a contrasting middle and harnesses.


def seat(x):
    def cushion(a, b, c):
        s = abs(a)
        rise = 0.075 * s ** 3.5 * (0.55 + 0.45 * min(1, 0.6 - c * 0.6))
        return x + a * 0.255, 0.265 + b * (0.115 + rise) + 0.030 * c * b, -0.265 + c * 0.265

    def back(a, b, c):
        s = abs(a)
        half = float(np.interp(b, [0, 0.18, 0.45, 0.66, 0.80, 0.90, 1.0], [0.225, 0.250, 0.262, 0.268, 0.190, 0.148, 0.120]))
        bolster = float(np.interp(b, [0, 0.2, 0.5, 0.68, 0.85, 1.0], [0.080, 0.105, 0.085, 0.070, 0.045, 0.020]))
        lean = 0.150 * b ** 1.15
        front = 0.050 + bolster * s ** 3
        return x + a * half, 0.300 + b * 0.795, -0.490 - lean + (front if c > 0 else -0.030 + 0.035 * s ** 2) * 1.0

    def middle(a, b, c):
        # Lies on the front of the backrest.
        t = 0.12 + b * 0.55
        lean = 0.150 * t ** 1.15
        return x + a * 0.125, 0.300 + t * 0.795, -0.490 - lean + 0.046 + c * 0.011 + 0.006 * (1 - abs(a))

    def pad(a, b, c):
        return x + a * 0.140, 0.372 + b * 0.022 + 0.028 * c, -0.255 + c * 0.215

    keep(cage("Cushion", 9, [0, 0.5, 1], [-1, -0.5, 0.3, 0.8, 1], cushion, 1), "Body", "Seat")
    keep(cage("Back", 9, [0, 0.12, 0.3, 0.5, 0.68, 0.78, 0.88, 1], [-1, 1], back, 2), "Body", "Seat")
    keep(cage("Middle", 5, [0, 0.33, 0.66, 1], [-1, 1], middle, 1), "Body", "SeatAccent")
    keep(cage("Pad", 5, [0, 1], [-1, 0, 1], pad, 1), "Body", "SeatAccent")

    def front_of(t):
        return -0.490 - 0.150 * t ** 1.15 + 0.062

    for side in (-1, 1):
        # Slots for the belts, the belts themselves, and the lap belt.
        keep(box("Slot", (0.075, 0.030, 0.030), (x + side * 0.072, 0.300 + 0.76 * 0.795, front_of(0.76) - 0.010), 0.010, 2, rotate_x=0.18), "Body", "Trim")
        verts, faces = [], []
        path = [(0.76, 0.072), (0.70, 0.078), (0.55, 0.082), (0.40, 0.074), (0.26, 0.050), (0.16, 0.020)]
        for t, off in path:
            y, z = 0.300 + t * 0.795, front_of(t) + 0.010
            verts += [(x + side * off - 0.021, y, z), (x + side * off + 0.021, y, z)]
        faces = [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(len(path) - 1)]
        with option("harness.race"):
            keep(apply(fix_normals(add_mesh("Belt", verts, faces)), "SOLIDIFY", thickness=0.004, offset=0), "Body", "Decal")
    with option("harness.race"):
        keep(cylinder("Buckle", 0.024, 0, 0.014, "z", (x, 0.300 + 0.13 * 0.795, front_of(0.13) + 0.004), 18, 0.003), "Body", "Chrome")
    # Rails and a plain base.
    keep(box("Base", (0.40, 0.05, 0.42), (x, 0.262, -0.28), 0.01, 1), "Body", "Plastic")


seat(0.36)
seat(-0.36)

# A half cage behind the seats.
with option("cage.half"):
    # Close behind the seats and under the roof lining: the rear window starts right after them.
    half_hoop = [(0.590, 0.25, -0.640), (0.590, 0.80, -0.645), (0.572, 0.93, -0.640), (0.538, 1.030, -0.622), (0.480, 1.092, -0.606), (0.390, 1.122, -0.598), (0.30, 1.132, -0.595)]
    hoop = [(-x, y, z) for x, y, z in half_hoop] + half_hoop[::-1]
    cage_parts = [tube("hoop", hoop, 0.018, 12), tube("bar", [(-0.588, 0.78, -0.645), (0.588, 0.78, -0.645)], 0.015, 10)]
    for side in (-1, 1):  # the stays run down below the glass to the shelf
        cage_parts.append(tube("stay", [(side * 0.500, 1.060, -0.615), (side * 0.470, 0.875, -0.880)], 0.014, 10))
        cage_parts.append(cylinder("foot", 0.032, 0.880, 0.888, "y", (side * 0.470, 0, -0.876), 16))
    cage_parts.append(tube("cross", [(-0.505, 1.050, -0.625), (0.575, 0.790, -0.645)], 0.013, 10))
    keep(join("Cage", *cage_parts), "Body", "Accent")

# The plush cat on the rear shelf, and its little friend under the mirror.


def cat(center, size, group="Body"):
    x, y, z = center

    def ball(a, b, c):
        v = Vector((a, b * 2 - 1, c))
        v = v / max(abs(v.x), abs(v.y), abs(v.z), 1e-6) * 1.0 if v.length < 1e-6 else v.normalized()
        return x + v.x * size * 1.12, y + v.y * size * 0.86, z + v.z * size * 0.82

    keep(cage("Cat", 5, [0, 0.25, 0.5, 0.75, 1], [-1, -0.5, 0, 0.5, 1], ball, 1), group, "Plush")
    for side in (-1, 1):
        ear = Polygon([(side * 0.80, 0.42), (side * 0.72, 1.18), (side * 0.20, 0.80)])
        outline = scale(ear, size, size, origin=(0, 0))
        keep(soft(moved(prism(Polygon(outline.exterior), "z", -0.14 * size, 0.14 * size, "Ear"), Matrix.Translation(center)), 0.06 * size, 1), group, "Plush")
        # The face looks forward, to whoever is driving behind... and through the rear window, backwards too.
        for way in (-1, 1):
            at = Vector((side * 0.36 * size, 0.10 * size, way * 0.76 * size))
            keep(cage("Eye", 3, [0, 0.5, 1], [-1, 0, 1], lambda a, b, c, at=at: (x + at.x + a * 0.075 * size, y + at.y + (b - 0.5) * 0.17 * size, z + at.z + c * 0.03 * size), 1), group, "Trim")
            at2 = Vector((side * 0.62 * size, -0.12 * size, way * 0.655 * size))
            keep(cage("Cheek", 3, [0, 0.5, 1], [-1, 0, 1], lambda a, b, c, at=at2: (x + at.x + a * 0.13 * size, y + at.y + (b - 0.5) * 0.15 * size, z + at.z + c * 0.04 * size), 1), group, "Decal")


with option("plush.cat"):
    cat((0.27, 0.940, -0.840), 0.066)
keep(box("MirrorInside", (0.235, 0.062, 0.022), (0, 1.142, 0.262), 0.010, 3, rotate_x=0.12), "Body", "Plastic")
keep(box("MirrorFace", (0.218, 0.048, 0.003), (0, 1.1405, 0.2500), 0.001, 1, rotate_x=0.12), "Body", "Chrome")
keep(tube("MirrorStalk", [(0, 1.150, 0.275), (0, 1.190, 0.285)], 0.007, 8), "Body", "Plastic")
with option("plush.cat"):
    keep(tube("String", [(0, 1.112, 0.262), (0, 1.075, 0.262)], 0.0012, 4), "Body", "Decal")
    cat((0, 1.056, 0.262), 0.020)
for side in (-1, 1):
    keep(box("Visor", (0.36, 0.012, 0.110), (side * 0.255, 1.224, 0.050), 0.005, 2, rotate_x=0.06), "Body", "InteriorMid")

# --- What belongs to the driver ----------------------------------------------------------
# Modelled on the centre line and moved to whichever side the host picks.


def hood_shape(a, b, c):
    s = abs(a)
    arch = 0.060 * (1 - s ** 2.6)
    return a * 0.205, 0.918 + b * (0.018 + arch), 0.545 + c * 0.095 - 0.020 * s ** 2 * (c < 0)


binnacle = cage("Binnacle", 9, [0, 1], [-1, -0.8, 0.2, 1], hood_shape, 2)
cut(binnacle, box("mouth", (0.385, 0.30, 0.16), (0, 0.805, 0.440)))
keep(binnacle, "Driver", "Interior")
CLUSTER_TILT = 0.20
back_plate = rounded([(-0.192, 0.752), (0.192, 0.752), (0.188, 0.922), (0.110, 0.965), (-0.110, 0.965), (-0.188, 0.922)], 0.018)
plate = moved(prism(translate(back_plate, 0, -0.835), "z", 0.004, 0.012, "ClusterPlate"), Matrix.Translation((0, 0.835, 0.500)) @ Matrix.Rotation(CLUSTER_TILT, 4, "X"))
keep(plate, "Driver", "Gauge")
rpm = dial(-0.066, 0.888, 0.500, 0.0540, CLUSTER_TILT, "Driver", 32, 4, [str(k) for k in range(9)], 250, 5)
kmh = dial(0.066, 0.888, 0.500, 0.0540, CLUSTER_TILT, "Driver", 28, 4, [str(k * 40) for k in range(8)], 250)
for x, turn in ((-0.156, 0.8), (0.156, -0.3)):
    m = dial(x, 0.870, 0.499, 0.0260, CLUSTER_TILT, "Driver", 8, 4, None, 180)
    keep(moved(needle(0.0260), m @ Matrix.Rotation(turn, 4, "Z")), "Driver", "Glow")
for name in ("NeedleRpm", "NeedleSpeed"):
    keep(needle(0.0540, name), name, "Glow")
# Pedals: drilled plates on stalks, and a rest for the left foot.
for x, w, h, y in ((0.110, 0.052, 0.120, 0.345), (0.005, 0.075, 0.070, 0.385), (-0.100, 0.075, 0.070, 0.385)):
    m = Matrix.Translation((x, y, 0.650)) @ Matrix.Rotation(0.50, 4, "X")
    plate = box("Pedal", (w, h, 0.008), (0, 0, 0), 0.003, 1)
    keep(moved(plate, m), "Driver", "Chrome")
    dots = [cylinder("dot", 0.0065, -0.008, -0.003, "z", (dx, dy, 0), 8) for dx in np.arange(-w / 2 + 0.014, w / 2 - 0.006, 0.0185) for dy in np.arange(-h / 2 + 0.014, h / 2 - 0.006, 0.0185)]
    keep(moved(join("Dots", *dots), m), "Driver", "Rubber")
    keep(tube("Stalk", [(x, y + 0.02, 0.665), (x, y + 0.16, 0.720)], 0.008, 6), "Driver", "Plastic")
keep(box("FootRest", (0.075, 0.150, 0.010), (-0.205, 0.340, 0.690), 0.004, 1, rotate_x=0.55), "Driver", "Chrome")
# The steering column with its stalks.
column = tube("Column", [(0, 0.697, 0.330), (0, 0.660, 0.500)], 0.040, 16)
keep(column, "Driver", "Interior")
for side in (-1, 1):
    keep(tube("Stalk", [(side * 0.035, 0.697, 0.365), (side * 0.135, 0.720, 0.350)], 0.0065, 8), "Driver", "Plastic")
    keep(tube("StalkEnd", [(side * 0.105, 0.713, 0.3545), (side * 0.145, 0.7225, 0.3485)], 0.0095, 8), "Driver", "InteriorMid")

# The wheel: a thick rim, three drilled spokes that reach back to a deep hub. It faces the driver along -z.
RIM = 0.172
rim_profile = [(RIM + 0.0155 * math.cos(t), 0.0165 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 14, endpoint=False)]
ring = lathe("r", rim_profile, "z", (0, 0, 0), 48, closed=True)
keep(ring, "SteeringWheel", "InteriorMid")
band = lathe("band", [(RIM + 0.0172 * math.cos(t), 0.0182 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 14, endpoint=False)], "z", (0, 0, 0), 96, closed=True)
band = common(band, box("slice", (0.024, 0.08, 0.08), (0, RIM, 0)), "TopMark")
keep(band, "SteeringWheel", "Decal")
stitches = lathe("stitch", [(RIM - 0.0148 + 0.0016 * math.cos(t), 0.0045 + 0.0016 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 5, endpoint=False)], "z", (0, 0, 0), 48, closed=True)
keep(stitches, "SteeringWheel", "Decal")
for angle in (0, 118, -118):
    shape_ = rounded([(-0.024, -0.030), (0.024, -0.030), (0.019, -0.163), (-0.019, -0.163)], 0.004)
    spoke = prism(shape_, "z", -0.002, 0.002, "Spoke")
    cut(spoke, *[cylinder("hole", r, -0.01, 0.01, "z", (0, y, 0), 18) for r, y in ((0.0115, -0.078), (0.0095, -0.108), (0.0075, -0.133))])
    for v in spoke.data.vertices:  # reach back to the hub
        v.co.z += 0.038 * (1 - min(1, max(0, (-v.co.y - 0.045) / 0.112)))
    keep(moved(spoke, Matrix.Rotation(math.radians(angle), 4, "Z")), "SteeringWheel", "PlasticGloss")
keep(lathe("Hub", [(0.0005, 0.022), (0.028, 0.022), (0.031, 0.026), (0.031, 0.032), (0.046, 0.034), (0.048, 0.040), (0.040, 0.075), (0.0005, 0.075)], "z", (0, 0, 0), 28), "SteeringWheel", "Plastic")
keep(lathe("Horn", [(0.0005, 0.0185), (0.024, 0.0195), (0.026, 0.024)], "z", (0, 0, 0), 24), "SteeringWheel", "PlasticGloss")
keep(flat(Polygon(blossom(0.017, 0.2).exterior), 0.0165, 0.0195, "HornBlossom"), "SteeringWheel", "Decal")

# --- Engine bay and boot ----------------------------------------------------------------

towers = [cylinder("t", 0.10, 0, 0.10, "y", (x, 0.63, FRONT_AXLE), 24, 0.012) for x in (-0.56, 0.56)]
keep(join("BayTrim", box("tray", (0.56, 0.03, 1.20), (0, 0.25, 1.40)), *towers, box("battery", (0.17, 0.17, 0.24), (0.50, 0.60, 0.98), 0.01, 1)), "Body", "Trim")
keep(tube("Brace", [(-0.56, 0.738, FRONT_AXLE - 0.02), (-0.40, 0.752, FRONT_AXLE - 0.06), (0.40, 0.752, FRONT_AXLE - 0.06), (0.56, 0.738, FRONT_AXLE - 0.02)], 0.014, 10), "Body", "Accent")
keep(box("Engine", (0.34, 0.30, 0.62), (0, 0.46, 1.28), 0.02), "Body", "Metal")
keep(join("Pulleys", *[cylinder("p", r, 0, 0.03, "z", (x, y, 1.59), 24, 0.004) for r, x, y in ((0.085, 0, 0.40), (0.05, 0.14, 0.52), (0.055, -0.10, 0.55))]), "Body", "Plastic")
keep(join("BootTub", box("bf", (1.06, 0.03, 0.66), (0, 0.46, -1.66)), box("bs", (0.03, 0.36, 0.66), (0.53, 0.61, -1.66)),
          box("bt", (0.03, 0.36, 0.66), (-0.53, 0.61, -1.66)), box("bb", (1.06, 0.36, 0.03), (0, 0.63, -1.32)), box("br", (1.06, 0.18, 0.03), (0, 0.54, -1.96))), "Body", "Carpet")


# --- Parts to fit: bars, wings, scoop, flares, nitrous -----------------------------------------


def bar(name, points, radius=0.021):
    return tube(name, points, radius, 12)


def bow(half, low, high, z, lean=0.0, corner=0.07):
    """A loop as seen from the front, open below."""
    return [(-half * 0.86, low - 0.02, z), (-half, low + corner, z), (-half, high - corner, z + lean), (-half + corner * 0.3, high - corner * 0.3, z + lean), (-half + corner, high, z + lean),
            (half - corner, high, z + lean), (half - corner * 0.3, high - corner * 0.3, z + lean), (half, high - corner, z + lean), (half, low + corner, z), (half * 0.86, low - 0.02, z)]


def mounts(half, y, far, near):
    return [bar("mount", [(side * half, y, near), (side * half, y, far)], 0.019) for side in (-1, 1)]


# What the cover hides. It shows with any push bar on.
with option("bumper.none"):
    def rows_(count, w, y0, y1, z, thick, deep):
        step = (y1 - y0) / count
        return [box("fin", (w, thick, deep), (0, y0 + step * (k + 0.5), z)) for k in range(count)]

    # The beam that takes the knock, on two rails, with a folded lip along its edges.
    beam = Polygon([(x, 2.135 - 0.10 * abs(x / 0.62) ** 2.4) for x in np.linspace(-0.62, 0.62, 25)] + [(x, 2.075 - 0.10 * abs(x / 0.62) ** 2.4) for x in np.linspace(0.62, -0.62, 25)])
    steel = [soft(prism(beam, "y", 0.468, 0.552, "Beam"), 0.006, 2)]
    steel += [prism(beam.buffer(0.008), "y", y, y + 0.006, "BeamLip") for y in (0.468, 0.546)]
    for side in (-1, 1):
        steel += [box("Rail", (0.075, 0.105, 0.42), (side * 0.365, 0.495, 1.86), 0.006, 1), box("Flange", (0.130, 0.150, 0.010), (side * 0.365, 0.495, 2.052), 0.003, 1)]
    keep(join("Structure", *steel), "Body", "Metal")
    keep(join("FlangeBolts", *[cylinder("b", 0.009, 2.056, 2.070, "z", (side * 0.365 + dx, 0.495 + dy, 0), 6) for side in (-1, 1) for dx in (-0.050, 0.050) for dy in (-0.058, 0.058)]), "Body", "Chrome")
    # The frame that holds the coolers.
    support = [box("Post", (0.045, 0.40, 0.05), (side * 0.455, 0.385, 1.985), 0.006, 1) for side in (-1, 1)]
    support += [box("Low", (1.02, 0.045, 0.07), (0, 0.205, 1.985), 0.008, 1), box("High", (1.16, 0.040, 0.06), (0, 0.585, 1.975), 0.008, 1)]
    for side in (-1, 1):  # splash shields on the way to the wheels
        shield = Polygon([(side * 0.480, 0.215), (side * 0.640, 0.265), (side * 0.700, 0.40), (side * 0.700, 0.575), (side * 0.480, 0.575)])
        support.append(prism(shield if shield.exterior.is_ccw else Polygon(list(shield.exterior.coords)[::-1]), "z", 1.915, 1.925, "Shield"))
    keep(join("Support", *support), "Body", "Plastic")
    # The radiator behind, the intercooler in front of it: fins, end tanks and pipes.
    keep(join("RadiatorFins", *rows_(30, 0.70, 0.27, 0.60, 2.010, 0.0035, 0.012), *[box("tank", (0.050, 0.36, 0.06), (side * 0.375, 0.435, 1.995), 0.012, 2) for side in (-1, 1)]), "Body", "PlasticGloss")
    core = rows_(9, 0.56, 0.245, 0.455, 2.085, 0.0125, 0.062)
    core.append(box("web", (0.555, 0.200, 0.030), (0, 0.350, 2.080)))
    ends = [soft(prism(rounded([(side * 0.280, 0.238), (side * 0.345, 0.262), (side * 0.352, 0.438), (side * 0.280, 0.462)], 0.018), "z", 2.050, 2.120, "End"), 0.010, 2) for side in (-1, 1)]
    keep(join("Intercooler", *core, *ends), "Body", "Chrome")
    zigzag = []
    for k in range(8):
        y = 0.245 + 0.210 / 9 * (k + 1)
        pts = [(x, y + (0.0045 if n % 2 else -0.0045)) for n, x in enumerate(np.linspace(-0.275, 0.275, 25))]
        zigzag.append(prism(LineString(pts).buffer(0.0012, cap_style=2, join_style=2), "z", 2.098, 2.112, "Fin"))
    keep(join("Fins", *zigzag), "Body", "Metal")
    keep(join("Pipes", *[tube("Pipe", [(side * 0.335, 0.300, 2.085), (side * 0.430, 0.292, 2.080), (side * 0.500, 0.330, 2.030), (side * 0.520, 0.420, 1.900), (side * 0.500, 0.480, 1.780)], 0.030, 14) for side in (-1, 1)]), "Body", "Metal")
    keep(join("Hoses", *[lathe("Clamp", [(0.034, -0.012), (0.036, -0.012), (0.036, 0.012), (0.034, 0.012)], "x", (side * 0.392, 0.296, 2.084), 16, closed=True) for side in (-1, 1)],
              lathe("HornDisc", [(0.0005, 0.030), (0.030, 0.028), (0.044, 0.016), (0.046, 0.0), (0.030, -0.010), (0.0005, -0.012)], "z", (0.300, 0.405, 2.150), 18),
              tube("Loom", [(-0.60, 0.565, 2.03), (-0.44, 0.560, 2.055), (-0.20, 0.572, 2.045), (0.10, 0.563, 2.05), (0.42, 0.570, 2.045), (0.60, 0.560, 2.03)], 0.009, 8)), "Body", "Rubber")
    # The turn signals hang on brackets now.
    for side, word in ((-1, "Left"), (1, "Right")):
        keep(box("SignalBack", (0.150, 0.060, 0.030), (side * 0.605, 0.512, 2.045), 0.010, 2), "Body", "Plastic")
        keep(box("Signal", (0.136, 0.046, 0.014), (side * 0.605, 0.512, 2.064), 0.006, 2), "Body", "Indicator" + word)
    # Somewhere to hook the rope.
    hook = LineString([(0, 0), (0.0, 0.055), (0.030, 0.085), (0.0, 0.115), (-0.030, 0.085), (0.0, 0.055)]).buffer(0.0085)
    keep(moved(flat(max(getattr(hook, "geoms", [hook]), key=lambda g: g.area), -0.005, 0.005, "Hook"), Matrix.Translation((-0.235, 0.250, 2.075)) @ Matrix.Rotation(math.radians(90), 4, "X")), "Body", "Accent")


FRONT = max(on_body(0, y, 1) for y in (0.25, 0.35, 0.45, 0.55)) + 0.075
REAR = min(on_body(0, y, -1) for y in (0.35, 0.45, 0.55)) - 0.075
with option("bar.v"):
    # One long straight tube past both corners, two plates, and a V that meets in the middle below.
    y0, z0 = 0.462, 2.262
    pipes_ = [tube("Main", [(-0.885, y0, z0), (0.885, y0, z0)], 0.031, 18), tube("Post", [(0, y0, z0), (0, 0.178, z0 + 0.004)], 0.022, 14)]
    for side in (-1, 1):
        pipes_ += [tube("Vee", [(side * 0.520, y0 - 0.012, z0), (side * 0.012, 0.196, z0 + 0.004)], 0.021, 14),
                   box("Mount", (0.105, 0.150, 0.010), (side * 0.365, 0.495, 2.150), 0.003, 1),
                   *[soft(prism(Polygon([(2.150, 0.555), (2.150, 0.435), (z0, 0.440), (z0, 0.486)]), "x", side * 0.365 + dx - 0.004, side * 0.365 + dx + 0.004, "Gusset"), 0.001, 1) for dx in (-0.036, 0.036)]]
    keep(join("VBar", *pipes_), "Body", "Accent")
    keep(join("Caps", *[cylinder("Cap", 0.033, *sorted((side * 0.880, side * 0.902)), "x", (0, y0, z0), 18, 0.004) for side in (-1, 1)]), "Body", "Rubber")
    keep(join("MountBolts", *[cylinder("b", 0.009, 2.154, 2.168, "z", (side * 0.365 + dx, 0.495 + dy, 0), 6) for side in (-1, 1) for dx in (-0.030, 0.030) for dy in (-0.056, 0.056) if dy > 0 or True]), "Body", "Chrome")
with option("bar.hoop"):
    keep(join("HoopBar", bar("loop", bow(0.36, 0.25, 0.60, FRONT, -0.015)), bar("low", [(-0.33, 0.265, FRONT), (0.33, 0.265, FRONT)]), *mounts(0.25, 0.265, FRONT, 2.02),
              *[bar("post", [(x, 0.265, FRONT), (x, 0.60, FRONT - 0.015)], 0.014) for x in (-0.13, 0.13)]), "Body", "Accent")
with option("bar.bash"):
    keep(join("BashBar", *[bar("rail", [(-0.66, y, FRONT - 0.17), (-0.56, y, FRONT - 0.045), (-0.45, y, FRONT), (0.45, y, FRONT), (0.56, y, FRONT - 0.045), (0.66, y, FRONT - 0.17)], 0.024) for y in (0.275, 0.455)],
              *[bar("post", [(x, 0.275, FRONT - (0.028 if abs(x) > 0.5 else 0)), (x, 0.455, FRONT - (0.028 if abs(x) > 0.5 else 0))], 0.017) for x in (-0.52, -0.22, 0.22, 0.52)],
              *mounts(0.30, 0.275, FRONT, 2.02)), "Body", "Accent")
with option("bar.lamps"):
    keep(join("LampBar", bar("loop", bow(0.44, 0.25, 0.56, FRONT, -0.01)), bar("low", [(-0.41, 0.265, FRONT), (0.41, 0.265, FRONT)]), bar("mid", [(-0.44, 0.40, FRONT), (0.44, 0.40, FRONT)], 0.015), *mounts(0.28, 0.265, FRONT, 2.02)), "Body", "Accent")
    for x in (-0.235, 0.235):
        keep(lathe("Spot", [(0.0005, -0.055), (0.050, -0.045), (0.082, -0.010), (0.086, 0.020), (0.080, 0.024), (0.078, 0.016)], "z", (x, 0.475, FRONT + 0.055), 28), "Body", "PlasticGloss")
        keep(cylinder("SpotLens", 0.077, 0.012, 0.020, "z", (x, 0.475, FRONT + 0.055), 28, 0.004), "Body", "Headlight")
with option("rearbar.hoop"):
    keep(join("RearHoop", bar("loop", bow(0.42, 0.33, 0.62, REAR, 0.01)), bar("low", [(-0.39, 0.345, REAR), (0.39, 0.345, REAR)]), *mounts(0.30, 0.345, REAR, REAR + 0.28)), "Body", "Accent")

with option("diffuser.stock"):
    keep(prism(rounded([(-0.475, 0.212), (0.475, 0.212), (0.430, 0.335), (-0.430, 0.335)], 0.02), "z", on_body(0, 0.30, -1) + 0.030, on_body(0, 0.30, -1) + 0.060, "Valance"), "Body", "Plastic")
with option("splitter.lip"):
    edge = [(x, on_body(x, 0.22, 1)) for x in np.linspace(-0.70, 0.70, 29)]
    outer = Polygon([(x * 1.01, z + 0.022) for x, z in edge] + [(0.76, 1.85), (-0.76, 1.85)]).buffer(0)
    keep(apply(prism(outer, "y", 0.150, 0.200, "ChinLip"), "BEVEL", width=0.008, segments=2, limit_method="ANGLE"), "Body", "PlasticGloss")

with option("spoiler.duck"):
    def ducktail(a, b, c):
        t, s_ = (c + 1) / 2, abs(a)
        z = -1.86 - 0.215 * t + 0.050 * s_ ** 3
        base = min(top_center(z), 0.925) - 0.012 * s_ ** 4 - 0.030 * s_ ** 8
        return a * 0.640, base - 0.010 + b * (0.012 + 0.085 * t ** 1.7) * (1 - 0.35 * s_ ** 6), z
    keep(cage("Ducktail", 13, [0, 1], [-1, -0.3, 0.3, 0.8, 1], ducktail, 2), "Boot", "Paint")
with option("spoiler.gt"):
    def plank(a, b, c):
        z = -2.05 + c * 0.125
        return a * 0.800, 1.235 + b * 0.024 * (1 - 0.6 * abs(c)) + 0.045 * max(0, -c) ** 1.5 - 0.012 * (1 - c * c), z
    keep(cage("Plank", 9, [0, 1], [-1, -0.5, 0, 0.6, 1], plank, 2), "Boot", "PlasticGloss")
    for side in (-1, 1):
        plate_ = rounded([(-1.895, 1.300), (-2.215, 1.325), (-2.215, 1.170), (-1.930, 1.150)], 0.014)
        lo, hi = sorted((side * 0.798, side * 0.806))
        keep(prism(plate_, "x", lo, hi, "EndPlate"), "Boot", "Accent")
        # Swan necks: they rise in front of the wing and hold it from above.
        neck = Polygon([(-1.820, 0.905), (-1.960, 0.900), (-1.935, 1.150), (-1.950, 1.255), (-2.030, 1.285), (-2.080, 1.262), (-2.080, 1.238), (-2.010, 1.262), (-1.985, 1.300), (-1.900, 1.285), (-1.862, 1.200), (-1.850, 1.050)]).buffer(0)
        keep(soft(prism(max(getattr(neck, "geoms", [neck]), key=lambda g: g.area), "x", side * 0.34 - 0.006, side * 0.34 + 0.006, "Neck"), 0.002, 1), "Boot", "PlasticGloss")
        keep(box("NeckFoot", (0.050, 0.008, 0.150), (side * 0.34, 0.908, -1.890), 0.003, 1), "Boot", "PlasticGloss")

with option("hood.scoop"):
    def scoop(a, b, c):
        t, s_ = (c + 1) / 2, abs(a)
        z = 1.02 + 0.44 * t
        return a * (0.150 + 0.045 * t), top_center(z) - 0.008 + b * (0.012 + 0.072 * t ** 0.8) * (1 - 0.25 * s_ ** 4), z
    keep(cage("Scoop", 9, [0, 0.5, 1], [-1, -0.4, 0.2, 0.7, 1], scoop, 2), "Hood", "Paint")
    keep(box("ScoopMouth", (0.300, 0.040, 0.010), (0, top_center(1.46) + 0.034, 1.459), 0.012, 3), "Hood", "Trim")

# --- The engine: what can be bolted to it ------------------------------------------------------
# The head breathes in on the left and out on the right. Under the flat hood there is room up to y 0.74.

CYLINDERS = (1.08, 1.21, 1.34, 1.47)


def swept(name, points, radii, steps=14):
    """A tube that changes its thickness on the way."""
    points = [Vector(p) for p in points]
    verts, faces, side = [], [], None
    for i, p in enumerate(points):
        d = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        side = (side - d * side.dot(d)).normalized() if side else d.cross(Vector((0.02, 1, 0.01)) if abs(d.y) < 0.9 else Vector((1, 0, 0.01))).normalized()
        up = side.cross(d)
        verts += [p + (side * math.cos(2 * math.pi * k / steps) + up * math.sin(2 * math.pi * k / steps)) * radii[i] for k in range(steps)]
    for i in range(len(points) - 1):
        for k in range(steps):
            t = (k + 1) % steps
            faces.append((i * steps + k, i * steps + t, (i + 1) * steps + t, (i + 1) * steps + k))
    faces += [tuple(range(steps)), tuple(range((len(points) - 1) * steps, len(points) * steps))]
    return fix_normals(add_mesh(name, verts, faces))


def bent(name, points, radius, steps=14, each=6):
    """A pipe through these points, with round bends."""
    p = [Vector(q) for q in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    line = []
    for i in range(1, len(p) - 2):
        for k in range(each):
            t = k / each
            line.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t * t + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    line.append(p[-2])
    return swept(name, line, [radius] * len(line), steps)


def clamps(at, radius):
    """Steel bands round a pipe. at: (point, direction)."""
    rings = []
    for point, way in at:
        ring = cylinder("clamp", radius + 0.003, -0.006, 0.006, "z", (0, 0, 0), 18)
        ring.data.transform(Matrix.Translation(point) @ Vector((0, 0, 1)).rotation_difference(Vector(way)).to_matrix().to_4x4())
        rings.append(ring)
    return rings


def cone_filter(center, wide, narrow, length):
    """Pleated cotton between two caps, pointing forward."""
    x, y, z = center
    steps, verts, faces = 72, [], []
    for t in (0.0, 1.0):
        for k in range(steps):
            r = (wide + (narrow - wide) * t) * (1.0 if k % 2 else 0.90)
            verts.append((x + r * math.cos(2 * math.pi * k / steps), y + r * math.sin(2 * math.pi * k / steps), z + length * t))
    faces = [(k, (k + 1) % steps, steps + (k + 1) % steps, steps + k) for k in range(steps)] + [tuple(range(steps)), tuple(range(steps, 2 * steps))]
    keep(fix_normals(add_mesh("Cotton", verts, faces)), "Body", "Accent")
    keep(join("FilterCaps", cylinder("a", wide + 0.004, -0.014, 0.004, "z", center, 28, 0.003), cylinder("b", narrow + 0.004, length - 0.004, length + 0.010, "z", center, 28, 0.003)), "Body", "Chrome")


def snail(name, center, ring, thick, low, high, turn, way):
    """A volute around the z axis that grows from low to high and leaves straight on. turn: where the outlet is."""
    x, y, z = center
    points, radii = [], []
    for k in range(27):
        t = k / 26
        a = turn - way * (1 - t) * 1.9 * math.pi
        points.append((x + math.cos(a) * ring, y + math.sin(a) * ring, z))
        radii.append(thick * (low + (high - low) * t))
    out = Vector((-math.sin(turn), math.cos(turn), 0)) * way
    end = Vector(points[-1])
    for d in (0.02, 0.05):
        points.append(tuple(end + out * d * ring / 0.05))
        radii.append(thick * high)
    return swept(name, points, radii, 14), points[-1], out


def turbo(center, size, isOpen):
    """Hot side at the back, cold side in front, both round one shaft. Returns where the air comes out."""
    x, y, z = center
    s_ = size
    cold, out, _ = snail("Cold", (x, y, z + 0.050 * s_), 0.052 * s_, 0.030 * s_, 0.55, 1.0, math.radians(90), 1)
    face = z + 0.050 * s_
    mouth = 0.052 if isOpen else 0.036
    bell = lathe("Bell", [(0.050 * s_, face - 0.026 * s_), (0.050 * s_, face + 0.016 * s_), (0.036 * s_, face + 0.030 * s_), (0.036 * s_, face + 0.060 * s_), (mouth * s_, face + 0.078 * s_), (mouth * s_ - 0.004, face + 0.080 * s_), (0.031 * s_, face + 0.060 * s_), (0.031 * s_, face + 0.020 * s_), (0.001, face + 0.018 * s_)], "z", (x, y, 0), 30)
    blades = []
    for k in range(9):
        blade = box("blade", (0.003, 0.028 * s_, 0.026 * s_), (0, 0.016 * s_, 0), rotate_x=0.0)
        blade.data.transform(Matrix.Translation((x, y, face + 0.034 * s_)) @ Matrix.Rotation(2 * math.pi * k / 9, 4, "Z") @ Matrix.Rotation(0.6, 4, "Y"))
        blades.append(blade)
    keep(join("ColdSide", cold, bell, *blades, cylinder("nut", 0.007 * s_, face + 0.02 * s_, face + 0.056 * s_, "z", (x, y, 0), 6)), "Body", "Chrome")
    middle = cylinder("middle", 0.030 * s_, z - 0.030 * s_, z + 0.030 * s_, "z", (x, y, 0), 20)
    plates = [cylinder("plate", 0.054 * s_, z + d * s_ - 0.004, z + d * s_ + 0.004, "z", (x, y, 0), 28) for d in (-0.024, 0.022)]
    bolts_ = [cylinder("b", 0.005, z + 0.024 * s_, z + 0.034 * s_, "z", (x + 0.047 * s_ * math.cos(a), y + 0.047 * s_ * math.sin(a), 0), 6) for a in np.linspace(0, 2 * math.pi, 8, endpoint=False)]
    keep(join("Shaft", middle, *plates, *bolts_, tube("oil", [(x, y + 0.028 * s_, z), (x + 0.01, y + 0.060 * s_, z - 0.01), (x - 0.06, y + 0.070 * s_, z - 0.06), (0.15, 0.60, z - 0.10)], 0.006, 8)), "Body", "PlasticGloss")
    hot, _, _ = snail("Hot", (x, y, z - 0.055 * s_), 0.046 * s_, 0.032 * s_, 0.55, 1.0, math.radians(-90), -1)
    core = cylinder("core", 0.046 * s_, z - 0.080 * s_, z - 0.028 * s_, "z", (x, y, 0), 24)
    feed = bent("feed", [(0.245, 0.50, 1.44), (0.27, 0.485, z - 0.09 * s_), (x - 0.045 * s_, y - 0.050 * s_, z - 0.055 * s_)], 0.024 * s_)
    down = bent("down", [(x, y, z - 0.075 * s_), (x + 0.015, y - 0.01, z - 0.125 * s_), (x + 0.045, y - 0.07, z - 0.150 * s_), (x + 0.05, 0.28, z - 0.16 * s_)], 0.030 * s_)
    keep(join("HotSide", hot, core, feed, down), "Body", "Burnt")
    return out


def charge_pipe(start, radius):
    """Across the front of the engine to the plenum, with a valve that lets go when the throttle shuts."""
    x, y, z = start
    line = [(x + 0.01, y, z), (x - 0.06, 0.700, z), (0.06, 0.706, 1.675), (-0.14, 0.704, 1.660), (-0.285, 0.700, 1.620), (-0.330, 0.672, 1.535), (-0.330, 0.590, 1.475)]
    keep(bent("ChargePipe", line, radius), "Body", "Chrome")
    keep(join("Couplers", *clamps([((x - 0.045, 0.6985, z), (1, 0, 0)), ((-0.02, 0.7065, 1.668), (1, 0, 0.06)), ((-0.20, 0.704, 1.648), (1, 0, 0.2))], radius)), "Body", "PlasticGloss")
    keep(join("Valve", cylinder("v", 0.022, 1.675, 1.735, "z", (-0.09, 0.700, 0), 20, 0.004), cylinder("v", 0.028, 1.715, 1.728, "z", (-0.09, 0.700, 0), 20, 0.003)), "Body", "Accent")
    keep(tube("ValveHose", [(-0.09, 0.700, 1.735), (-0.09, 0.698, 1.760), (-0.12, 0.690, 1.765), (-0.20, 0.660, 1.70), (-0.30, 0.61, 1.57)], 0.005, 8), "Body", "Rubber")


with option("turbo.street"):
    spot = (0.325, 0.600, 1.640)
    out = turbo(spot, 1.0, False)
    charge_pipe(out, 0.026)
    cone_filter((spot[0], spot[1], 1.775), 0.054, 0.040, 0.105)
with option("turbo.big"):
    spot = (0.318, 0.592, 1.660)
    out = turbo(spot, 1.42, True)
    charge_pipe(out, 0.030)
    # The gate that dumps what the turbine does not need, straight out.
    keep(join("Gate", cylinder("g", 0.030, 0.565, 0.600, "y", (0.405, 0, 1.36), 22, 0.004), cylinder("g", 0.022, 0.600, 0.640, "y", (0.405, 0, 1.36), 22, 0.006)), "Body", "Accent")
    keep(join("Screamer", bent("s", [(0.300, 0.500, 1.36), (0.350, 0.510, 1.36), (0.405, 0.565, 1.36)], 0.017), bent("s", [(0.420, 0.580, 1.345), (0.440, 0.595, 1.27), (0.430, 0.640, 1.215), (0.415, 0.700, 1.200)], 0.019)), "Body", "Burnt")

with option("blower.roots"):
    case = Polygon([(-0.070, 0.745), (0.070, 0.745), (0.104, 0.775), (0.108, 0.815), (0.085, 0.852), (-0.085, 0.852), (-0.108, 0.815), (-0.104, 0.775)])
    body = [soft(prism(case, "z", 1.030, 1.375, "Case"), 0.006, 2), box("foot", (0.19, 0.070, 0.36), (0, 0.712, 1.20), 0.010, 2)]
    body += [prism(case.buffer(0.006), "z", z, z + 0.007, "rib") for z in np.linspace(1.055, 1.345, 9)]
    keep(join("Blower", *body), "Body", "Chrome")
    keep(join("BlowerEnds", *[soft(prism(case.buffer(0.012), "z", low, low + 0.022, "End"), 0.004, 1) for low in (1.012, 1.374)], cylinder("snout", 0.030, 1.39, 1.640, "z", (0, 0.806, 0), 24)), "Body", "Metal")
    wheel_ = [cylinder("top", 0.046, 1.632, 1.672, "z", (0, 0.806, 0), 32, 0.004), cylinder("hub", 0.020, 1.672, 1.680, "z", (0, 0.806, 0), 6), cylinder("low", 0.080, 1.632, 1.672, "z", (0, 0.40, 0), 36, 0.004), cylinder("idler", 0.028, 1.632, 1.672, "z", (0.085, 0.60, 0), 24, 0.004)]
    keep(join("BlowerPulleys", *wheel_), "Body", "Accent")
    from shapely.geometry import Point
    around = Point(0, 0.806).buffer(0.050).union(Point(0, 0.40).buffer(0.084)).convex_hull
    belt = prism(around, "z", 1.636, 1.668, "Belt")
    cut(belt, prism(around.buffer(-0.005), "z", 1.6, 1.7))
    keep(belt, "Body", "Rubber")

    def hat(a, b, c):  # wide mouth ahead, closed behind
        t = (c + 1) / 2
        z = 1.070 + 0.290 * t + 0.030 * b
        return a * (0.105 + 0.020 * t), 0.888 + b * (0.060 + 0.056 * t ** 0.7) * (1 - 0.12 * abs(a) ** 4), z

    keep(join("Hat", cage("Hat", 9, [0, 0.5, 1], [-1, -0.4, 0.3, 0.9, 1], hat, 2), box("neck", (0.185, 0.040, 0.270), (0, 0.868, 1.20), 0.008, 2)), "Body", "Accent")
    mouths = [(-0.072, 0.0), (0.0, 0.0), (0.072, 0.0)]
    lean = Matrix.Translation((0, 0.9445, 1.3755)) @ Matrix.Rotation(0.27, 4, "X")
    keep(join("Throats", *[moved(lathe("t", [(0.0335, -0.012), (0.0335, 0.006), (0.0290, 0.006), (0.0290, -0.012)], "z", (x, 0, 0), 26, closed=True), lean) for x, _ in mouths],
              *[moved(cylinder("rod", 0.0025, -0.029, 0.029, "x", (x, 0, 0.002), 8), lean) for x, _ in mouths]), "Body", "Chrome")
    keep(join("Flaps", *[moved(cylinder("f", 0.0300, -0.002, 0.001, "z", (x, 0, 0), 26), lean) for x, _ in mouths]), "Body", "Trim")


def runners():
    pipes = [bent("i", [(-0.10, 0.62, z), (-0.20, 0.645, z), (-0.28, 0.625, z), (-0.32, 0.56, z)], 0.026, 12, 4) for z in CYLINDERS]
    keep(join("Plenum", *pipes, box("plenum", (0.11, 0.11, 0.52), (-0.33, 0.55, 1.28), 0.035, 3)), "Body", "Metal")


with option("intake.stock"):
    runners()
    keep(join("Airbox", cylinder("airbox", 0.085, -0.10, 0.10, "z", (-0.40, 0.56, 1.72), 24, 0.012), bent("snorkel", [(-0.40, 0.56, 1.64), (-0.375, 0.555, 1.58), (-0.335, 0.55, 1.52)], 0.036)), "Body", "Plastic")
with option("intake.cone"):
    runners()
    keep(bent("ColdPipe", [(-0.335, 0.55, 1.52), (-0.350, 0.552, 1.58), (-0.395, 0.560, 1.64), (-0.405, 0.565, 1.71)], 0.036), "Body", "Chrome")
    keep(join("ColdClamp", *clamps([((-0.340, 0.550, 1.548), (-0.2, 0, 1)), ((-0.405, 0.564, 1.690), (0, 0, 1))], 0.037)), "Body", "PlasticGloss")
    cone_filter((-0.405, 0.565, 1.715), 0.074, 0.050, 0.150)
with option("intake.trumpets"):
    lean = [Matrix.Translation((-0.205, 0.664, z)) @ Matrix.Rotation(math.radians(-62), 4, "Z") for z in CYLINDERS]
    horn_ = [(0.026, -0.120), (0.026, 0.010), (0.029, 0.045), (0.039, 0.068), (0.050, 0.076), (0.051, 0.079), (0.046, 0.079), (0.034, 0.068), (0.024, 0.045), (0.022, 0.010), (0.022, -0.02), (0.001, -0.02)]
    turned = Matrix.Rotation(math.radians(124), 4, "Z")
    keep(join("Trumpets", *[moved(lathe("t", horn_, "y", (0, 0, 0), 30), m @ turned) for m in lean]), "Body", "Chrome")
    keep(join("Throttles", *[moved(box("b", (0.066, 0.050, 0.066), (0, -0.030, 0), 0.006, 2), m @ turned) for m in lean], cylinder("rail", 0.010, 1.03, 1.52, "z", (-0.150, 0.690, 0), 14)), "Body", "Accent")


def headers(material):
    """Four equal pipes that swing into one."""
    pipes = [box("flange", (0.012, 0.075, 0.47), (0.176, 0.530, 1.275), 0.004, 1)]
    for k, z in enumerate(CYLINDERS):
        spread = (k - 1.5) * 0.030
        pipes.append(bent("h", [(0.172, 0.535, z), (0.225, 0.562, z), (0.285 - 0.008 * (k % 2), 0.520, z + (1.27 - z) * 0.18), (0.300, 0.420, 1.27 + (z - 1.27) * 0.42), (0.290 + spread * 0.3, 0.310, 1.27 + spread)], 0.0195, 12, 5))
    pipes.append(cylinder("collector", 0.045, 0.265, 0.330, "y", (0.290, 0, 1.27), 20, 0.008))
    keep(join("Headers", *pipes), "Body", material)


def manifold():
    stubs = [bent("m", [(0.165, 0.530, z), (0.205, 0.525, z), (0.232, 0.495, z)], 0.024, 12, 3) for z in CYLINDERS]
    keep(join("Manifold", *stubs, cylinder("log", 0.030, 1.05, 1.50, "z", (0.236, 0.488, 0), 18, 0.008), bent("m", [(0.236, 0.488, 1.10), (0.260, 0.42, 1.08), (0.262, 0.28, 1.05)], 0.028)), "Body", "Metal")


def tip(x, y, radius, longer, lean, material, soot):
    """An open end behind the car. longer: how far it sticks out."""
    m = Matrix.Translation((x, y, -2.10)) @ Matrix.Rotation(-lean, 4, "X")
    outside = -0.075 - longer
    keep(moved(lathe("Tip", [(radius - 0.003, outside), (radius, outside + 0.010), (radius, 0.12), (radius - 0.006, 0.12), (radius - 0.006, outside + 0.004)], "z", (0, 0, 0), 32, closed=True), m), "Body", material)
    keep(moved(cylinder("Soot", radius - 0.005, outside + 0.06, outside + 0.064, "z", (0, 0, 0), 28), m), "Body", soot)
    return m, outside


with option("exhaust.stock"):
    manifold()
with option("exhaust.cannon"):  # one pipe a cat could sleep in
    headers("Chrome")
    m, end = tip(0.290, 0.240, 0.078, 0.075, 0.10, "Chrome", "Trim")
    keep(moved(cylinder("Silencer", 0.092, end + 0.055, 0.14, "z", (0, 0, 0), 36, 0.010), m), "Body", "Metal")
with option("exhaust.titan"):
    headers("Burnt")
    for x in (0.215, 0.350):
        m, end = tip(x, 0.240, 0.056, 0.080, 0.16, "Chrome", "Trim")
        keep(moved(lathe("Burn", [(0.0530, end - 0.002), (0.0575, end), (0.0575, end + 0.055), (0.0565, end + 0.055), (0.0510, end + 0.004)], "z", (0, 0, 0), 32, closed=True), m), "Body", "Burnt")

with option("cooling.stock"):
    keep(box("Radiator", (0.72, 0.34, 0.05), (0, 0.44, 1.98), 0.008, 1), "Body", "Trim")
    keep(tube("Hose", [(0.10, 0.61, 1.58), (0.18, 0.645, 1.70), (0.22, 0.60, 1.86), (0.22, 0.56, 1.96)], 0.022, 10), "Body", "Plastic")
with option("cooling.race"):
    keep(join("Core", box("core", (0.62, 0.32, 0.050), (0, 0.440, 1.985), 0.004, 1), *[box("tank", (0.055, 0.350, 0.070), (side * 0.335, 0.440, 1.980), 0.012, 2) for side in (-1, 1)], cylinder("neck", 0.024, 0.605, 0.640, "y", (0.225, 0, 1.970), 20), box("top", (0.62, 0.014, 0.060), (0, 0.603, 1.982), 0.003, 1)), "Body", "Chrome")
    shrouds, blades = [], []
    for x in (-0.150, 0.150):
        shrouds.append(lathe("ring", [(0.142, 1.955), (0.142, 1.925), (0.134, 1.925), (0.134, 1.955)], "z", (x, 0.440, 0), 36, closed=True))
        shrouds += [cylinder("motor", 0.038, 1.905, 1.945, "z", (x, 0.440, 0), 24, 0.006)]
        for k in range(4):
            arm = box("arm", (0.012, 0.115, 0.008), (0, 0.080, 0))
            arm.data.transform(Matrix.Translation((x, 0.440, 1.929)) @ Matrix.Rotation(math.pi / 4 + k * math.pi / 2, 4, "Z"))
            shrouds.append(arm)
        for k in range(7):
            blade = box("blade", (0.045, 0.092, 0.003), (0, 0.083, 0))
            blade.data.transform(Matrix.Translation((x, 0.440, 1.944)) @ Matrix.Rotation(2 * math.pi * k / 7, 4, "Z") @ Matrix.Rotation(0.45, 4, "Y"))
            blades.append(blade)
    keep(join("Fans", *shrouds), "Body", "PlasticGloss")
    keep(join("FanBlades", *blades), "Body", "Plastic")
    keep(bent("Silicone", [(0.10, 0.60, 1.58), (0.150, 0.640, 1.66), (0.205, 0.655, 1.80), (0.222, 0.655, 1.92), (0.225, 0.630, 1.968)], 0.022), "Body", "Accent")
    keep(join("HoseClamps", *clamps([((0.128, 0.625, 1.625), (0.6, 0.4, 1)), ((0.215, 0.657, 1.86), (0.1, 0, 1))], 0.023), cylinder("cap", 0.028, 0.638, 0.650, "y", (0.225, 0, 1.970), 20, 0.003)), "Body", "Chrome")


def lid(material, *more):
    keep(join("CamCover", box("cover", (0.22, 0.070, 0.60), (0.02, 0.640, 1.28), 0.025, 3), *more), "Body", material)


with option("tune.stock"):
    lid("Accent", *[box("rib", (0.012, 0.012, 0.50), (0.02 + x, 0.676, 1.28), 0.003, 1) for x in (-0.05, 0, 0.05)])
with option("tune.street"):  # a coil on every plug and a computer that has been told to stop being careful
    lid("PlasticGloss", box("rail", (0.030, 0.010, 0.52), (-0.050, 0.678, 1.28), 0.003, 1), box("rail", (0.030, 0.010, 0.52), (0.090, 0.678, 1.28), 0.003, 1))
    keep(join("Coils", *[box("coil", (0.052, 0.030, 0.062), (0.020, 0.682, z), 0.008, 2) for z in CYLINDERS]), "Body", "Accent")
    keep(join("Leads", *[bent("lead", [(0.040, 0.690, z), (0.085, 0.712, z - 0.02), (0.135, 0.690, z - 0.05), (0.150, 0.640, z - 0.09), (0.160, 0.640, 0.985 + 0.012 * k)], 0.0055, 8, 5) for k, z in enumerate(CYLINDERS)]), "Body", "Decal")
    keep(join("Computer", box("ecu", (0.200, 0.120, 0.032), (0.160, 0.640, 0.945), 0.006, 2), *[box("fin", (0.004, 0.110, 0.008), (0.078 + 0.018 * k, 0.640, 0.964)) for k in range(10)]), "Body", "Metal")
with option("tune.race"):  # built from the block up, with the cam drive in the open
    lid("Chrome", *[box("fin", (0.190, 0.007, 0.008), (0.02, 0.677, z)) for z in np.linspace(1.03, 1.53, 21)], *[cylinder("bolt", 0.008, 0.660, 0.690, "y", (0.02 + dx, 0, z), 6) for dx in (-0.098, 0.098) for z in (1.02, 1.16, 1.28, 1.40, 1.54)])
    gears, teeth = [], 24
    for x in (-0.052, 0.036):
        rim = Polygon([(x + (0.0405 if k % 2 else 0.0365) * math.cos(math.pi * k / teeth), 0.628 + (0.0405 if k % 2 else 0.0365) * math.sin(math.pi * k / teeth)) for k in range(teeth * 2)])
        wheel_ = prism(rim, "z", 1.592, 1.612, "gear")
        cut(wheel_, *[cylinder("hole", 0.0085, 1.58, 1.63, "z", (x + 0.022 * math.cos(a), 0.628 + 0.022 * math.sin(a), 0), 12) for a in np.linspace(0, 2 * math.pi, 5, endpoint=False)])
        gears.append(wheel_)
    keep(join("CamGears", *gears), "Body", "Accent")
    keep(join("CatchCan", cylinder("can", 0.040, 0.560, 0.690, "y", (-0.455, 0, 1.200), 28, 0.006), cylinder("cap", 0.043, 0.690, 0.704, "y", (-0.455, 0, 1.200), 28, 0.003), box("bracket", (0.05, 0.060, 0.012), (-0.480, 0.610, 1.155), 0.003, 1)), "Body", "Chrome")
    keep(join("OilLines", bent("l", [(-0.080, 0.655, 1.06), (-0.180, 0.700, 1.03), (-0.340, 0.720, 1.08), (-0.440, 0.735, 1.16), (-0.450, 0.700, 1.195)], 0.009, 10), bent("l", [(-0.080, 0.655, 1.03), (-0.190, 0.690, 0.99), (-0.360, 0.710, 1.03), (-0.465, 0.740, 1.15), (-0.468, 0.700, 1.200)], 0.009, 10)), "Body", "Rubber")

with option("fenders.flares"):
    for z in (FRONT_AXLE, REAR_AXLE):
        for side in (-1, 1):
            rows, steps = [(WELL - 0.012, 0.004), (WELL - 0.014, 0.052), (WELL + 0.006, 0.056), (WELL + 0.040, 0.030), (WELL + 0.062, 0.006), (WELL + 0.064, -0.006)], 40
            verts, faces, bolts_ = [], [], []
            for k in range(steps + 1):
                t = math.radians(-18 + 216 * k / steps)
                c, s_ = math.cos(t), math.sin(t)
                fade_ = min(1, k / 5, (steps - k) / 5) ** 0.5
                for r_, out in rows:
                    probe = max(r_, WELL + 0.007)
                    y1, z1 = WHEEL_Y + 0.005 + probe * s_, z + probe * c
                    verts.append((side * (beside(max(y1, 0.21), z1) + (out * (0.35 + 0.65 * fade_) if out > 0.01 else out)), WHEEL_Y + 0.005 + r_ * s_, z + r_ * c))
                if k in range(4, 38, 5):
                    y1, z1 = WHEEL_Y + 0.005 + (WELL + 0.036) * s_, z + (WELL + 0.036) * c
                    x1 = beside(max(y1, 0.21), z1) + 0.022 * (0.35 + 0.65 * fade_)
                    bolts_.append(cylinder("bolt", 0.0085, *sorted((side * x1, side * (x1 + 0.016))), "x", (0, y1, z1), 8))
            n = len(rows)
            for k in range(steps):
                for i in range(n - 1):
                    faces.append((k * n + i, k * n + i + 1, (k + 1) * n + i + 1, (k + 1) * n + i))
            flare = add_mesh("Flare", verts, faces)
            if sum(p.normal.x * side for p in flare.data.polygons) < 0:
                flare.data.flip_normals()
            keep(flare, "Body", "PlasticGloss")
            keep(join("FlareBolts", *bolts_), "Body", "Chrome")


def bottle(z):
    m = Matrix.Translation((0, 0.575, z))
    body_ = lathe("Bottle", [(0.0005, -0.270), (0.050, -0.268), (0.078, -0.250), (0.083, -0.225), (0.083, 0.165), (0.074, 0.200), (0.045, 0.228), (0.024, 0.236), (0.022, 0.262), (0.0005, 0.264)], "x", (0, 0, 0), 28)
    keep(moved(body_, m), "Body", "Bottle")
    keep(moved(join("Valve", cylinder("v", 0.017, 0.262, 0.300, "x", (0, 0, 0), 12), box("knob", (0.012, 0.050, 0.014), (0.306, 0, 0), 0.004, 1), cylinder("nut", 0.011, 0.010, 0.050, "y", (0.280, 0, 0), 8)), m), "Body", "Chrome")
    for x in (-0.150, 0.080):
        keep(moved(lathe("Strap", [(0.0845, x - 0.014), (0.088, x - 0.014), (0.088, x + 0.014), (0.0845, x + 0.014)], "x", (0, 0, 0), 28, closed=True), m), "Body", "Metal")
        keep(moved(box("Bracket", (0.030, 0.030, 0.190), (x, -0.085, 0), 0.004, 1), m), "Body", "Metal")
    keep(moved(box("Label", (0.160, 0.003, 0.070), (-0.030, 0.0835, 0), 0.001, 1), m), "Body", "Plate")
    keep(tube("Line", [(0.280, 0.625, z), (0.360, 0.640, z), (0.440, 0.600, z + 0.05), (0.480, 0.540, z + 0.14)], 0.007, 6), "Body", "Chrome")


with option("nitro.single"):
    bottle(-1.62)
with option("nitro.twin"):
    bottle(-1.53)
    bottle(-1.76)


# --- Wheel -------------------------------------------------------------------------------
# Built once with its outer face towards +x; the game turns it round for the left side.

R, W = WHEEL_RADIUS, TIRE_WIDTH / 2
tread = []
for groove in (-0.045, 0, 0.045):
    tread += [(R, groove - 0.008), (R - 0.007, groove - 0.006), (R - 0.007, groove + 0.006), (R, groove + 0.008)]
tire = lathe("Tire", [(0.246, -W + 0.010), (0.272, -W), (0.312, -W - 0.004), (0.336, -W + 0.012), (0.346, -W + 0.024), (R, -W + 0.036), *tread,
                      (R, W - 0.036), (0.346, W - 0.024), (0.336, W - 0.012), (0.312, W + 0.004), (0.272, W), (0.246, W - 0.010)], "x", (0, 0, 0), 48, closed=True)
keep(tire, "Wheel", "Rubber")
def lip_and_barrel(deep, lip_material):
    face = W - deep
    keep(lathe("Lip", [(0.258, W + 0.001), (0.258, W - 0.008), (0.250, W - 0.014), (0.226, W - 0.024), (0.218, min(W - 0.034, W - 0.024)), (0.216, face), (0.204, face - 0.004),
                       (0.204, face - 0.012), (0.210, face - 0.016), (0.212, W - 0.030), (0.222, W - 0.018), (0.248, W - 0.006), (0.252, W + 0.001)], "x", (0, 0, 0), 48, closed=True), "Wheel", lip_material)
    return face, lathe("Barrel", [(0.210, face - 0.008), (0.210, -W + 0.02), (0.250, -W + 0.004), (0.243, -W + 0.002), (0.203, -W + 0.018), (0.203, face - 0.008)], "x", (0, 0, 0), 40, closed=True)


def center(face, cap=True):
    nuts = [cylinder("n", 0.0085, face - 0.024, face - 0.004, "x", (0, 0.043 * math.cos(a), 0.043 * math.sin(a)), 6) for a in np.linspace(0, 2 * math.pi, 5, endpoint=False) + 0.4]
    keep(join("Nuts", *nuts), "Wheel", "Chrome")
    if cap:
        keep(cylinder("Cap", 0.021, face - 0.008, face - 0.003, "x", (0, 0, 0), 20, 0.002), "Wheel", "Accent")
    return lathe("h", [(0.001, face - 0.006), (0.024, face - 0.008), (0.028, face - 0.014), (0.056, face - 0.017), (0.062, face - 0.026), (0.062, face - 0.055), (0.001, face - 0.055)], "x", (0, 0, 0), 28)


def spokes(count, outline, face, dish, groove=None, thick=0.028):
    pieces = []
    for k in range(count):
        spoke = soft(prism(outline, "x", face - thick + 0.004, face + 0.004, "s"), 0.005, 1 if count > 6 else 2)
        if groove:
            cut(spoke, box("groove", groove, (face + 0.004, 0.122, 0), 0.0))
        for v in spoke.data.vertices:  # a gentle curve in towards the hub
            v.co.x -= dish * (1 - min(1, math.hypot(v.co.y, v.co.z) / 0.205)) ** 1.6
        pieces.append(moved(spoke, Matrix.Rotation(2 * math.pi * k / count, 4, "X")))
    return pieces


def ledge(face):
    return lathe("ledge", [(0.206, face + 0.002), (0.190, face - 0.004), (0.190, face - 0.016), (0.206, face - 0.016)], "x", (0, 0, 0), 40, closed=True)


with option("wheels.stock"):  # what the car left the factory with: five plain spokes
    face, barrel = lip_and_barrel(0.034, "Rim")
    star = Polygon([(-0.034, 0.040), (0.034, 0.040), (0.036, 0.120), (0.058, 0.206), (-0.058, 0.206), (-0.036, 0.120)]).buffer(-0.004).buffer(0.004)
    keep(join("Rim", barrel, *spokes(5, star, face, 0.012), center(face), ledge(face)), "Wheel", "Rim")
with option("wheels.steel"):  # a pressed steel wheel with round holes
    face, barrel = lip_and_barrel(0.052, "Rim")
    plate_ = lathe("plate", [(0.030, face - 0.012), (0.066, face - 0.012), (0.086, face + 0.010), (0.128, face + 0.012), (0.166, face - 0.004), (0.207, face - 0.002), (0.207, face - 0.008), (0.166, face - 0.010), (0.128, face + 0.006),
                             (0.086, face + 0.004), (0.066, face - 0.018), (0.030, face - 0.018)], "x", (0, 0, 0), 48, closed=True)
    cut(plate_, *[cylinder("hole", 0.0165, face - 0.05, face + 0.05, "x", (0, 0.150 * math.cos(a), 0.150 * math.sin(a)), 14) for a in np.linspace(0, 2 * math.pi, 10, endpoint=False)])
    keep(join("Rim", barrel, plate_), "Wheel", "Rim")
    center(face, False)
    keep(lathe("Dust", [(0.001, face + 0.012), (0.024, face + 0.010), (0.030, face - 0.012)], "x", (0, 0, 0), 20), "Wheel", "Chrome")
with option("wheels.drift"):  # deep dish with six forged spokes
    face, barrel = lip_and_barrel(0.074, "Chrome")
    outline = Polygon([(-0.026, 0.040), (0.026, 0.040), (0.024, 0.100), (0.034, 0.178), (0.052, 0.207), (-0.052, 0.207), (-0.034, 0.178), (-0.024, 0.100)]).buffer(-0.004).buffer(0.004)
    keep(join("Rim", barrel, *spokes(6, outline, face, 0.022, (0.012, 0.085, 0.018)), center(face), ledge(face)), "Wheel", "Rim")
    keep(join("Bolts", *[cylinder("b", 0.0045, face, face + 0.006, "x", (0, 0.1995 * math.cos(a), 0.1995 * math.sin(a)), 6) for a in np.linspace(0, 2 * math.pi, 24, endpoint=False) + 0.13]), "Wheel", "Chrome")
with option("wheels.mesh"):  # crossed thin spokes, as on touring cars of the eighties
    face, barrel = lip_and_barrel(0.056, "Chrome")
    pieces = []
    for lean in (-1, 1):
        thin = Polygon([(-0.0060, 0.050), (0.0060, 0.050), (0.0060 + lean * 0.052, 0.206), (-0.0060 + lean * 0.052, 0.206)])
        pieces += spokes(12, thin, face - 0.003 * (lean > 0), 0.018, None, 0.014)
    keep(join("Rim", barrel, *pieces, center(face), ledge(face)), "Wheel", "Rim")
def around(name, shape_, count, face, thick, dish=0.0, material="Rim", turn=0.0):
    """The same flat piece again and again round the hub, set back towards the middle."""
    out = []
    for k in range(count):
        piece = soft(prism(shape_, "x", face - thick, face + 0.004, name), 0.004, 1)
        for v in piece.data.vertices:
            v.co.x -= dish * (1 - min(1, math.hypot(v.co.y, v.co.z) / 0.205)) ** 1.4
        out.append(moved(piece, Matrix.Rotation(turn + 2 * math.pi * k / count, 4, "X")))
    return out


with option("wheels.split"):  # five pairs
    face, barrel = lip_and_barrel(0.052, "Rim")
    pair = Polygon([(-0.027, 0.045), (0.027, 0.045), (0.037, 0.120), (0.052, 0.207), (0.029, 0.207), (0.0145, 0.112), (-0.0145, 0.112), (-0.029, 0.207), (-0.052, 0.207), (-0.037, 0.120)]).buffer(-0.002).buffer(0.002)
    keep(join("Rim", barrel, *around("s", pair, 5, face, 0.024, 0.022), center(face), ledge(face)), "Wheel", "Rim")
with option("wheels.tri"):  # three fat ones, straight out of the nineties
    face, barrel = lip_and_barrel(0.030, "Rim")
    fat = Polygon([(-0.056, 0.030), (0.056, 0.030), (0.052, 0.095), (0.066, 0.150), (0.104, 0.180), (0.060, 0.2005), (0.0, 0.208), (-0.060, 0.2005), (-0.104, 0.180), (-0.066, 0.150), (-0.052, 0.095)]).buffer(-0.006).buffer(0.006)
    keep(join("Rim", barrel, *around("s", fat, 3, face, 0.034, 0.010), center(face), ledge(face)), "Wheel", "Rim")
    keep(join("Inlay", *[moved(prism(Polygon([(-0.018, 0.088), (0.018, 0.088), (0.026, 0.158), (-0.026, 0.158)]).buffer(0.006), "x", face + 0.001, face + 0.0065, "i"), Matrix.Rotation(2 * math.pi * k / 3, 4, "X")) for k in range(3)]), "Wheel", "Accent")
with option("wheels.turbine"):  # blades that pull air through the brakes
    face, barrel = lip_and_barrel(0.044, "Chrome")
    edge_ = [(0.018 * math.sin(3.0 * t) + 0.080 * t ** 1.5, 0.045 + 0.162 * t) for t in np.linspace(0, 1, 9)]
    blade_ = Polygon([(x - 0.0105 - 0.004 * i / 8, y) for i, (x, y) in enumerate(edge_)] + [(x + 0.0105 + 0.004 * i / 8, y) for i, (x, y) in reversed(list(enumerate(edge_)))]).buffer(0)
    keep(join("Rim", barrel, *around("s", blade_, 13, face, 0.026, 0.024), center(face), ledge(face)), "Wheel", "Rim")
with option("wheels.aero"):  # a cover with slots, for people who read about drag
    face, barrel = lip_and_barrel(0.026, "Rim")
    cover_ = lathe("cover", [(0.024, face + 0.010), (0.090, face + 0.014), (0.150, face + 0.012), (0.207, face - 0.001), (0.207, face - 0.008), (0.150, face + 0.004), (0.090, face + 0.006), (0.024, face + 0.002)], "x", (0, 0, 0), 60, closed=True)
    slot_ = Polygon([(-0.0075, 0.125), (0.0075, 0.125), (0.0105, 0.188), (-0.0105, 0.188)]).buffer(0.004)
    cut(cover_, *[moved(prism(slot_, "x", face - 0.05, face + 0.05, "hole"), Matrix.Rotation(2 * math.pi * k / 16, 4, "X")) for k in range(16)])
    keep(join("Rim", barrel, cover_, center(face, False), ledge(face)), "Wheel", "Rim")
    keep(lathe("Ring", [(0.108, face + 0.0135), (0.114, face + 0.0165), (0.120, face + 0.0135)], "x", (0, 0, 0), 48), "Wheel", "Accent")
    keep(lathe("Dome", [(0.001, face + 0.022), (0.018, face + 0.020), (0.026, face + 0.010), (0.026, face - 0.004)], "x", (0, 0, 0), 24), "Wheel", "Chrome")
with option("wheels.crown"):  # seven forged forks behind a ring of bolts
    face, barrel = lip_and_barrel(0.060, "Chrome")
    fork = Polygon([(-0.014, 0.040), (0.014, 0.040), (0.0135, 0.108), (0.052, 0.207), (0.034, 0.207), (0, 0.132), (-0.034, 0.207), (-0.052, 0.207), (-0.0135, 0.108)]).buffer(-0.002).buffer(0.002)
    keep(join("Rim", barrel, *spokes(7, fork, face, 0.026, None, 0.022), center(face), ledge(face)), "Wheel", "Rim")
    keep(join("Bolts", *[cylinder("b", 0.0048, face, face + 0.007, "x", (0, 0.1995 * math.cos(a), 0.1995 * math.sin(a)), 6) for a in np.linspace(0, 2 * math.pi, 28, endpoint=False) + 0.1]), "Wheel", "Chrome")
    keep(lathe("Crown", [(0.001, face + 0.010), (0.016, face + 0.010), (0.022, face + 0.004), (0.026, face - 0.012)], "x", (0, 0, 0), 7), "Wheel", "Chrome")
keep(lathe("Disc", [(0.06, -0.012), (0.160, -0.012), (0.160, -0.034), (0.06, -0.034)], "x", (0, 0, 0), 40, closed=True), "Wheel", "Metal")
arc = Polygon([(r * math.sin(a), r * math.cos(a)) for r, span in ((0.188, np.linspace(-0.42, 0.42, 9)), (0.105, np.linspace(0.42, -0.42, 9))) for a in span])
caliper = soft(prism(arc, "x", -0.058, 0.008, "Caliper"))
caliper.data.transform(Matrix.Rotation(math.radians(90), 4, "X"))
keep(caliper, "Caliper", "Accent")

# --- Hinges -------------------------------------------------------------------------------

PIVOTS = {
    "Body": (0, 0, 0),
    "DoorRight": (0.835, 0.6, DOOR_FRONT - 0.005),
    "DoorLeft": (-0.835, 0.6, DOOR_FRONT - 0.005),
    "Hood": (0, 0.905, 0.855),
    "Boot": (0, 0.925, -1.335),
    "PopRight": (0.595, 0.755, 1.715),
    "PopLeft": (-0.595, 0.755, 1.715),
    "Driver": (0, 0, 0),
    "SteeringWheel": (0, 0, 0),
    # The dials' middles, from the driver's centre line. The needles stand straight up at rest.
    "NeedleRpm": tuple(rpm.translation),
    "NeedleSpeed": tuple(kmh.translation),
    "Wheel": (0, 0, 0),
    "Caliper": (0, 0, 0),
}


def check_cabin(options):
    """Nothing in the cabin may stick out through the roof or a window, or even touch it."""
    from mathutils.bvhtree import BVHTree
    verts, faces = [], []
    for obj, group, material in parts:
        if group in ("Body", "DoorLeft", "DoorRight") and material in ("Glass", "Paint"):
            base = len(verts)
            verts += [obj.matrix_world @ v.co for v in obj.data.vertices]
            faces += [tuple(base + i for i in p.vertices) for p in obj.data.polygons]
    skin, middle = BVHTree.FromPolygons(verts, faces), Vector((0, 1.0, 0.1))
    for obj, group, _ in parts:
        if group in [f"Body#{name}" for name in options]:
            for v in obj.data.vertices:
                p = obj.matrix_world @ v.co
                if p.y > 0.93:
                    way = p - middle
                    assert skin.ray_cast(middle, way.normalized(), way.length + 0.008)[0] is None, f"{group} {obj.name} goes through the cabin at {tuple(round(c, 3) for c in p)}"


if __name__ == "__main__":
    check_cabin(("cage.half", "plush.cat", "harness.race"))
    import car_export
    car_export.run(finished({"Paint": 1.2, "PlasticGloss": 1.0, "Rubber": 0.8}), PIVOTS, sys.argv[1] if len(sys.argv) > 1 else None)
