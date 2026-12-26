"""The second half of truck_model.py: the engine, what can be bolted on, the wheels and what goes in the bed.
Runs in the same namespace; nothing else should import it."""

# --- Engine: a V8 between the frame rails -----------------------------------------------------------------------

BANKS = (1.29, 1.43, 1.57, 1.71)  # z of the four cylinders on each side
keep(join("BayTrim", box("tray", (0.50, 0.03, 0.80), (0, 0.40, 1.50)), box("battery", (0.19, 0.20, 0.27), (-0.62, 0.99, 1.30), 0.010, 1), box("shelf", (0.24, 0.02, 0.32), (-0.62, 0.885, 1.30)),
          box("fuses", (0.16, 0.07, 0.24), (0.62, 0.975, 1.32), 0.010, 2)), "Body", "Trim")
keep(join("Poles", *[cylinder("p", 0.012, 1.085, 1.105, "y", (-0.62 + dx, 0, 1.40), 12) for dx in (-0.055, 0.055)]), "Body", "Chrome")
block = Polygon([(-0.13, 0.42), (0.13, 0.42), (0.17, 0.60), (0.29, 0.76), (0.19, 0.86), (0.0, 0.75), (-0.19, 0.86), (-0.29, 0.76), (-0.17, 0.60)])
keep(soft(prism(block, "z", 1.20, 1.80, "Block"), 0.010, 2), "Body", "Metal")
keep(join("Pulleys", *[cylinder("p", r, 1.82, 1.855, "z", (x, y, 0), 28, 0.004) for r, x, y in ((0.090, 0, 0.50), (0.070, 0, 0.70), (0.045, 0.20, 0.66), (0.050, -0.21, 0.70))], cylinder("alternator", 0.070, 1.70, 1.82, "z", (-0.21, 0.70, 0), 24, 0.010)), "Body", "Plastic")


def on_bank(side):
    """The top of one bank of cylinders: x across it, y out of it."""
    return Matrix.Translation((side * 0.243, 0.812, 1.50)) @ Matrix.Rotation(-side * math.radians(45), 4, "Z")


def covers(material, *more):
    """The two valve covers. more: functions that add something in the cover's own frame."""
    made = []
    for side in (-1, 1):
        made.append(moved(soft(box("cover", (0.120, 0.075, 0.56), (0, 0.035, 0)), 0.022, 3), on_bank(side)))
        for one in more:
            made += [moved(piece, on_bank(side)) for piece in one()]
    keep(join("Covers", *made), "Body", material)


with option("tune.stock"):
    covers("Trim", lambda: [box("rib", (0.010, 0.010, 0.46), (dx, 0.074, 0), 0.003, 1) for dx in (-0.028, 0, 0.028)])
with option("tune.street"):
    covers("Accent", lambda: [box("rail", (0.090, 0.010, 0.50), (0, 0.073, 0), 0.003, 1)])
    keep(join("Coils", *[moved(box("coil", (0.052, 0.034, 0.056), (0, 0.090, z - 1.50), 0.008, 2), on_bank(side)) for side in (-1, 1) for z in BANKS]), "Body", "PlasticGloss")
    keep(join("Leads", *[bent("lead", [(side * 0.315, 0.880, z), (side * 0.375, 0.870, z), (side * 0.375, 0.790, z - 0.01), (side * 0.330, 0.740, z - 0.02)], 0.006, 8, 4) for side in (-1, 1) for z in BANKS]), "Body", "Decal")
    keep(join("Computer", box("ecu", (0.034, 0.120, 0.20), (0.72, 1.00, 1.62), 0.006, 2), *[box("fin", (0.010, 0.110, 0.004), (0.700, 1.00, 1.545 + 0.018 * k)) for k in range(9)]), "Body", "Metal")
with option("tune.race"):
    covers("Chrome", lambda: [box("fin", (0.104, 0.008, 0.007), (0, 0.074, z)) for z in np.linspace(-0.24, 0.24, 20)])
    keep(join("Distributor", cylinder("d", 0.050, 0.86, 0.94, "y", (0, 0, 1.215), 24, 0.006), *[cylinder("post", 0.008, 0.94, 0.965, "y", (0.032 * math.cos(a), 0, 1.215 + 0.032 * math.sin(a)), 8) for a in np.linspace(0, 2 * math.pi, 8, endpoint=False)]), "Body", "Accent")
    keep(join("Leads", *[bent("lead", [(side * 0.03, 0.960, 1.215), (side * 0.12, 0.985, 1.24), (side * 0.30, 0.935, z - 0.06), (side * 0.375, 0.850, z), (side * 0.330, 0.750, z)], 0.0065, 8, 5) for side in (-1, 1) for z in BANKS]), "Body", "Decal")

# --- What it breathes in ---


def plenum(material="Metal"):
    runs = [bent("r", [(side * 0.175, 0.835, z), (side * 0.095, 0.875, z), (side * 0.030, 0.865, z)], 0.028, 12, 4) for side in (-1, 1) for z in BANKS]
    keep(join("Manifold", *runs, soft(box("p", (0.140, 0.070, 0.52), (0, 0.875, 1.50)), 0.015, 2)), "Body", material)


with option("air.stock"):  # the round tin on top
    plenum()
    keep(join("AirCleaner", cylinder("neck", 0.055, 0.905, 0.950, "y", (0, 0, 1.52), 24), cylinder("base", 0.175, 0.950, 0.960, "y", (0, 0, 1.52), 44, 0.003), cylinder("lid", 0.178, 1.010, 1.024, "y", (0, 0, 1.52), 44, 0.005)), "Body", "Trim")
    keep(join("AirFilter", cylinder("f", 0.155, 0.960, 1.010, "y", (0, 0, 1.52), 44), cylinder("nut", 0.012, 1.024, 1.036, "y", (0, 0, 1.52), 6)), "Body", "Plush")
with option("air.cold"):
    plenum()
    keep(bent("ColdPipe", [(0, 0.930, 1.52), (0.02, 0.985, 1.56), (0.10, 0.985, 1.74), (0.32, 0.975, 1.98), (0.50, 0.965, 2.06)], 0.045, 18), "Body", "Chrome")
    keep(join("ColdClamps", *clamps([((0.06, 0.987, 1.66), (0.4, 0, 1)), ((0.46, 0.966, 2.05), (1, 0, 0.3))], 0.046)), "Body", "PlasticGloss")
    before = len(shaping.parts)
    cone_filter((0, 0, 0), 0.085, 0.060, 0.150)
    for obj, _, _ in shaping.parts[before:]:
        obj.data.transform(Matrix.Translation((0.52, 0.965, 2.065)) @ Matrix.Rotation(math.radians(80), 4, "Y"))
