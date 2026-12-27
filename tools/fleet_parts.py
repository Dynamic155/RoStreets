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


def sticking_out(x, y, z, margin=0.0):
    """How far a point is outside the car's skin, m. Under the hood and below the windows it is inside the body."""
    if y <= max(deck(x, z), BOTTOM) - margin and abs(x) <= beside(min(y, top_edge(z) - 0.03), z) - margin:
        return 0
    if y < BASE:
        return max(0, abs(x) - beside(y, z) + margin)
    if y > on_roof(x, z) - margin:
        return y - on_roof(x, z) + margin
    return max(0, z - on_cabin(x, y, 1) + margin, on_cabin(x, y, -1) - z + margin, abs(x) - cabin_side(y, z) + margin)


def pressed_in(x, y, z, margin):
    """The nearest place inside: in from the side first, then back from the windscreen."""
    for _ in range(80):
        if sticking_out(x, y, z, margin) <= 0:
            break
        if y >= BASE and abs(x) > cabin_side(y, z) - margin and cabin_side(y, z) > 0.3:
            x = math.copysign(cabin_side(y, z) - margin - 0.001, x)
        else:
            z -= 0.012 if z > (FOOT_FRONT + FOOT_REAR) / 2 else -0.012
    return x, y, z


import fleet_render

dash_parts = []
for material in ("Interior", "InteriorMid"):  # made to measure: nothing of it may look out through the windscreen
    points, normals, faces = fleet_render.decode("CarMesh", "Body_" + material)
    seen, ids, verts = {}, [], []
    for q in points:  # corners that were split for their normals are one again
        key = tuple(round(c, 4) for c in q)
        if key not in seen:
            seen[key] = len(verts)
            x, y, z = q[0] * IN[0], q[1] * IN[1] + IN[3], -q[2] * IN[2] + IN[4]
            if q[1] > 1.0 and not top:  # the sun visors hang from the roof, wherever that is
                y, z = q[1] - max(p[1] for p in points) + on_roof(0.36, HEAD_FRONT - 0.13) - 0.048, -q[2] + min(p[2] for p in points if p[1] > 1.0) + HEAD_FRONT - 0.045
            verts.append(pressed_in(x, y, z, 0.040))
        ids.append(seen[key])
    faces = [(ids[a], ids[c], ids[b]) for a, b, c in faces]
    faces = [f for f in faces if len(set(f)) == 3 and (not top or material == "Interior" or max(verts[i][1] for i in f) < top)]
    made = add_mesh("Dash", verts, faces)
    dash_parts.append(made)
    keep(made, "Body", material)
lend("CarMesh", r"Body_(Screen|Glow|Gauge|GaugeMark)", IN[:3], (0, IN[3], IN[4]), prefix="In_")
lend("CarMesh", r"Driver_.*", (1, 1, 1), there)
lend("CarMesh", r"SteeringWheel_.*|Needle.*")
seat = (S.get("seat", DRIVER / 0.36), 1, 1)
lend("CarMesh", r"Body_(Seat\d|SeatAccent)", seat, there, prefix="In_")
lend("CarMesh", r"Body_harness_race_.*", seat, there)
if S.get("cage", True):
    # A half cage, bent for this very car: a hoop behind the seats that follows its sides and roof, a diagonal, a bar for
    # the belts, and stays back to where the wheels push.
    floor_ = S.get("floor_y", BOTTOM + 0.06) + 0.010
    zh = -0.605 + DZ + S.get("cage_z", 0.0)

    def beside_me(y, z, off=0.062):
        """How far out a tube can go at that height."""
        low_ = min(beside(max(y, BOTTOM + 0.10), z) - 0.115, HALF_LOW * 0.93)
        if y < BASE:
            return low_
        return min(low_, cabin_side(y, z) - off) if y < BASE + 0.12 else cabin_side(y, z) - off

    crown = on_roof(0, zh) - 0.058
    right = [(beside_me(y, zh), y, zh) for y in np.linspace(floor_, crown - 0.115, 9)]
    corner = right[-1][0]
    for t in np.linspace(0.25, 1, 5):  # round the shoulder and along under the roof
        x = corner * (1 - 0.30 * t ** 1.6)
        right.append((x, min(crown - 0.115 + 0.115 * math.sin(t * math.pi / 2), on_roof(x, zh) - 0.056), zh))
    right += [(x, on_roof(x, zh) - 0.056, zh) for x in np.linspace(corner * 0.52, 0, 4)]
    hoop_ = [(-x, y, z) for x, y, z in right] + right[-2::-1]
    yb = 0.78 + DY  # shoulders
    xb = beside_me(yb, zh)
    made = [tube("hoop", hoop_, 0.021, 12), tube("bar", [(-xb, yb, zh), (xb, yb, zh)], 0.017, 10)]
    made.append(tube("cross", [(-corner * 0.97, crown - 0.10, zh), (xb * 0.985, yb + 0.012, zh)], 0.016, 10))
    made.append(tube("low", [(xb * 0.985, yb - 0.012, zh), (-beside_me(floor_ + 0.10, zh), floor_ + 0.10, zh)], 0.016, 10))
    ze = max(REAR, FOOT_REAR + 0.10)
    arch_top = WHEEL_Y + S.get("well_up", 0.012) + WELL + 0.012
    xe = min(S["inner"] + 0.10, beside_me(arch_top, ze))
    for side in (-1, 1):
        ys = crown - 0.115
        for _ in range(40):  # as high as the slope of the back allows
            way = [(beside_me(ys, zh) * (1 - t) + xe * t, ys * (1 - t) + arch_top * t, zh * (1 - t) + ze * t) for t in np.linspace(0, 1, 12)]
            if max(sticking_out(*q, 0.045) for q in way[1:]) <= 0:
                break
            ys -= 0.015
        made.append(tube("stay", [(side * x, y, z) for x, y, z in (way[0], way[-1])], 0.017, 10))
        made.append(soft(box("foot", (0.11, 0.008, 0.11), (side * xe, arch_top, ze)), 0.003, 1))
        made.append(soft(box("plate", (0.11, 0.008, 0.11), (side * right[0][0], floor_, zh)), 0.003, 1))
    with option("cage.half"):
        keep(join("Cage", *made), "Body", "Accent")
