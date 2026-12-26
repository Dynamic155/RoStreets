"""The second half of fleet.py: what can be bolted on, what is borrowed, and writing it all down.
Runs in the same namespace; nothing else should import it."""

HAS_LID = bool(LID)
BACK = "Boot" if (LID or GATE) else "Body"  # what a spoiler sits on
LOW_Y = BOTTOM + 0.02

# --- The front -------------------------------------------------------------------------------------------------------------


def around_nose(y, out, back, half, name, y0, y1, steps=25):
    """A flat blade that follows the foot of the nose."""
    line = [(x, on_body(x, y, 1) + out) for x in np.linspace(-half, half, steps)]
    rear = [(x, z - out - back) for x, z in line[::-1]]
    return prism(Polygon(line + rear).buffer(0), "y", y0, y1, name)


LIP = S.get("lip_y", BOTTOM + 0.07)
FACE_HALF = S.get("face_half", width(NOSE - 0.15) * 0.86)
if S.get("splitters", True):
    with option("splitter.lip"):
        keep(soft(around_nose(LIP + 0.04, 0.035, 0.20, FACE_HALF, "Lip", LIP - 0.045, LIP - 0.010), 0.008, 2), "Body", "PlasticGloss")
    with option("splitter.race"):
        keep(soft(around_nose(LIP + 0.04, 0.095, 0.30, FACE_HALF * 1.03, "Blade", LIP - 0.055, LIP - 0.035), 0.004, 1), "Body", "PlasticGloss")
        rods = [tube("rod", [(x, LIP - 0.036, on_body(x, LIP + 0.04, 1) + 0.070), (x, LIP + 0.13, on_body(x, LIP + 0.13, 1) - 0.01)], 0.006, 6) for x in (-FACE_HALF * 0.45, FACE_HALF * 0.45)]
        rods += [box("fence", (0.006, 0.085, 0.24), (s * FACE_HALF * 1.02, LIP, on_body(s * FACE_HALF * 0.98, LIP + 0.04, 1) - 0.06)) for s in (-1, 1)]
        keep(join("Struts", *rods), "Body", "Chrome")
if S.get("bars", True):
    y0, y1 = S.get("bar_y", (BOTTOM + 0.10, BOTTOM + 0.44))
    z0 = max(on_body(0, y, 1) for y in np.linspace(y0, y1, 5)) + 0.085

    def hoop(half, top):
        half *= S.get("bar_wide", 1)
        return [(-half * 0.72, y0, z0 - 0.26), (-half * 0.74, y0, z0 - 0.02), (-half * 0.80, y0 + 0.05, z0), (-half, top - 0.07, z0), (-half * 0.93, top, z0), (half * 0.93, top, z0), (half, top - 0.07, z0), (half * 0.80, y0 + 0.05, z0), (half * 0.74, y0, z0 - 0.02), (half * 0.72, y0, z0 - 0.26)]
    with option("bar.hoop"):
        keep(join("Hoop", bar("hoop", hoop(0.42, y1), 0.024), bar("mid", [(-0.37 * S.get("bar_wide", 1), (y0 + y1) / 2, z0), (0.37 * S.get("bar_wide", 1), (y0 + y1) / 2, z0)], 0.018)), "Body", "Accent")
    with option("bar.lamps"):
        keep(join("LampBar", bar("hoop", hoop(0.56, y1 - 0.03), 0.024), bar("low", [(-0.47 * S.get("bar_wide", 1), y0 + 0.06, z0), (0.47 * S.get("bar_wide", 1), y0 + 0.06, z0)], 0.018)), "Body", "Accent")
        for x in (-0.24 * S.get("bar_wide", 1), 0.24 * S.get("bar_wide", 1)):
            y = (y0 + y1) / 2 + 0.01
            keep(lathe("Spot", [(0.0005, -0.065), (0.055, -0.050), (0.088, -0.010), (0.090, 0.020), (0.083, 0.024), (0.080, 0.014)], "z", (x, y, z0 + 0.03), 26), "Body", "PlasticGloss")
            keep(cylinder("SpotLens", 0.081, 0.011, 0.018, "z", (x, y, z0 + 0.03), 26, 0.004), "Body", "Headlight")