with option("air.snorkel"):  # up the pillar, for rivers and for looks
    plenum()
    keep(join("SnorkelBox", soft(box("b", (0.24, 0.18, 0.30), (0.60, 0.960, 1.66)), 0.025, 3), bent("hose", [(0.50, 0.965, 1.60), (0.34, 0.985, 1.58), (0.14, 0.985, 1.54), (0, 0.930, 1.52)], 0.042, 16)), "Body", "Plastic")
    mast = [(0.975, 0.880, 1.420), (1.005, 0.960, 1.380), (0.985, 1.100, 1.200), (0.915, 1.300, 0.880), (0.840, 1.600, 0.610), (0.805, 1.780, 0.470), (0.805, 1.910, 0.430)]
    keep(join("Snorkel", bent("mast", mast, 0.036, 18), soft(box("head", (0.105, 0.130, 0.110), (0.805, 1.955, 0.440)), 0.026, 3), box("foot", (0.022, 0.120, 0.17), (0.972, 0.880, 1.420), 0.008, 2)), "Body", "PlasticGloss")
    keep(join("SnorkelMouth", *[box("slat", (0.080, 0.006, 0.012), (0.805, 1.920 + 0.022 * k, 0.496), 0, 1) for k in range(4)], box("strap", (0.060, 0.030, 0.05), (0.845, 1.560, 0.645), 0.004, 1)), "Body", "Trim")

# --- What blows into it ---


def spinner(center, size, side):
    """A small turbo, its mouth to the front."""
    x, y, z = center
    s_ = size
    cold, out, _ = snail("Cold", (x, y, z + 0.050 * s_), 0.052 * s_, 0.030 * s_, 0.55, 1.0, math.radians(90 + side * 50), side)
    face_ = z + 0.050 * s_
    bell = lathe("Bell", [(0.050 * s_, face_ - 0.026 * s_), (0.050 * s_, face_ + 0.016 * s_), (0.036 * s_, face_ + 0.030 * s_), (0.036 * s_, face_ + 0.062 * s_), (0.031 * s_, face_ + 0.062 * s_), (0.031 * s_, face_ - 0.010 * s_)], "z", (x, y, 0), 28, closed=True)
    keep(join("ColdSide", cold, bell), "Body", "Chrome")
    keep(cylinder("Shaft", 0.044 * s_, z - 0.026 * s_, z + 0.026 * s_, "z", (x, y, 0), 24, 0.004), "Body", "PlasticGloss")
    hot, _, _ = snail("Hot", (x, y, z - 0.055 * s_), 0.046 * s_, 0.032 * s_, 0.55, 1.0, math.radians(-90), side)
    keep(join("HotSide", hot, cylinder("core", 0.046 * s_, z - 0.080 * s_, z - 0.028 * s_, "z", (x, y, 0), 24), bent("feed", [(side * 0.36, 0.640, 1.70), (side * 0.40, 0.660, z - 0.10), (x, y - 0.075 * s_, z - 0.055 * s_)], 0.026 * s_, 12)), "Body", "Burnt")
    return out


with option("turbo.twins"):
    ends = [spinner((side * 0.430, 0.800, 1.960), 1.05, side) for side in (-1, 1)]
    for side, end in zip((-1, 1), ends):
        keep(bent("ChargePipe", [end, (side * 0.36, 0.955, 2.02), (side * 0.18, 0.995, 1.96), (side * 0.045, 0.990, 1.80), (side * 0.030, 0.930, 1.60)], 0.029, 16), "Body", "Chrome")
        cone_filter((side * 0.430, 0.800, 2.085), 0.052, 0.040, 0.080)
with option("turbo.diesel"):  # one, the size of a bucket
    end = spinner((0.405, 0.800, 1.930), 1.85, 1)
    keep(bent("ChargePipe", [end, (0.30, 0.990, 2.00), (0.12, 1.000, 1.95), (0.02, 0.990, 1.78), (0, 0.930, 1.60)], 0.042, 18), "Body", "Chrome")
    keep(join("Couplers", *clamps([((0.20, 0.998, 1.978), (1, 0, 0.3)), ((0.045, 0.996, 1.84), (0.4, 0, 1))], 0.043)), "Body", "Accent")
before = len(shaping.parts)
borrow.stretch(globals(), 'with option("blower.roots"):', "def runners():")
for obj, _, _ in shaping.parts[before:]:
    obj.data.transform(Matrix.Translation((0, 0.215, 0.290)))
borrow.take(globals(), "bar", "around")  # that stretch uses the same words for something else

# --- What it breathes out ---


def logs():
    for side in (-1, 1):
        keep(join("Manifold", *[bent("m", [(side * 0.270, 0.735, z), (side * 0.320, 0.715, z), (side * 0.345, 0.670, z)], 0.024, 10, 3) for z in BANKS], cylinder("log", 0.032, 1.26, 1.74, "z", (side * 0.350, 0.655, 0), 18, 0.008),
                  bent("down", [(side * 0.350, 0.655, 1.30), (side * 0.345, 0.560, 1.24), (side * 0.300, 0.430, 1.15)], 0.030, 12)), "Body", "Metal")


def headers(material):
    for side in (-1, 1):
        pipes = [bent("h", [(side * 0.270, 0.735, z), (side * 0.340, 0.745, z), (side * 0.400, 0.680, z + (1.45 - z) * 0.2), (side * 0.395, 0.560, 1.42 + (z - 1.42) * 0.4), (side * (0.335 + 0.02 * k), 0.430, 1.30)], 0.020, 12, 5) for k, z in enumerate(BANKS)]
        keep(join("Headers", *pipes), "Body", material)


def open_end(at, way, radius, material="Chrome"):
    """The last bit of a pipe, open, with soot in it."""
    m = Matrix.Translation(at) @ Vector((0, 0, 1)).rotation_difference(Vector(way).normalized()).to_matrix().to_4x4()
    keep(moved(lathe("Tip", [(radius - 0.004, 0), (radius, -0.010), (radius, -0.20), (radius - 0.006, -0.20), (radius - 0.007, -0.006)], "z", (0, 0, 0), 28, closed=True), m), "Body", material)
    keep(moved(cylinder("Soot", radius - 0.005, -0.080, -0.075, "z", (0, 0, 0), 24), m), "Body", "Trim")


with option("pipes.stock"):  # one, out of sight behind the right rear wheel
    logs()
    keep(join("Exhaust", bent("e", [(0.24, 0.42, 1.10), (0.25, 0.37, 0.40), (0.26, 0.37, -0.90)], 0.034, 12), cylinder("silencer", 0.095, -1.30, -0.75, "z", (0.24, 0.39, 0), 24, 0.012), bent("e", [(0.25, 0.39, -1.30), (0.30, 0.50, -1.75), (0.50, 0.42, -2.25), (0.80, 0.36, -2.52)], 0.032, 12)), "Body", "Metal")
    open_end((0.930, 0.350, -2.600), (1, -0.06, -0.55), 0.036)
