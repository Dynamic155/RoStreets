"""Models the vehicles in traffic and writes them as Luau modules.

Run from the repo root:  python3 tools/traffic.py [preview_folder]
Needs: pip install bpy numpy shapely scipy

Metres: x right, y up from the ground, z forward, the middle of the vehicle at z = 0.
Lengths, widths and axles must match src/shared/Traffic/Kinds.luau.
They are seen from outside only, so the glass is dark and there is nothing behind it.
"""
import base64
import os
import sys

import car_export
from shaping import *

OUT = "src/shared/TrafficMesh"
GAP = 0.004
models = {}


class Model:
    def __init__(self, name, front, rear, wheel, track, wide=0.20):
        self.name, self.axles, self.wheel, self.track, self.wide = name, (front, rear), wheel, track, wide
        self.objects = []  # (object, material, whether it hides what lies below its surface)
        self.bed = None
        parts.clear()
        references.clear()
        models[name] = self

    def add(self, obj, material, hides=False):
        """hides: everything below the outer surface (grooves, wheel arches) turns dark."""
        self.objects.append((obj, material, hides))
        return obj

    def shows(self, p):
        """Wheel arches and the pickup's bed are deep, but in plain sight."""
        if self.bed and abs(p.x) < 0.78 and self.bed[0] < p.z < self.bed[1] and p.y > 0.6:
            return True
        return any(math.hypot(p.y - self.wheel - 0.02, p.z - z) < self.wheel + 0.085 for z in self.axles)

    def core(self, half, y0, y1, low, high):
        self.add(box("core", (half * 2, y1 - y0, high - low), (0, (y0 + y1) / 2, (low + high) / 2)), "Trim")

    def close(self):
        """Turns the objects into triangles by material, while their reference surfaces are still known."""
        self.faces = {}
        for obj, material, hides in self.objects:
            if hides:
                # Cutting leaves slivers on nearly flat faces; merge those.
                apply(obj, "DECIMATE", decimate_type="DISSOLVE", angle_limit=math.radians(1.6))
            normals = corner_normals(obj, reach=0.035 if hides else 0.004)
            mesh = obj.data
            mesh.calc_loop_triangles()
            for tri in mesh.loop_triangles:
                if tri.area < 1e-8:
                    continue
                m = material
                if hides:
                    normal = tri.normal
                    _, outward, _, deep = min((r[0].find_nearest(tri.center) for r in references), key=lambda hit: hit[3])
                    on_skin = deep < 0.035 and outward.dot(normal) > 0.75
                    if not on_skin:
                        # A dark core stands behind the gaps, so what is deep inside can go.
                        if hides == "skin" or (deep > 0.03 and not self.shows(tri.center)):
                            continue
                        m = "Trim"
                self.faces.setdefault(m, []).append([(mesh.vertices[v].co.copy(), normals[l]) for v, l in zip(tri.vertices, tri.loops)])
        for obj, _, _ in self.objects:
            bpy.data.objects.remove(obj)
        self.objects = []
        return self


# --- Building blocks ------------------------------------------------------------------------------

def levels(low, high, *middle):
    """Cage stations from z values."""
    return [2 * (z - low) / (high - low) - 1 for z in (low, *middle, high)]


def hull(tail, nose, stations, top, bottom, width, nose_bow=0.20, tail_bow=0.15, lean=0.12, crown=0.05, tuck=0.93, shoulder=0.955):
    """The lower body. top, bottom and width are curves along z."""
    profile = PchipInterpolator([0, 0.14, 0.4, 0.66, 0.88, 1.0], [tuck, 0.972, 0.992, 1.0, 0.985, shoulder])

    def shape(a, b, c):
        z = (c + 1) / 2 * (nose - tail) + tail
        side = abs(a)
        f = max(0.0, (z - nose + 1.2) / 1.2) ** 2.4
        r = max(0.0, (tail + 1.0 - z) / 1.0) ** 2.4
        z_out = z - f * (nose_bow * side ** 2.6 + lean * max(0, b - 0.45) ** 1.4 + 0.08 * max(0, 0.28 - b))
        z_out += r * (tail_bow * side ** 2.8 + 0.05 * max(0, b - 0.55) + 0.14 * max(0, 0.30 - b))
        y0, y1 = bottom(z), top(z) - crown * side ** 2.4
        return a * width(z) * float(profile(b)), y0 + (y1 - y0) * b, z_out

    def crease(p, q, A, B, C):
        along = p[2] != q[2]
        edge = p[0] in (0, A - 1) and q[0] in (0, A - 1)
        if along and edge and p[1] == q[1] == 0:
            return 0.8
        if along and edge and p[1] == q[1] == B - 1:
            return 0.35
        return 0.0

    obj = cage("hull", 7, [0, 0.14, 0.4, 0.68, 0.9, 1.0], levels(tail, nose, *stations), shape, 1, crease)
    remember(obj)
    return obj


def cabin(base_front, base_rear, top_front, top_rear, y0, roof, half0, half1, bow=0.14, crown=0.03):
    def shape(a, b, c):
        side, t = abs(a), (c + 1) / 2
        front = base_front + (top_front - base_front) * b
        rear = base_rear + (top_rear - base_rear) * b ** 0.95
        z = rear + (front - rear) * t
        z -= bow * side ** 2.3 * max(0, c) ** 3 * (1 - 0.3 * b)
        z += bow * 0.7 * side ** 2.3 * max(0, -c) ** 3
        half = half0 + (half1 - half0) * b ** 1.15
        half *= 1 - 0.05 * max(0, -c) ** 2 - 0.05 * max(0, c) ** 2
        return a * half, y0 + (roof - y0) * b - crown * side ** 2.6 * b - 0.02 * c * c * b, z

    obj = cage("cabin", 7, [0, 0.3, 0.65, 0.9, 1.0], [-1, -0.9, -0.55, 0, 0.55, 0.9, 1], shape, 1)
    remember(obj)
    return obj


def both(poly):
    return poly, Polygon([(-x, y) for x, y in poly.exterior.coords])


def inlay(model, solid, poly, axis, low, high, material, gap=0.003):
    """Turns part of a surface into another material, with a fine seam around it."""
    piece = common(solid, prism(poly, axis, low, high), material)
    if len(piece.data.polygons):
        model.add(piece, material, "skin")
    cut(solid, prism(poly.buffer(gap), axis, low, high))


def glaze(model, solid, poly, axis, low, high):
    piece = common(solid, prism(poly, axis, low, high), "pane")
    for v in piece.data.vertices:
        v.co -= v.normal * 0.004
    model.add(piece, "Glass", "skin")
    cut(solid, prism(poly.buffer(0.003), axis, low, high))


