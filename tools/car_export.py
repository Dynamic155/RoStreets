"""Writes the car's meshes as Luau modules and, on request, renders previews of them."""
import base64
import math
import os
import struct

import bpy
from mathutils import Matrix, Vector

OUT = "src/shared/CarMesh"
STUD = 0.28
MAX_TRIANGLES = 5000  # small enough to bend quickly in a crash
COLORS = {
    "PlasticGloss": ((0.014, 0.013, 0.016), 0.18, 0.0), "InteriorMid": ((0.075, 0.072, 0.082), 0.6, 0), "SeatAccent": ((0.16, 0.145, 0.17), 0.85, 0),
    "Glow": ((0.95, 0.25, 0.60), 0.5, 0), "GaugeMark": ((0.95, 0.90, 0.95), 0.5, 0), "Screen": ((0.28, 0.10, 0.36), 0.2, 0), "Decal": ((0.80, 0.26, 0.48), 0.5, 0), "Film": ((0.80, 0.26, 0.48), 0.5, 0),
    "Banner": ((0.012, 0.011, 0.014), 0.3, 0), "Plush": ((0.85, 0.80, 0.83), 0.95, 0), "Rim": ((0.42, 0.42, 0.44), 0.3, 0.7), "Burnt": ((0.16, 0.11, 0.21), 0.28, 0.9), "Bottle": ((0.02, 0.10, 0.42), 0.25, 0.3),
    "Paint": ((0.62, 0.03, 0.05), 0.22, 0.0), "PaintDark": ((0.30, 0.015, 0.025), 0.4, 0.0), "Glass": ((0.03, 0.04, 0.05), 0.03, 0.0),
    "Trim": ((0.012, 0.012, 0.013), 0.8, 0), "Plastic": ((0.03, 0.03, 0.032), 0.55, 0), "Chrome": ((0.75, 0.75, 0.77), 0.12, 1),
    "Interior": ((0.05, 0.05, 0.055), 0.6, 0), "Carpet": ((0.03, 0.03, 0.034), 0.95, 0), "Seat": ((0.12, 0.11, 0.10), 0.8, 0),
    "Gauge": ((0.8, 0.8, 0.75), 0.5, 0), "Metal": ((0.45, 0.45, 0.47), 0.4, 1), "Alloy": ((0.62, 0.63, 0.65), 0.25, 0.9),
    "Rubber": ((0.02, 0.02, 0.021), 0.85, 0), "Accent": ((0.72, 0.18, 0.38), 0.3, 0), "Plate": ((0.8, 0.8, 0.78), 0.5, 0),
    "TailLight": ((0.45, 0.01, 0.015), 0.1, 0), "IndicatorLeft": ((0.7, 0.25, 0.02), 0.1, 0), "IndicatorRight": ((0.7, 0.25, 0.02), 0.1, 0),
    "ReverseLight": ((0.75, 0.75, 0.75), 0.1, 0), "Headlight": ((0.85, 0.87, 0.9), 0.05, 0),
    # Toys and stickers, see extras.py.
    "White": ((0.80, 0.79, 0.75), 0.5, 0), "Pink": ((0.86, 0.30, 0.46), 0.5, 0), "Red": ((0.55, 0.02, 0.02), 0.35, 0), "Yellow": ((0.88, 0.58, 0.04), 0.4, 0), "Orange": ((0.82, 0.22, 0.02), 0.5, 0),
    "Green": ((0.16, 0.45, 0.09), 0.7, 0), "Purple": ((0.26, 0.09, 0.50), 0.7, 0), "Gold": ((0.70, 0.44, 0.10), 0.2, 1), "Screen2": ((0.95, 0.72, 0.30), 0.4, 0),
}