# The dog sits on the dashboard, as far ahead as there is room for its ears.
from mathutils.bvhtree import BVHTree
trees = [BVHTree.FromPolygons([v.co for v in m.data.vertices], [tuple(p.vertices) for p in m.data.polygons]) for m in dash_parts]


def shelf_at(x, z):
    """How high the dashboard is there."""
    y0 = min(on_roof(x, z), on_cabin(x, SILL, 1) and ROOF) - 0.05
    hits = [t.ray_cast(Vector((x, min(y0, 1.02 + IN[3]), z)), Vector((0, -1, 0)))[0] for t in trees]
    return max((h.y for h in hits if h), default=None)


DOG = None
for dog_size in (1.0, 0.85, 0.7, 0.6):
    for z in np.arange(FOOT_FRONT, 0.2 + DZ, -0.01):
        ys = [shelf_at(x, z + d) for x in (-0.06, 0.02) for d in (-0.04, 0.04)]
        if None in ys or max(ys) - min(ys) > 0.012 or max(ys) < 0.80 + IN[3] - 0.10 * (1 - IN[1]):
            continue
        y = max(ys)
        if all(sticking_out(x, y + h * dog_size, z + d * dog_size, 0.022) <= 0 for x in (-0.06, 0.02) for h in (0.02, 0.085) for d in (-0.06, 0.05)):
            DOG = (y, z, dog_size)
            break
    if DOG:
        break
assert DOG, "no room for the dog"
print("DOG", NAME, [round(float(v), 3) for v in DOG])
lend("TruckMesh", r"Body_plush_dog_.*", (DOG[2],) * 3, (0, DOG[0] - 1.15 * DOG[2], DOG[1] - 0.79 * DOG[2]))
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

# --- Does it all fit inside? ----------------------------------------------------------------------------------------------------


def survey():
    """Tells what of the borrowed cabin parts looks out of the car, and where."""
    import fleet_render
    for name, group, material, fitted, folder, mesh, size, move, turned in borrowed:
        if not re.match(r"In_|Driver_|SteeringWheel|Needle|Body_(plush|harness|cage)", name):
            continue
        points = fleet_render.decode(folder, mesh)[0]
        at = (0, 0, 0)
        if group == "Driver":
            at = (DRIVER, 0, 0)
        elif group == "SteeringWheel":
            at = (DRIVER, 0.68 + DY, 0.30 + DZ)
        elif group.startswith("Needle"):
            at = (DRIVER + PIVOTS[group][0], PIVOTS[group][1], PIVOTS[group][2])
        worst = max(((sticking_out(*(p * k), 0.030), p * k) for q in points[::2] for p, k in [(np.array((q[0] * size[0] + move[0] + at[0], q[1] * size[1] + move[1] + at[1], -q[2] * size[2] + move[2] + at[2])), 1)]), key=lambda t: t[0])
        if worst[0] > 0.0:
            print(f"OUT {NAME:8s} {name:28s} {worst[0]:.3f} m at {worst[1][0]:.2f} {worst[1][1]:.2f} {worst[1][2]:.2f}")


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

if os.environ.get("SURVEY"):
    survey()
    sys.exit()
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
        "engine": E["at"], "bottles": S["bottles"], "dog": (float(DOG[0]), float(DOG[1])), "floor": S.get("floor_y", 1.1), "sill_width": x,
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