def groove(solid, poly, axis, low, high):
    """A panel gap: a thin line around an outline."""
    outer, inner = poly.buffer(GAP), poly.buffer(-GAP)
    ring = prism(outer, axis, low, high)
    cut(ring, prism(inner, axis, low - 1, high + 1))
    cut(solid, ring)


def arches(model, solid, reach=0.42, room=0.055):
    for z in model.axles:
        for side in (-1, 1):
            low, high = (reach, 1.6) if side > 0 else (-1.6, -reach)
            cut(solid, cylinder("arch", model.wheel + room, low, high, "x", (0, model.wheel + 0.02, z), 36))


def side_windows(edge_front, edge_rear, y0, y1, posts=(), pillar=0.09, round_=0.035, post=0.085, last=0.09):
    """Panes between the pillars. The edges are ((z, y), (z, y)) lines of the cabin seen from the side."""
    def at(edge, y):
        (za, ya), (zb, yb) = edge
        return za + (zb - za) * (y - ya) / (yb - ya)

    cuts = [None, *sorted(posts, reverse=True), None]
    for i in range(len(cuts) - 1):
        f0 = at(edge_front, y0) - pillar * 1.5 if cuts[i] is None else cuts[i] - post / 2
        f1 = at(edge_front, y1) - pillar if cuts[i] is None else cuts[i] - post / 2 - 0.01
        r0 = at(edge_rear, y0) + last * 1.3 if cuts[i + 1] is None else cuts[i + 1] + post / 2
        r1 = at(edge_rear, y1) + last if cuts[i + 1] is None else cuts[i + 1] + post / 2 - 0.01
        yield rounded([(f0, y0), (f1, y1), (r1, y1), (r0, y0)], round_)


def mirrors(model, x, y, z, size=(0.17, 0.12, 0.10), material="Paint"):
    for side in (-1, 1):
        model.add(box("mirror", size, (side * (x + size[0] / 2), y, z), 0.028, 3), material)
        model.add(box("arm", (0.08, 0.035, 0.05), (side * (x - 0.01), y - 0.045, z), 0.008, 1), "Trim")
        model.add(box("mirrorglass", (size[0] - 0.035, size[1] - 0.03, 0.006), (side * (x + size[0] / 2), y, z - size[2] / 2 - 0.001), 0.002, 1), "Chrome")


def plates(model, front, rear, y0, y1):
    model.add(box("plate", (0.50, 0.11, 0.012), (0, y0, front), 0.003, 1), "Plate")
    model.add(box("plate", (0.50, 0.11, 0.012), (0, y1, rear), 0.003, 1), "Plate")


def underside(model, half, y, low, high):
    model.add(box("floor", (half * 2, 0.14, high - low), (0, y, (low + high) / 2)), "Trim")


def door(solid, front, rear, y0, y1, x=0.55):
    outline = rounded([(front, y1), (front, y0 + 0.12), (front - 0.08, y0), (rear + 0.06, y0), (rear, y0 + 0.12), (rear, y1)], 0.05)
    for low, high in ((x, 1.6), (-1.6, -x)):
        groove(solid, outline, "x", low, high)


def handles(model, solid_half, y, *zs):
    for z in zs:
        for side in (-1, 1):
            model.add(box("handle", (0.025, 0.028, 0.16), (side * solid_half, y, z), 0.008, 1), "Trim")


# --- Cars -----------------------------------------------------------------------------------------------

def finish_car(m, h, c):
    m.add(h, "Paint", True)
    m.add(c, "Paint", True)
    m.close()


def hatch():
    m = Model("Hatch", 1.26, -1.27, 0.31, 0.75)
    top = curve((-2.0, 0.95), (-1.8, 0.99), (-1.0, 0.985), (-0.3, 0.955), (0.7, 0.965), (1.3, 0.915), (1.7, 0.83), (2.0, 0.70))
    bottom = curve((-2.0, 0.30), (-1.7, 0.22), (1.5, 0.20), (2.0, 0.23))
    width = curve((-2.0, 0.78), (-1.6, 0.85), (-1.2, 0.87), (0, 0.848), (1.2, 0.868), (1.6, 0.85), (2.0, 0.74))
    h = hull(-2.0, 2.0, (-1.94, -1.75, -1.45, -1.27, -1.0, -0.5, 0.1, 0.7, 1.0, 1.26, 1.5, 1.75, 1.93), top, bottom, width, lean=0.18)
    c = cabin(1.04, -1.93, 0.22, -1.42, 0.82, 1.47, 0.775, 0.595)
    arches(m, h)
    front, rear = ((1.04, 0.82), (0.22, 1.47)), ((-1.93, 0.82), (-1.42, 1.47))
    for poly in side_windows(front, rear, 0.985, 1.355, (-0.27, -1.12), last=0.16):
        glaze(m, c, poly, "x", 0.4, 1.2)
        glaze(m, c, poly, "x", -1.2, -0.4)
    glaze(m, c, rounded([(-0.675, 0.99), (0.675, 0.99), (0.525, 1.385), (-0.525, 1.385)], 0.05), "z", 0.05, 1.5)
    glaze(m, c, rounded([(-0.57, 1.05), (0.57, 1.05), (0.47, 1.355), (-0.47, 1.355)], 0.06), "z", -2.3, -1.2)
    for p in both(rounded([(0.44, 0.625), (0.86, 0.68), (0.86, 0.765), (0.52, 0.735)], 0.025)):
        inlay(m, h, p, "z", 1.45, 2.3, "Headlight")
    for n, p in zip(("Right", "Left"), both(rounded([(0.60, 0.43), (0.76, 0.44), (0.76, 0.485), (0.60, 0.475)], 0.015))):
        inlay(m, h, p, "z", 1.5, 2.3, "Indicator" + n)
    for p in both(rounded([(0.58, 0.745), (0.95, 0.745), (0.95, 0.93), (0.66, 0.93)], 0.035)):
        inlay(m, h, p, "z", -2.3, -1.72, "TailLight")
    for n, p in zip(("Right", "Left"), both(rounded([(0.60, 0.69), (0.95, 0.69), (0.95, 0.735), (0.60, 0.735)], 0.012))):
        inlay(m, h, p, "z", -2.3, -1.72, "Indicator" + n)
    inlay(m, h, rounded([(-0.46, 0.30), (0.46, 0.30), (0.40, 0.45), (-0.40, 0.45)], 0.04), "z", 1.6, 2.3, "Trim")
    inlay(m, h, rounded([(-0.38, 0.60), (0.38, 0.60), (0.40, 0.645), (-0.40, 0.645)], 0.015), "z", 1.6, 2.3, "Trim")
    inlay(m, h, rounded([(-0.62, 0.29), (0.62, 0.29), (0.58, 0.40), (-0.58, 0.40)], 0.03), "z", -2.3, -1.6, "Trim")
    door(h, 0.78, -0.25, 0.30, 1.2)
    door(h, -0.25, -0.98, 0.34, 1.2)
    groove(h, rounded([(-0.69, 0.98), (0.69, 0.98), (0.62, 1.80), (-0.62, 1.80)], 0.06), "y", 0.72, 1.3)
    handles(m, 0.862, 0.83, -0.10, -0.83)
    mirrors(m, 0.78, 1.02, 0.66)
    plates(m, 2.0, -2.005, 0.52, 0.62)
    m.core(0.62, 0.30, 0.86, -0.85, 0.85)
    m.core(0.42, 0.30, 0.68, -1.75, 1.68)
    m.core(0.50, 0.80, 1.36, -1.20, 0.25)
    underside(m, 0.44, 0.26, -1.75, 1.75)
    m.add(box("wing", (1.02, 0.03, 0.18), (0, 1.445, -1.49), 0.012, 2), "Paint")
    finish_car(m, h, c)