with option("pipes.twin"):  # straight back under the bumper, two and two
    headers("Chrome")
    for side in (-1, 1):
        keep(bent("Pipe", [(side * 0.30, 0.42, 1.25), (side * 0.27, 0.37, 0.50), (side * 0.27, 0.37, -1.10), (side * 0.30, 0.53, -1.80), (side * 0.50, 0.44, -2.45), (side * 0.60, 0.420, -2.80)], 0.036, 12), "Body", "Metal")
        for x in (0.555, 0.665):
            open_end((side * x, 0.415, -3.010), (0, 0.10, -1), 0.049)
with option("pipes.side"):  # along the sills
    headers("Burnt")
    for side in (-1, 1):
        keep(bent("Pipe", [(side * 0.33, 0.42, 1.25), (side * 0.55, 0.36, 1.14), (side * 0.90, 0.355, 1.06), (side * 0.985, 0.355, 0.96), (side * 0.985, 0.355, -0.85)], 0.052, 18), "Body", "Chrome")
        shield = [box("guard", (0.012, 0.070, 0.11), (side * 1.036, 0.362, z), 0.003, 1) for z in np.linspace(0.80, -0.45, 11)]
        keep(join("Guards", *shield), "Body", "Burnt")
        open_end((side * 1.055, 0.340, -1.020), (side * 0.75, -0.08, -1), 0.054)
        keep(tube("Turn", [(side * 0.985, 0.355, -0.84), (side * 0.990, 0.352, -0.91), (side * 1.012, 0.347, -0.965)], 0.052, 18), "Body", "Chrome")
STACK_X, STACK_Z = 0.690, -1.120
with option("pipes.stacks"):  # up through the bed, as on a long-haul tractor
    headers("Chrome")
    for side in (-1, 1):
        x = side * STACK_X
        keep(join("Stack", cylinder("s", 0.070, 0.760, 1.830, "y", (x, 0, STACK_Z), 30), lathe("flange", [(0.070, 0.770), (0.105, 0.770), (0.105, 0.785), (0.070, 0.785)], "y", (x, 0, STACK_Z), 30, closed=True)), "Body", "Chrome")
        guard = lathe("g", [(0.086, 1.05), (0.090, 1.05), (0.090, 1.62), (0.086, 1.62)], "y", (x, 0, STACK_Z), 30, closed=True)
        cut(guard, *[box("slot", (0.4, 0.022, 0.050), (x, y, STACK_Z)) for y in np.linspace(1.10, 1.57, 9)])
        keep(guard, "Body", "PlasticGloss")
        open_end((x, 1.980, STACK_Z - 0.060), (0, 1, -0.42), 0.074)
        keep(swept("Neck", [(x, 1.80, STACK_Z), (x, 1.84, STACK_Z - 0.004), (x, 1.88, STACK_Z - 0.018)], [0.070, 0.071, 0.072], 28), "Body", "Chrome")

with option("cooling.stock"):
    keep(box("Radiator", (0.96, 0.44, 0.06), (0, 0.800, 2.300), 0.010, 1), "Body", "Trim")
    fan = [cylinder("hub", 0.045, 1.880, 1.930, "z", (0, 0.70, 0), 18)]
    for k in range(7):
        fan.append(moved(box("blade", (0.075, 0.150, 0.004), (0, 0.115, 0)), Matrix.Translation((0, 0.70, 1.905)) @ Matrix.Rotation(2 * math.pi * k / 7, 4, "Z") @ Matrix.Rotation(0.45, 4, "Y")))
    keep(join("Fan", *fan, bent("Hose", [(0.05, 0.820, 1.80), (0.12, 0.930, 1.92), (0.26, 0.990, 2.12), (0.30, 0.970, 2.28)], 0.026, 12)), "Body", "Plastic")
with option("cooling.race"):
    keep(join("Core", box("core", (0.86, 0.42, 0.060), (0, 0.800, 2.300), 0.004, 1), *[box("tank", (0.065, 0.450, 0.085), (side * 0.460, 0.800, 2.295), 0.014, 2) for side in (-1, 1)]), "Body", "Chrome")
    rings, blades = [], []
    for x in (-0.205, 0.205):
        rings.append(lathe("ring", [(0.185, 2.268), (0.185, 2.230), (0.176, 2.230), (0.176, 2.268)], "z", (x, 0.800, 0), 36, closed=True))
        rings.append(cylinder("motor", 0.048, 2.205, 2.250, "z", (x, 0.800, 0), 24, 0.006))
        for k in range(8):
            blades.append(moved(box("blade", (0.050, 0.125, 0.003), (0, 0.112, 0)), Matrix.Translation((x, 0.800, 2.250)) @ Matrix.Rotation(2 * math.pi * k / 8, 4, "Z") @ Matrix.Rotation(0.45, 4, "Y")))
    keep(join("Fans", *rings), "Body", "PlasticGloss")
    keep(join("Blades", *blades), "Body", "Plastic")
    keep(bent("Silicone", [(0.05, 0.820, 1.80), (0.12, 0.930, 1.92), (0.30, 0.990, 2.10), (0.42, 0.985, 2.26)], 0.028, 14), "Body", "Accent")

# --- Four driven wheels: a box that splits the drive, with a shaft forward ---
with option("drive.all"):
    keep(join("Transfer", soft(box("case", (0.40, 0.20, 0.24), (0.06, 0.420, 0.28)), 0.030, 3), cylinder("snout", 0.055, 0.40, 0.52, "z", (0.20, 0.400, 0), 20, 0.008), cylinder("snout", 0.055, 0.04, 0.16, "z", (0, 0.420, 0), 20, 0.008)), "Body", "Metal")
keep(join("Gearbox", soft(box("bell", (0.36, 0.30, 0.20), (0, 0.560, 1.08)), 0.040, 3), soft(box("case", (0.24, 0.24, 0.62), (0, 0.480, 0.70)), 0.030, 3)), "Body", "Metal")

# --- The front ----------------------------------------------------------------------------------------------------


def lamp_pod(x, y, z, radius, group="Body"):
    keep(lathe("Spot", [(0.0005, -radius * 0.70), (radius * 0.62, -radius * 0.55), (radius * 0.98, -radius * 0.10), (radius, radius * 0.22), (radius * 0.93, radius * 0.26), (radius * 0.90, radius * 0.16)], "z", (x, y, z), 26), group, "PlasticGloss")
    keep(cylinder("SpotLens", radius * 0.90, radius * 0.12, radius * 0.20, "z", (x, y, z), 26, 0.004), group, "Headlight")