if not IS_CAB:
    hz0, hz1 = HOOD[2], HOOD[3]
    with option("hood.vents"):
        for side in (-1, 1):
            z = hz0 + (hz1 - hz0) * 0.42
            slots = [soft(box("l", (0.20, 0.014, 0.034), (side * HOOD[0] * 0.44, deck(side * HOOD[0] * 0.44, z + k) + 0.006, z + k), rotate_x=0.40), 0.004, 1) for k in np.linspace(-0.16, 0.16, 6)]
            keep(join("Vents", *slots), "Hood", "PlasticGloss")
    with option("hood.scoop"):
        def scoop(a, b, c):
            t, s_ = (c + 1) / 2, abs(a)
            z = hz0 + (hz1 - hz0) * (0.22 + 0.42 * t)
            return a * (0.20 + 0.02 * t), deck(a * 0.19, z) - 0.012 + b * (0.014 + S.get("scoop", 0.085) * (0.35 + 0.65 * t)) * (1 - 0.30 * s_ ** 4), z
        keep(cage("Scoop", 9, [0, 0.5, 1], [-1, -0.6, 0, 0.6, 1], scoop, 2), "Hood", "Paint")
        zf = hz0 + (hz1 - hz0) * 0.64
        keep(box("ScoopMouth", (0.33, S.get("scoop", 0.085) * 0.55, 0.012), (0, deck(0, zf) + S.get("scoop", 0.085) * 0.45, zf + 0.001), 0.008, 2), "Hood", "Trim")

# --- The sides -----------------------------------------------------------------------------------------------------------------
if not IS_CAB:
    with option("fenders.flares"):
        rows = [(WELL - 0.014, 0.002), (WELL - 0.016, 0.060), (WELL + 0.006, 0.068), (WELL + 0.040, 0.042), (WELL + 0.058, 0.008), (WELL + 0.060, -0.008)]
        keep(arch(rows, 36, "Flare"), "Body", "PlasticGloss")
        bolts = []
        for z in AXLES:
            for side in (-1, 1):
                for a in np.linspace(18, 162, 8):
                    c, s_ = math.cos(math.radians(a)), math.sin(math.radians(a))
                    y1, z1 = WHEEL_Y + (WELL + 0.036) * s_, z + (WELL + 0.036) * c
                    if y1 < top_edge(z) - 0.06:
                        x1 = beside(y1, z1) + 0.036
                        bolts.append(cylinder("bolt", 0.009, *sorted((side * x1, side * (x1 + 0.014))), "x", (0, y1, z1), 6))
        keep(join("FlareBolts", *bolts), "Body", "Chrome")

z_front, z_rear = FRONT - WELL - 0.05, (REAR + WELL + 0.05 if not IS_CAB else TAIL + 0.1)


def along_sill(y, out, inside, name, low, high):
    line = [(beside(y, z) + out, z) for z in np.linspace(z_rear, z_front, 15)]
    poly = Polygon(line + [(x - out - inside, z) for x, z in line[::-1]]).buffer(0)
    right = soft(prism(poly, "y", low, high, name), 0.008, 2)
    return right, mirror(right, name)


if S.get("skirts", True):
    with option("skirts.street"):
        keep(join("Skirts", *along_sill(BOTTOM + 0.08, 0.022, 0.10, "Skirt", BOTTOM - 0.050, BOTTOM + 0.070)), "Body", "Paint")
        keep(join("SkirtBlades", *along_sill(BOTTOM + 0.08, 0.050, 0.16, "Blade", BOTTOM - 0.066, BOTTOM - 0.050)), "Body", "PlasticGloss")
if S.get("steps"):
    with option("steps.tube"):
        x = beside(BOTTOM + 0.10, (z_front + z_rear) / 2) + 0.030
        for side in (-1, 1):
            keep(join("SideTube", bar("t", [(side * (x - 0.12), BOTTOM + 0.02, z_front + 0.02), (side * x, BOTTOM - 0.02, z_front - 0.08), (side * x, BOTTOM - 0.02, z_rear + 0.08), (side * (x - 0.12), BOTTOM + 0.02, z_rear - 0.02)], 0.034)), "Body", "Chrome")

# --- The back ---------------------------------------------------------------------------------------------------------------------
if GATE:  # over the rear window
    EDGE_Z = HEAD_REAR + S.get("roof_edge", 0.02)
    EDGE_Y = lambda x: on_roof(x, EDGE_Z + 0.05)
    SPAN = HALF_HIGH * 0.88