def sedan():
    m = Model("Sedan", 1.40, -1.38, 0.325, 0.78)
    top = curve((-2.33, 0.955), (-2.12, 1.01), (-1.5, 1.015), (-0.6, 0.965), (0.8, 0.955), (1.5, 0.895), (2.0, 0.805), (2.33, 0.69))
    bottom = curve((-2.33, 0.32), (-2.0, 0.23), (1.8, 0.20), (2.33, 0.23))
    width = curve((-2.33, 0.80), (-1.9, 0.875), (-1.38, 0.903), (0, 0.880), (1.4, 0.903), (1.9, 0.88), (2.33, 0.76))
    h = hull(-2.33, 2.33, (-2.27, -2.05, -1.7, -1.38, -1.05, -0.5, 0.2, 0.8, 1.1, 1.4, 1.7, 2.02, 2.25), top, bottom, width)
    c = cabin(1.02, -1.86, 0.20, -0.95, 0.84, 1.44, 0.79, 0.585)
    arches(m, h)
    front, rear = ((1.02, 0.84), (0.20, 1.44)), ((-1.86, 0.84), (-0.95, 1.44))
    for poly in side_windows(front, rear, 0.985, 1.335, (-0.30,), last=0.27):
        glaze(m, c, poly, "x", 0.4, 1.2)
        glaze(m, c, poly, "x", -1.2, -0.4)
    glaze(m, c, rounded([(-0.69, 0.985), (0.69, 0.985), (0.52, 1.36), (-0.52, 1.36)], 0.05), "z", 0.05, 1.5)
    glaze(m, c, rounded([(-0.56, 1.035), (0.56, 1.035), (0.43, 1.35), (-0.43, 1.35)], 0.06), "z", -2.3, -0.9)
    for p in both(rounded([(0.42, 0.625), (0.92, 0.66), (0.92, 0.735), (0.46, 0.70)], 0.02)):
        inlay(m, h, p, "z", 1.75, 2.6, "Headlight")
    for n, p in zip(("Right", "Left"), both(rounded([(0.60, 0.40), (0.80, 0.41), (0.80, 0.445), (0.60, 0.435)], 0.012))):
        inlay(m, h, p, "z", 1.75, 2.6, "Indicator" + n)
    for p in both(rounded([(0.40, 0.765), (0.95, 0.765), (0.95, 0.885), (0.46, 0.885)], 0.02)):
        inlay(m, h, p, "z", -2.6, -2.02, "TailLight")
    for n, p in zip(("Right", "Left"), both(rounded([(0.52, 0.715), (0.95, 0.715), (0.95, 0.757), (0.52, 0.757)], 0.012))):
        inlay(m, h, p, "z", -2.6, -2.02, "Indicator" + n)
    inlay(m, h, rounded([(-0.36, 0.545), (0.36, 0.545), (0.40, 0.675), (-0.40, 0.675)], 0.03), "z", 1.8, 2.6, "Trim")
    inlay(m, h, rounded([(-0.62, 0.285), (0.62, 0.285), (0.55, 0.395), (-0.55, 0.395)], 0.03), "z", 1.8, 2.6, "Trim")
    inlay(m, h, rounded([(-0.60, 0.29), (0.60, 0.29), (0.56, 0.38), (-0.56, 0.38)], 0.025), "z", -2.6, -1.9, "Trim")
    for y in (0.585, 0.63):
        m.add(box("bar", (0.70, 0.010, 0.02), (0, y, 2.285), 0.003, 1), "Chrome")
    door(h, 0.80, -0.28, 0.30, 1.2)
    door(h, -0.28, -1.09, 0.33, 1.2)
    groove(h, rounded([(-0.72, 0.98), (0.72, 0.98), (0.66, 2.10), (-0.66, 2.10)], 0.06), "y", 0.74, 1.3)
    groove(h, rounded([(-0.66, -1.80), (0.66, -1.80), (0.66, -2.7), (-0.66, -2.7)], 0.05), "y", 0.90, 1.3)
    handles(m, 0.893, 0.835, -0.12, -0.92)
    mirrors(m, 0.80, 1.01, 0.68)
    plates(m, 2.33, -2.335, 0.47, 0.60)
    m.core(0.65, 0.30, 0.86, -0.95, 0.98)
    m.core(0.42, 0.30, 0.66, -2.10, 1.95)
    m.core(0.50, 0.80, 1.33, -0.90, 0.20)
    underside(m, 0.46, 0.26, -2.0, 2.0)
    finish_car(m, h, c)