with option("nose.bull"):  # over the bumper, up past the lamps
    y0, y1, z0 = 0.560, 1.020, 2.950
    hoop = [(-0.500, 0.480, 2.900), (-0.500, 0.620, z0), (-0.500, y1 - 0.08, z0), (-0.460, y1 - 0.02, z0), (-0.40, y1, z0), (0.40, y1, z0), (0.460, y1 - 0.02, z0), (0.500, y1 - 0.08, z0), (0.500, 0.620, z0), (0.500, 0.480, 2.900)]
    keep(join("BullBar", bar("hoop", hoop, 0.031), bar("mid", [(-0.500, 0.850, z0), (0.500, 0.850, z0)], 0.024), bar("low", [(-0.500, 0.700, z0), (0.500, 0.700, z0)], 0.024),
              *[bar("post", [(x, 0.700, z0), (x, y1, z0)], 0.020) for x in (-0.18, 0.18)],
              *[bar("wing", [(side * 0.500, 0.700, z0), (side * 0.800, 0.720, 2.900), (side * 0.930, 0.760, 2.800), (side * 0.935, 0.900, 2.785), (side * 0.800, 0.985, 2.880), (side * 0.500, 0.950, z0)], 0.022) for side in (-1, 1)]), "Body", "Accent")
    keep(soft(prism(rounded([(-0.300, 0.440), (0.300, 0.440), (0.360, 0.545), (-0.360, 0.545)], 0.02), "z", 2.86, 2.872, "Skid"), 0.003, 1), "Body", "Chrome")
with option("nose.winch"):  # folded plate, a winch and two hooks
    steel = [bumper("Steel", 2.930, 0.500, 0.760, 0.10, 0.990, 0.190, "x"), *[box("fin", (0.012, 0.30, 0.24), (side * 0.47, 0.63, 2.78), 0.003, 1) for side in (-1, 1)]]
    lip = steel[0]
    cut(lip, box("mouth", (0.62, 0.135, 0.5), (0, 0.640, 2.95), 0.0), *[cylinder("hole", 0.062, 2.6, 3.1, "z", (side * 0.63, 0.640, 0), 24) for side in (-1, 1)])
    keep(join("WinchBumper", *steel, tube("hoop", [(-0.42, 0.755, 2.88), (-0.36, 0.930, 2.90), (-0.28, 0.985, 2.90), (0.28, 0.985, 2.90), (0.36, 0.930, 2.90), (0.42, 0.755, 2.88)], 0.028, 14)), "Body", "PlasticGloss")
    keep(join("Winch", cylinder("drum", 0.050, -0.20, 0.20, "x", (0, 0.640, 2.845), 24), *[cylinder("end", 0.068, *sorted((side * 0.20, side * 0.30)), "x", (0, 0.640, 2.845), 24, 0.008) for side in (-1, 1)]), "Body", "Metal")
    keep(join("Rope", *[lathe("turn", [(0.052, x - 0.006), (0.060, x), (0.052, x + 0.006)], "x", (0, 0.640, 2.845), 24) for x in np.linspace(-0.18, 0.18, 28)], tube("line", [(0.02, 0.640, 2.900), (0.0, 0.640, 2.950)], 0.007, 8)), "Body", "Accent")
    keep(join("Fairlead", box("f", (0.26, 0.070, 0.022), (0, 0.640, 2.940), 0.010, 2)), "Body", "Chrome")
    for side in (-1, 1):
        lamp_pod(side * 0.63, 0.640, 2.865, 0.058)
        keep(join("Shackle", *[tube("s", [(side * 0.40 + dx, 0.530, 2.935), (side * 0.40 + dx, 0.500, 2.965), (side * 0.40, 0.455, 2.975)], 0.012, 8) for dx in (-0.030, 0.030)]), "Body", "Accent")
    keep(box("PlateFront", (0.40, 0.110, 0.010), (0, 0.820, 2.925), 0.004, 1), "Body", "Plate")
with option("nose.tube"):  # what desert racers use
    main = [[(side * 0.36, 0.460, 2.55), (side * 0.38, 0.430, 2.80), (side * 0.40, 0.560, 2.930), (side * 0.40, 0.740, 2.930)] for side in (-1, 1)]
    keep(join("TubeFront", *[bar("t", line, 0.026) for line in main], *[bar("t", [(-0.90, y, 2.66), (-0.78, y, 2.80), (-0.40, y, 2.930), (0.40, y, 2.930), (0.78, y, 2.80), (0.90, y, 2.66)], 0.026) for y in (0.560, 0.740)],
              *[bar("t", [(side * 0.78, 0.560, 2.80), (side * 0.78, 0.740, 2.80)], 0.020) for side in (-1, 1)]), "Body", "Accent")
    keep(soft(prism(Polygon([(2.92, 0.600), (2.80, 0.425), (2.40, 0.395), (2.40, 0.408), (2.79, 0.440), (2.905, 0.605)]), "x", -0.36, 0.36, "SkidPlate"), 0.002, 1), "Body", "Chrome")
    for x in (-0.24, 0, 0.24):
        lamp_pod(x, 0.650, 2.900, 0.078)

with option("hood.cowl"):
    def cowl_scoop(a, b, c):
        t, s_ = (c + 1) / 2, abs(a)
        z = 1.115 + 0.95 * t
        return a * (0.330 - 0.090 * t), top_center(z) - 0.010 + b * (0.012 + 0.070 * (1 - t) ** 0.8) * (1 - 0.20 * s_ ** 4), z
    keep(cage("Cowl", 9, [0, 0.5, 1], [-1, -0.6, 0, 0.6, 1], cowl_scoop, 2), "Hood", "Paint")
    keep(box("CowlMouth", (0.56, 0.046, 0.008), (0, top_center(1.115) + 0.030, 1.112), 0.010, 2), "Hood", "Trim")
with option("hood.louvres"):
    for side in (-1, 1):
        keep(join("Louvres", *[soft(box("l", (0.200, 0.016, 0.040), (side * 0.290, top_center(z) + 0.008, z), rotate_x=0.35), 0.005, 1) for z in np.linspace(1.42, 2.02, 9)]), "Hood", "PlasticGloss")
        keep(box("LouvreBack", (0.225, 0.006, 0.68), (side * 0.290, top_center(1.72) + 0.002, 1.72), 0.002, 1, rotate_x=0.040), "Hood", "Trim")

# --- The roof ---
ROOF_FRONT = 0.42
with option("roof.markers"):  # five small amber lamps
    for x in (-0.52, -0.26, 0, 0.26, 0.52):
        y = 1.822 - 0.028 * (abs(x) / 0.75) ** 3
        keep(cage("Marker", 5, [0, 1], [-1, 0, 1], lambda a, b, c, x=x, y=y: (x + a * 0.045 * (1 - 0.35 * max(0, c)), y - 0.012 + b * 0.034 * (1 - 0.4 * abs(c)), 0.375 + c * 0.055), 2), "Body", "Marker")