else:  # on the lid
    EDGE_Z = (LID[3] if LID else TAIL) + 0.03
    EDGE_Y = lambda x: deck(x, EDGE_Z + 0.03)
    SPAN = (LID[1] if LID else 0.6) * 0.96
if not IS_CAB:
    with option("spoiler.lip"):
        kick = 0.060 if not GATE else 0.018
        def duck(a, b, c):
            t = (c + 1) / 2  # 1 in front
            return a * SPAN * (1 - 0.05 * (1 - t)), EDGE_Y(a * SPAN * 0.98) - 0.012 + b * (0.010 + kick * (1 - t) ** 1.6), EDGE_Z + 0.10 * t - (0.05 + (0.09 if GATE else 0.0)) * (1 - t) * (1 - 0.25 * abs(a) ** 3)
        keep(cage("Duck", 11, [0, 1], [-1, -0.4, 0.3, 1], duck, 2), BACK, "Paint")

    def wing(name, half, up, back, chord, plate, material="PlasticGloss"):
        """A plank on two feet."""
        base = max(EDGE_Y(0.0), EDGE_Y(half * 0.5))
        y0, z0 = base + up, EDGE_Z - back
        def plank(a, b, c):
            return a * half, y0 + b * 0.024 * (1 - 0.6 * abs(c)) + 0.040 * max(0, -c) ** 1.5 - 0.010 * (1 - c * c), z0 + c * chord / 2
        keep(cage(name, 9, [0, 1], [-1, -0.5, 0, 0.6, 1], plank, 2), BACK, material)
        if plate:
            keep(join("EndPlates", *[prism(rounded([(z0 + chord * 0.55, y0 + 0.055), (z0 - chord * 0.62, y0 + 0.080), (z0 - chord * 0.62, y0 - 0.085), (z0 + chord * 0.45, y0 - 0.10)], 0.012), "x", *sorted((s * half, s * (half + 0.009))), "Plate") for s in (-1, 1)]), BACK, "Accent")
        foot = []
        for s in (-1, 1):
            x = s * min(half * 0.62, SPAN * 0.74)
            yb = EDGE_Y(x)
            foot.append(soft(prism(Polygon([(EDGE_Z + 0.09, yb - 0.012), (EDGE_Z - 0.03, yb - 0.012), (z0 - chord * 0.18, y0 + 0.010), (z0 + chord * 0.26, y0 + 0.010)]), "x", x - 0.007, x + 0.007, "Foot"), 0.002, 1))
        keep(join("Feet", *foot), BACK, "PlasticGloss")
    with option("spoiler.street"):
        wing("StreetWing", SPAN * 0.98, S.get("wing_up", 0.17), 0.05 if not GATE else 0.10, 0.20, False, "Paint")
    with option("spoiler.gt"):
        wing("GtWing", min(HALF_LOW * 1.02, 0.90), S.get("wing_up", 0.17) + 0.15, 0.10 if not GATE else 0.16, 0.30, True)
    y = S.get("tail_y", BOTTOM + 0.10)
    if S.get("diffusers", True):
        with option("diffuser.race"):
            zt = on_body(0, y + 0.04, -1)
            fins = [prism(Polygon([(zt - 0.050, y + 0.09), (zt - 0.055, y - 0.050), (zt + 0.42, y - 0.055), (zt + 0.42, y - 0.030)]), "x", x - 0.004, x + 0.004, "fin") for x in np.linspace(-0.42, 0.42, 7)]
            keep(join("Diffuser", prism(Polygon([(zt - 0.045, y + 0.095), (zt - 0.045, y + 0.080), (zt + 0.42, y - 0.045), (zt + 0.42, y - 0.030)]), "x", -0.47, 0.47, "tray"), *fins), "Body", "PlasticGloss")