def suv():
    m = Model("Suv", 1.37, -1.36, 0.365, 0.80, 0.23)
    top = curve((-2.31, 1.03), (-2.1, 1.09), (-0.8, 1.085), (0.7, 1.08), (1.4, 1.03), (1.95, 0.95), (2.31, 0.80))
    bottom = curve((-2.31, 0.42), (-2.0, 0.31), (1.9, 0.29), (2.31, 0.36))
    width = curve((-2.31, 0.83), (-1.9, 0.905), (-1.36, 0.94), (0, 0.91), (1.37, 0.94), (1.9, 0.91), (2.31, 0.80))
    h = hull(-2.31, 2.31, (-2.25, -2.05, -1.7, -1.36, -1.0, -0.5, 0.2, 0.8, 1.05, 1.37, 1.7, 2.0, 2.24), top, bottom, width, lean=0.13)
    c = cabin(1.00, -2.20, 0.34, -1.78, 0.92, 1.68, 0.83, 0.645)
    arches(m, h, room=0.06)
    front, rear = ((1.00, 0.92), (0.34, 1.68)), ((-2.20, 0.92), (-1.78, 1.68))
    for poly in side_windows(front, rear, 1.105, 1.555, (-0.24, -1.20), last=0.15):
        glaze(m, c, poly, "x", 0.4, 1.2)
        glaze(m, c, poly, "x", -1.2, -0.4)
    glaze(m, c, rounded([(-0.72, 1.105), (0.72, 1.105), (0.57, 1.585), (-0.57, 1.585)], 0.05), "z", 0.1, 1.5)
    glaze(m, c, rounded([(-0.58, 1.15), (0.58, 1.15), (0.50, 1.555), (-0.50, 1.555)], 0.06), "z", -2.6, -1.5)
    for p in both(rounded([(0.50, 0.755), (0.96, 0.785), (0.96, 0.855), (0.52, 0.835)], 0.02)):
        inlay(m, h, p, "z", 1.7, 2.6, "Headlight")
    for n, p in zip(("Right", "Left"), both(rounded([(0.62, 0.56), (0.82, 0.57), (0.82, 0.62), (0.62, 0.61)], 0.015))):
        inlay(m, h, p, "z", 1.7, 2.6, "Indicator" + n)
    for p in both(rounded([(0.62, 0.86), (0.98, 0.86), (0.98, 1.04), (0.66, 1.04)], 0.025)):
        inlay(m, h, p, "z", -2.6, -1.98, "TailLight")
    for n, p in zip(("Right", "Left"), both(rounded([(0.62, 0.80), (0.98, 0.80), (0.98, 0.85), (0.62, 0.85)], 0.012))):
        inlay(m, h, p, "z", -2.6, -1.98, "Indicator" + n)
    inlay(m, h, rounded([(-0.44, 0.62), (0.44, 0.62), (0.46, 0.83), (-0.46, 0.83)], 0.05), "z", 1.8, 2.6, "Trim")
    for x in (-0.3, -0.15, 0, 0.15, 0.3):
        m.add(box("slat", (0.022, 0.17, 0.02), (x, 0.725, 2.245 - 0.3 * x * x), 0.004, 1), "Chrome")
    # Dark cladding along the bottom, and roof rails.
    inlay(m, h, Polygon([(-2.6, 0.1), (2.6, 0.1), (2.6, 0.50), (-2.6, 0.50)]), "x", -1.5, 1.5, "Trim", 0.002)
    m.add(box("skid", (0.9, 0.09, 0.05), (0, 0.44, 2.27), 0.02, 2), "Chrome")
    for side in (-1, 1):
        m.add(tube("rail", [(side * 0.60, 1.655, 0.10), (side * 0.60, 1.705, 0.0), (side * 0.60, 1.715, -0.8), (side * 0.60, 1.70, -1.55), (side * 0.59, 1.645, -1.66)], 0.017, 8), "Trim")
    door(h, 0.80, -0.22, 0.42, 1.3)
    door(h, -0.22, -1.03, 0.44, 1.3)
    groove(h, rounded([(-0.76, 0.98), (0.76, 0.98), (0.70, 2.06), (-0.70, 2.06)], 0.06), "y", 0.85, 1.4)
    handles(m, 0.922, 0.965, -0.06, -0.86)
    mirrors(m, 0.84, 1.16, 0.70, (0.18, 0.15, 0.11))
    plates(m, 2.325, -2.32, 0.57, 0.72)
    m.core(0.68, 0.40, 0.98, -0.90, 0.90)
    m.core(0.44, 0.40, 0.78, -2.05, 1.95)
    m.core(0.55, 0.90, 1.57, -1.60, 0.30)
    underside(m, 0.48, 0.36, -2.0, 2.0)
    finish_car(m, h, c)


def pickup():
    m = Model("Pickup", 1.62, -1.58, 0.375, 0.80, 0.24)
    top = curve((-2.62, 1.10), (-0.9, 1.10), (0.8, 1.10), (1.6, 1.07), (2.2, 1.00), (2.62, 0.84))
    bottom = curve((-2.62, 0.50), (-2.2, 0.42), (2.1, 0.36), (2.62, 0.42))
    width = curve((-2.62, 0.88), (-1.58, 0.925), (0, 0.905), (1.62, 0.94), (2.2, 0.915), (2.62, 0.82))
    h = hull(-2.62, 2.62, (-2.58, -2.35, -1.95, -1.58, -1.2, -0.7, 0.1, 0.9, 1.25, 1.62, 1.95, 2.28, 2.55), top, bottom, width, tail_bow=0.03, lean=0.10, crown=0.035)
    c = cabin(1.32, -0.88, 0.68, -0.66, 0.95, 1.79, 0.82, 0.65)
    arches(m, h, room=0.065)
    m.bed = (-2.54, -0.94)
    cut(h, box("bed", (1.52, 0.9, 1.56), (0, 1.12, -1.74)))
    front, rear = ((1.32, 0.95), (0.68, 1.79)), ((-0.88, 0.95), (-0.66, 1.79))
    for poly in side_windows(front, rear, 1.125, 1.655, (0.06,), last=0.11):
        glaze(m, c, poly, "x", 0.4, 1.2)
        glaze(m, c, poly, "x", -1.2, -0.4)
    glaze(m, c, rounded([(-0.72, 1.125), (0.72, 1.125), (0.575, 1.685), (-0.575, 1.685)], 0.05), "z", 0.4, 1.9)
    glaze(m, c, rounded([(-0.60, 1.21), (0.60, 1.21), (0.54, 1.62), (-0.54, 1.62)], 0.05), "z", -1.4, -0.5)
    for p in both(rounded([(0.55, 0.76), (0.98, 0.76), (0.98, 0.905), (0.57, 0.905)], 0.025)):
        inlay(m, h, p, "z", 2.1, 2.9, "Headlight")
    for n, p in zip(("Right", "Left"), both(rounded([(0.58, 0.68), (0.98, 0.68), (0.98, 0.74), (0.58, 0.74)], 0.015))):
        inlay(m, h, p, "z", 2.1, 2.9, "Indicator" + n)
    for p in both(rounded([(0.775, 0.78), (0.98, 0.78), (0.98, 1.03), (0.775, 1.03)], 0.02)):
        inlay(m, h, p, "z", -2.9, -2.45, "TailLight")
    for n, p in zip(("Right", "Left"), both(rounded([(0.775, 0.70), (0.98, 0.70), (0.98, 0.77), (0.775, 0.77)], 0.012))):
        inlay(m, h, p, "z", -2.9, -2.45, "Indicator" + n)
    inlay(m, h, rounded([(-0.50, 0.68), (0.50, 0.68), (0.50, 0.90), (-0.50, 0.90)], 0.04), "z", 2.15, 2.9, "Trim")
    m.add(box("bar", (0.96, 0.035, 0.03), (0, 0.79, 2.565), 0.01, 2), "Chrome")
    m.add(box("bumper", (1.72, 0.17, 0.16), (0, 0.53, 2.53), 0.05, 3), "Trim")
    m.add(box("step", (1.66, 0.13, 0.17), (0, 0.55, -2.62), 0.03, 2), "Chrome")
    groove(h, rounded([(-0.74, 0.60), (0.74, 0.60), (0.74, 1.3), (-0.74, 1.3)], 0.03), "z", -2.9, -2.55)
    door(h, 1.02, 0.07, 0.46, 1.3)
    door(h, 0.07, -0.76, 0.46, 1.3)
    groove(h, rounded([(-0.78, 1.30), (0.78, 1.30), (0.72, 2.36), (-0.72, 2.36)], 0.06), "y", 0.90, 1.4)
    handles(m, 0.918, 0.985, 0.20, -0.62)
    mirrors(m, 0.83, 1.20, 1.04, (0.20, 0.19, 0.11), "Trim")
    m.add(tube("bar", [(-0.70, 1.05, -1.0), (-0.66, 1.62, -0.98), (-0.55, 1.70, -0.98), (0.55, 1.70, -0.98), (0.66, 1.62, -0.98), (0.70, 1.05, -1.0)], 0.03, 10), "Trim")
    plates(m, 2.615, -2.71, 0.53, 0.56)
    m.core(0.68, 0.50, 1.00, -0.85, 1.10)
    m.core(0.44, 0.50, 0.64, -2.45, 1.0)
    m.core(0.44, 0.50, 0.84, 1.0, 2.25)
    m.core(0.55, 0.95, 1.68, -0.55, 0.60)
    underside(m, 0.48, 0.46, -2.3, 2.2)
    finish_car(m, h, c)