with option("roof.bar"):
    keep(join("LightBar", soft(box("b", (1.18, 0.078, 0.070), (0, 1.900, 0.395)), 0.012, 2), *[box("foot", (0.030, 0.110, 0.050), (side * 0.60, 1.855, 0.380), 0.004, 1) for side in (-1, 1)], *[box("fin", (1.10, 0.004, 0.018), (0, 1.878 + 0.011 * k, 0.354)) for k in range(5)]), "Body", "PlasticGloss")
    keep(box("LightBarLens", (1.12, 0.050, 0.012), (0, 1.900, 0.433), 0.005, 2), "Body", "Headlight")
with option("roof.rack"):
    rails_ = [bar("r", [(side * 0.62, 1.835, 0.30), (side * 0.62, 1.920, 0.24), (side * 0.62, 1.920, -0.70), (side * 0.62, 1.835, -0.76)], 0.017) for side in (-1, 1)]
    rails_ += [bar("x", [(-0.62, 1.915, z), (0.62, 1.915, z)], 0.013) for z in np.linspace(0.20, -0.66, 7)]
    keep(join("RoofRack", *rails_), "Body", "PlasticGloss")
    for x in (-0.36, -0.12, 0.12, 0.36):
        lamp_pod(x, 1.985, 0.245, 0.070)

# --- The sides ---
with option("steps.tube"):
    for side in (-1, 1):
        keep(join("SideTube", bar("t", [(side * 0.86, 0.400, 0.90), (side * 1.000, 0.385, 0.80), (side * 1.010, 0.385, -0.62), (side * 0.86, 0.400, -0.74)], 0.036), *[box("b", (0.30, 0.030, 0.050), (side * 0.80, 0.415, z), 0.004, 1) for z in (0.55, -0.35)]), "Body", "Chrome")
        keep(join("Tread", *[box("p", (0.052, 0.010, 0.36), (side * 1.008, 0.420, z), 0.004, 1) for z in (0.42, -0.36)]), "Body", "Rubber")
with option("steps.board"):
    for side in (-1, 1):
        keep(soft(box("Board", (0.170, 0.034, 1.86), (side * 0.985, 0.400, 0.08)), 0.010, 2), "Body", "PlasticGloss")
        keep(join("Ribs", *[box("r", (0.120, 0.008, 0.016), (side * 0.990, 0.420, z)) for z in np.linspace(-0.76, 0.92, 29)]), "Body", "Rubber")
        keep(box("Edge", (0.012, 0.020, 1.84), (side * 1.070, 0.402, 0.08), 0.004, 1), "Body", "Chrome")
with option("arches.flares"):
    for z in (FRONT_AXLE, REAR_AXLE):
        for side in (-1, 1):
            rows, steps = [(WELL - 0.014, 0.004), (WELL - 0.016, 0.088), (WELL + 0.008, 0.096), (WELL + 0.052, 0.056), (WELL + 0.074, 0.010), (WELL + 0.076, -0.008)], 40
            verts, faces, bolts_ = [], [], []
            for k in range(steps + 1):
                t = math.radians(-6 + 192 * k / steps)
                c, s_ = math.cos(t), math.sin(t)
                fade_ = min(1, k / 5, (steps - k) / 5) ** 0.5
                for r_, out in rows:
                    probe = max(r_, WELL + 0.008)
                    y1, z1 = min(WHEEL_Y + 0.015 + probe * s_, 1.06), z + probe * c
                    verts.append((side * (beside(max(y1, 0.45), z1) + (out * (0.40 + 0.60 * fade_) if out > 0.01 else out)), min(WHEEL_Y + 0.015 + r_ * s_, 1.075), z + r_ * c))
                if k in range(4, 38, 4):
                    y1, z1 = WHEEL_Y + 0.015 + (WELL + 0.046) * s_, z + (WELL + 0.046) * c
                    x1 = beside(min(max(y1, 0.45), 1.05), z1) + 0.058 * (0.40 + 0.60 * fade_)
                    bolts_.append(cylinder("bolt", 0.010, *sorted((side * x1, side * (x1 + 0.014))), "x", (0, min(y1, 1.05), z1), 8))
            n = len(rows)
            flare = add_mesh("Flare", verts, [(k * n + i, k * n + i + 1, (k + 1) * n + i + 1, (k + 1) * n + i) for k in range(steps) for i in range(n - 1)])
            if sum(p.normal.x * side for p in flare.data.polygons) < 0:
                flare.data.flip_normals()
            keep(flare, "Body", "PlasticGloss")
            keep(join("FlareBolts", *bolts_), "Body", "Chrome")

# --- The bed ---
with option("bed.bar"):  # a sport bar behind the cab, with lamps on it
    for z, lean in ((-1.10, 0.0),):
        hoop = [(-0.80, 1.10, z), (-0.80, 1.60, z), (-0.76, 1.76, z), (-0.66, 1.86, z), (-0.50, 1.90, z), (0.50, 1.90, z), (0.66, 1.86, z), (0.76, 1.76, z), (0.80, 1.60, z), (0.80, 1.10, z)]
        stays = [bar("s", [(side * 0.790, 1.660, z), (side * 0.815, 1.150, -1.95)], 0.024) for side in (-1, 1)]
        keep(join("SportBar", bar("hoop", hoop, 0.031), *stays, *[box("foot", (0.10, 0.012, 0.13), (side * 0.835, 1.138, at), 0.003, 1) for side in (-1, 1) for at in (z, -1.95)], bar("cross", [(-0.79, 1.62, z), (0.79, 1.62, z)], 0.018)), "Body", "Accent")
        for x in (-0.36, -0.12, 0.12, 0.36):
            lamp_pod(x, 1.975, z + 0.01, 0.078)
with option("bed.box"):  # a tool box from side to side, behind the cab
    keep(join("ToolBox", soft(box("lid", (1.66, 0.075, 0.44), (0, 1.185, -1.225)), 0.012, 2), box("tub", (1.50, 0.36, 0.40), (0, 0.980, -1.225), 0.008, 1), *[box("rib", (1.60, 0.006, 0.012), (0, 1.224, z), 0.002, 1) for z in np.linspace(-1.40, -1.05, 8)]), "Body", "Chrome")
    keep(join("Latches", *[box("l", (0.090, 0.050, 0.014), (x, 1.165, -1.450), 0.006, 2) for x in (-0.50, 0.50)]), "Body", "PlasticGloss")