def encode(triangles):
    """Shared corners, 16-bit positions inside the bounds, 8-bit normals. Mirrored in z for Roblox."""
    index, corners, tris, seen = {}, [], [], set()
    for tri in triangles:
        ids = []
        for co, n in tri:
            key = (round(co.x, 5), round(co.y, 5), round(-co.z, 5), *(max(-127, min(127, round(v * 127))) for v in (n.x, n.y, -n.z)))
            if key not in index:
                index[key] = len(corners)
                corners.append(key)
            ids.append(index[key])
        key = tuple(sorted(ids))
        if len(set(ids)) == 3 and key not in seen:
            seen.add(key)
            tris.append((ids[0], ids[2], ids[1]))  # the mirror flips the winding
    low = [min(c[i] for c in corners) for i in range(3)]
    high = [max(c[i] for c in corners) for i in range(3)]
    size = [max(h - l, 1e-4) for l, h in zip(low, high)]
    data = bytearray(struct.pack("<II6f", len(corners), len(tris), *low, *size))
    for c in corners:
        data += struct.pack("<3H", *(round((c[i] - low[i]) / size[i] * 65535) for i in range(3)))
    for c in corners:
        data += struct.pack("<3b", *c[3:])
    for t in tris:
        data += struct.pack("<3H", *t)
    return data, len(corners), len(tris)


def run(merged, pivots, preview, script="car_model.py"):
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        os.remove(os.path.join(OUT, f))
    total = 0
    manifest = []
    for (group, material), triangles in sorted(merged.items()):
        # From nose to tail, so that a dent touches as few pieces as possible.
        triangles = sorted(triangles, key=lambda tri: -sum(co.z for co, _ in tri))
        chunks = [triangles[i:i + MAX_TRIANGLES] for i in range(0, len(triangles), MAX_TRIANGLES)]
        for n, chunk in enumerate(chunks):
            group_, _, fitted = group.partition("#")
            name = f"{group_}_{fitted.replace('.', '_') + '_' if fitted else ''}{material}" + (str(n + 1) if len(chunks) > 1 else "")
            data, corners, count = encode(chunk)
            total += count
            text = base64.b64encode(bytes(data)).decode()
            assert len(text) < 195000, (name, len(text))
            with open(f"{OUT}/{name}.luau", "w") as f:
                f.write(f'return "{text}"\n')
            manifest.append((name, group_, material, fitted))
            print(f"{name:26} {corners:6} corners {count:6} triangles")
    with open(f"{OUT}/Manifest.luau", "w") as f:
        f.write(f"--!strict\n-- Written by tools/{script}. Pivots are in the car frame, in metres.\nreturn {{\n\tmeshes = {{\n")
        for name, group, material, fitted in manifest:
            f.write(f'\t\t{{ name = "{name}", group = "{group}", material = "{material}"{f', option = "{fitted}"' if fitted else ''} }},\n')
        f.write("\t},\n\tpivots = {\n")
        for group, p in pivots.items():
            f.write(f"\t\t{group} = vector.create({p[0]:g}, {p[1]:g}, {p[2]:g}),\n")
        f.write("\t},\n}\n")
    print("total", total)
    if preview:
        render(merged, pivots, preview)