def van():
    m = Model("Van", 1.72, -1.46, 0.335, 0.83, 0.21)
    top = curve((-2.55, 1.15), (1.2, 1.15), (1.7, 1.10), (2.2, 0.98), (2.55, 0.80))
    bottom = curve((-2.55, 0.32), (-2.3, 0.26), (2.1, 0.24), (2.55, 0.28))
    width = curve((-2.55, 0.93), (-1.5, 0.972), (0.8, 0.965), (1.72, 0.965), (2.2, 0.93), (2.55, 0.82))
    h = hull(-2.55, 2.55, (-2.51, -2.3, -1.8, -1.46, -1.1, -0.4, 0.4, 1.0, 1.35, 1.72, 2.05, 2.32, 2.5), top, bottom, width, tail_bow=0.03, lean=0.20)
    c = cabin(2.02, -2.525, 1.06, -2.44, 1.0, 2.17, 0.955, 0.80, crown=0.05)
    arches(m, h)
    front = ((2.02, 1.0), (1.06, 2.17))
    glaze(m, c, next(side_windows(front, ((0.42, 1.0), (0.42, 2.17)), 1.16, 1.72, pillar=0.10)), "x", 0.5, 1.3)
    glaze(m, c, next(side_windows(front, ((0.42, 1.0), (0.42, 2.17)), 1.16, 1.72, pillar=0.10)), "x", -1.3, -0.5)
    glaze(m, c, rounded([(-0.81, 1.17), (0.81, 1.17), (0.70, 1.93), (-0.70, 1.93)], 0.06), "z", 0.9, 2.6)
    for x0, x1 in ((-0.74, -0.06), (0.06, 0.74)):
        glaze(m, c, rounded([(x0, 1.25), (x1, 1.25), (x1 * 0.96, 1.78), (x0 * 0.96, 1.78)], 0.05), "z", -2.9, -2.2)
    for p in both(rounded([(0.48, 0.70), (0.94, 0.78), (0.94, 0.90), (0.56, 0.84)], 0.03)):
        inlay(m, h, p, "z", 1.9, 2.8, "Headlight")
    for n, p in zip(("Right", "Left"), both(rounded([(0.66, 0.52), (0.84, 0.53), (0.84, 0.58), (0.66, 0.57)], 0.015))):
        inlay(m, h, p, "z", 1.9, 2.8, "Indicator" + n)
    for p in both(rounded([(0.83, 0.80), (1.02, 0.80), (1.02, 1.10), (0.83, 1.10)], 0.02)):
        inlay(m, h, p, "z", -2.8, -2.42, "TailLight")
    for n, p in zip(("Right", "Left"), both(rounded([(0.83, 0.70), (1.02, 0.70), (1.02, 0.785), (0.83, 0.785)], 0.012))):
        inlay(m, h, p, "z", -2.8, -2.42, "Indicator" + n)
    inlay(m, h, rounded([(-0.42, 0.62), (0.42, 0.62), (0.44, 0.74), (-0.44, 0.74)], 0.03), "z", 2.0, 2.8, "Trim")
    inlay(m, h, Polygon([(-1.2, 0.1), (1.2, 0.1), (1.2, 0.47), (-1.2, 0.47)]), "z", 1.85, 2.8, "Trim", 0.002)
    inlay(m, h, Polygon([(-1.2, 0.1), (1.2, 0.1), (1.2, 0.46), (-1.2, 0.46)]), "z", -2.8, -2.35, "Trim", 0.002)
    # The sliding door, its rail, the front doors and the back doors.
    for solid in (h, c):
        for low, high in ((0.6, 1.3), (-1.3, -0.6)):
            groove(solid, rounded([(0.36, 0.38), (0.36, 2.0), (-0.86, 2.0), (-0.86, 0.38)], 0.05), "x", low, high)
        groove(solid, rounded([(0, 0.52), (0.80, 0.52), (0.72, 2.02), (0, 2.02)], 0.02), "z", -2.9, -2.3)
        groove(solid, rounded([(0, 0.52), (-0.80, 0.52), (-0.72, 2.02), (0, 2.02)], 0.02), "z", -2.9, -2.3)
    door(h, 1.42, 0.42, 0.36, 1.6, 0.6)
    for side in (-1, 1):
        m.add(box("rail", (0.02, 0.03, 1.3), (side * 0.962, 1.20, -1.56), 0.006, 1), "Trim")
        m.add(box("strip", (0.03, 0.09, 2.3), (side * 0.965, 0.60, -0.05), 0.012, 2), "Trim")
    handles(m, 0.972, 0.98, 0.56, 0.20)
    mirrors(m, 0.95, 1.30, 1.42, (0.17, 0.26, 0.12), "Trim")
    plates(m, 2.55, -2.56, 0.50, 0.60)
    m.core(0.74, 0.34, 1.05, -0.98, 1.22)
    m.core(0.50, 0.34, 0.74, -2.42, 2.10)
    m.core(0.70, 1.00, 2.05, -2.35, 0.95)
    underside(m, 0.52, 0.30, -2.3, 2.2)
    finish_car(m, h, c)