with option("bed.cover"):
    keep(soft(box("Cover", (1.70, 0.030, 1.735), (0, 1.142, (BED_FRONT + TAIL) / 2 - 0.004)), 0.010, 2), "Body", "PlasticGloss")
    keep(join("CoverFolds", *[box("f", (1.66, 0.006, 0.014), (0, 1.157, z), 0.002, 1) for z in (-1.42, -1.86, -2.30)]), "Body", "Rubber")
with option("bed.wing"):  # nobody needs one on a pickup
    def plank(a, b, c):
        return a * 0.900, 1.500 + b * 0.026 * (1 - 0.6 * abs(c)) + 0.050 * max(0, -c) ** 1.5 - 0.012 * (1 - c * c), -2.560 + c * 0.150
    keep(cage("Plank", 9, [0, 1], [-1, -0.5, 0, 0.6, 1], plank, 2), "Body", "PlasticGloss")
    for side in (-1, 1):
        keep(prism(rounded([(-2.38, 1.575), (-2.74, 1.605), (-2.74, 1.430), (-2.42, 1.410)], 0.014), "x", *sorted((side * 0.898, side * 0.908)), "EndPlate"), "Body", "Accent")
        keep(soft(prism(Polygon([(-2.42, 1.125), (-2.66, 1.125), (-2.63, 1.500), (-2.50, 1.500)]), "x", side * 0.835 - 0.007, side * 0.835 + 0.007, "Upright"), 0.002, 1), "Body", "PlasticGloss")
        keep(box("Foot", (0.070, 0.010, 0.28), (side * 0.850, 1.138, -2.54), 0.003, 1), "Body", "PlasticGloss")

# --- For a trailer, one day ---
BALL = (0, 0.520, -3.115)
with option("tow.ball"):
    keep(join("Hitch", box("receiver", (0.090, 0.090, 0.26), (0, 0.440, -2.880), 0.006, 1), box("cross", (1.00, 0.080, 0.080), (0, 0.440, -2.780), 0.008, 1), box("bar", (0.062, 0.062, 0.24), (0, 0.440, -3.030), 0.004, 1), box("shelf", (0.075, 0.022, 0.110), (0, 0.470, -3.110), 0.006, 1), *[tube("ring", [(side * 0.075, 0.440, -2.965), (side * 0.115, 0.415, -2.975), (side * 0.075, 0.395, -2.965)], 0.008, 8) for side in (-1, 1)]), "Body", "PlasticGloss")
    keep(join("Ball", cage("ball", 5, [0, 0.25, 0.5, 0.75, 1], [-1, -0.5, 0, 0.5, 1], lambda a, b, c: tuple(Vector(BALL) + Vector((a, b * 2 - 1, c)).normalized() * 0.029), 1), cylinder("neck", 0.014, 0.478, 0.505, "y", (0, 0, BALL[2]), 16), cylinder("nut", 0.024, 0.440, 0.459, "y", (0, 0, BALL[2]), 6)), "Body", "Chrome")
    keep(box("Socket", (0.060, 0.050, 0.030), (0.17, 0.455, -2.900), 0.006, 1), "Body", "Plastic")
with option("tow.pintle"):  # ball, pin and a rack to set the height
    keep(join("Hitch", box("receiver", (0.100, 0.100, 0.26), (0, 0.440, -2.880), 0.006, 1), box("cross", (1.10, 0.090, 0.090), (0, 0.440, -2.780), 0.008, 1), box("bar", (0.070, 0.070, 0.20), (0, 0.440, -3.010), 0.004, 1),
              *[box("side", (0.012, 0.32, 0.080), (side * 0.045, 0.440, -3.100), 0.003, 1) for side in (-1, 1)], box("shelf", (0.095, 0.026, 0.130), (0, 0.470, -3.150), 0.006, 1)), "Body", "Accent")
    keep(join("Ball", cage("ball", 5, [0, 0.25, 0.5, 0.75, 1], [-1, -0.5, 0, 0.5, 1], lambda a, b, c: tuple(Vector((0, 0.525, -3.165)) + Vector((a, b * 2 - 1, c)).normalized() * 0.032), 1), cylinder("neck", 0.016, 0.480, 0.508, "y", (0, 0, -3.165), 16), *[cylinder("pin", 0.009, -0.065, 0.065, "x", (0, y, -3.100), 10) for y in (0.32, 0.38, 0.44, 0.50, 0.56)]), "Body", "Chrome")

# --- Inside, to fit ---
with option("cage.cab"):
    half_hoop = [(0.755, 0.58, -0.640), (0.755, 1.10, -0.640), (0.735, 1.35, -0.640), (0.690, 1.60, -0.640), (0.620, 1.690, -0.640), (0.48, 1.725, -0.640), (0.30, 1.733, -0.640)]
    hoop = [(-x, y, z) for x, y, z in half_hoop] + half_hoop[::-1]
    keep(join("Cage", tube("hoop", hoop, 0.021, 12), tube("bar", [(-0.750, 1.16, -0.640), (0.750, 1.16, -0.640)], 0.017, 10), tube("x", [(-0.690, 1.590, -0.640), (0.750, 1.17, -0.640)], 0.016, 10), tube("x", [(0.690, 1.590, -0.640), (-0.750, 1.17, -0.640)], 0.016, 10),
              *[tube("stay", [(side * 0.700, 1.560, -0.640), (side * 0.680, 1.12, -0.855)], 0.016, 10) for side in (-1, 1)]), "Body", "Accent")
borrow.take(globals(), "bottle")


def bottles(*at):
    before = len(shaping.parts)
    for z in at:
        bottle(z)
    for obj, _, _ in shaping.parts[before:]:  # upright against the back wall of the cab, where the back seat's middle is
        obj.data.transform(Matrix.Translation((0, 0.400, 0)))


with option("nitro.single"):
    bottles(-0.735)
with option("nitro.twin"):
    bottles(-0.735)
    before = len(shaping.parts)
    bottles(-0.735)
    for obj, _, _ in shaping.parts[before:]:
        obj.data.transform(Matrix.Translation((0, 0.215, -0.02)))

# --- Wheels -----------------------------------------------------------------------------------------------------------