HITCH = S.get("hitch")  # y and z of the ball
if HITCH:
    hy, hz = HITCH
    with option("tow.ball"):
        keep(join("Hitch", box("receiver", (0.075, 0.075, 0.24), (0, hy - 0.080, hz + 0.23), 0.006, 1), box("cross", (0.90, 0.065, 0.065), (0, hy - 0.080, hz + 0.33), 0.008, 1), box("bar", (0.055, 0.055, 0.20), (0, hy - 0.080, hz + 0.09), 0.004, 1), box("shelf", (0.07, 0.020, 0.10), (0, hy - 0.050, hz + 0.005), 0.006, 1)), "Body", "PlasticGloss")
        keep(join("Ball", cage("ball", 5, [0, 0.25, 0.5, 0.75, 1], [-1, -0.5, 0, 0.5, 1], lambda a, b, c: tuple(Vector((0, hy, hz)) + Vector((a, b * 2 - 1, c)).normalized() * 0.027), 1), cylinder("neck", 0.013, hy - 0.042, hy - 0.015, "y", (0, 0, hz), 14)), "Body", "Chrome")

# --- The roof -----------------------------------------------------------------------------------------------------------------------
RZ0, RZ1 = HEAD_REAR + 0.22, HEAD_FRONT - 0.16
if S.get("roof", True):
    rh = HALF_HIGH * 0.86
    if "rack" in S.get("roof_kinds", "rack box"):
      with option("roof.rack"):
        rails_ = [bar("r", [(s * rh, on_roof(s * rh, z) + 0.070 if 0 < i < 5 else on_roof(s * rh, z) - 0.010, z) for i, z in enumerate((RZ1, RZ1 - 0.05, RZ1 - (RZ1 - RZ0) * 0.35, RZ1 - (RZ1 - RZ0) * 0.7, RZ0 + 0.05, RZ0))], 0.015) for s in (-1, 1)]
        rails_ += [bar("x", [(-rh, on_roof(rh, z) + 0.075, z), (rh, on_roof(rh, z) + 0.075, z)], 0.011) for z in np.linspace(RZ1 - 0.10, RZ0 + 0.10, 6)]
        keep(join("RoofRack", *rails_), "Body", "PlasticGloss")
    if "box" in S.get("roof_kinds", "rack box"):
      with option("roof.box"):  # for skis, or so they say
        zc, long = (RZ0 + RZ1) / 2, min((RZ1 - RZ0) * 0.95, 1.7)
        yb = on_roof(0, zc) + 0.075
        def pod(a, b, c):
            return a * 0.34 * (1 - 0.10 * abs(c) ** 3), yb + b * 0.25 * (1 - 0.35 * max(0, c) ** 2) * (1 - 0.12 * a * a), zc + c * long / 2 * (1 - 0.06 * b)
        keep(cage("RoofBox", 7, [0, 0.5, 1], [-1, -0.7, 0, 0.6, 1], pod, 2), "Body", "PlasticGloss")
        keep(join("BoxBars", *[bar("x", [(-rh, on_roof(rh, z) - 0.005, z), (-rh * 0.97, yb - 0.02, z), (rh * 0.97, yb - 0.02, z), (rh, on_roof(rh, z) - 0.005, z)], 0.013) for z in (zc + long * 0.28, zc - long * 0.28)]), "Body", "Chrome")
    with option("roof.bar"):
        z = HEAD_FRONT - 0.04
        yb = on_roof(0, z) + 0.075
        keep(join("LightBar", soft(box("b", (rh * 1.7, 0.070, 0.065), (0, yb, z)), 0.012, 2), *[box("foot", (0.030, 0.12, 0.045), (s * rh * 0.88, on_roof(s * rh * 0.88, z) + 0.03, z), 0.004, 1) for s in (-1, 1)]), "Body", "PlasticGloss")
        keep(box("LightBarLens", (rh * 1.6, 0.044, 0.012), (0, yb, z + 0.036), 0.005, 2), "Body", "Headlight")

# --- What it breathes out ---------------------------------------------------------------------------------------------------------------
tips = {}


def tip(at, way, radius, material="Chrome", long=0.18):
    m = Matrix.Translation(at) @ Vector((0, 0, 1)).rotation_difference(Vector(way).normalized()).to_matrix().to_4x4()
    keep(moved(lathe("Tip", [(radius - 0.004, 0), (radius, -0.008), (radius, -long), (radius - 0.006, -long), (radius - 0.007, -0.006)], "z", (0, 0, 0), 26, closed=True), m), "Body", material)
    keep(moved(cylinder("Soot", radius - 0.005, -0.070, -0.066, "z", (0, 0, 0), 20), m), "Body", "Trim")
    tips.setdefault(shaping.fitted, []).append((at, tuple(Vector(way).normalized())))


