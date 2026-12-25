"""Models the coupe in Blender and writes one Luau module per mesh.

Run from the repo root:  python3 tools/car_model.py [preview_folder]
Needs: pip install bpy numpy shapely scipy

Everything is in the car's own frame, in metres: x right, y up from the ground, z forward.
"""
import math
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform
from scipy.interpolate import PchipInterpolator
from shapely.geometry import Polygon

FRONT_AXLE, REAR_AXLE = 1.51, -1.26
HALF_TRACK, WHEEL_RADIUS, TIRE_WIDTH = 0.74, 0.35, 0.215
WHEEL_Y = 0.38  # wheel centre above the car's origin with the springs settled
GAP = 0.005  # half of a panel gap

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
parts = []  # (object, group, material)


# --- Mesh helpers -----------------------------------------------------------

def add_mesh(name, verts, faces):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    mesh.validate()
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    return obj


def apply(obj, kind, **settings):
    """Adds a modifier and bakes it into the mesh."""
    mod = obj.modifiers.new("m", kind)
    for key, value in settings.items():
        setattr(mod, key, value)
    bpy.context.view_layer.update()
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = bpy.data.meshes.new_from_object(evaluated)
    obj.modifiers.clear()
    obj.data = mesh
    return obj


def copy(obj, name=None):
    new = obj.copy()
    new.data = obj.data.copy()
    new.name = name or obj.name
    scene.collection.objects.link(new)
    return new


def fix_normals(obj):
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def boolean(obj, cutter, operation):
    return apply(obj, "BOOLEAN", object=cutter, operation=operation, solver="EXACT")


def cut(obj, *cutters):
    for cutter in cutters:
        boolean(obj, cutter, "DIFFERENCE")
    return obj


def common(obj, cutter, name):
    return boolean(copy(obj, name), cutter, "INTERSECT")


def join(name, *objects):
    verts, faces = [], []
    for obj in objects:
        base = len(verts)
        verts += [obj.matrix_world @ v.co for v in obj.data.vertices]
        faces += [tuple(base + i for i in p.vertices) for p in obj.data.polygons]
    return add_mesh(name, verts, faces)


def rounded(points, radius):
    """A polygon with rounded corners."""
    return Polygon(points).buffer(0).buffer(-radius).buffer(radius * 2, quad_segs=6).buffer(-radius, quad_segs=6)


def prism(poly, axis, low, high, name="cutter"):
    """Extrudes a 2D outline. axis x takes (z, y), y takes (x, z), z takes (x, y)."""
    ring = list(poly.exterior.coords)[:-1]
    place = {"x": lambda p, d: (d, p[1], p[0]), "y": lambda p, d: (p[0], d, p[1]), "z": lambda p, d: (p[0], p[1], d)}[axis]
    n = len(ring)
    verts = [place(p, low) for p in ring] + [place(p, high) for p in ring]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    faces += [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)]
    return fix_normals(add_mesh(name, verts, faces))


