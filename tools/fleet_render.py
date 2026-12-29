"""Pictures of a car straight from its finished modules, borrowed parts and all.
python3 tools/fleet_render.py hatch folder    FIT=... SHOTS=front,rear,side,open,seat,tow
TRAILER=trailer.boat hangs one behind it."""
import base64
import json
import math
import os
import re
import struct
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import bpy
from mathutils import Matrix, Vector
from car_export import COLORS

TURN = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


def decode(folder, name):
    data = base64.b64decode(open(f"src/shared/{folder}/{name}.luau").read().split('"')[1])
    corners, count, *box = struct.unpack_from("<II6f", data)
    low, size = box[:3], box[3:]
    points = [tuple(low[k] + v / 65535 * size[k] for k, v in enumerate(struct.unpack_from("<3H", data, 32 + i * 6))) for i in range(corners)]
    at = 32 + corners * 6
    normals = [struct.unpack_from("<3b", data, at + i * 3) for i in range(corners)]
    at += corners * 3
    faces = [struct.unpack_from("<3H", data, at + i * 6) for i in range(count)]
    return points, normals, faces


def run(name, folder, out, pivots=None, spec=None, *_):
    from fleet_specs import SPECS
    S = spec or SPECS[name]
    scene = bpy.data.scenes.new("fleet")
    mats = {}
    color = tuple(c / 255 for c in S.get("show", (170, 30, 30)))
    for key, (c, rough, metal) in {**COLORS, "Marker": ((0.7, 0.25, 0.02), 0.2, 0)}.items():
        m = bpy.data.materials.new(key)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*(tuple(v ** 2.2 for v in color) if key == "Paint" else c), 1)
        b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = rough, metal
        if key == "Paint":
            b.inputs["Coat Weight"].default_value = 0.5
        if key == "Glass":
            b.inputs["Alpha"].default_value = 0.42
        mats[key] = m
    skin = os.environ.get("WRAP")  # a picture that fleet_livery.py wrote, laid on as the game does it
    if skin:
        image = bpy.data.images.load(os.path.abspath(skin))
        node = mats["Paint"].node_tree.nodes.new("ShaderNodeTexImage")
        node.image = image
        mats["Paint"].node_tree.links.new(node.outputs[0], mats["Paint"].node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    text = open(f"src/shared/{folder}/Manifest.luau").read()
    pivot = {m[1]: tuple(float(v) for v in m[2].split(",")) for m in re.finditer(r"(\w+) = vector.create\(([^)]+)\),\n", text)}
    data = json.load(open(f"tools/.fleet/{name}.json"))
    fit = set(os.environ.get("FIT", S["stock"]).split(","))
    if "panel.cut" not in fit:
        fit.add("panel.whole")
    fit.add("plate.front")
    groups = {}
    for m in re.finditer(r'\{ name = "([^"]+)", group = "([^"]+)", material = "([^"]+)"(?:, option = "([^"]+)")?(?:, from = "([^"]+)", mesh = "([^"]+)")?(?:, size = vector.create\(([^)]+)\))?(?:, move = vector.create\(([^)]+)\))?(, turned = true)? \}', text):
        full, group, material, option, source, mesh, size, move, turned = m.groups()
        if (option and option not in fit) or (os.environ.get("NOGLASS") and material == "Glass"):
            continue
        points, normals, faces = decode(source or folder, mesh or full)
        s = [float(v) for v in size.split(",")] if size else (1, 1, 1)
        t = [float(v) for v in move.split(",")] if move else (0, 0, 0)
        if turned:
            points, normals = [(-p[0], p[1], -p[2]) for p in points], [(-n[0], n[1], -n[2]) for n in normals]
        points = [(p[0] * s[0] + t[0], p[1] * s[1] + t[1], -p[2] * s[2] + t[2]) for p in points]
        me = bpy.data.meshes.new("p")
        me.from_pydata(points, [], [(a, c, b) for a, b, c in faces])
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        me.normals_split_custom_set_from_vertices([Vector((n[0], n[1], -n[2])).normalized() for n in normals])
        me.materials.append(mats[material])
        if skin and material == "Paint":
            layer = me.uv_layers.new()
            low, high = data["low"], data["high"]
            span = [h - l for l, h in zip(low, high)]
            k = min(1024 / span[2], 1024 / (span[1] * 3 + span[0]), 1024 / (span[0] * 2)) * 0.985
            long_, wide, tall = int(span[2] * k), int(span[0] * k), int(span[1] * k)
            at = [(1, 1), (1, tall + 3), (1, tall * 2 + 5), (1, tall * 2 + wide + 7), (wide + 3, tall * 2 + wide + 7)]
            for poly in me.polygons:
                n = [sum(normals[i][j] for i in poly.vertices) for j in range(3)]
                size_ = math.sqrt(sum(v * v for v in n)) or 1
                n = [v / size_ for v in n]
                view = 2 if n[1] > 0.62 else (0 if n[0] < 0 else 1) if abs(n[0]) * 1.15 > abs(n[2]) else (3 if n[2] < 0 else 4)
                for loop in poly.loop_indices:
                    x, y, z = points[me.loops[loop].vertex_index]
                    x, y, z = (max(l, min(h, v)) for v, l, h in zip((x, y, -z), low, high))
                    u, v = at[view]
                    a, b = (z - low[2], high[1] - y) if view < 2 else (z - low[2], x - low[0]) if view == 2 else (x - low[0], high[1] - y)
                    layer.data[loop].uv = ((u + a * k) / 1024, 1 - (v + b * k) / 1024)
        places = [Matrix.Identity(4)]
        if group in ("Wheel", "Caliper"):
            places = [Matrix.Translation((side * S["track"], S["wheel_y"], z)) @ (Matrix.Rotation(math.pi, 4, "Y") if side < 0 else Matrix.Identity(4)) for z in S["axles"] for side in (-1, 1)]
        elif group == "Driver":
            places = [Matrix.Translation((data["driver"], 0, 0))]
        elif group == "SteeringWheel":
            w = data["wheelAt"]
            places = [Matrix.Translation((data["driver"], w[1], -w[2])) @ Matrix.Rotation(0.38, 4, "X")]
        elif group.startswith("Needle"):
            p = pivot[group]
            places = [Matrix.Translation((data["driver"] + p[0], p[1], p[2])) @ Matrix.Rotation(0.2, 4, "X")]
        for place in places:
            o = bpy.data.objects.new("p", me)
            o.matrix_world = TURN @ place
            scene.collection.objects.link(o)
            groups.setdefault(group, []).append((o, place))
    towed = os.environ.get("TRAILER")
    if towed:
        entry = re.search(r'id = "%s"(.*?)\n\t\}' % re.escape(towed), open("src/shared/Garage/Trailers.luau").read(), re.S)[1]
        size_of = lambda key: float(re.search(r"\b" + key + r" = ([\d.]+)", entry)[1])
        hubs = [float(v) for v in re.search(r"hubs = \{ ([^}]+) \}", entry)[1].split(",")]
        big = "isSemi = true" in entry
        behind = -1.72 if big else float(re.search(name + r" = \{.*?hitch = \{ [\d.]+, ([-\d.]+)", open("src/shared/Garage/Fleet.luau").read(), re.S)[1])
        for key, (c, rough, metal) in {"WoodDark": ((0.25, 0.16, 0.08), 0.8, 0), "Wood": ((0.42, 0.28, 0.16), 0.8, 0), "BoatWhite": ((0.8, 0.8, 0.77), 0.2, 0), "Rust": ((0.22, 0.09, 0.05), 0.9, 0), "Accent": ((0.03, 0.03, 0.035), 0.5, 0)}.items():
            m = mats["Metal"].copy()
            b = m.node_tree.nodes["Principled BSDF"]
            b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = (*c, 1), rough, metal
            mats[key] = m
        kind = {"trailer.utility": "utility", "trailer.boat": "boat", "trailer.box": "box", "trailer.carrier": "carrier", "semi.flat": "flat", "semi.box": "semibox", "semi.tank": "tank"}[towed]
        for m in re.finditer(r'\{ name = "([^"]+)", group = "([^"]+)", material = "([^"]+)"(?:, from = "([^"]+)", mesh = "([^"]+)")?(?:, size = vector.create\(([^)]+)\))?(?:, move = vector.create\(([^)]+)\))?(, turned = true)? \}', open("src/shared/TrailerMesh/Manifest.luau").read()):
            full, group, material, source, mesh, size, move, turned = m.groups()
            isWheel = group == ("WheelBig" if big else "WheelSmall")
            if group != kind and not isWheel:
                continue
            points, normals, faces = decode(source or "TrailerMesh", mesh or full)
            s = [float(v) for v in size.split(",")] if size else (1, 1, 1)
            t = [float(v) for v in move.split(",")] if move else (0, 0, 0)
            if turned:
                points, normals = [(-p[0], p[1], -p[2]) for p in points], [(-n[0], n[1], -n[2]) for n in normals]
            points = [(p[0] * s[0] + t[0], p[1] * s[1] + t[1], -p[2] * s[2] + t[2]) for p in points]
            me = bpy.data.meshes.new("p")
            me.from_pydata(points, [], [(a, c, b) for a, b, c in faces])
            me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
            me.normals_split_custom_set_from_vertices([Vector((n[0], n[1], -n[2])).normalized() for n in normals])
            me.materials.append(mats[material])
            base = Matrix.Translation((0, 0, behind))
            places = [base]
            if isWheel:
                k = size_of("wheel") / (0.5 if big else 0.3)
                places = [base @ Matrix.Translation((side * size_of("track") / 2, size_of("wheel"), z)) @ (Matrix.Rotation(math.pi, 4, "Y") if side < 0 else Matrix.Identity(4)) @ Matrix.Scale(k, 4) for z in hubs for side in (-1, 1)]
            for place in places:
                o = bpy.data.objects.new("p", me)
                o.matrix_world = TURN @ place
                scene.collection.objects.link(o)
    ground = bpy.data.meshes.new("g")
    ground.from_pydata([(-40, -40, 0), (40, -40, 0), (40, 40, 0), (-40, 40, 0)], [], [(0, 1, 2, 3)])
    g = bpy.data.materials.new("g")
    g.use_nodes = True
    g.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.16, 0.16, 0.165, 1)
    ground.materials.append(g)
    isCutout = os.environ.get("CUTOUT") is not None  # the car alone, on nothing
    if not isCutout:
        scene.collection.objects.link(bpy.data.objects.new("g", ground))
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.62, 0.72, 1)
    scene.world = world
    sun = bpy.data.lights.new("s", "SUN")
    sun.energy, sun.angle = 3.2, 0.05
    so = bpy.data.objects.new("s", sun)
    so.rotation_euler = (math.radians(48), 0, math.radians(150))
    scene.collection.objects.link(so)
    cam = bpy.data.cameras.new("c")
    co = bpy.data.objects.new("c", cam)
    scene.collection.objects.link(co)
    scene.camera = co
    scene.render.engine = "CYCLES"
    scene.cycles.samples = int(os.environ.get("SAMPLES", "10"))
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 800, 450
    scene.view_settings.view_transform = "Standard" if isCutout else "AgX"
    scene.render.film_transparent = isCutout

    def pose(group, angle, axis):
        p = Vector(pivot[group])
        for obj, place in groups.get(group, []):
            obj.matrix_world = TURN @ Matrix.Translation(p) @ Matrix.Rotation(math.radians(angle), 4, axis) @ Matrix.Translation(-p) @ place

    far, mid = S.get("render_far", 1.0), S.get("render_mid", 0.55)
    def shot(tag, eye, look, lens=50):
        a, b = TURN @ Vector(eye), TURN @ Vector(look)
        co.location, co.rotation_euler, cam.lens = a, (b - a).to_track_quat("-Z", "Y").to_euler(), lens
        scene.render.filepath = os.path.join(out, f"{name}_{tag}.png")
        bpy.ops.render.render(write_still=True, scene=scene.name)
    wanted = os.environ.get("SHOTS", "front,rear,side,open").split(",")
    if "tow" in wanted and towed:
        tail = size_of("tail") - behind
        shot("tow", (-3.5 - tail * 0.85, 1.6 + tail * 0.18, -tail * 0.95), (0, 0.9 if not big else 1.6, 1.4 - tail * 0.5), 34)
        shot("hook", (-2.2, 1.5, behind - 2.4), (0, 0.6, behind), 40)
    if "side" in wanted:
        shot("side", (8 * far, 1.1, 0.0), (0, mid + 0.05, 0.0), 50)
    if "front" in wanted:
        shot("front", (3.7 * far, 1.6 * far, 5.1 * far), (0, mid, 0.15))
    if "rear" in wanted:
        shot("rear", (-3.7 * far, 1.8 * far, -5.1 * far), (0, mid, -0.1))
    if "seat" in wanted:
        e = data["eye"]
        shot("seat", (data["driver"], e[1], -e[2]), (data["driver"] - 0.08, e[1] - 0.12, -e[2] + 1), 17)
    if "dash" in wanted:  # down through the windscreen, then in through the open door, then at the cage from behind
        e = data["eye"]
        shot("dash", (1.3, e[1] + 0.75, -e[2] + 2.9), (0, e[1] - 0.12, -e[2] + 0.35), 50)
        shot("close", (-0.9, e[1] + 0.45, -e[2] + 2.2), (0.15, e[1] - 0.25, -e[2] + 0.5), 40)
        shot("back", (1.2, e[1] + 0.8, -e[2] - 3.0), (0, e[1] - 0.2, -e[2] - 1.0), 42)
        pose("DoorRight", -62, "Y")
        shot("door", (2.9 * far, e[1] + 0.35, -e[2] + 0.9), (0.2, e[1] - 0.25, -e[2] - 0.1), 34)
        shot("cage", (-1.9, e[1] + 0.95, -e[2] - 3.4), (0.1, e[1] - 0.2, -e[2] - 0.7), 42)
    if "open" in wanted:
        pose("DoorRight", -58, "Y"); pose("DoorLeft", 58, "Y")
        pose("Hood", S.get("hood_open", -50), "X"); pose("Boot", S.get("boot_open", 60), S.get("boot_axis", "X"))
        shot("open", (4.0 * far, 2.6 * far, 4.4 * far), (0, mid, 0.1))
        shot("back", (-3.0 * far, 2.5 * far, -4.8 * far), (0, mid, -0.5))


if __name__ == "__main__":
    run(sys.argv[1], sys.argv[1].capitalize() + "Mesh", sys.argv[2])