for name, spec in S["exhausts"].items():
    with option(name):
        for one in spec["pipes"]:
            keep(bent("Pipe", one, spec.get("radius", 0.030), 10, 4), "Body", spec.get("material", "Metal"))
        for at, way in spec["tips"]:
            tip(at, way, spec.get("tip", 0.040), spec.get("tip_material", "Chrome"), spec.get("tip_long", 0.18))
        if spec.get("silencer"):
            x, y, z, r, long = spec["silencer"]
            keep(cylinder("Silencer", r, z - long / 2, z + long / 2, "z", (x, y, 0), 22, 0.012), "Body", "Metal")

# --- What comes from the other two cars --------------------------------------------------------------------------------------------------------
borrowed = []  # name, group, material, option, folder, mesh, size, move, whether it is turned back to front


def lend(folder, pattern, size=(1, 1, 1), move=(0, 0, 0), rename=None, prefix="", group=None, turned=False):
    """Takes meshes out of another car's folder by name."""
    found = 0
    for line in open(f"src/shared/{folder}/Manifest.luau"):
        m = re.search(r'name = "([^"]+)", group = "([^"]+)", material = "([^"]+)"(?:, option = "([^"]+)")?', line)
        if m and re.fullmatch(pattern, m[1]) and "from =" not in line:
            fitted = m[4]
            if rename and fitted:
                fitted = rename.get(fitted, fitted)
            borrowed.append((f"{prefix}{m[1]}", group or m[2], m[3], fitted, folder, m[1], size, move, turned))
            found += 1
    assert found, (folder, pattern)


DX, DY, DZ = S["dash"]  # how much wider, higher and further ahead than in the coupe everything about the driver is
DRIVER = S.get("driver", 0.36)
there = (0, DY, DZ)
IN = S.get("inside", (DX, 1, 1, DY, DZ))  # what is done to the dashboard and all around it: x, y and z times, then up and ahead
top = S.get("visors_off")  # too low a roof for the sun visors: then what is above this stays behind
if top:
    import fleet_render
    points, normals, faces = fleet_render.decode("CarMesh", "Body_InteriorMid")
    points = [(p[0] * IN[0], p[1] * IN[1] + IN[3], -p[2] * IN[2] + IN[4]) for p in points]
    keep(add_mesh("Interior", points, [(a, c, b) for a, b, c in faces if max(points[i][1] for i in (a, b, c)) < top]), "Body", "InteriorMid")
lend("CarMesh", r"Body_(" + ("" if top else "InteriorMid|") + r"Interior|Screen|Glow|Gauge|GaugeMark)", IN[:3], (0, IN[3], IN[4]), prefix="In_")
lend("CarMesh", r"Driver_.*", (1, 1, 1), there)
lend("CarMesh", r"SteeringWheel_.*|Needle.*")
seat = (S.get("seat", DRIVER / 0.36), 1, 1)
lend("CarMesh", r"Body_(Seat\d|SeatAccent)", seat, there, prefix="In_")
lend("CarMesh", r"Body_harness_race_.*", seat, there)
if S.get("cage", True):
    sx, sy, sz, my, mz = S["cage"] if "cage" in S else (DX, 1, 1, DY, DZ)
    lend("CarMesh", r"Body_cage_half_.*", (sx, sy, sz), (0, my, mz))
lend("TruckMesh", r"Body_plush_dog_.*", (1, 1, 1), (S.get("dog", 0.0), S["dog_y"] - 1.15, S["dog_z"] - 0.80))
COOL = S.get("cooler") or (0, 0, min(on_body(s * 0.36, y, 1) for s in (-1, 1) for y in (0.36, 0.5, 0.6)) - 0.05)
NX, NY, NZ = S["bottles"]
lend("CarMesh", r"Body_nitro_.*", (1, 1, 1), (NX, NY - 0.47, NZ + 1.62))

E = S["engine"]
scale_ = E.get("size", 1)
if E["from"] == "coupe":
    size, move = (scale_,) * 3, tuple(t - scale_ * c for t, c in zip(E["at"], (0, 0.55, 1.27)))
    lend("CarMesh", r"Body_Metal", size, move, prefix="Engine_")
    lend("CarMesh", r"Body_(tune|intake|turbo|blower)_.*", size, move)
    lend("CarMesh", r"Body_cooling_.*", (1, 1, 1), (COOL[0], COOL[1], COOL[2] - 2.02))