# --- Heavy vehicles --------------------------------------------------------------------------------------

def slab(model, low, high, half, y0, y1, material, bevel=0.04):
    return model.add(box("slab", (half * 2, y1 - y0, high - low), (0, (y0 + y1) / 2, (low + high) / 2), bevel, 2), material)


def truck():
    m = Model("Truck", 2.35, -2.10, 0.46, 0.96, 0.27)

    def cab_shape(a, b, c):
        side = abs(a)
        z = 1.78 + (c + 1) / 2 * (3.95 - 1.78)
        f = max(0, c) ** 2.5
        z -= f * (0.16 * side ** 2.8 + 0.34 * max(0, b - 0.42) ** 1.25)
        return a * (1.13 - 0.10 * max(0, b - 0.45) ** 1.3), 0.62 + (2.62 - 0.62) * b - 0.05 * side ** 2.6 * b, z

    cab = cage("cab", 7, [0, 0.1, 0.25, 0.45, 0.7, 0.92, 1], [-1, -0.92, -0.4, 0.2, 0.7, 0.92, 1], cab_shape, 1)
    remember(cab)
    for side in (-1, 1):
        low, high = (0.55, 1.6) if side > 0 else (-1.6, -0.55)
        cut(cab, cylinder("arch", 0.57, low, high, "x", (0, 0.48, 2.35), 36))
    window = rounded([(3.42, 1.60), (3.20, 2.36), (2.30, 2.36), (2.30, 1.52), (3.20, 1.52)], 0.05)
    glaze(m, cab, window, "x", 0.6, 1.4)
    glaze(m, cab, window, "x", -1.4, -0.6)
    glaze(m, cab, rounded([(-0.98, 1.58), (0.98, 1.58), (0.90, 2.40), (-0.90, 2.40)], 0.07), "z", 2.9, 4.2)
    for p in both(rounded([(0.62, 0.86), (1.06, 0.88), (1.06, 1.04), (0.64, 1.02)], 0.03)):
        inlay(m, cab, p, "z", 3.3, 4.2, "Headlight")
    for n, p in zip(("Right", "Left"), both(rounded([(0.92, 1.07), (1.12, 1.07), (1.12, 1.16), (0.92, 1.16)], 0.015))):
        inlay(m, cab, p, "z", 3.3, 4.2, "Indicator" + n)
    inlay(m, cab, rounded([(-0.52, 0.86), (0.52, 0.86), (0.60, 1.34), (-0.60, 1.34)], 0.05), "z", 3.4, 4.2, "Trim")
    for y in (0.98, 1.10, 1.22):
        m.add(box("bar", (1.02, 0.02, 0.03), (0, y, 3.925), 0.005, 1), "Chrome")
    inlay(m, cab, Polygon([(-1.4, 0.4), (1.4, 0.4), (1.4, 0.80), (-1.4, 0.80)]), "z", 2.95, 4.2, "Trim", 0.002)
    door(cab, 3.12, 2.10, 0.98, 2.44, 0.7)
    handles(m, 1.128, 1.40, 2.26)
    m.core(0.92, 1.10, 2.45, 1.85, 3.30)
    m.core(0.52, 0.72, 1.40, 1.85, 3.60)
    m.add(cab, "Paint", True)
    mirrors(m, 1.10, 1.95, 3.36, (0.16, 0.42, 0.12), "Trim")
    # The box: white panels, metal corner posts, roll-up door.
    slab(m, -3.92, 1.66, 1.17, 0.96, 3.28, "Cargo", 0.02)
    for side in (-1, 1):
        for z in (-3.90, 1.64):
            m.add(box("post", (0.07, 2.34, 0.07), (side * 1.15, 2.12, z), 0.012, 1), "Chrome")
        for y in (0.98, 3.26):
            m.add(box("edge", (0.06, 0.07, 5.58), (side * 1.155, y, -1.13), 0.012, 1), "Chrome")
        m.add(box("guard", (0.04, 0.28, 2.1), (side * 1.05, 0.62, 0.30), 0.01, 1), "Trim")
        m.add(box("rail", (0.09, 0.22, 7.0), (side * 0.42, 0.78, -0.35), 0.01, 1), "Trim")
        m.add(box("flap", (0.50, 0.42, 0.03), (side * 0.90, 0.40, -2.68), 0.01, 1), "Trim")
        n = "Right" if side > 0 else "Left"
        m.add(box("tail", (0.34, 0.12, 0.05), (side * 0.88, 0.80, -3.93), 0.012, 1), "TailLight")
        m.add(box("tail", (0.14, 0.12, 0.05), (side * 0.62, 0.80, -3.93), 0.012, 1), "Indicator" + n)
    for i in range(7):
        m.add(box("slat", (1.98, 0.285, 0.03), (0, 1.17 + i * 0.30, -3.925), 0.01, 1), "Cargo")
    m.add(box("bumper", (2.2, 0.13, 0.10), (0, 0.62, -3.86), 0.02, 1), "Trim")
    m.add(cylinder("tank", 0.27, 0.55, 1.05, "x", (0, 0.62, 1.30), 20, 0.02), "Chrome")
    m.add(box("deflector", (1.7, 0.42, 0.7), (0, 2.80, 2.35), 0.12, 3), "Paint")
    slab(m, 1.6, 1.85, 0.9, 0.7, 2.3, "Trim", 0.01)
    plates(m, 3.955, -3.90, 0.70, 0.70)
    m.close()