R, W = WHEEL_RADIUS, TIRE_WIDTH / 2
tire = lathe("Tire", [(0.246, -W + 0.022), (0.268, -W + 0.004), (0.320, -W - 0.006), (0.368, -W + 0.004), (0.388, -W + 0.022), (0.392, -W + 0.050), (0.392, W - 0.050), (0.388, W - 0.022), (0.368, W - 0.004), (0.320, W + 0.006), (0.268, W - 0.004), (0.246, W - 0.022)], "x", (0, 0, 0), 48, closed=True)
lugs = []
for k in range(26):
    turn = 2 * math.pi * k / 26
    for side in (-1, 1):
        # A lug that comes round the shoulder, and a block nearer the middle, half a step on.
        lug = prism(Polygon([(side * (W + 0.002), 0.352), (side * (W - 0.004), 0.390), (side * (W - 0.030), R), (side * (W - 0.078), R), (side * (W - 0.078), 0.385), (side * (W - 0.030), 0.380)]).buffer(0), "z", -0.031, 0.031, "lug")
        lugs.append(moved(lug, Matrix.Rotation(turn + (0.12 if side > 0 else 0), 4, "X")))
        lugs.append(moved(box("block", (0.050, 0.022, 0.066), (side * 0.032, R - 0.011, side * 0.012), 0.0), Matrix.Rotation(turn + 0.06, 4, "X")))
keep(join("Tire", tire, *lugs), "Wheel", "Rubber")
borrow.take(globals(), "lip_and_barrel", "center", "spokes", "ledge")


def ring_of_bolts(face, count, radius=0.0062, out=0.2045):
    return [cylinder("b", radius, face, face + 0.008, "x", (0, out * math.cos(a), out * math.sin(a)), 6) for a in np.linspace(0, 2 * math.pi, count, endpoint=False) + 0.1]


def hub(face, material="Chrome"):
    keep(lathe("Hub", [(0.001, face + 0.030), (0.030, face + 0.028), (0.036, face + 0.018), (0.040, face - 0.012)], "x", (0, 0, 0), 24), "Wheel", material)


with option("wheels.stock"):  # six polished spokes, as it came
    face, barrel = lip_and_barrel(0.030, "Rim")
    spoke = Polygon([(-0.030, 0.040), (0.030, 0.040), (0.031, 0.110), (0.052, 0.206), (-0.052, 0.206), (-0.031, 0.110)]).buffer(-0.005).buffer(0.005)
    keep(join("Rim", barrel, *spokes(6, spoke, face, 0.014, (0.012, 0.105, 0.012), 0.034), center(face, False), ledge(face)), "Wheel", "Rim")
    hub(face, "Rim")
with option("wheels.wagon"):  # white steel, for the farm
    face, barrel = lip_and_barrel(0.058, "Rim")
    slot = Polygon([(-0.026, 0.130), (0.026, 0.130), (0.032, 0.172), (-0.032, 0.172)]).buffer(0.008)
    plate_ = lathe("plate", [(0.030, face - 0.012), (0.066, face - 0.012), (0.090, face + 0.012), (0.184, face + 0.006), (0.207, face - 0.004), (0.207, face - 0.011), (0.184, face - 0.001), (0.090, face + 0.005), (0.066, face - 0.019), (0.030, face - 0.019)], "x", (0, 0, 0), 48, closed=True)
    cut(plate_, *[moved(prism(slot, "x", face - 0.05, face + 0.05, "hole"), Matrix.Rotation(2 * math.pi * k / 8, 4, "X")) for k in range(8)])
    keep(join("Rim", barrel, plate_), "Wheel", "Rim")
    center(face, False)
    hub(face)
with option("wheels.bead"):  # a bolted ring that holds the tyre on at no pressure at all
    face, barrel = lip_and_barrel(0.048, "Rim")
    spoke = Polygon([(-0.024, 0.040), (0.024, 0.040), (0.030, 0.140), (0.040, 0.206), (-0.040, 0.206), (-0.030, 0.140)]).buffer(-0.004).buffer(0.004)
    keep(join("Rim", barrel, *spokes(8, spoke, face, 0.020, None, 0.030), center(face, False), ledge(face)), "Wheel", "Rim")
    keep(lathe("Bead", [(0.222, W + 0.002), (0.222, W + 0.014), (0.264, W + 0.014), (0.264, W - 0.002)], "x", (0, 0, 0), 48, closed=True), "Wheel", "Accent")
    keep(join("BeadBolts", *ring_of_bolts(W + 0.013, 24, 0.0070, 0.243)), "Wheel", "Chrome")
    hub(face, "Accent")
with option("wheels.mags"):  # slots from the seventies
    face, barrel = lip_and_barrel(0.040, "Chrome")
    dish = lathe("dish", [(0.030, face + 0.004), (0.075, face + 0.010), (0.130, face + 0.012), (0.207, face - 0.001), (0.207, face - 0.024), (0.130, face - 0.014), (0.075, face - 0.016), (0.030, face - 0.020)], "x", (0, 0, 0), 60, closed=True)
    slot = Polygon([(-0.024, 0.112), (0.024, 0.112), (0.036, 0.166), (-0.036, 0.166)]).buffer(0.010)
    cut(dish, *[moved(prism(slot, "x", face - 0.06, face + 0.06, "hole"), Matrix.Rotation(2 * math.pi * k / 5, 4, "X")) for k in range(5)])
    keep(join("Rim", barrel, dish, center(face, False)), "Wheel", "Rim")
    hub(face)
with option("wheels.brute"):  # eight fat Y spokes and a dark face
    face, barrel = lip_and_barrel(0.036, "Rim")
    fork = Polygon([(-0.018, 0.040), (0.018, 0.040), (0.018, 0.105), (0.060, 0.207), (0.030, 0.207), (0, 0.142), (-0.030, 0.207), (-0.060, 0.207), (-0.018, 0.105)]).buffer(-0.002).buffer(0.002)
    keep(join("Rim", barrel, *spokes(8, fork, face, 0.016, None, 0.032), center(face, False), ledge(face)), "Wheel", "Rim")
    keep(join("Rivets", *ring_of_bolts(face + 0.002, 16, 0.0052, 0.198)), "Wheel", "Accent")
    hub(face, "Accent")
with option("wheels.dually"):  # deep, with ten holes, off a much bigger truck
    face, barrel = lip_and_barrel(0.098, "Chrome")
    bowl = lathe("bowl", [(0.030, face + 0.062), (0.086, face + 0.062), (0.098, face + 0.052), (0.120, face + 0.006), (0.207, face - 0.002), (0.207, face - 0.010), (0.114, face - 0.002), (0.090, face + 0.046), (0.030, face + 0.052)], "x", (0, 0, 0), 60, closed=True)
    cut(bowl, *[cylinder("hole", 0.0185, face - 0.05, face + 0.05, "x", (0, 0.163 * math.cos(a), 0.163 * math.sin(a)), 18) for a in np.linspace(0, 2 * math.pi, 10, endpoint=False)])
    keep(join("Rim", barrel, bowl), "Wheel", "Rim")
    keep(join("Nuts", *[cylinder("n", 0.0095, face + 0.060, face + 0.080, "x", (0, 0.064 * math.cos(a), 0.064 * math.sin(a)), 6) for a in np.linspace(0, 2 * math.pi, 8, endpoint=False)]), "Wheel", "Chrome")
    keep(lathe("Cap", [(0.001, face + 0.108), (0.026, face + 0.104), (0.034, face + 0.090), (0.036, face + 0.058)], "x", (0, 0, 0), 24), "Wheel", "Chrome")