else:
    ahead = -1 if E.get("backwards") else 1  # behind the seats the gearbox points forward
    size, move = (scale_,) * 3, tuple(t - k * scale_ * c for t, c, k in zip(E["at"], (0, 0.70, 1.50), (1, 1, ahead)))
    lend("TruckMesh", r"Body_Metal", size, move, prefix="Engine_", turned=ahead < 0)
    lend("TruckMesh", r"Body_(tune|air_stock|air_cold|turbo" + ("|blower" if HOLE else "") + r")_?.*", size, move, turned=ahead < 0)
    lend("TruckMesh", r"Body_cooling_.*", (S.get("cool_size", 0.8),) * 3, (COOL[0], COOL[1] + 0.02, COOL[2] - 2.34 * S.get("cool_size", 0.8)))
if "drive.all" in S.get("drives", ()):
    lend("TruckMesh", r"Body_drive_all_.*", (1, 1, 1), (0, BOTTOM - 0.40, 0))

# Wheels: tyres and rims of the coupe or of the pickup, grown or shrunk.
folder, radius, thick = ("TruckMesh", 0.405, 0.285) if S["rims"] == "truck" else ("CarMesh", 0.35, 0.225)
size = (S["tire"] / thick, R / radius, R / radius)
lend(folder, r"Wheel_.*", size)
lend(folder, r"Caliper_.*", size)

# --- Writing it down --------------------------------------------------------------------------------------------------------------------------------
PIVOTS = {
    "Body": (0, 0, 0), "DoorRight": (beside(LEDGE - 0.15, DOOR["front"]) - 0.02, LEDGE - 0.25, DOOR["front"] - 0.005), "DoorLeft": (-beside(LEDGE - 0.15, DOOR["front"]) + 0.02, LEDGE - 0.25, DOOR["front"] - 0.005),
    "Driver": (0, 0, 0), "SteeringWheel": (0, 0, 0), "Wheel": (0, 0, 0), "Caliper": (0, 0, 0),
}
if IS_CAB:
    PIVOTS.update(S["pivots"])
else:
    PIVOTS["Hood"] = (0, deck(0, HOOD[3] if S.get("hood_ahead") else HOOD[2]) - 0.012, HOOD[3] - 0.02 if S.get("hood_ahead") else HOOD[2] + 0.015)
    if LID:
        z = LID[3] if S.get("lid_behind") else LID[2]
        PIVOTS["Boot"] = (0, deck(0, z) - 0.012, z + (0.02 if S.get("lid_behind") else -0.015))
    else:
        PIVOTS["Boot"] = (0, K.get("gate_top", ROOF - 0.075) + 0.02, on_cabin(0, K.get("gate_top", ROOF - 0.075), -1) + 0.02) if not S.get("gate_side") else (-GATE[0], (GATE[1] + ROOF) / 2, TAIL + 0.06)
for line in open("src/shared/CarMesh/Manifest.luau"):
    m = re.search(r"(Needle\w+) = vector.create\(([^)]+)\)", line)
    if m:
        x, y, z = (float(t) for t in m[2].split(","))
        PIVOTS[m[1]] = (x * (IN[0] if S.get('dials_wide') else 1), y * IN[1] + IN[3], z * IN[2] + IN[4])

FOLDER = NAME.capitalize() + "Mesh"


def lua(value):
    if isinstance(value, (int, float)):
        return f"{round(float(value), 4):g}"
    if isinstance(value, str):
        return f'"{value}"'
    if isinstance(value, dict):
        return "{ " + ", ".join(f'["{k}"] = {lua(v)}' for k, v in value.items()) + " }"
    return "{ " + ", ".join(lua(v) for v in value) + " }"


def bounds():
    """Of everything that is painted with the body."""
    points = [obj.matrix_world @ v.co for obj, group, material in shaping.parts if material == "Paint" for v in obj.data.vertices]
    return [min(p[i] for p in points) for i in range(3)], [max(p[i] for p in points) for i in range(3)]