def bus():
    m = Model("Bus", 2.75, -2.95, 0.48, 1.03, 0.29)

    def shape(a, b, c):
        side = abs(a)
        z = c * 5.3
        z -= max(0, c) ** 14 * (0.22 * side ** 3 + 0.20 * max(0, b - 0.3) ** 1.4) - max(0, -c) ** 14 * (0.10 * side ** 3 + 0.06 * max(0, b - 0.5))
        return a * (1.25 - 0.07 * max(0, b - 0.55) ** 1.5), 0.34 + (2.98 - 0.34) * b - 0.07 * side ** 3 * b, z

    body = cage("bus", 7, [0, 0.06, 0.25, 0.5, 0.8, 0.95, 1], [-1, -0.985, -0.94, -0.6, -0.2, 0.2, 0.6, 0.94, 0.985, 1], shape, 1)
    remember(body)
    arches(m, body, 0.6, 0.07)
    # A band of dark glass with thin posts, and doors on the left. BusRight is the mirror image.
    z = 4.72
    for i in range(6):
        w = 1.50
        pane = rounded([(z, 1.28), (z, 2.42), (z - w, 2.42), (z - w, 1.28)], 0.05)
        glaze(m, body, pane, "x", 0.9, 1.6)
        if i not in (0, 3):
            glaze(m, body, pane, "x", -1.6, -0.9)
        else:
            for k in (0, 1):
                a, b = z - k * 0.76, z - k * 0.76 - 0.72
                leaf = rounded([(a, 0.52), (a, 2.42), (b, 2.42), (b, 0.52)], 0.05)
                glaze(m, body, leaf, "x", -1.6, -0.9)
        z -= w + 0.07
    glaze(m, body, rounded([(-1.10, 1.18), (1.10, 1.18), (1.04, 2.38), (-1.04, 2.38)], 0.09), "z", 4.7, 5.6)
    glaze(m, body, rounded([(-0.98, 1.60), (0.98, 1.60), (0.94, 2.40), (-0.94, 2.40)], 0.08), "z", -5.6, -5.0)
    inlay(m, body, rounded([(-0.86, 2.47), (0.86, 2.47), (0.82, 2.77), (-0.82, 2.77)], 0.04), "z", 4.7, 5.6, "Trim")
    for p in both(rounded([(0.72, 0.72), (1.14, 0.74), (1.14, 0.90), (0.76, 0.88)], 0.04)):
        inlay(m, body, p, "z", 4.6, 5.6, "Headlight")
    for n, p in zip(("Right", "Left"), both(rounded([(0.50, 0.74), (0.68, 0.74), (0.72, 0.87), (0.54, 0.87)], 0.02))):
        inlay(m, body, p, "z", 4.6, 5.6, "Indicator" + n)
    for p in both(rounded([(0.98, 1.00), (1.16, 1.00), (1.16, 1.42), (0.98, 1.42)], 0.03)):
        inlay(m, body, p, "z", -5.6, -5.0, "TailLight")
    for n, p in zip(("Right", "Left"), both(rounded([(0.98, 0.80), (1.16, 0.80), (1.16, 0.97), (0.98, 0.97)], 0.02))):
        inlay(m, body, p, "z", -5.6, -5.0, "Indicator" + n)
    inlay(m, body, Polygon([(-6, 0.2), (6, 0.2), (6, 0.50), (-6, 0.50)]), "x", -1.6, 1.6, "Trim", 0.002)
    inlay(m, body, rounded([(-0.80, 0.62), (0.80, 0.62), (0.80, 1.42), (-0.80, 1.42)], 0.04), "z", -5.6, -5.15, "Trim")
    m.core(1.10, 1.20, 2.75, -5.05, 4.85)
    m.core(0.62, 0.42, 1.25, -5.05, 4.85)
    m.core(1.10, 0.42, 1.25, -2.25, 2.05)
    m.add(body, "Paint", True)
    m.add(box("roof", (1.7, 0.18, 2.6), (0, 3.02, -1.2), 0.06, 3), "Cargo")
    m.add(box("roof", (1.5, 0.14, 1.4), (0, 3.00, 2.6), 0.05, 3), "Cargo")
    mirrors(m, 1.17, 2.15, 5.22, (0.16, 0.38, 0.12), "Trim")
    plates(m, 5.30, -5.31, 0.56, 0.56)
    m.close()


def mirrored(name, new):
    """The same vehicle for the other side of the road."""
    old = models[name]
    m = Model(new, *old.axles, old.wheel, old.track, old.wide)
    m.faces = {}
    for material, faces in old.faces.items():
        swapped = material.replace("Left", "#").replace("Right", "Left").replace("#", "Right")
        m.faces[swapped] = [[(Vector((-c.x, c.y, c.z)), Vector((-n.x, n.y, n.z))) for c, n in reversed(tri)] for tri in faces]


def taxi_sign():
    """Stands on the roof of a taxi."""
    m = Model("TaxiSign", 0, 0, 0, 0)
    m.add(box("sign", (0.52, 0.15, 0.16), (0, 1.515, -0.30), 0.035, 3), "TaxiLamp")
    m.add(box("foot", (0.34, 0.03, 0.12), (0, 1.435, -0.30), 0.008, 1), "Trim")
    m.close()


def wheel(name, rim):
    """A wheel of radius 1 and width 1; the game scales it. Its outer face looks towards +x."""
    m = Model(name, 0, 0, 0, 0)
    w = 0.5
    tire = lathe("tire", [(0.66, -w + 0.06), (0.75, -w), (0.92, -w + 0.03), (1.0, -w + 0.20), (1.0, w - 0.20), (0.92, w - 0.03), (0.75, w), (0.66, w - 0.06)], "x", (0, 0, 0), 28, closed=True)
    m.add(tire, "Rubber")
    if rim == "Car":
        m.add(lathe("rim", [(0.69, w - 0.05), (0.69, w - 0.12), (0.61, w - 0.20), (0.60, -w + 0.1), (0.64, -w + 0.1), (0.64, w - 0.05)], "x", (0, 0, 0), 28, closed=True), "Alloy")
        for k in range(5):
            spoke = prism(Polygon([(-0.10, 0.10), (0.10, 0.10), (0.15, 0.64), (0.03, 0.655), (0, 0.45), (-0.03, 0.655), (-0.15, 0.64)]), "x", w - 0.34, w - 0.16, "s")
            spoke.data.transform(Matrix.Rotation(2 * math.pi * k / 5, 4, "X"))
            m.add(spoke, "Alloy")
        m.add(cylinder("hub", 0.17, w - 0.34, w - 0.14, "x", (0, 0, 0), 16, 0.02), "Alloy")
        m.add(cylinder("back", 0.62, -0.05, 0.0, "x", (0, 0, 0), 24), "Trim")
    else:
        m.add(lathe("rim", [(0.70, w - 0.03), (0.70, w - 0.10), (0.60, w - 0.14), (0.54, 0.05), (0.28, 0.10), (0.26, w - 0.16), (0.001, w - 0.14), (0.001, 0.0), (0.62, -0.02)], "x", (0, 0, 0), 28), "Alloy")
        for k in range(8):
            a = 2 * math.pi * k / 8
            m.add(cylinder("nut", 0.035, 0.06, 0.16, "x", (0, 0.39 * math.cos(a), 0.39 * math.sin(a)), 6), "Chrome")
    m.close()


# --- Writing ------------------------------------------------------------------------------------------------

