"""Blender helpers shared by the scripts that model vehicles."""
import contextlib
import math

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform
from scipy.interpolate import PchipInterpolator
from shapely.geometry import Polygon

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


touching = False


def boolean(obj, cutter, operation):
    # The cabin's shell touches itself in tight corners. Without use_self the solver fills it or drops it there.
    return apply(obj, "BOOLEAN", object=cutter, operation=operation, solver="EXACT", use_self=touching)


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


def corner_normals(obj, angle=38, reach=0.004):
    """Smooth normals with hard edges past an angle, replaced by the uncut surface where a face lies on it."""
    mesh = obj.data
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.set_sharp_from_angle(angle=math.radians(angle))
    normals = [Vector(n.vector) for n in mesh.corner_normals]
    for poly in mesh.polygons:
        for tree, verts, vnormals, tris in references:
            hit, _, i, distance = tree.find_nearest(poly.center, reach)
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


fitted = None  # the option that parts being made belong to, such as "spoiler.wing"


@contextlib.contextmanager
def option(name):
    """Everything kept inside belongs to a part that can be fitted or left off."""
    global fitted
    before, fitted = fitted, name
    yield
    fitted = before


def keep(obj, group, material, name=None):
    if fitted:
        group = f"{group}#{fitted}"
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


def finished(simplify=None):
    """Merges parts that move together and look alike, and triangulates them."""
    merged = {}
    for obj, group, material in parts:
        if simplify and material in simplify:
            # Cutting leaves many slivers on nearly flat faces. The normals come from the uncut surface anyway.
            apply(obj, "DECIMATE", decimate_type="DISSOLVE", angle_limit=math.radians(simplify[material]))
        normals = corner_normals(obj, reach=0.012 if simplify and material in simplify else 0.004)
        obj.data.calc_loop_triangles()
        entry = merged.setdefault((group, material), [])
        for tri in obj.data.loop_triangles:
            if tri.area < 1e-9:
                continue
            entry.append([(obj.data.vertices[v].co.copy(), normals[l]) for v, l in zip(tri.vertices, tri.loops)])
    return merged