with option("wheels.saw"):  # for those with the pass
    face, barrel = lip_and_barrel(0.050, "Chrome")
    tooth = Polygon([(-0.034, 0.042), (0.020, 0.042), (0.030, 0.110), (0.074, 0.207), (0.012, 0.207), (-0.014, 0.120)]).buffer(-0.002).buffer(0.002)
    keep(join("Rim", barrel, *spokes(9, tooth, face, 0.024, None, 0.028), center(face, False), ledge(face)), "Wheel", "Rim")
    keep(join("Bolts", *ring_of_bolts(face, 27, 0.0055, 0.1995)), "Wheel", "Chrome")
    keep(lathe("Spike", [(0.001, face + 0.080), (0.012, face + 0.050), (0.026, face + 0.026), (0.038, face + 0.014), (0.040, face - 0.012)], "x", (0, 0, 0), 8), "Wheel", "Accent")
keep(lathe("Disc", [(0.06, -0.012), (0.172, -0.012), (0.172, -0.038), (0.06, -0.038)], "x", (0, 0, 0), 40, closed=True), "Wheel", "Metal")
arc = Polygon([(r * math.sin(a), r * math.cos(a)) for r, span in ((0.198, np.linspace(-0.42, 0.42, 9)), (0.108, np.linspace(0.42, -0.42, 9))) for a in span])
caliper = soft(prism(arc, "x", -0.064, 0.008, "Caliper"))
caliper.data.transform(Matrix.Rotation(math.radians(90), 4, "X"))
keep(caliper, "Caliper", "Accent")

PIVOTS = {
    "Body": (0, 0, 0),
    "DoorRight": (0.955, 0.8, DOOR_FRONT - 0.005), "DoorLeft": (-0.955, 0.8, DOOR_FRONT - 0.005),
    "Hood": (0, 1.085, 1.100), "Boot": (0, 0.712, -2.760),
    "Driver": (0, 0, 0), "SteeringWheel": (0, 0, 0), "Wheel": (0, 0, 0), "Caliper": (0, 0, 0),
    "NeedleRpm": tuple(rpm.translation + LIFT.translation), "NeedleSpeed": tuple(kmh.translation + LIFT.translation),
}

# --- What can be loaded. Each around its own middle, for src/shared/CargoMesh ------------------------------------------

load = {}


def cargo(name, *made):
    """made: (object, material)."""
    before = len(shaping.parts)
    for obj, material in made:
        keep(obj, name, material)
    load[name] = shaping.parts[before:]
    del shaping.parts[before:]


DRUM, TALL = 0.280, 0.440
drum = [(0.001, -TALL + 0.018), (DRUM - 0.022, -TALL + 0.018), (DRUM - 0.016, -TALL), (DRUM, -TALL + 0.006), (DRUM - 0.004, -TALL + 0.030)]
for y in (-0.145, 0.145):
    drum += [(DRUM - 0.008, y - 0.022), (DRUM + 0.003, y), (DRUM - 0.008, y + 0.022)]
drum += [(DRUM - 0.004, TALL - 0.030), (DRUM, TALL - 0.006), (DRUM - 0.016, TALL), (DRUM - 0.022, TALL - 0.018), (0.001, TALL - 0.018)]
cargo("Barrel", (lathe("Drum", drum, "y", (0, 0, 0), 32), "Drum"),
      (join("Bungs", cylinder("b", 0.032, TALL - 0.019, TALL - 0.004, "y", (0.150, 0, 0), 14, 0.003), cylinder("b", 0.018, TALL - 0.019, TALL - 0.004, "y", (-0.170, 0, 0), 12, 0.003)), "Metal"),
      (lathe("Band", [(DRUM - 0.0045, -0.075), (DRUM - 0.003, -0.070), (DRUM - 0.003, 0.070), (DRUM - 0.0045, 0.075)], "y", (0, 0, 0), 32), "Band"))
CRATE = 0.230
boards = [box("b", (CRATE * 2, 0.105, 0.018), (0, -CRATE + 0.060 + k * 0.1135, side * (CRATE - 0.009)), 0.003, 1) for k in range(4) for side in (-1, 1)]
boards += [box("b", (0.018, 0.105, CRATE * 2 - 0.036), (side * (CRATE - 0.009), -CRATE + 0.060 + k * 0.1135, 0), 0.003, 1) for k in range(4) for side in (-1, 1)]
boards += [box("b", (0.105, 0.018, CRATE * 2), (-CRATE + 0.060 + k * 0.1135, side * (CRATE + 0.002), 0), 0.003, 1) for k in range(4) for side in (-1, 1)]
posts = [box("p", (0.045, CRATE * 2 - 0.012, 0.020), (sx * (CRATE - 0.024), 0, sz * (CRATE + 0.006)), 0.003, 1) for sx in (-1, 1) for sz in (-1, 1)]
cargo("Crate", (join("Boards", *boards), "Wood"), (join("Posts", *posts), "WoodDark"))
for n in (1, 2, 3):
    rng = np.random.default_rng(40 + n)
    points = rng.normal(size=(17, 3))
    points = points / np.linalg.norm(points, axis=1)[:, None] * rng.uniform(0.86, 1.05, (17, 1)) * np.array([1.0, 0.84, 0.94]) * 1.10
    import bmesh
    bm = bmesh.new()
    for p in points:
        bm.verts.new(p)
    hull_ = bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    mesh = bpy.data.meshes.new("rock")
    bm.to_mesh(mesh)
    bm.free()
    rock = bpy.data.objects.new("rock", mesh)
    scene.collection.objects.link(rock)
    cargo(f"Rock{n}", (soft(fix_normals(rock), 0.05, 1), "Stone"))
LOG = 0.105
cargo("Log", (cylinder("Log", LOG, -0.72, 0.72, "z", (0, 0, 0), 18, 0.004), "Bark"), (join("Ends", *[cylinder("e", LOG - 0.010, *sorted((s * 0.715, s * 0.7215)), "z", (0, 0, 0), 18) for s in (-1, 1)]), "Wood"))

if __name__ == "__main__":
    import car_export
    car_export.OUT = "src/shared/TruckMesh"
    car_export.run(finished({"Paint": 1.2, "PlasticGloss": 1.0, "Rubber": 0.8}), PIVOTS, None, "truck_model.py")
    shaping.parts[:] = [part for group in load.values() for part in group]
    shaping.references.clear()
    car_export.OUT = "src/shared/CargoMesh"
    car_export.run(finished(), {name: (0, 0, 0) for name in load}, None, "truck_model.py")