def box(name, size, center, bevel=0.0, segments=2, rotate_x=0.0):
    x, y, z = (s / 2 for s in size)
    verts = [(a * x, b * y, c * z) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    obj = add_mesh(name, verts, faces)
    if bevel:
        apply(obj, "BEVEL", width=bevel, segments=segments, limit_method="ANGLE")
    obj.data.transform(Matrix.Translation(center) @ Matrix.Rotation(rotate_x, 4, "X"))
    return obj


def lathe(name, profile, axis, center, steps=40, closed=False):
    """Spins (radius, offset along the axis) points around an axis."""
    n = len(profile)
    verts, faces = [], []
    for s in range(steps):
        a = 2 * math.pi * s / steps
        for r, d in profile:
            u, v = r * math.cos(a), r * math.sin(a)
            verts.append({"x": (d, u, v), "y": (u, d, v), "z": (u, v, d)}[axis])
    for s in range(steps):
        t = (s + 1) % steps
        for i in range(n if closed else n - 1):
            j = (i + 1) % n
            faces.append((s * n + i, s * n + j, t * n + j, t * n + i))
    if not closed:
        faces += [tuple(s * n for s in range(steps)), tuple(s * n + n - 1 for s in range(steps))]
    obj = fix_normals(add_mesh(name, verts, faces))
    obj.data.transform(Matrix.Translation(center))
    return obj


def cylinder(name, radius, low, high, axis, center, steps=32, bevel=0.0):
    b = bevel
    profile = [(radius - b, low), (radius, low + b), (radius, high - b), (radius - b, high)] if b else [(radius, low), (radius, high)]
    return lathe(name, profile, axis, center, steps)


def tube(name, points, radius, steps=10):
    points = [Vector(p) for p in points]
    verts, faces = [], []
    for i, p in enumerate(points):
        d = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        side = d.cross(Vector((0, 1, 0.01))).normalized()
        up = side.cross(d)
        for s in range(steps):
            a = 2 * math.pi * s / steps
            verts.append(p + side * math.cos(a) * radius + up * math.sin(a) * radius)
    for i in range(len(points) - 1):
        for s in range(steps):
            t = (s + 1) % steps
            faces.append((i * steps + s, i * steps + t, (i + 1) * steps + t, (i + 1) * steps + s))
    faces += [tuple(range(steps)), tuple(range((len(points) - 1) * steps, len(points) * steps))]
    return fix_normals(add_mesh(name, verts, faces))


def cage(name, na, b_levels, c_levels, shape, levels=2, crease=None):
    """A box grid pushed into shape(a, b, c), then smoothed. a is -1..1 across, b 0..1 up, c -1..1 along."""
    a_levels = [math.copysign(abs(t) ** 0.8, t) for t in np.linspace(-1, 1, na)]
    A, B, C = len(a_levels), len(b_levels), len(c_levels)
    index, verts, faces = {}, [], []

    def vertex(i, j, k):
        if (i, j, k) not in index:
            index[i, j, k] = len(verts)
            verts.append(shape(a_levels[i], b_levels[j], c_levels[k]))
        return index[i, j, k]

    for i in range(A - 1):
        for k in range(C - 1):
            for j in (0, B - 1):
                faces.append((vertex(i, j, k), vertex(i + 1, j, k), vertex(i + 1, j, k + 1), vertex(i, j, k + 1)))
        for j in range(B - 1):
            for k in (0, C - 1):
                faces.append((vertex(i, j, k), vertex(i + 1, j, k), vertex(i + 1, j + 1, k), vertex(i, j + 1, k)))
    for j in range(B - 1):
        for k in range(C - 1):
            for i in (0, A - 1):
                faces.append((vertex(i, j, k), vertex(i, j + 1, k), vertex(i, j + 1, k + 1), vertex(i, j, k + 1)))
    obj = fix_normals(add_mesh(name, verts, faces))
    if crease:
        ids = {v: k for k, v in index.items()}
        layer = obj.data.attributes.new("crease_edge", "FLOAT", "EDGE")
        for e in obj.data.edges:
            layer.data[e.index].value = crease(ids[e.vertices[0]], ids[e.vertices[1]], A, B, C)
    return apply(obj, "SUBSURF", levels=levels, render_levels=levels)


# Outer surfaces before any cutting. Cut panels borrow their normals, so seams stay invisible in the light.
references = []


def remember(obj):
    mesh = obj.data
    mesh.calc_loop_triangles()
    verts = [v.co.copy() for v in mesh.vertices]
    normals = [v.normal.copy() for v in mesh.vertices]
    tris = [tuple(t.vertices) for t in mesh.loop_triangles]
    references.append((BVHTree.FromPolygons(verts, tris), verts, normals, tris))


def corner_normals(obj, angle=38):
    """Smooth normals with hard edges past an angle, replaced by the uncut surface where a face lies on it."""
    mesh = obj.data
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.set_sharp_from_angle(angle=math.radians(angle))
    normals = [Vector(n.vector) for n in mesh.corner_normals]
    for poly in mesh.polygons:
        for tree, verts, vnormals, tris in references:
            hit, _, i, distance = tree.find_nearest(poly.center, 0.004)
            if hit is None:
                continue
            a, b, c = tris[i]
            face = (vnormals[a] + vnormals[b] + vnormals[c]).normalized()
            if face.dot(poly.normal) < 0.85:
                continue
            for loop in poly.loop_indices:
                co = mesh.vertices[mesh.loops[loop].vertex_index].co
                h, _, t, _ = tree.find_nearest(co)
                a, b, c = tris[t]
                n = barycentric_transform(h, verts[a], verts[b], verts[c], vnormals[a], vnormals[b], vnormals[c])
                if n.length > 0.1:
                    normals[loop] = n.normalized()
            break
    return normals


def keep(obj, group, material, name=None):
    if name:
        obj.name = name
    parts.append((obj, group, material))
    return obj


def mirror(obj, name):
    new = copy(obj, name)
    new.data.transform(Matrix.Scale(-1, 4, (1, 0, 0)))
    new.data.flip_normals()
    return new


def curve(*points):
    z, v = zip(*sorted(points))
    f = PchipInterpolator(z, v)
    return lambda t: float(f(np.clip(t, z[0], z[-1])))


# --- Lower body --------------------------------------------------------------

NOSE, TAIL = 2.34, -2.13
top_center = curve((-2.13, 0.90), (-1.95, 0.945), (-1.5, 0.95), (-0.6, 0.93), (0.8, 0.93), (1.4, 0.855), (1.9, 0.755), (2.15, 0.685), (2.34, 0.61))
top_edge = curve((-2.13, 0.85), (-1.95, 0.89), (-1.26, 0.915), (-0.5, 0.875), (0.6, 0.865), (1.1, 0.86), (1.51, 0.845), (1.9, 0.745), (2.15, 0.665), (2.34, 0.59))
bottom = curve((-2.13, 0.32), (-1.9, 0.24), (-1.2, 0.18), (1.4, 0.17), (1.95, 0.17), (2.34, 0.20))
width = curve((-2.13, 0.80), (-1.8, 0.85), (-1.26, 0.885), (-0.55, 0.862), (0.1, 0.852), (0.8, 0.860), (1.51, 0.885), (1.9, 0.855), (2.34, 0.77))
b_profile = PchipInterpolator([0, 0.12, 0.35, 0.62, 0.85, 1.0], [0.92, 0.965, 0.985, 1.0, 0.965, 0.90])


def body_shape(a, b, c):
    z = (c + 1) / 2 * (NOSE - TAIL) + TAIL
    side = abs(a)
    # Bow the bumpers in plan, and lean the nose and tail in side view.
    front = max(0.0, (z - 1.0) / (NOSE - 1.0)) ** 2.2
    rear = max(0.0, (-1.1 - z) / (-1.1 - TAIL)) ** 2.2
    plan = 0.21 * side ** 2.4
    z_out = z - front * (plan + 0.17 * max(0, b - 0.45) ** 1.5 + 0.12 * max(0, 0.3 - b))
    z_out += rear * (0.17 * side ** 2.6 + 0.02 * max(0, b - 0.6) + 0.22 * max(0, 0.35 - b))
    x = a * width(z) * float(b_profile(b))
    top = top_center(z) + (top_edge(z) - top_center(z)) * side ** 2.2
    # Wings stand slightly proud of the hood.
    wing = math.exp(-((side - 0.74) / 0.16) ** 2) * math.exp(-((z - 1.45) / 0.42) ** 2) * 0.030
    low = bottom(z) + 0.02 * side ** 4
    return x, low + (top + wing * b - low) * b, z_out


c_stations = [2 * (z - TAIL) / (NOSE - TAIL) - 1 for z in
              (-2.13, -2.09, -1.98, -1.75, -1.5, -1.26, -1.0, -0.7, -0.35, 0.05, 0.45, 0.8, 1.05, 1.3, 1.51, 1.72, 1.95, 2.15, 2.29, 2.34)]


def body_crease(p, q, A, B, C):
    # A soft shoulder line along the car, and a firm sill edge.
    along = p[2] != q[2]
    if along and p[0] in (0, A - 1) and p[1] == B - 1 and q[1] == B - 1:
        return 0.25
    if along and p[0] in (0, A - 1) and p[1] == 0 and q[1] == 0:
        return 0.7
    return 0.0


body_outer = cage("body", 11, [0, 0.12, 0.35, 0.6, 0.82, 1.0], c_stations, body_shape, 2, body_crease)
remember(body_outer)

# --- Cabin -------------------------------------------------------------------

ROOF = 1.285


def cabin_shape(a, b, c):
    side = abs(a)
    base_front, base_rear, top_front, top_rear = 0.90, -1.66, 0.20, -0.78
    front = base_front + (top_front - base_front) * b
    rear = base_rear + (top_rear - base_rear) * b ** 0.92
    t = (c + 1) / 2
    z = rear + (front - rear) * t
    z -= 0.16 * side ** 2.2 * max(0, c) ** 3 * (1 - 0.35 * b)
    z += 0.12 * side ** 2.2 * max(0, -c) ** 3
    half = 0.735 + (0.545 - 0.735) * b ** 1.15
    half *= 1 - 0.10 * max(0, -c) ** 2 - 0.05 * max(0, c) ** 2
    y = 0.80 + (ROOF - 0.80) * b - 0.028 * side ** 2.5 * b - 0.02 * c * c * b
    return a * half, y, z


cabin_outer = cage("cabin", 9, [0, 0.3, 0.62, 0.88, 1.0], [-1, -0.9, -0.6, -0.3, 0, 0.3, 0.6, 0.9, 1], cabin_shape, 2)
remember(cabin_outer)

# --- Cut the shell into panels -------------------------------------------------

shell = apply(copy(body_outer, "shell"), "SOLIDIFY", thickness=0.022, offset=-1)

wheel_wells = []
for z in (FRONT_AXLE, REAR_AXLE):
    for side in (-1, 1):
        low, high = (0.50, 1.1) if side > 0 else (-1.1, -0.50)
        well = cylinder("well", 0.392, low, high, "x", (0, WHEEL_Y + 0.005, z), 56)
        wheel_wells.append(well)
cut(shell, *wheel_wells)

# Everything under the glass is open to the interior.
opening = rounded([(-0.665, 0.80), (0.665, 0.80), (0.665, -0.95), (0.56, -1.50), (-0.56, -1.50), (-0.665, -0.95)], 0.06)
cut(shell, prism(opening, "y", 0.70, 1.2))


def split(solid, poly, axis, low, high, name):
    """Takes a panel out of the solid and leaves an even gap around it."""
    panel = common(solid, prism(poly.buffer(-GAP), axis, low, high), name)
    cut(solid, prism(poly.buffer(GAP), axis, low, high))
    return panel


hood_outline = rounded([(-0.655, 0.80), (0.655, 0.80), (0.645, 1.50), (0.405, 1.63), (0.395, 2.10), (-0.395, 2.10), (-0.405, 1.63), (-0.645, 1.50)], 0.035)
hood = split(shell, hood_outline, "y", 0.60, 1.2, "Hood")

boot_outline = rounded([(-0.60, -1.60), (0.60, -1.60), (0.62, -2.4), (-0.62, -2.4)], 0.04)
boot = split(shell, boot_outline, "y", 0.80, 1.2, "Boot")

DOOR_FRONT, DOOR_REAR = 0.70, -0.60
door_outline = rounded([(DOOR_FRONT, 1.0), (DOOR_FRONT, 0.40), (DOOR_FRONT - 0.07, 0.285), (DOOR_REAR + 0.16, 0.285), (DOOR_REAR, 0.47), (DOOR_REAR - 0.02, 1.0)], 0.06)
door_right = split(shell, door_outline, "x", 0.60, 1.2, "DoorRight")
door_left = split(shell, door_outline, "x", -1.2, -0.60, "DoorLeft")

lid_outline = rounded([(0.455, 1.70), (0.735, 1.70), (0.735, 1.955), (0.455, 2.01)], 0.03)
lid_mirror = Polygon([(-x, z) for x, z in lid_outline.exterior.coords])
lid_right = split(shell, lid_outline, "y", 0.60, 1.0, "LidRight")
lid_left = split(shell, lid_mirror, "y", 0.60, 1.0, "LidLeft")


def lamps(poly, low, high, name, has_sides=False):
    other = Polygon([(-x, y) for x, y in poly.exterior.coords])
    keep(split(shell, poly, "z", low, high, name + "Right"), "Body", "IndicatorRight" if has_sides else name)
    keep(split(shell, other, "z", low, high, name + "Left"), "Body", "IndicatorLeft" if has_sides else name)


GAP_BODY, GAP = GAP, 0.002
lamps(rounded([(0.42, 0.655), (0.668, 0.655), (0.668, 0.755), (0.42, 0.755)], 0.02), -2.4, -1.70, "TailLight")
lamps(rounded([(0.678, 0.655), (0.95, 0.655), (0.95, 0.755), (0.678, 0.755)], 0.02), -2.4, -1.86, "Indicator", True)
lamps(rounded([(0.32, 0.655), (0.41, 0.655), (0.41, 0.755), (0.32, 0.755)], 0.02), -2.4, -1.70, "ReverseLight")
lamps(rounded([(0.50, 0.40), (0.72, 0.40), (0.72, 0.465), (0.50, 0.465)], 0.022), 1.95, 2.5, "IndicatorFront", True)
GAP = GAP_BODY

# The mouth in the front bumper, and a plate recess at the back.
mouth = rounded([(-0.40, 0.27), (0.40, 0.27), (0.36, 0.40), (-0.36, 0.40)], 0.05)
cut(shell, prism(mouth, "z", 2.0, 2.6))
keep(box("MouthMesh", (0.86, 0.17, 0.02), (0, 0.335, 2.17)), "Body", "Trim")
for i in range(3):
    keep(box("MouthBar", (0.80, 0.010, 0.02), (0, 0.300 + i * 0.035, 2.215), 0.003, 1), "Body", "Plastic")
keep(shell, "Body", "Paint", "Shell")

# --- Glass and roof --------------------------------------------------------------

cabin = apply(copy(cabin_outer, "cabin_shell"), "SOLIDIFY", thickness=0.022, offset=-1)
cut(cabin, box("under", (2, 0.6, 4), (0, 0.555, 0)))
glass_solid = copy(cabin, "glass_solid")
for v in glass_solid.data.vertices:  # set the glass a little into its frame
    v.co -= v.normal * 0.004

windscreen = rounded([(-0.665, 0.875), (0.665, 0.875), (0.500, 1.234), (-0.500, 1.234)], 0.035)
rear_window = rounded([(-0.575, 0.93), (0.575, 0.93), (0.400, 1.222), (-0.400, 1.222)], 0.05)
side_window = Polygon([(0.70, 0.84), (0.150, 1.222), (-0.555, 1.236), (-0.615, 0.84)]).buffer(0)
quarter = rounded([(-0.68, 0.905), (-0.635, 1.215), (-0.735, 1.207), (-1.20, 0.955), (-1.17, 0.905)], 0.025)


def pane(poly, axis, low, high, name, group):
    keep(common(glass_solid, prism(poly.buffer(0.004), axis, low, high), name), group, "Glass")
    cut(cabin, prism(poly, axis, low, high))


pane(windscreen, "z", 0.13, 1.5, "Windscreen", "Body")
pane(rear_window, "z", -2.2, -0.80, "RearWindow", "Body")
for side, group in ((1, "DoorRight"), (-1, "DoorLeft")):
    low, high = (0.45, 1.2) if side > 0 else (-1.2, -0.45)
    pane(side_window.buffer(-0.004), "x", low, high, "SideGlass", group)
    pane(quarter, "x", low, high, "Quarter", "Body")
keep(cabin, "Body", "Paint", "Roof")

# --- Doors -------------------------------------------------------------------------

for side, door, group in ((1, door_right, "DoorRight"), (-1, door_left, "DoorLeft")):
    keep(door, group, "Paint")
    pieces = []
    card = rounded([(DOOR_FRONT - 0.02, 0.86), (DOOR_FRONT - 0.03, 0.42), (DOOR_FRONT - 0.09, 0.31), (DOOR_REAR + 0.17, 0.31), (DOOR_REAR + 0.02, 0.48), (DOOR_REAR + 0.02, 0.86)], 0.05)
    pieces.append(apply(prism(card, "x", 0.735, 0.775, "Card"), "BEVEL", width=0.008, segments=2, limit_method="ANGLE"))
    pieces.append(box("Armrest", (0.07, 0.05, 0.50), (0.705, 0.60, 0.02), 0.015))
    pieces.append(box("Pocket", (0.045, 0.12, 0.60), (0.715, 0.41, 0.08), 0.015))
    inner = join("DoorCard" + group[4:], *pieces)
    pull = join("DoorPull" + group[4:], box("p", (0.02, 0.02, 0.14), (0.725, 0.72, 0.30), 0.006), box("w", (0.045, 0.012, 0.012), (0.71, 0.52, 0.32), 0.004))
    handle = box("Handle", (0.018, 0.028, 0.15), (0.862, 0.735, -0.43), 0.008)
    # Mirror: a rounded pod on a short arm.
    pod = cage("Mirror", 5, [0, 0.5, 1], [-1, -0.4, 0.3, 1], lambda a, b, c: (
        0.93 + a * 0.095 * (1 - 0.18 * max(0, c)), 0.945 + (b - 0.5) * 0.125 * (1 - 0.35 * max(0, c)), 0.52 + c * 0.075 - 0.03 * a), 2)
    arm = box("Arm", (0.12, 0.035, 0.05), (0.80, 0.905, 0.52), 0.012)
    glass = box("MirrorGlass", (0.140, 0.082, 0.004), (0.932, 0.945, 0.441), 0.001, 1)
    for obj, material in ((inner, "Interior"), (pull, "Chrome"), (handle, "PaintDark"), (pod, "Paint"), (arm, "Plastic"), (glass, "Chrome")):
        keep(obj if side > 0 else mirror(obj, obj.name), group, material)

# --- Hood, boot and pop-up lamps -----------------------------------------------------

keep(hood, "Hood", "Paint")
keep(join("HoodFrame", *[box("r", (0.05, 0.02, 0.95), (x, 0.79, 1.28), 0.005, 1, rotate_x=0.115) for x in (-0.36, 0, 0.36)]), "Hood", "PaintDark")
keep(boot, "Boot", "Paint")
spoiler = cage("Spoiler", 9, [0, 1], [-1, 0, 1], lambda a, b, c: (
    a * 0.60, 0.948 + b * (0.028 if c < 0.5 else 0.012) - 0.02 * abs(a) ** 3, -2.005 + c * 0.055 + 0.07 * abs(a) ** 2.6), 2)
keep(spoiler, "Boot", "Paint")
keep(box("StopLamp", (0.24, 0.012, 0.01), (0, 0.962, -2.060), 0.003, 1), "Boot", "TailLight")

POP_ANGLE = 38
POP_PIVOT = (0.755, 1.715)  # y, z
for side, lid, group in ((1, lid_right, "PopRight"), (-1, lid_left, "PopLeft")):
    keep(lid, group, "Paint")
    # Placed where the lamp faces the road, then folded down with the lid.
    pod = box("PodRight", (0.235, 0.105, 0.13), (0.595, 0.738, 1.836), 0.018)
    ring = box("BezelRight", (0.222, 0.098, 0.008), (0.595, 0.738, 1.900), 0.02, 3)
    lens = box("LensRight", (0.200, 0.080, 0.012), (0.595, 0.738, 1.904), 0.02, 3)
    pivot = Matrix.Translation((0, *POP_PIVOT))
    for obj, material in ((pod, "Plastic"), (ring, "Chrome"), (lens, "Headlight")):
        obj.data.transform(pivot @ Matrix.Rotation(math.radians(POP_ANGLE), 4, "X") @ pivot.inverted())
        keep(obj if side > 0 else mirror(obj, obj.name.replace("Right", "Left")), group, material)

# --- Trim ---------------------------------------------------------------------------

keep(box("PlateRear", (0.44, 0.115, 0.012), (0, 0.565, -2.142), 0.004, 1), "Body", "Plate")
keep(box("PlateFront", (0.40, 0.095, 0.012), (0, 0.50, 2.347), 0.004, 1), "Body", "Plate")
sills = [box("s", (0.05, 0.05, 1.95), (x, 0.185, 0.12), 0.015) for x in (-0.795, 0.795)]
lip = cage("lip", 9, [0, 1], [-1, 1], lambda a, b, c: (a * 0.72, 0.165 + b * 0.028, 2.18 - 0.30 * abs(a) ** 2.4 + c * 0.05), 2)
wipers = [tube("w", [(x, 0.925, 0.90), (x - 0.30, 0.955, 0.80), (x - 0.50, 0.965, 0.765)], 0.007, 6) for x in (0.55, 0.05)]
keep(join("LowerTrim", *sills, lip, *wipers), "Body", "Plastic")
pipes = [lathe("e", [(0.036, 0), (0.036, 0.16), (0.030, 0.16), (0.030, 0.01)], "z", (x, 0.240, -2.06), 24) for x in (0.42, 0.51)]
keep(join("Exhaust", *pipes), "Body", "Chrome")
liners = []
for z in (FRONT_AXLE, REAR_AXLE):
    for side in (-1, 1):
        ring = [(0.396, 0.75), (0.396, 0.52), (0.05, 0.50), (0.05, 0.52), (0.388, 0.53), (0.388, 0.75)]
        liner = lathe("liner", [(r, d * side) for r, d in ring], "x", (0, WHEEL_Y + 0.005, z), 40, closed=True)
        liners.append(cut(liner, box("c", (3, 1, 2), (0, -0.17, z))))
keep(join("Liners", *liners), "Body", "Trim")

# --- Interior -----------------------------------------------------------------------

floor = [
    box("floor", (1.40, 0.03, 1.75), (0, 0.235, -0.10)),
    box("firewall", (1.44, 0.62, 0.03), (0, 0.55, 0.80)),
    box("bulkhead", (1.40, 0.62, 0.03), (0, 0.52, -0.98), rotate_x=-0.18),
    box("shelf", (1.26, 0.025, 0.62), (0, 0.865, -1.27), 0.008),
    box("tunnel", (0.22, 0.20, 1.55), (0, 0.33, -0.12), 0.04, 3),
    box("console", (0.20, 0.10, 0.50), (0, 0.46, -0.22), 0.025, 3),
]
keep(join("Tub", *floor), "Body", "Carpet")
dash = cage("dash", 9, [0, 0.5, 1], [-1, 0, 1], lambda a, b, c: (
    a * 0.70, 0.60 + b * (0.27 if c > 0 else 0.235), 0.62 + c * 0.14 + 0.05 * abs(a) ** 2 - (0.05 * (1 - b) if c < 0 else 0)), 2)
stack = box("stack", (0.24, 0.30, 0.10), (0, 0.60, 0.44), 0.02, 3, rotate_x=-0.2)
keep(join("Dash", dash, stack), "Body", "Interior")
keep(join("Vents", *[box("v", (0.13, 0.045, 0.02), (x, 0.79, 0.468), 0.012, 3) for x in (-0.57, -0.07, 0.07, 0.57)],
          box("radio", (0.18, 0.055, 0.02), (0, 0.68, 0.392), 0.004, 1, rotate_x=-0.2)), "Body", "Trim")
lever = tube("lever", [(0, 0.50, -0.02), (0, 0.61, -0.04)], 0.009, 8)
knob = lathe("knob", [(0.001, -0.026), (0.018, -0.018), (0.025, 0), (0.018, 0.018), (0.001, 0.026)], "y", (0, 0.625, -0.043), 16)
keep(join("Shifter", lever, knob), "Body", "Chrome")


def seat(x):
    def cushion(a, b, c):
        side = abs(a) ** 3
        return x + a * 0.25, 0.27 + b * (0.15 + 0.045 * side) + 0.03 * c, -0.32 + c * 0.25

    def back(a, b, c):
        lean = b * 0.17
        half = 0.245 * (1 - 0.22 * b ** 3)
        return x + a * half, 0.40 + b * 0.52, -0.54 - lean + c * 0.055 + (0.045 * abs(a) ** 3 if c > 0 else 0)

    def rest(a, b, c):
        return x + a * 0.125, 0.955 + b * 0.15, -0.735 + c * 0.04

    return [cage("sc", 7, [0, 0.5, 1], [-1, -0.5, 0.4, 1], cushion, 1), cage("sb", 7, [0, 0.3, 0.65, 1], [-1, 0, 1], back, 1),
            cage("sh", 5, [0, 0.5, 1], [-1, 1], rest, 1)]


keep(join("Seats", *seat(0.36), *seat(-0.36)), "Body", "Seat")

# The driver's side is modelled on the centre line and moved to whichever side the host picks.
binnacle = cage("Binnacle", 5, [0, 1], [-1, 0, 1], lambda a, b, c: (a * 0.17, 0.80 + b * (0.105 - 0.02 * c), 0.53 + c * 0.09), 2)
keep(binnacle, "Driver", "Interior")
keep(box("Gauges", (0.25, 0.075, 0.006), (0, 0.845, 0.443), 0.02, 3), "Driver", "Gauge")
wheel_ring = lathe("r", [(0.178 + 0.0145 * math.cos(t), 0.0145 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 10, endpoint=False)], "z", (0, 0, 0), 36, closed=True)
hub = lathe("h", [(0.001, -0.02), (0.045, -0.018), (0.055, 0.0), (0.045, 0.02), (0.001, 0.02)], "z", (0, 0, 0), 24)
spokes = []
for angle in (0, 135, -135):
    s = box("s", (0.032, 0.14, 0.012), (0, 0.105, 0.004), 0.005, 1)
    s.data.transform(Matrix.Rotation(math.radians(angle + 180), 4, "Z"))
    spokes.append(s)
keep(join("SteeringWheel", wheel_ring, hub, *spokes), "SteeringWheel", "Interior")

# --- Engine bay and boot ----------------------------------------------------------------

bay = [box("tray", (1.10, 0.03, 1.20), (0, 0.25, 1.40)), box("radiator", (0.72, 0.36, 0.05), (0, 0.45, 2.00), 0.008, 1)]
towers = [cylinder("t", 0.10, 0, 0.12, "y", (x, 0.63, FRONT_AXLE), 24, 0.012) for x in (-0.56, 0.56)]
keep(join("BayTrim", *bay, *towers, box("battery", (0.17, 0.17, 0.24), (0.50, 0.60, 0.98), 0.01, 1)), "Body", "Trim")
block = box("block", (0.34, 0.30, 0.62), (0, 0.46, 1.28), 0.02)
intake = [tube("i", [(-0.10, 0.62, z), (-0.25, 0.64, z), (-0.32, 0.56, z)], 0.026, 10) for z in (1.08, 1.21, 1.34, 1.47)]
plenum = box("plenum", (0.11, 0.11, 0.52), (-0.33, 0.55, 1.28), 0.035, 3)
airbox = cylinder("airbox", 0.09, -0.10, 0.10, "z", (-0.40, 0.58, 1.72), 24, 0.012)
keep(join("Engine", block, *intake, plenum), "Body", "Metal")
cover = box("cover", (0.22, 0.075, 0.60), (0.02, 0.645, 1.28), 0.025, 3)
ribs = [box("rib", (0.012, 0.012, 0.50), (0.02 + x, 0.684, 1.28), 0.003, 1) for x in (-0.05, 0, 0.05)]
keep(join("CamCover", cover, *ribs), "Body", "Accent")
pulleys = [cylinder("p", r, 0, 0.03, "z", (x, y, 1.59), 24, 0.004) for r, x, y in ((0.085, 0, 0.40), (0.05, 0.14, 0.52), (0.055, -0.10, 0.55))]
hose = tube("hose", [(0.10, 0.62, 1.58), (0.18, 0.66, 1.72), (0.22, 0.62, 1.90), (0.22, 0.58, 1.98)], 0.022, 10)
keep(join("BayParts", *pulleys, hose, airbox), "Body", "Plastic")
keep(join("BootTub", box("bf", (0.98, 0.03, 0.50), (0, 0.46, -1.68)), box("bs", (0.03, 0.36, 0.50), (0.48, 0.62, -1.68)),
          box("bt", (0.03, 0.36, 0.50), (-0.48, 0.62, -1.68)), box("bb", (0.98, 0.40, 0.03), (0, 0.63, -1.44)), box("br", (0.98, 0.18, 0.03), (0, 0.54, -1.92))), "Body", "Carpet")

# --- Wheel -------------------------------------------------------------------------------
# Built once with its outer face towards +x; the game turns it round for the left side.

R, W = WHEEL_RADIUS, TIRE_WIDTH / 2
tire = lathe("Tire", [(0.232, -W + 0.012), (0.262, -W), (0.312, -W - 0.004), (0.338, -W + 0.014), (R, -W + 0.040), (R, -0.033), (R - 0.007, -0.031), (R - 0.007, -0.024), (R, -0.022),
                      (R, 0.022), (R - 0.007, 0.024), (R - 0.007, 0.031), (R, 0.033), (R, W - 0.040), (0.338, W - 0.014), (0.312, W + 0.004), (0.262, W), (0.232, W - 0.012)], "x", (0, 0, 0), 48, closed=True)
keep(tire, "Wheel", "Rubber")
barrel = lathe("b", [(0.243, W - 0.004), (0.243, W - 0.016), (0.226, W - 0.024), (0.212, W - 0.07), (0.212, -W + 0.02), (0.243, -W + 0.004), (0.236, -W + 0.002), (0.204, -W + 0.02), (0.204, W - 0.07), (0.219, W - 0.012), (0.236, W - 0.002)], "x", (0, 0, 0), 48, closed=True)
spokes = []
for k in range(5):
    for lean in (-1, 1):
        outline = rounded([(lean * 0.006 - 0.011, 0.045), (lean * 0.006 + 0.011, 0.045), (lean * 0.044 + 0.013, 0.222), (lean * 0.044 - 0.013, 0.222)], 0.003)
        spoke = apply(prism(outline, "x", W - 0.052, W - 0.020, "s"), "BEVEL", width=0.005, segments=2, limit_method="ANGLE")
        for v in spoke.data.vertices:  # dish the spokes in towards the hub
            v.co.x -= 0.018 * (1 - min(1, math.hypot(v.co.y, v.co.z) / 0.22)) ** 1.5
        spoke.data.transform(Matrix.Rotation(2 * math.pi * k / 5, 4, "X"))
        spokes.append(spoke)
hub = lathe("h", [(0.001, W - 0.022), (0.026, W - 0.024), (0.030, W - 0.030), (0.062, W - 0.036), (0.068, W - 0.046), (0.068, W - 0.08), (0.001, W - 0.08)], "x", (0, 0, 0), 32)
nuts = [cylinder("n", 0.0085, W - 0.045, W - 0.028, "x", (0, 0.046 * math.cos(a), 0.046 * math.sin(a)), 8) for a in np.linspace(0, 2 * math.pi, 4, endpoint=False) + 0.4]
keep(join("Rim", barrel, *spokes, hub, *nuts), "Wheel", "Alloy")
keep(lathe("Disc", [(0.06, 0.012), (0.150, 0.012), (0.150, -0.010), (0.06, -0.010)], "x", (0, 0, 0), 40, closed=True), "Wheel", "Metal")
arc = Polygon([(r * math.sin(a), r * math.cos(a)) for r, span in ((0.180, np.linspace(-0.42, 0.42, 9)), (0.100, np.linspace(0.42, -0.42, 9))) for a in span])
caliper = apply(prism(arc, "x", -0.035, 0.040, "Caliper"), "BEVEL", width=0.008, segments=2, limit_method="ANGLE")
caliper.data.transform(Matrix.Rotation(math.radians(90), 4, "X"))
keep(caliper, "Caliper", "Accent")

# --- Hinges -------------------------------------------------------------------------------

PIVOTS = {
    "Body": (0, 0, 0),
    "DoorRight": (0.835, 0.6, DOOR_FRONT - 0.005),
    "DoorLeft": (-0.835, 0.6, DOOR_FRONT - 0.005),
    "Hood": (0, 0.905, 0.815),
    "Boot": (0, 0.925, -1.605),
    "PopRight": (0.595, 0.755, 1.715),
    "PopLeft": (-0.595, 0.755, 1.715),
    "Driver": (0, 0, 0),
    "SteeringWheel": (0, 0, 0),
    "Wheel": (0, 0, 0),
    "Caliper": (0, 0, 0),
}


def finished():
    """Merges parts that move together and look alike, and triangulates them."""
    merged = {}
    for obj, group, material in parts:
        normals = corner_normals(obj)
        obj.data.calc_loop_triangles()
        entry = merged.setdefault((group, material), [])
        for tri in obj.data.loop_triangles:
            if tri.area < 1e-9:
                continue
            entry.append([(obj.data.vertices[v].co.copy(), normals[l]) for v, l in zip(tri.vertices, tri.loops)])
    return merged


if __name__ == "__main__":
    import car_export
    car_export.run(finished(), PIVOTS, sys.argv[1] if len(sys.argv) > 1 else None)