car_export.COLORS.update({
    "PaintDark": ((0.03, 0.03, 0.03), 0.4, 0.0), "Glass": ((0.012, 0.016, 0.02), 0.06, 0.0), "Cargo": ((0.72, 0.72, 0.70), 0.45, 0.0), "TaxiLamp": ((0.95, 0.85, 0.45), 0.4, 0.0),
    "Plate": ((0.80, 0.80, 0.76), 0.5, 0.0), "Rubber": ((0.02, 0.02, 0.021), 0.85, 0.0),
    "TailLight": ((0.35, 0.01, 0.015), 0.15, 0.0), "IndicatorLeft": ((0.75, 0.28, 0.03), 0.2, 0.0), "IndicatorRight": ((0.75, 0.28, 0.03), 0.2, 0.0),
})


def write():
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        os.remove(os.path.join(OUT, f))
    total = 0
    for name, m in models.items():
        lines, count = [], 0
        for material, faces in sorted(m.faces.items()):
            data, _, n = car_export.encode(faces)
            count += n
            lines.append(f'\t{material} = "{base64.b64encode(bytes(data)).decode()}",\n')
        body = "return {\n" + "".join(lines) + "}\n"
        assert len(body) < 195000, (name, len(body))
        with open(f"{OUT}/{name}.luau", "w") as f:
            f.write(body)
        total += count
        points = [co for faces in m.faces.values() for tri in faces for co, _ in tri]
        size = [max(p[i] for p in points) - min(p[i] for p in points) for i in range(3)]
        print(f"{name:10} {count:6} triangles {len(m.faces)} materials {len(body) // 1024:4} KB  {size[2]:.2f} x {size[0]:.2f} x {size[1]:.2f} m")
    with open(f"{OUT}/Manifest.luau", "w") as f:
        f.write("--!strict\n-- Written by tools/traffic.py. Half the track and the width of the tires, in metres.\nreturn {\n")
        for name, m in models.items():
            if m.wheel:
                f.write(f"\t{name} = {{ track = {m.track:g}, tire = {m.wide:g} }},\n")
        f.write("} :: { [string]: { track: number, tire: number } }\n")
    print("total", total)


def preview(folder):
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 1500, 720
    scene.view_settings.view_transform = "AgX"
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)  # what was used for cutting
    up = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    materials = {}

    def material(name, color=None):
        key = (name, color)
        if key not in materials:
            base, rough, metal = car_export.COLORS[name]
            m = bpy.data.materials.new(name)
            m.use_nodes = True
            b = m.node_tree.nodes["Principled BSDF"]
            b.inputs["Base Color"].default_value = (*(color or base), 1)
            b.inputs["Roughness"].default_value = rough
            b.inputs["Metallic"].default_value = metal
            if name == "Paint":
                b.inputs["Coat Weight"].default_value = 0.6
            materials[key] = m
        return materials[key]

    def show(model, place, paint=None):
        for name, faces in model.faces.items():
            mesh = bpy.data.meshes.new("p")
            mesh.from_pydata([c[0] for t in faces for c in t], [], [(i, i + 1, i + 2) for i in range(0, len(faces) * 3, 3)])
            mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
            mesh.normals_split_custom_set([c[1] for t in faces for c in t])
            mesh.materials.append(material(name, paint if name == "Paint" else None))
            obj = bpy.data.objects.new("p", mesh)
            obj.matrix_world = up @ place
            scene.collection.objects.link(obj)

    row = [("Bus", (0.05, 0.18, 0.36)), ("Truck", (0.45, 0.07, 0.05)), ("Van", (0.62, 0.62, 0.60)), ("Pickup", (0.05, 0.09, 0.15)),
           ("Suv", (0.18, 0.20, 0.17)), ("Sedan", (0.42, 0.43, 0.45)), ("Hatch", (0.55, 0.20, 0.03)), ]
    x = 0
    spots = {}
    for name, paint in row:
        m = models[name]
        x += 3.6
        spots[name] = x
        at = Matrix.Translation((x, 0, 0))
        show(m, at, paint)
        big = name in ("Truck", "Bus")
        for z in m.axles:
            for side in (-1, 1):
                place = at @ Matrix.Translation((side * m.track, m.wheel, z))
                if side < 0:
                    place = place @ Matrix.Rotation(math.pi, 4, "Y")
                show(models["WheelTruck" if big else "WheelCar"], place @ Matrix.Diagonal((m.wide, m.wheel, m.wheel, 1)))
    show(models["TaxiSign"], Matrix.Translation((spots["Sedan"], 0, 0)))
    ground = bpy.data.meshes.new("g")
    ground.from_pydata([(-90, -90, 0), (90, -90, 0), (90, 90, 0), (-90, 90, 0)], [], [(0, 1, 2, 3)])
    ground.materials.append(material("Carpet", (0.13, 0.13, 0.135)))
    scene.collection.objects.link(bpy.data.objects.new("g", ground))
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.63, 0.75, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.8
    scene.world = world
    sun = bpy.data.lights.new("s", "SUN")
    sun.energy, sun.angle = 3.2, 0.03
    so = bpy.data.objects.new("s", sun)
    so.rotation_euler = (math.radians(50), 0, math.radians(150))
    scene.collection.objects.link(so)
    cam = bpy.data.cameras.new("c")
    co = bpy.data.objects.new("c", cam)
    scene.collection.objects.link(co)
    scene.camera = co

    def shot(name, eye, look, lens):
        a, b = up @ Vector(eye), up @ Vector(look)
        co.location = a
        co.rotation_euler = (b - a).to_track_quat("-Z", "Y").to_euler()
        cam.lens = lens
        scene.render.filepath = os.path.join(folder, name + ".png")
        bpy.ops.render.render(write_still=True)

    wanted = os.environ.get("SHOTS", "traffic_front,traffic_rear").split(",")
    if "traffic_front" in wanted:
        shot("traffic_front", (26.5, 5.2, 15.5), (15.0, 0.6, 0.6), 36)
    if "traffic_rear" in wanted:
        shot("traffic_rear", (26.5, 4.6, -15.0), (15.0, 0.6, -0.4), 36)
    for name in spots:
        if name in wanted:
            shot(name, (spots[name] + 4.2, 1.7, 7.4 if name not in ("Bus", "Truck") else 11), (spots[name], 0.75, 0.3), 42)


if __name__ == "__main__":
    for make in (hatch, sedan, suv, pickup, van, truck, bus, taxi_sign):
        make()
    mirrored("Bus", "BusRight")
    wheel("WheelCar", "Car")
    wheel("WheelTruck", "Truck")
    write()
    if len(sys.argv) > 1:
        preview(sys.argv[1])