def describe():
    """The numbers the game needs; tools/fleet_facts.py makes src/shared/Garage/Fleet.luau out of them."""
    low, high = bounds()
    back = lambda p: (p[0], p[1], -p[2])
    pipes = {name: [{"at": back(at), "way": back(way)} for at, way in ends] for name, ends in tips.items()}
    x = beside(BOTTOM + 0.06, (z_front + z_rear) / 2) - 0.10
    under = BOTTOM + 0.008
    long = lambda x, y, z: (x, y, -z)
    return {
        "nose": NOSE, "tail": S.get("rear_end", TAIL), "low": (low[0] - 0.02, low[1] - 0.03, -high[2] - 0.03), "high": (high[0] + 0.02, high[1] + 0.03, -low[2] + 0.03),
        "wide": width(0) if not IS_CAB else 1.21, "roof": ROOF, "bottom": BOTTOM, "belt": SILL, "cabin": (FOOT_REAR if not IS_CAB else TAIL, FOOT_FRONT), "half_top": HALF_HIGH, "driver": DRIVER, "wheelAt": (0, 0.68 + DY, -(0.30 + DZ)), "cabinAt": (0, 0.62 + DY, 0.10 - DZ),
        "eye": (0, 1.0856 + DY, 0.365 - DZ), "bonnet": (0, deck(0, FOOT_FRONT + 0.05) + 0.24, -(FOOT_FRONT - 0.05)), "smoke": (0, deck(0, E["at"][2]) - 0.05 if not IS_CAB else 1.2, -E["at"][2]),
        "pipes": pipes, "tubes": [[long(*p) for p in t] for t in S["tubes"]] if S.get("tubes") else [[(-x, under, -(z_rear + 0.02)), (-x, under, -(z_front - 0.02))], [(x, under, -(z_rear + 0.02)), (x, under, -(z_front - 0.02))], [(-0.40, under + 0.02, -(TAIL + 0.30)), (0.40, under + 0.02, -(TAIL + 0.30))], [(-0.40, under + 0.02, -(NOSE - 0.34)), (0.40, under + 0.02, -(NOSE - 0.34))]],
        "hitch": HITCH or (0, 0), "pivots": {k: PIVOTS[k] for k in ("DoorRight", "DoorLeft", "Hood", "Boot")}, "axles": S["axles"], "track": S["track"], "wheel": R, "wheel_y": WHEEL_Y,
        "door": (DOOR["front"], DOOR["rear"], DOOR["low"], LEDGE), "hood": HOOD or (0, 0, 0, 0), "lid": LID or (0, 0, 0, 0), "dash": (DX, DY, DZ), "side_gate": bool(S.get("gate_side")), "is_gate": bool(GATE), "mid": bool(S.get("mid")), "is_cab": IS_CAB,
        "engine": E["at"], "bottles": S["bottles"], "dog": (S["dog_y"], S["dog_z"]), "floor": S.get("floor_y", 1.1), "sill_width": x,
    }


if __name__ == "__main__":
    import car_export
    car_export.OUT = f"src/shared/{FOLDER}"
    merged = finished({"Paint": 1.2, "PlasticGloss": 1.0, "Rubber": 0.8})
    # The front plate has to be told from the one at the back.
    car_export.run(merged, PIVOTS, None, f"fleet.py {NAME}")
    text = open(f"src/shared/{FOLDER}/Manifest.luau").read()
    lines = "".join(f'\t\t{{ name = "{n}", group = "{g}", material = "{m}"{f", option = " + lua(o) if o else ""}, from = "{f}", mesh = "{mesh}"'
                    + (f", size = vector.create({s[0]:.4g}, {s[1]:.4g}, {s[2]:.4g})" if s != (1, 1, 1) else "") + (f", move = vector.create({mv[0]:.4g}, {mv[1]:.4g}, {mv[2]:.4g})" if mv != (0, 0, 0) else "") + (", turned = true" if turned else "") + " },\n"
                    for n, g, m, o, f, mesh, s, mv, turned in borrowed)
    text = text.replace("\t},\n\tpivots", lines + "\t},\n\tpivots", 1)
    open(f"src/shared/{FOLDER}/Manifest.luau", "w").write(text)
    import json
    os.makedirs("tools/.fleet", exist_ok=True)
    json.dump(describe(), open(f"tools/.fleet/{NAME}.json", "w"), indent=1)
    if len(sys.argv) > 2:
        import fleet_render
        fleet_render.run(NAME, FOLDER, sys.argv[2], PIVOTS, S, DRIVER, DY, DZ)