def render(merged, pivots, folder):
    scene = bpy.data.scenes.new("preview")
    bpy.context.window_manager  # keeps the module loaded
    turn = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # y up to z up
    materials = {}
    for name, (color, rough, metal) in COLORS.items():
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*color, 1)
        b.inputs["Roughness"].default_value = rough
        b.inputs["Metallic"].default_value = metal
        if name == "Paint":
            b.inputs["Coat Weight"].default_value = 0.6
            import livery
            art = livery.picture(os.environ.get("WRAP"))[::-1]
            image = bpy.data.images.new("livery", livery.SIZE, livery.SIZE)
            image.pixels[:] = [v for v in __import__("numpy").dstack([art / 255.0, __import__("numpy").ones(art.shape[:2])]).ravel()]
            image.pack()
            node = m.node_tree.nodes.new("ShaderNodeTexImage")
            node.image = image
            m.node_tree.links.new(node.outputs[0], b.inputs["Base Color"])
        if name in ("Glow", "GaugeMark", "Screen"):
            b.inputs["Emission Color"].default_value = (*color, 1)
            b.inputs["Emission Strength"].default_value = 1.6
        if name == "Glass":
            b.inputs["Alpha"].default_value = 0.38
        materials[name] = m
    groups = {}

    def build(group, material, triangles, place):
        mesh = bpy.data.meshes.new("p")
        mesh.from_pydata([c[0] for t in triangles for c in t], [], [(i, i + 1, i + 2) for i in range(0, len(triangles) * 3, 3)])
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
        mesh.normals_split_custom_set([c[1] for t in triangles for c in t])
        mesh.materials.append(materials[material])
        if material == "Paint":
            # The same wrapping as Shared/Damage/Paintwork.
            import livery
            size, views = livery.layout()
            low, high = livery.LOW, livery.HIGH
            layer = mesh.uv_layers.new()
            for t, tri in enumerate(triangles):
                n = sum((c[1] for c in tri), Vector()).normalized()
                view = 2 if n.y > 0.62 else (0 if n.x < 0 else 1) if abs(n.x) * 1.15 > abs(n.z) else (3 if n.z > 0 else 4)
                u, v = views[view][:2]
                for k, (p, _) in enumerate(tri):
                    a = high[2] - p.z if view < 3 else p.x - low[0]
                    b2 = p.x - low[0] if view == 2 else high[1] - p.y
                    layer.data[t * 3 + k].uv = ((u + a * size) / livery.SIZE, 1 - (v + b2 * size) / livery.SIZE)
        obj = bpy.data.objects.new("p", mesh)
        obj.matrix_world = turn @ place
        scene.collection.objects.link(obj)
        groups.setdefault(group, []).append((obj, place))

    fittings = os.environ.get("FIT", "wheels.stock,diffuser.stock,bumper.front,panel.whole,exhaust.stock,intake.stock,cooling.stock,tune.stock").split(",")
    for (group, material), triangles in merged.items():
        group, _, fitted = group.partition("#")
        if fitted and fitted not in fittings:
            continue
        if group in ("Wheel", "Caliper"):
            for z in (1.51, -1.26):
                for side in (-1, 1):
                    place = Matrix.Translation((side * 0.74, 0.38, z))
                    if side < 0:
                        place = place @ Matrix.Rotation(math.pi, 4, "Y")
                    build(group, material, triangles, place)
        elif group.startswith("Needle"):
            p = pivots[group]
            build(group, material, triangles, Matrix.Translation((0.36 + p[0], p[1], p[2])) @ Matrix.Rotation(0.20, 4, "X") @ Matrix.Rotation(1.4, 4, "Z"))
        elif group == "Driver":
            build(group, material, triangles, Matrix.Translation((0.36, 0, 0)))
        elif group == "SteeringWheel":
            build(group, material, triangles, Matrix.Translation((0.36, 0.68, 0.30)) @ Matrix.Rotation(0.38, 4, "X"))
        else:
            build(group, material, triangles, Matrix.Identity(4))

    ground = bpy.data.meshes.new("g")
    ground.from_pydata([(-40, -40, 0.03), (40, -40, 0.03), (40, 40, 0.03), (-40, 40, 0.03)], [], [(0, 1, 2, 3)])
    g = bpy.data.materials.new("g")
    g.use_nodes = True
    g.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.12, 0.12, 0.125, 1)
    ground.materials.append(g)
    scene.collection.objects.link(bpy.data.objects.new("g", ground))
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    sky = world.node_tree.nodes.new("ShaderNodeTexGradient")
    ramp = world.node_tree.nodes.new("ShaderNodeValToRGB")
    coord = world.node_tree.nodes.new("ShaderNodeTexCoord")
    split = world.node_tree.nodes.new("ShaderNodeSeparateXYZ")
    links = world.node_tree.links
    links.new(coord.outputs["Generated"], split.inputs[0])
    links.new(split.outputs[2], ramp.inputs[0])
    links.new(ramp.outputs[0], world.node_tree.nodes["Background"].inputs[0])
    ramp.color_ramp.elements[0].color = (0.75, 0.72, 0.68, 1)
    ramp.color_ramp.elements[1].color = (0.18, 0.32, 0.62, 1)
    scene.world = world
    sun = bpy.data.lights.new("s", "SUN")
    sun.energy, sun.angle = 3.5, 0.03
    so = bpy.data.objects.new("s", sun)
    so.rotation_euler = (math.radians(48), 0, math.radians(150))
    scene.collection.objects.link(so)
    cam = bpy.data.cameras.new("c")
    co = bpy.data.objects.new("c", cam)
    scene.collection.objects.link(co)
    scene.camera = co
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 20
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 960, 540
    scene.view_settings.view_transform = "AgX"

    def pose(group, angle, axis):
        p = Vector(pivots[group])
        for obj, place in groups.get(group, []):
            obj.matrix_world = turn @ Matrix.Translation(p) @ Matrix.Rotation(math.radians(angle), 4, axis) @ Matrix.Translation(-p) @ place

    def shot(name, eye, look, lens=50):
        a, b = turn @ Vector(eye), turn @ Vector(look)
        co.location = a
        co.rotation_euler = (b - a).to_track_quat("-Z", "Y").to_euler()
        cam.lens = lens
        scene.render.filepath = os.path.join(folder, name + ".png")
        bpy.ops.render.render(write_still=True, scene=scene.name)

    wanted = os.environ.get("SHOTS", "front,rear,side,open,cockpit,seats").split(",")
    lamp = bpy.data.lights.new("cabin", "POINT")
    lamp.energy, lamp.color, lamp.shadow_soft_size = 3, (1, 0.6, 0.85), 0.1
    lo = bpy.data.objects.new("cabin", lamp)
    lo.location = turn @ Vector((0, 0.60, 0.42))
    scene.collection.objects.link(lo)
    if "side" in wanted:
        shot("side", (7.5, 1.0, 0.1), (0, 0.6, 0.1), 52)
    pose("PopRight", -38, "X")
    pose("PopLeft", -38, "X")
    if "front" in wanted:
        shot("front", (3.6, 1.3, 4.9), (0, 0.55, 0.2))
    if "nose" in wanted:
        shot("nose", (0, 0.9, 6.5), (0, 0.6, 0), 60)
    if "rear" in wanted:
        shot("rear", (-3.6, 1.6, -4.9), (0, 0.55, -0.1))
    if "above" in wanted:
        shot("above", (0.01, 8, 0), (0, 0, 0), 50)
    # From inside: no tint, so daylight comes in.
    inside = {"cockpit", "dash", "seats"} & set(wanted)
    glass = [o for o in scene.collection.objects if o.type == "MESH" and o.data.materials and o.data.materials[0] in (materials["Glass"], materials["Banner"], materials["Film"])]
    for o in glass:
        o.hide_render = bool(inside)
    if "cockpit" in wanted:
        shot("cockpit", (0.36, 1.07, -0.365), (0.30, 0.95, 0.6), 17)
    if "dash" in wanted:
        shot("dash", (0.05, 1.02, -0.42), (0.10, 0.72, 0.5), 22)
    if "seats" in wanted:
        shot("seats", (0.0, 1.06, 0.12), (0.0, 0.70, -0.6), 15)
    for o in glass:
        o.hide_render = False
    pose("DoorRight", -58, "Y")
    pose("DoorLeft", 58, "Y")
    pose("Hood", -52, "X")
    pose("Boot", 62, "X")
    if "open" in wanted:
        shot("open", (4.3, 2.3, 4.6), (0, 0.6, 0.2))
    if "back" in wanted:
        shot("back", (-2.6, 2.2, -4.4), (0, 0.6, -0.8))
