"""What makes each of the cars in fleet.py what it is. All shapes are our own; none is a copy of a real car.
Curves are (z, value) pairs. Lamps and openings are outlines seen from the front, x and y, for the right half."""

SPECS = {}

SPECS["hatch"] = {
    "show": (228, 90, 28), "stock": "wheels.stock,exhaust.stock,intake.stock,cooling.stock,tune.stock,plush.dog",
    "nose": 2.02, "tail": -1.93, "axles": (1.28, -1.25), "wheel": 0.325, "wheel_y": 0.350, "tire": 0.215, "track": 0.735, "inner": 0.50, "bottom": 0.20,
    "top_center": [(-1.93, 0.965), (0.80, 0.965), (1.25, 0.925), (1.70, 0.850), (2.02, 0.730)],
    "top_edge": [(-1.93, 0.945), (0.80, 0.940), (1.25, 0.890), (1.70, 0.805), (2.02, 0.690)],
    "bottom_line": [(-1.93, 0.270), (-1.4, 0.210), (1.4, 0.200), (2.02, 0.235)],
    "width": [(-1.93, 0.800), (-1.3, 0.850), (0.0, 0.865), (1.3, 0.855), (2.02, 0.790)],
    "bulge": (0.016, 0.022), "nose_round": (0.24, 0.62, [0.07, 0.02, 0.0, 0.0, 0.02, 0.07, 0.13]), "tail_round": (0.13, 0.40, [0.05, 0.02, 0.0, 0.0, 0.0, 0.02, 0.05]),
    "ridges": [(0.62, 0.012, 0.09, 0.85, 1.95)],
    "cabin": {"roof": 1.440, "base": 0.885, "front": 1.02, "rear": -1.900, "top_front": 0.20, "top_rear": -1.480, "half": 0.805, "half_top": 0.585, "sill": 0.985, "slope": 0.050, "back_power": 1.7, "gate_top": 1.365, "c_pillar": 0.17, "c_low": 1.6, "kick": 0.05, "rear_top": 1.335, "sill_rear": 1.03, "foot_in": 0.28},
    "hood": (0.680, 0.560, 0.985, 1.860), "hole": (0.150, 1.05, 1.62),
    "door": {"front": 0.800, "rear": -0.330, "low": 0.285, "knee": 0.46},
    "gate": (0.640, 0.560, 0.545), "gate_from": -1.30, "gate_deep": 0.26, "roof_edge": 0.05,
    "lamps_front": [{"points": [(0.500, 0.590), (0.760, 0.630), (0.800, 0.720), (0.600, 0.690), (0.490, 0.650)], "name": "Headlight", "radius": 0.018}, {"points": [(0.600, 0.400), (0.720, 0.400), (0.720, 0.445), (0.600, 0.445)], "name": "Indicator", "has_sides": True}],
    "lamps_rear": [{"points": [(0.655, 0.740), (0.900, 0.740), (0.900, 0.925), (0.655, 0.925)], "name": "TailLight"}, {"points": [(0.655, 0.690), (0.900, 0.690), (0.900, 0.732), (0.655, 0.732)], "name": "Indicator", "has_sides": True}, {"points": [(0.480, 0.330), (0.600, 0.330), (0.600, 0.370), (0.480, 0.370)], "name": "ReverseLight"}],
    "openings": [{"points": [(-0.440, 0.610), (0.440, 0.610), (0.420, 0.665), (-0.420, 0.665)], "slats": 1, "frame": "Accent"}, {"points": [(-0.520, 0.285), (0.520, 0.285), (0.460, 0.460), (-0.460, 0.460)], "slats": 4, "posts": 0}],
    "panels": [{"points": [(-0.62, 0.20), (0.62, 0.20), (0.55, 0.395), (-0.55, 0.395)], "way": -1, "material": "Plastic"}],
    "plate": (0.510, 0.480), "back_seat": (0.50, -0.86, 0.60), "floor_y": 0.250,
    "exhausts": {
        "exhaust.stock": {"pipes": [[(0.20, 0.30, 0.95), (0.18, 0.22, 0.30), (0.20, 0.22, -0.90), (0.42, 0.27, -1.62)]], "tips": [((0.460, 0.265, -1.950), (0, -0.05, -1))], "tip": 0.030, "radius": 0.024, "silencer": (0.24, 0.245, -0.95, 0.075, 0.45)},
        "exhaust.sport": {"pipes": [[(0.20, 0.30, 0.95), (0.18, 0.22, 0.30), (0.10, 0.22, -0.90), (0.0, 0.25, -1.62)]], "tips": [((-0.055, 0.270, -1.985), (0, 0, -1)), ((0.055, 0.270, -1.985), (0, 0, -1))], "tip": 0.046, "radius": 0.028},
        "exhaust.big": {"pipes": [[(0.20, 0.30, 0.95), (0.18, 0.22, 0.30), (0.20, 0.22, -0.90), (0.44, 0.26, -1.62)]], "tips": [((0.480, 0.275, -2.080), (0.04, 0.04, -1))], "tip": 0.072, "tip_material": "Burnt", "tip_long": 0.34, "radius": 0.034},
    },
    "dash": (0.98, 0.085, 0.070), "bottles": (0, 0.44, -1.52), "drives": ("drive.all",),
    "engine": {"from": "coupe", "at": (0, 0.54, 1.30), "size": 0.92}, "rims": "coupe", "wing_up": 0.07, "hitch": (0.420, -2.080), "bar_y": (0.28, 0.66), "tail_y": 0.24, "render_far": 0.92, "render_mid": 0.62,
}


def muscle_more(g):
    """Slats over the rear window."""
    with g["option"]("louvers.rear"):
        n, made = 9, []
        for i in range(n):
            y = 0.985 + (1.235 - 0.985) * i / (n - 1)
            z = g["on_cabin"](0, y, -1)
            half = (g["half_at"](y) - 0.10)
            made.append(g["box"]("l", (half * 2, 0.010, 0.105), (0, y + 0.030, z - 0.012), 0.003, 1, rotate_x=-0.10))
        for x in (-0.42, 0.0, 0.42):
            made.append(g["tube"]("r", [(x, y + 0.018, g["on_cabin"](x, y, -1) - 0.012) for y in (0.985, 1.05, 1.12, 1.18, 1.235)], 0.009, 6))
        g["keep"](g["join"]("Louvers", *made), "Body", "PlasticGloss")


SPECS["muscle"] = {
    "show": (24, 62, 128), "stock": "wheels.stock,exhaust.stock,air.stock,cooling.stock,tune.stock,plush.dog",
    "nose": 2.42, "tail": -2.36, "axles": (1.55, -1.32), "wheel": 0.350, "wheel_y": 0.365, "tire": 0.255, "track": 0.800, "inner": 0.54, "bottom": 0.20,
    "top_center": [(-2.36, 0.900), (-1.9, 0.955), (-1.0, 0.965), (0.7, 0.965), (1.4, 0.945), (2.0, 0.905), (2.42, 0.850)],
    "top_edge": [(-2.36, 0.880), (-1.9, 0.930), (-1.3, 0.950), (-0.6, 0.905), (0.7, 0.905), (1.5, 0.890), (2.42, 0.820)],
    "bottom_line": [(-2.36, 0.330), (-1.8, 0.220), (1.6, 0.200), (2.42, 0.260)],
    "width": [(-2.36, 0.860), (-1.35, 0.940), (-0.3, 0.910), (1.5, 0.925), (2.42, 0.850)],
    "bulge": (0.012, 0.030), "fold": (0.40, 0.46, 0.74), "wide": [0.900, 0.945, 0.985, 1.0, 0.985, 0.955, 0.890],
    "nose_round": (0.10, 0.50, [0.16, 0.10, 0.03, 0.02, 0.0, 0.0, 0.03]), "tail_round": (0.07, 0.40, [0.14, 0.10, 0.03, 0.02, 0.0, 0.0, 0.02]),
    "ridges": [(0.34, 0.026, 0.09, 0.75, 2.30), (0.0, 0.010, 0.14, 0.75, 2.30)],
    "cabin": {"roof": 1.330, "base": 0.880, "front": 0.830, "rear": -1.700, "top_front": 0.060, "top_rear": -0.880, "half": 0.800, "half_top": 0.560, "sill": 0.965, "slope": 0.035, "back_power": 1.15, "c_pillar": 0.52, "c_low": 0.72, "rear_top": 1.225, "sill_rear": 0.985, "a_pillar": 0.17, "rear_reach": -0.92, "kick": 0.03, "foot_in": 0.16},
    "hood": (0.700, 0.620, 0.780, 2.200), "hole": (0.170, 1.10, 1.78),
    "door": {"front": 0.700, "rear": -0.560, "low": 0.290, "knee": 0.44},
    "lid": (0.640, 0.660, -1.735, -2.270),
    "lamps_front": [{"points": [(0.520, 0.600), (0.660, 0.600), (0.660, 0.735), (0.520, 0.735)], "name": "Headlight", "radius": 0.060}, {"points": [(0.675, 0.605), (0.800, 0.605), (0.800, 0.730), (0.675, 0.730)], "name": "Headlight", "radius": 0.055}, {"points": [(0.560, 0.395), (0.740, 0.395), (0.740, 0.440), (0.560, 0.440)], "name": "Indicator", "has_sides": True}],
    "lamps_rear": [{"points": [(x, 0.655), (x + 0.115, 0.655), (x + 0.115, 0.775), (x, 0.775)], "name": "TailLight"} for x in (0.330, 0.465, 0.600)] + [{"points": [(0.735, 0.655), (0.840, 0.655), (0.840, 0.775), (0.735, 0.775)], "name": "Indicator", "has_sides": True}, {"points": [(0.520, 0.440), (0.640, 0.440), (0.640, 0.485), (0.520, 0.485)], "name": "ReverseLight"}],
    "openings": [{"points": [(-0.500, 0.590), (0.500, 0.590), (0.500, 0.745), (-0.500, 0.745)], "slats": 5, "posts": 0, "frame": "Chrome"}, {"points": [(-0.480, 0.300), (0.480, 0.300), (0.440, 0.385), (-0.440, 0.385)], "slats": 1}],
    "panels": [], "plate": (0.500, 0.560), "back_seat": (0.380, -0.74, 0.56, False), "floor_y": 0.250, "handle": 0.09,
    "more": muscle_more,
    "exhausts": {
        "exhaust.stock": {"pipes": [[(s * 0.26, 0.32, 1.30), (s * 0.24, 0.22, 0.60), (s * 0.26, 0.21, -0.90), (s * 0.46, 0.27, -2.00)] for s in (-1, 1)], "tips": [((s * 0.480, 0.275, -2.330), (s * 0.05, -0.04, -1)) for s in (-1, 1)], "tip": 0.034, "radius": 0.028},
        "exhaust.dual": {"pipes": [[(s * 0.26, 0.32, 1.30), (s * 0.24, 0.22, 0.60), (s * 0.26, 0.21, -0.90), (s * 0.46, 0.27, -2.00)] for s in (-1, 1)], "tips": [((s * x, 0.275, -2.370), (0, 0, -1)) for s in (-1, 1) for x in (0.420, 0.530)], "tip": 0.046, "radius": 0.032},
        "exhaust.side": {"pipes": [[(s * 0.30, 0.34, 1.20), (s * 0.50, 0.26, 1.00), (s * 0.92, 0.205, 0.80), (s * 0.945, 0.205, 0.40), (s * 0.945, 0.205, -0.62)] for s in (-1, 1)], "tips": [((s * 0.965, 0.205, -0.800), (s * 0.35, 0, -1)) for s in (-1, 1)], "tip": 0.052, "radius": 0.046, "material": "Chrome"},
    },
    "dash": (1.0, 0.030, -0.075), "bottles": (0, 0.50, -1.95), "drives": ("drive.all",),
    "engine": {"from": "truck", "at": (0, 0.500, 1.46), "size": 0.92}, "cool_size": 0.80, "rims": "coupe", "hitch": (0.400, -2.500), "bar_y": (0.28, 0.66), "tail_y": 0.30, "roof": False, "scoop": 0.075, "render_far": 1.08,
}


def super_more(g):
    """A scoop on the roof that feeds the engine, and intakes in the flanks."""
    np = g["np"]
    with g["option"]("roof.scoop"):
        def scoop(a, b, c):
            t = (c + 1) / 2
            z = -0.78 + 0.62 * t
            return a * (0.13 - 0.05 * (1 - t)), g["on_roof"](0, max(z, -0.50)) - 0.02 + b * (0.115 * (0.30 + 0.70 * t ** 0.6)) - (0.10 * max(0, -0.50 - z) / 0.28), z
        g["keep"](g["cage"]("Snorkel", 7, [0, 0.5, 1], [-1, -0.4, 0.3, 1], scoop, 2), "Body", "PlasticGloss")
        g["keep"](g["box"]("SnorkelMouth", (0.20, 0.060, 0.012), (0, g["on_roof"](0, -0.16) + 0.042, -0.155), 0.010, 2), "Body", "Trim")


def super_cut(g):
    for side in (-1, 1):
        poly = g["rounded"]([(-0.80, 0.42), (-0.62, 0.40), (-0.55, 0.72), (-0.84, 0.76)], 0.03)
        g["cut"](g["shell"], g["prism"](poly, "x", *sorted((side * 0.6, side * 2))))
        g["keep"](g["prism"](poly.buffer(0.02), "x", *sorted((side * 0.80, side * 0.81)), "Duct"), "Body", "Trim")
        slats = [g["box"]("s", (0.030, 0.008, 0.30), (side * 0.905, y, -0.70), 0.002, 1, rotate_x=0.12) for y in (0.49, 0.57, 0.65)]
        g["keep"](g["join"]("DuctSlats", *slats), "Body", "PlasticGloss")


SPECS["super"] = {
    "show": (108, 190, 40), "stock": "wheels.stock,exhaust.stock,air.stock,cooling.stock,tune.stock,plush.dog",
    "nose": 2.26, "tail": -2.12, "axles": (1.38, -1.30), "wheel": 0.345, "wheel_y": 0.350, "tire": 0.265, "track": 0.835, "inner": 0.710, "bottom": 0.13, "well_gap": 0.050,
    "top_center": [(-2.12, 0.800), (-1.5, 0.880), (-0.9, 0.890), (0.6, 0.780), (1.1, 0.735), (1.7, 0.610), (2.26, 0.455)],
    "top_edge": [(-2.12, 0.785), (-1.35, 0.885), (-0.7, 0.830), (0.4, 0.760), (1.38, 0.835), (1.8, 0.700), (2.26, 0.430)],
    "bottom_line": [(-2.12, 0.300), (-1.6, 0.160), (1.4, 0.130), (2.26, 0.165)],
    "width": [(-2.12, 0.920), (-1.30, 0.985), (-0.3, 0.930), (0.5, 0.925), (1.38, 0.965), (2.26, 0.830)],
    "bulge": (0.014, 0.020), "fold": (0.36, 0.42, 0.74), "wide": [0.920, 0.955, 0.975, 0.985, 0.995, 0.975, 0.900],
    "nose_round": (0.34, 0.80, [0.04, 0.0, 0.02, 0.05, 0.08, 0.10, 0.12]), "tail_round": (0.10, 0.40, [0.16, 0.10, 0.02, 0.0, 0.0, 0.02, 0.04]),
    "ridges": [(0.55, 0.012, 0.10, 0.95, 2.05)],
    "cabin": {"roof": 1.150, "base": 0.690, "front": 1.120, "rear": -1.020, "top_front": 0.080, "top_rear": -0.560, "half": 0.790, "half_top": 0.500, "sill": 0.845, "slope": 0.025, "back_power": 1.0, "c_pillar": 0.20, "rear_top": 1.075, "sill_rear": 0.955, "sill_front": 0.800, "a_pillar": 0.22, "curve": (0.26, 0.04), "quarter": False, "black": True, "rear_reach": -0.60},
    "hood": (0.640, 0.420, 1.080, 1.960), "hole": (0.165, -1.62, -1.03), "mid": True,
    "door": {"front": 0.860, "rear": -0.420, "low": 0.230, "knee": 0.40},
    "lid": (0.560, 0.600, -1.045, -1.990),
    "lamps_front": [{"points": [(0.440, 0.500), (0.790, 0.600), (0.830, 0.690), (0.700, 0.660), (0.440, 0.555)], "name": "Headlight", "radius": 0.012}, {"points": [(0.640, 0.420), (0.800, 0.455), (0.800, 0.480), (0.640, 0.445)], "name": "Indicator", "has_sides": True, "radius": 0.006}],
    "lamps_rear": [{"points": [(0.300, 0.680), (0.900, 0.695), (0.900, 0.735), (0.300, 0.720)], "name": "TailLight", "radius": 0.010}, {"points": [(0.640, 0.615), (0.880, 0.625), (0.880, 0.662), (0.640, 0.652)], "name": "Indicator", "has_sides": True, "radius": 0.008}, {"points": [(0.480, 0.400), (0.600, 0.400), (0.600, 0.430), (0.480, 0.430)], "name": "ReverseLight"}],
    "openings": [{"points": [(-0.320, 0.215), (0.320, 0.215), (0.300, 0.330), (-0.300, 0.330)], "slats": 2}, {"points": [(0.390, 0.215), (0.760, 0.230), (0.740, 0.370), (0.440, 0.330)], "slats": 2}, {"points": [(-0.760, 0.230), (-0.390, 0.215), (-0.440, 0.330), (-0.740, 0.370)], "slats": 2}, {"points": [(-0.560, 0.560), (0.560, 0.560), (0.580, 0.655), (-0.580, 0.655)], "way": -1, "slats": 3}],
    "panels": [{"points": [(-0.78, 0.13), (0.78, 0.13), (0.62, 0.370), (-0.62, 0.370)], "way": -1, "material": "PlasticGloss"}],
    "plate": (0.375, 0.490), "floor_y": 0.180, "handle": 0.085, "mirror": 0.215, "mirror_size": 0.85, "extra_cut": super_cut, "more": super_more, "face_half": 0.72, "lip_y": 0.18,
    "exhausts": {
        "exhaust.stock": {"pipes": [[(s * 0.24, 0.38, -1.40), (s * 0.26, 0.34, -1.75), (s * 0.24, 0.32, -1.98)] for s in (-1, 1)], "tips": [((s * 0.240, 0.320, -2.110), (0, 0, -1)) for s in (-1, 1)], "tip": 0.046, "radius": 0.030},
        "exhaust.center": {"pipes": [[(s * 0.24, 0.38, -1.40), (s * 0.18, 0.34, -1.75), (s * 0.075, 0.32, -1.98)] for s in (-1, 1)], "tips": [((x, 0.320, -2.150), (0, 0.03, -1)) for x in (-0.110, 0, 0.110)], "tip": 0.050, "radius": 0.030, "tip_material": "Burnt"},
        "exhaust.high": {"pipes": [[(s * 0.24, 0.38, -1.40), (s * 0.30, 0.50, -1.75), (s * 0.20, 0.60, -1.95)] for s in (-1, 1)], "tips": [((s * 0.200, 0.625, -2.140), (0, 0.08, -1)) for s in (-1, 1)], "tip": 0.062, "radius": 0.032, "tip_material": "Burnt", "tip_long": 0.24},
    },
    "dash": (0.98, -0.115, -0.015), "inside": (0.98, 0.90, 0.95, -0.020, 0.005), "visors_off": 1.05, "bottles": (0, 0.36, 1.45), "drives": ("drive.all",),
    "engine": {"from": "truck", "at": (0, 0.420, -1.33), "size": 0.88, "backwards": True}, "cool_size": 0.62, "cooler": (0, -0.22, 2.00), "rims": "coupe", "bar_y": (0.20, 0.48), "tail_y": 0.24, "bars": False, "roof": False, "scoop": 0.055, "wing_up": 0.16, "render_far": 1.02, "render_mid": 0.48,
}


def offroad_more(g):
    """The spare wheel on the door at the back, and a grille of its own."""
    np, keep, lathe = g["np"], g["keep"], g["lathe"]
    y, z = 1.12, g["on_body"](0, 0.95, -1) - 0.015
    R, w = 0.385, 0.235
    keep(lathe("Spare", [(0.235, 0), (R - 0.035, 0), (R - 0.006, -0.030), (R, -0.075), (R, -w + 0.075), (R - 0.006, -w + 0.030), (R - 0.035, -w), (0.255, -w), (0.235, -w + 0.02)], "z", (0.10, y, z), 40, closed=True), "Boot", "Rubber")
    keep(lathe("SpareCover", [(0.0005, -w - 0.012), (0.215, -w - 0.008), (0.262, -w + 0.004), (0.262, -w + 0.020), (0.0005, -w + 0.020)], "z", (0.10, y, z), 36), "Boot", "Paint")
    keep(g["box"]("SpareArm", (0.30, 0.10, 0.05), (0.10, y, z + 0.005), 0.01, 1), "Boot", "Plastic")
    for s in (-1, 1):  # handles to hold on to
        keep(g["bar"]("Rail", [(s * 0.66, 1.03, 0.98), (s * 0.66, 1.075, 1.00), (s * 0.66, 1.075, 1.50), (s * 0.66, 1.02, 1.55)], 0.010), "Body", "PlasticGloss")


SPECS["offroad"] = {
    "show": (150, 142, 104), "stock": "wheels.stock,exhaust.stock,air.stock,cooling.stock,tune.stock,plush.dog",
    "nose": 2.06, "tail": -2.10, "axles": (1.36, -1.34), "wheel": 0.405, "wheel_y": 0.445, "tire": 0.275, "track": 0.770, "inner": 0.52, "bottom": 0.50, "well_gap": 0.080, "well_up": 0.02,
    "top_center": [(-2.10, 1.100), (0.80, 1.100), (1.3, 1.085), (2.06, 1.050)],
    "top_edge": [(-2.10, 1.090), (0.80, 1.085), (1.3, 1.065), (2.06, 1.025)],
    "bottom_line": [(-2.10, 0.600), (-1.5, 0.520), (1.5, 0.500), (2.06, 0.560)],
    "width": [(-2.10, 0.870), (0.0, 0.890), (1.4, 0.885), (2.06, 0.850)],
    "bulge": (0.0, 0.0), "fold": (0.40, 0.44, 0.80), "wide": [0.955, 0.985, 1.0, 1.0, 0.995, 0.985, 0.955], "shoulder": 0.020,
    "nose_round": (0.035, 0.30, [0.06, 0.03, 0.0, 0.0, 0.0, 0.0, 0.02]), "tail_round": (0.02, 0.30, [0.03, 0.01, 0.0, 0.0, 0.0, 0.0, 0.01]), "corner": 0.6, "creases": {0: 0.9, 2: 0.4, 3: 0.4, 5: 0.6, 6: 0.7}, "crown": 4,
    "ridges": [(0.45, 0.018, 0.10, 0.85, 1.95)],
    "cabin": {"roof": 1.860, "base": 1.030, "front": 0.830, "rear": -2.060, "top_front": 0.460, "top_rear": -1.960, "half": 0.850, "half_top": 0.735, "sill": 1.150, "slope": 0.0, "back_power": 1.0, "crease": 0.6, "c_pillar": 0.13, "gate_top": 1.765, "rear_top": 1.700, "sill_rear": 1.200, "a_pillar": 0.15, "curve": (0.04, 0.01), "pillar": 0.085, "taper": 0.01, "foot_in": 0.20, "posts": [-0.98], "top": 1.745},
    "hood": (0.700, 0.680, 0.790, 1.940), "hole": (0.170, 1.00, 1.66),
    "door": {"front": 0.760, "rear": -0.220, "low": 0.590, "knee": 0.70, "cut": 0.06},
    "gate": (0.690, 0.620, 0.650, 0.650), "gate_from": -1.80, "gate_deep": 0.18, "gate_side": True, "boot_axis": "Y", "boot_open": 70, "roof_edge": 0.03,
    "lamps_front": [{"points": [(0.545, 0.800), (0.740, 0.800), (0.740, 0.990), (0.545, 0.990)], "name": "Headlight", "radius": 0.090}, {"points": [(0.760, 0.800), (0.815, 0.800), (0.815, 0.920), (0.760, 0.920)], "name": "Indicator", "has_sides": True}],
    "lamps_rear": [{"points": [(0.735, 0.860), (0.850, 0.860), (0.850, 1.020), (0.735, 1.020)], "name": "TailLight"}, {"points": [(0.735, 0.775), (0.850, 0.775), (0.850, 0.850), (0.735, 0.850)], "name": "Indicator", "has_sides": True}, {"points": [(0.735, 0.725), (0.850, 0.725), (0.850, 0.765), (0.735, 0.765)], "name": "ReverseLight"}],
    "openings": [{"points": [(-0.500, 0.800), (0.500, 0.800), (0.500, 0.970), (-0.500, 0.970)], "slats": 0, "posts": 8, "frame": "Plastic"}],
    "panels": [{"points": [(-1.0, 0.50), (1.0, 0.50), (1.0, 0.735), (-1.0, 0.735)], "way": 1, "material": "Plastic"}, {"points": [(-1.0, 0.50), (1.0, 0.50), (1.0, 0.690), (-1.0, 0.690)], "way": -1, "material": "Plastic"}],
    "plate": (0.655, 0.640), "back_seat": (0.83, -0.95, 0.60), "floor_y": 0.560, "arch_trim": 0.050, "steps": True, "skirts": False, "splitters": False, "diffusers": False, "mirror_size": 1.35, "mirror_material": "Plastic", "handle_material": "Plastic", "more": offroad_more,
    "exhausts": {
        "exhaust.stock": {"pipes": [[(0.28, 0.55, 1.10), (0.36, 0.48, 0.40), (0.38, 0.48, -0.90), (0.62, 0.52, -1.90)]], "tips": [((0.640, 0.520, -2.120), (0.10, -0.10, -1))], "tip": 0.036, "radius": 0.028, "silencer": (0.38, 0.50, -0.6, 0.085, 0.5)},
        "exhaust.dual": {"pipes": [[(s * 0.28, 0.55, 1.10), (s * 0.36, 0.48, 0.40), (s * 0.38, 0.48, -0.90), (s * 0.62, 0.52, -1.90)] for s in (-1, 1)], "tips": [((s * 0.640, 0.520, -2.150), (s * 0.10, 0, -1)) for s in (-1, 1)], "tip": 0.052, "radius": 0.032},
        "exhaust.side": {"pipes": [[(s * 0.30, 0.55, 1.10), (s * 0.55, 0.49, 0.80), (s * 0.80, 0.47, 0.40), (s * 0.82, 0.47, -0.45)] for s in (-1, 1)], "tips": [((s * 0.885, 0.470, -0.640), (s * 0.8, 0, -1)) for s in (-1, 1)], "tip": 0.050, "radius": 0.040, "material": "Burnt", "tip_material": "Burnt"},
    },
    "dash": (1.0, 0.290, -0.10), "bottles": (0, 0.72, -1.50), "drives": (),
    "engine": {"from": "truck", "at": (0, 0.665, 1.32), "size": 0.88}, "cool_size": 0.80, "rims": "truck", "hitch": (0.560, -2.240), "bar_y": (0.58, 1.04), "tail_y": 0.58, "wing_up": 0.10, "render_far": 1.08, "render_mid": 0.85,
}


def van_cut(g):
    for s in (-1, 1):  # the sliding door and its rail
        g["groove"]([(0.02, 1.02), (0.02, 0.36), (-0.03, 0.30), (-0.96, 0.30), (-1.02, 0.44), (-1.02, 1.02)], s)
        g["groove"]([(-1.03, 0.86), (-1.98, 0.86)], s, wide=0.009)


def van_more(g):
    """A second row further back, since there is room for one."""
    for z, y in ((-1.62, 0.70),):
        half = 0.58
        g["keep"](g["join"]("ThirdRow", g["soft"](g["box"]("c", (half * 2, 0.14, 0.42), (0, y, z)), 0.04, 3), g["soft"](g["box"]("b", (half * 2, 0.52, 0.12), (0, y + 0.31, z - 0.25), rotate_x=-0.16), 0.04, 3)), "Body", "Seat")


SPECS["van"] = {
    "show": (176, 186, 196), "stock": "wheels.stock,exhaust.stock,intake.stock,cooling.stock,tune.stock,plush.dog",
    "nose": 2.36, "tail": -2.42, "axles": (1.55, -1.43), "wheel": 0.335, "wheel_y": 0.355, "tire": 0.215, "track": 0.800, "inner": 0.56, "bottom": 0.22,
    "top_center": [(-2.42, 1.020), (1.10, 1.020), (1.60, 0.960), (2.05, 0.860), (2.36, 0.740)],
    "top_edge": [(-2.42, 1.005), (1.10, 0.995), (1.60, 0.925), (2.05, 0.815), (2.36, 0.700)],
    "bottom_line": [(-2.42, 0.300), (-1.8, 0.230), (1.6, 0.220), (2.36, 0.260)],
    "width": [(-2.42, 0.890), (-1.4, 0.935), (0.8, 0.940), (1.6, 0.915), (2.36, 0.830)],
    "bulge": (0.010, 0.006), "nose_round": (0.32, 0.75, [0.07, 0.02, 0.0, 0.0, 0.04, 0.10, 0.16]), "tail_round": (0.10, 0.40, [0.05, 0.02, 0.0, 0.0, 0.0, 0.01, 0.03]), "fold": (0.38, 0.43, 0.78),
    "cabin": {"roof": 1.760, "base": 0.940, "front": 1.560, "rear": -2.380, "top_front": 0.520, "top_rear": -2.080, "half": 0.885, "half_top": 0.680, "sill": 1.050, "slope": 0.030, "back_power": 1.5, "gate_top": 1.665, "rear_top": 1.630, "sill_rear": 1.090, "a_pillar": 0.30, "c_pillar": 0.14, "c_low": 1.3, "foot_in": 0.30, "posts": [-1.00], "curve": (0.20, 0.06), "top": 1.655},
    "hood": (0.720, 0.560, 1.530, 2.110), "hole": (0.150, 1.56, 1.96),
    "door": {"front": 1.090, "rear": 0.040, "low": 0.300, "knee": 0.46},
    "gate": (0.740, 0.480, 0.640), "gate_from": -1.85, "gate_deep": 0.28, "roof_edge": 0.05,
    "lamps_front": [{"points": [(0.500, 0.600), (0.800, 0.640), (0.850, 0.770), (0.620, 0.730), (0.500, 0.690)], "name": "Headlight", "radius": 0.020}, {"points": [(0.600, 0.380), (0.740, 0.380), (0.740, 0.425), (0.600, 0.425)], "name": "Indicator", "has_sides": True}],
    "lamps_rear": [{"points": [(0.760, 0.780), (0.960, 0.780), (0.960, 0.985), (0.760, 0.985)], "name": "TailLight"}, {"points": [(0.760, 0.700), (0.960, 0.700), (0.960, 0.770), (0.760, 0.770)], "name": "Indicator", "has_sides": True}, {"points": [(0.760, 0.650), (0.960, 0.650), (0.960, 0.690), (0.760, 0.690)], "name": "ReverseLight"}],
    "openings": [{"points": [(-0.450, 0.590), (0.450, 0.590), (0.440, 0.680), (-0.440, 0.680)], "slats": 2, "frame": "Chrome"}, {"points": [(-0.500, 0.300), (0.500, 0.300), (0.460, 0.430), (-0.460, 0.430)], "slats": 3}],
    "panels": [{"points": [(-0.80, 0.22), (0.80, 0.22), (0.74, 0.420), (-0.74, 0.420)], "way": -1, "material": "Plastic"}],
    "plate": (0.500, 0.570), "back_seat": (0.68, -0.55, 0.60), "floor_y": 0.280, "extra_cut": van_cut, "more": van_more, "mirror_size": 1.2, "mirror_back": 0.10,
    "exhausts": {
        "exhaust.stock": {"pipes": [[(0.20, 0.32, 1.50), (0.22, 0.24, 0.80), (0.24, 0.24, -1.00), (0.52, 0.28, -2.10)]], "tips": [((0.560, 0.270, -2.410), (0.06, -0.08, -1))], "tip": 0.030, "radius": 0.026, "silencer": (0.28, 0.26, -1.2, 0.085, 0.5)},
        "exhaust.sport": {"pipes": [[(0.20, 0.32, 1.50), (0.22, 0.24, 0.80), (0.24, 0.24, -1.00), (0.52, 0.28, -2.10)]], "tips": [((x, 0.280, -2.460), (0, 0, -1)) for x in (0.480, 0.590)], "tip": 0.046, "radius": 0.030},
        "exhaust.big": {"pipes": [[(0.20, 0.32, 1.50), (0.22, 0.24, 0.80), (0.24, 0.24, -1.00), (0.52, 0.28, -2.10)]], "tips": [((0.560, 0.290, -2.550), (0.05, 0.05, -1))], "tip": 0.076, "tip_material": "Burnt", "tip_long": 0.34, "radius": 0.036},
    },
    "dash": (1.10, 0.190, 0.38), "driver": 0.42, "bottles": (0, 0.52, -2.05), "drives": ("drive.all",),
    "engine": {"from": "coupe", "at": (0, 0.58, 1.62), "size": 0.92}, "rims": "coupe", "hitch": (0.420, -2.570), "bar_y": (0.30, 0.70), "tail_y": 0.28, "wing_up": 0.10, "render_far": 1.16, "render_mid": 0.78,
}


def lorry_cut(g):
    """The flap under the windscreen and the locker behind the door, which stand in for a hood and a boot."""
    r, split, keep = g["rounded"], g["split"], g["keep"]
    keep(split(g["shell"], r([(-0.86, 1.30), (0.86, 1.30), (0.86, 1.68), (-0.86, 1.68)], 0.04), "z", 2.30, 4, "Flap"), "Hood", "Paint")
    keep(split(g["shell"], r([(0.70, 1.16), (1.22, 1.16), (1.22, 1.60), (0.70, 1.60)], 0.03), "x", 0.6, 2, "Locker"), "Boot", "Paint")
    keep(g["box"]("LockerBox", (0.02, 0.50, 0.58), (0.86, 1.38, 0.96)), "Body", "Carpet")
    keep(g["box"]("FlapBack", (1.80, 0.44, 0.02), (0, 1.49, 2.52)), "Body", "Trim")


def lorry_more(g):
    np, math, keep, box, join, cylinder, soft, bar, option, lathe = (g[k] for k in ("np", "math", "keep", "box", "join", "cylinder", "soft", "bar", "option", "lathe"))
    prism, Polygon, tube, cage = g["prism"], g["Polygon"], g["tube"], g["cage"]
    # The frame and all that hangs from it.
    rails = [box("rail", (0.085, 0.26, 5.0), (s * 0.43, 0.83, -0.12), 0.006, 1) for s in (-1, 1)]
    rails += [box("tie", (0.80, 0.14, 0.09), (0, 0.80, z), 0.006, 1) for z in (0.3, -0.6, -1.35, -2.30)]
    keep(join("Frame", *rails, cylinder("axle", 0.085, -0.90, 0.90, "x", (0, 0.52, -1.85), 16), box("beam", (1.70, 0.12, 0.12), (0, 0.46, 1.95), 0.02, 1), cylinder("shaft", 0.050, -1.85, 1.0, "z", (0, 0.60, 0), 12)), "Body", "Trim")
    keep(cage("Diff", 5, [0, 0.5, 1], [-1, 0, 1], lambda a, b, c: tuple(np.array((0, 0.52, -1.85)) + np.array((a, b * 2 - 1, c)) / max(1e-6, math.sqrt(a * a + (b * 2 - 1) ** 2 + c * c)) * 0.21), 2), "Body", "Trim")
    for s in (-1, 1):  # tanks
        keep(cylinder("Tank", 0.305, -0.86, 0.30, "z", (s * 0.86, 0.68, 0), 32, 0.03), "Body", "Chrome")
        keep(join("Straps", *[cylinder("strap", 0.311, z - 0.022, z + 0.022, "z", (s * 0.86, 0.68, 0), 32) for z in (-0.62, 0.06)]), "Body", "Trim")
        # Mudguards over the wheels at the back.
        ring = []
        for t in np.linspace(math.radians(8), math.radians(172), 19):
            ring.append((-1.85 + 0.575 * math.cos(t), 0.52 + 0.575 * math.sin(t)))
        inner_ = [(-1.85 + (z + 1.85) * 0.975, 0.52 + (y - 0.52) * 0.975) for z, y in ring]
        keep(prism(Polygon(ring + inner_[::-1]), "x", *sorted((s * 0.60, s * 1.20)), "Guard"), "Body", "PlasticGloss")
        keep(box("Flap", (0.56, 0.42, 0.012), (s * 0.92, 0.42, -2.45), 0.004, 1), "Body", "Rubber")
        keep(box("Stay", (0.20, 0.05, 0.05), (s * 0.52, 1.07, -1.85), 0.005, 1), "Body", "Trim")
        # Steps up to the door.
        keep(join("Steps", *[soft(box("step", (0.22, 0.030, 0.42), (s * 1.09, y, 1.28 - 0.04 * i)), 0.006, 1) for i, y in enumerate((0.42, 0.74, 1.02))]), "Body", "Chrome")
        keep(box("StepBack", (0.02, 0.72, 0.44), (s * 0.97, 0.72, 1.26), 0.006, 1), "Body", "Trim")
    keep(join("Deck", box("deck", (1.10, 0.025, 1.30), (0, 0.985, -0.28), 0.006, 1), *[box("t", (1.06, 0.010, 0.020), (0, 1.002, z)) for z in np.linspace(-0.85, 0.28, 10)]), "Body", "Metal")
    # The plate a trailer rides on.
    plate = Polygon([(-0.46, -1.34), (0.46, -1.34), (0.47, -1.62), (0.40, -1.92), (0.10, -2.12), (0.045, -1.72), (-0.045, -1.72), (-0.10, -2.12), (-0.40, -1.92), (-0.47, -1.62)]).buffer(0.02).buffer(-0.02)
    keep(prism(plate, "y", 1.075, 1.115, "FifthWheel"), "Body", "Metal")
    keep(join("PlateFeet", *[box("foot", (0.10, 0.13, 0.34), (s * 0.40, 1.01, -1.66), 0.01, 1) for s in (-1, 1)]), "Body", "Trim")
    keep(join("Hoses", *[tube("hose", [(x, 1.75, 0.50), (x * 1.5, 1.62, 0.30), (x * 2, 1.35, 0.10), (x, 1.12, -0.10), (x * 0.6, 1.05, -0.30)], 0.014, 8) for x in (-0.16, -0.06, 0.06, 0.16)]), "Body", "Accent")
    # The bar at the very back.
    keep(box("RearBar", (2.10, 0.15, 0.06), (0, 0.76, -2.60), 0.01, 1), "Body", "PlasticGloss")
    for s, side in ((1, "Right"), (-1, "Left")):
        keep(box("Tail", (0.17, 0.095, 0.020), (s * 0.94, 0.76, -2.636), 0.006, 1), "Body", "TailLight")
        keep(box("Turn", (0.12, 0.095, 0.020), (s * 0.785, 0.76, -2.636), 0.006, 1), "Body", "Indicator" + side)
        keep(box("Back", (0.09, 0.095, 0.020), (s * 0.67, 0.76, -2.636), 0.006, 1), "Body", "ReverseLight")
    keep(box("PlateRear", (0.44, 0.115, 0.010), (0, 0.76, -2.637), 0.004, 1), "Body", "Plate")
    keep(box("PlateFront", (0.44, 0.100, 0.010), (0, 0.615, g["on_body"](0, 0.615, 1) + 0.006), 0.004, 1), "Body#plate.front", "Plate")
    keep(box("Bunk", (2.05, 0.16, 0.55), (0, 1.62, 0.90), 0.05, 3), "Body", "Seat")
    keep(box("BackWall", (2.06, 0.90, 0.02), (0, 2.12, 0.70), 0.005, 1), "Body", "Interior")
    top = g["on_roof"]
    with option("fairing.roof"):
        def dome(a, b, c):
            t = (c + 1) / 2
            z = 0.62 + 1.55 * t
            return a * (0.98 - 0.10 * t), top(a * 0.9, z) - 0.03 + b * 0.92 * (1 - t ** 2.2) ** 0.75 * (1 - 0.06 * a * a), z
        keep(cage("Fairing", 9, [0, 0.4, 0.8, 1], [-1, -0.7, -0.2, 0.3, 0.7, 1], dome, 2), "Body", "Paint")
    with option("fairing.side"):
        for s in (-1, 1):
            keep(soft(prism(Polygon([(0.60, 0.46), (0.60, 1.10), (0.44, 1.14), (-0.98, 1.14), (-1.16, 0.98), (-1.06, 0.46)]), "x", *sorted((s * 1.165, s * 1.195)), "Side"), 0.006, 1), "Body", "Paint")
    with option("horns.air"):
        for x in (-0.36, 0.36):
            z = 1.75
            y = top(x, z) + 0.085
            keep(lathe("Horn", [(0.0005, -0.36), (0.022, -0.36), (0.022, -0.04), (0.032, 0.10), (0.052, 0.20), (0.088, 0.262), (0.080, 0.262), (0.040, 0.16), (0.0005, 0.08)], "z", (x, y, z), 24), "Body", "Chrome")
            keep(join("HornFeet", *[box("f", (0.03, 0.09, 0.03), (x, y - 0.055, z + d), 0.004, 1) for d in (-0.26, 0.04)]), "Body", "Chrome")
    with option("visor.sun"):
        y = 2.80
        line = [(x, g["on_cabin"](x, y, 1)) for x in np.linspace(-0.98, 0.98, 17)]
        poly = Polygon([(x, z + 0.02) for x, z in line] + [(x, z + 0.27) for x, z in line[::-1]])
        keep(g["moved"](prism(poly, "y", y, y + 0.018, "Visor"), g["Matrix"].Translation((0, 0.07, 0)) @ g["Matrix"].Translation((0, y, 2.6)) @ g["Matrix"].Rotation(0.30, 4, "X") @ g["Matrix"].Translation((0, -y, -2.6))), "Body", "PlasticGloss")
        keep(join("VisorLamps", *[box("l", (0.10, 0.022, 0.012), (x, y + 0.078, g["on_cabin"](x, y, 1) + 0.20), 0.004, 1) for x in (-0.7, -0.35, 0, 0.35, 0.7)]), "Body", "Marker")


SPECS["lorry"] = {
    "show": (176, 34, 30), "stock": "wheels.stock,exhaust.stock,air.stock,cooling.stock,tune.stock,plush.dog",
    "cab": True, "nose": 2.75, "tail": 0.56, "rear_end": -2.64, "axles": (1.95, -1.85), "wheel": 0.500, "wheel_y": 0.520, "tire": 0.330, "track": 0.985, "inner": 0.66, "bottom": 0.34, "well_gap": 0.075, "well_up": 0.03,
    "top_center": [(0.56, 1.790), (2.75, 1.760)], "top_edge": [(0.56, 1.785), (2.75, 1.740)],
    "bottom_line": [(0.56, 1.080), (1.10, 1.060), (1.40, 0.420), (2.10, 0.350), (2.75, 0.370)],
    "width": [(0.56, 1.195), (2.0, 1.210), (2.75, 1.170)], "corner": 0.45,
    "nose_round": (0.12, 0.60, [0.10, 0.05, 0.0, 0.0, 0.02, 0.03, 0.04]), "tail_round": (0.02, 0.20, [0.0] * 7), "wide": [0.970, 0.990, 1.0, 1.0, 0.995, 0.990, 0.980], "fold": (0.30, 0.34, 0.80), "creases": {0: 0.8, 2: 0.3, 3: 0.3, 5: 0.2, 6: 0.3},
    "cabin": {"roof": 3.020, "base": 1.700, "front": 2.690, "rear": 0.560, "top_front": 2.420, "top_rear": 0.620, "half": 1.185, "half_top": 1.080, "sill": 1.880, "slope": 0.0, "back_power": 1.0, "front_power": 1.25, "crease": 0.45, "sill_front": 1.850, "top": 2.720, "a_pillar": 0.16, "rear_window": False, "quarter": False, "curve": (0.12, 0.01), "pillar": 0.095, "taper": 0.0},
    "door": {"front": 2.540, "rear": 1.420, "low": 1.130, "knee": 1.20, "cut": 0.03}, "handle": 0.42,
    "lamps_front": [{"points": [(0.620, 0.520), (1.060, 0.520), (1.090, 0.690), (0.640, 0.690)], "name": "Headlight", "radius": 0.025}, {"points": [(1.080, 0.760), (1.300, 0.760), (1.300, 0.900), (1.080, 0.900)], "name": "Indicator", "has_sides": True}],
    "lamps_rear": [],
    "openings": [{"points": [(-0.780, 0.780), (0.780, 0.780), (0.820, 1.230), (-0.820, 1.230)], "slats": 7, "posts": 0, "frame": "Chrome"}, {"points": [(-0.480, 0.420), (0.480, 0.420), (0.480, 0.530), (-0.480, 0.530)], "slats": 2}],
    "panels": [], "floor": False, "extra_cut": lorry_cut, "more": lorry_more, "mirror": 0.170, "mirror_size": 2.6, "mirror_up": 0.30, "mirror_back": -0.02, "mirror_material": "PlasticGloss", "handle_material": "Chrome", "wipers": (0.95, 0.20),
    "exhausts": {
        "exhaust.stock": {"pipes": [[(0.30, 0.80, 1.60), (0.55, 0.62, 0.90), (0.62, 0.42, 0.45)]], "tips": [((0.700, 0.400, 0.330), (0.8, -0.3, -0.5))], "tip": 0.060, "radius": 0.050},
        "exhaust.stack": {"pipes": [[(0.30, 0.80, 1.60), (0.55, 0.70, 0.80), (0.90, 1.02, 0.42), (0.98, 1.25, 0.40), (0.98, 2.95, 0.40)]], "tips": [((0.980, 3.260, 0.330), (0, 0.8, -0.55))], "tip": 0.080, "radius": 0.066, "material": "Chrome", "tip_long": 0.34},
        "exhaust.stacks": {"pipes": [[(s * 0.30, 0.80, 1.60), (s * 0.55, 0.70, 0.80), (s * 0.90, 1.02, 0.42), (s * 0.98, 1.25, 0.40), (s * 0.98, 3.05, 0.40)] for s in (-1, 1)], "tips": [((s * 0.980, 3.420, 0.310), (0, 0.8, -0.55)) for s in (-1, 1)], "tip": 0.105, "radius": 0.088, "material": "Chrome", "tip_long": 0.40},
    },
    "dash": (1.40, 0.920, 1.780), "driver": 0.50, "seat": 1.39, "cage": False, "bottles": (0, 1.22, 0.10), "drives": (),
    "engine": {"from": "truck", "at": (0, 0.720, 1.90), "size": 1.0}, "cool_size": 1.0, "cooler": (0, 0.0, 2.56), "rims": "truck", "bar_y": (0.46, 1.16), "bar_wide": 1.75, "roof_kinds": "bar", "steps": False, "skirts": False, "splitters": False,
    "pivots": {"Hood": (0, 1.685, 2.70), "Boot": (1.19, 1.605, 0.96)}, "boot_axis": "Z", "boot_open": 80, "hood_open": -80, "render_far": 1.75, "render_mid": 1.45,
    "tubes": [[(-0.98, 0.36, 0.86), (-0.98, 0.36, -0.30)], [(0.98, 0.36, 0.86), (0.98, 0.36, -0.30)], [(-0.80, 0.66, 2.55), (0.80, 0.66, 2.55)], [(-0.80, 0.36, -2.10), (0.80, 0.36, -2.10)]],
}


def ribbon(g, points, radius=0.007, group="Body", material="Glow", name="Seam"):
    """A thin tube of light that lies half in the skin."""
    g["keep"](g["tube"](name, points, radius, 6), group, material)


def cruiser_cut(g):
    for s in (-1, 1):  # the doors at the back, which stay shut
        g["groove"]([(-0.52, 0.98), (-0.52, 0.36), (-0.57, 0.31), (-1.16, 0.31), (-1.24, 0.44), (-1.34, 0.72), (-1.34, 0.98)], s)


def cruiser_more(g):
    np, keep, box, join, tube, cage = (g[k] for k in ("np", "keep", "box", "join", "tube", "cage"))
    beside, on_body, deck, soft = g["beside"], g["on_body"], g["deck"], g["soft"]
    for s in (-1, 1):
        # One long line of chrome from lamp to lamp, another along the sill, and handles for the doors at the back.
        for y, radius in ((0.700, 0.0085), (0.345, 0.0110)):
            first, last = (2.30, -2.36) if y > 0.6 else (1.22, -1.12)
            door = "DoorRight" if s > 0 else "DoorLeft"  # what is on the door opens with it
            for z1, z0, group in ((first, 0.778, "Body"), (0.762, -0.422, door), (-0.438, last, "Body")):
                keep(tube("Line", [(s * (beside(y, z) + 0.001), y, z) for z in np.linspace(z1, z0, 17)], radius, 6), group, "Chrome")
        hy, hz = 0.845, -1.10
        keep(soft(box("Handle", (0.018, 0.020, 0.150), (s * (beside(hy, hz) + 0.008), hy, hz)), 0.006, 2), "Body", "Chrome")
        # Three slots behind the front wheel, because it breathes a lot of air.
        keep(join("Ports", *[g["cylinder"]("p", 0.024, *sorted((s * (beside(0.775, z) - 0.010), s * (beside(0.775, z) + 0.006))), "x", (0, 0.775, z), 18) for z in (1.06, 0.98, 0.90)]), "Body", "Chrome")
    # The bumpers: two long blades.
    for way, y, z_reach in ((1, 0.405, 0.80), (-1, 0.430, 0.78)):
        pts = [(x, y, on_body(x, y, way) + way * 0.020) for x in np.linspace(-z_reach, z_reach, 33)]
        # Round the corners and a little way along the flanks.
        zc = pts[0][2] - way * 0.16
        ends = [[(s * (beside(y, zc - way * d) + 0.016), y, zc - way * d) for d in (0.0, 0.10, 0.22)] for s in (-1, 1)]
        def corner(s):
            """Outside the corner itself, felt from within."""
            out = []
            for t in np.linspace(0.25, 1.15, 6):
                start, d = g["Vector"]((s * 0.55, y, pts[0][2] - way * 0.42)), g["Vector"]((s * float(np.sin(t)), 0, way * float(np.cos(t))))
                hit = g["tree"].ray_cast(start, d)[0]
                if hit and abs(hit.x) > 0.80 and (hit.z - ends[0][0][2]) * way > 0.02:
                    out.append(tuple(hit + d * 0.018))
            return out
        keep(tube("Blade", ends[0][::-1] + corner(-1)[::-1] + pts + corner(1) + ends[1], 0.020, 10), "Body", "Chrome")
    # The company's cat, in chrome, on the nose. It looks where you are going.
    z = 2.36
    y = deck(0, z) - 0.004
    ball = lambda n, c, r: cage(n, 5, [0, 0.25, 0.5, 0.75, 1], [-1, -0.5, 0, 0.5, 1], lambda a, b, d: tuple(np.array(c) + np.array((a, b * 2 - 1, d)) / max(1e-6, float(np.sqrt(a * a + (b * 2 - 1) ** 2 + d * d))) * np.array(r)), 1)
    cat = [ball("b", (0, y + 0.034, z - 0.012), (0.021, 0.034, 0.030)), ball("h", (0, y + 0.078, z + 0.010), (0.021, 0.019, 0.019)), g["cylinder"]("foot", 0.026, y - 0.004, y + 0.005, "y", (0, 0, z - 0.008), 20)]
    for s in (-1, 1):
        cat.append(g["prism"](g["Polygon"]([(s * 0.004, y + 0.090), (s * 0.019, y + 0.086), (s * 0.015, y + 0.112)]), "z", z + 0.004, z + 0.013, "ear"))
    cat.append(tube("tail", [(0, y + 0.012, z - 0.040), (0, y + 0.024, z - 0.058), (0, y + 0.050, z - 0.062), (0, y + 0.064, z - 0.052)], 0.005, 6))
    keep(join("Mascot", *cat), "Hood", "Chrome")


SPECS["cruiser"] = {
    "show": (46, 14, 34), "stock": "wheels.stock,exhaust.stock,air.stock,cooling.stock,tune.stock,plush.dog",
    "nose": 2.72, "tail": -2.70, "axles": (1.72, -1.62), "wheel": 0.360, "wheel_y": 0.375, "tire": 0.245, "track": 0.815, "inner": 0.56, "bottom": 0.21,
    "top_center": [(-2.70, 0.860), (-2.2, 0.935), (-1.2, 0.985), (0.8, 0.990), (1.6, 0.975), (2.3, 0.945), (2.72, 0.900)],
    "top_edge": [(-2.70, 0.895), (-2.2, 0.930), (-1.2, 0.935), (0.8, 0.925), (1.7, 0.930), (2.4, 0.915), (2.72, 0.880)],
    "bottom_line": [(-2.70, 0.330), (-2.1, 0.230), (1.9, 0.210), (2.72, 0.270)],
    "width": [(-2.70, 0.850), (-1.6, 0.935), (0.0, 0.945), (1.7, 0.935), (2.72, 0.880)],
    "bulge": (0.008, 0.018), "fold": (0.36, 0.42, 0.78), "wide": [0.915, 0.955, 0.990, 1.0, 0.990, 0.965, 0.900],
    "nose_round": (0.10, 0.45, [0.10, 0.05, 0.01, 0.0, 0.0, 0.0, 0.02]), "tail_round": (0.10, 0.45, [0.12, 0.06, 0.02, 0.0, 0.0, 0.02, 0.05]),
    "ridges": [(0.42, 0.014, 0.10, 0.80, 2.60), (0.0, 0.012, 0.10, 0.80, 2.60)],
    "cabin": {"roof": 1.425, "base": 0.915, "front": 0.900, "rear": -2.020, "top_front": 0.160, "top_rear": -1.300, "half": 0.815, "half_top": 0.590, "sill": 1.005, "slope": 0.040, "back_power": 1.15, "c_pillar": 0.34, "c_low": 0.90, "rear_top": 1.320, "sill_rear": 1.030, "a_pillar": 0.18, "rear_reach": -1.30, "kick": 0.03, "foot_in": 0.18, "posts": [-0.50 - 0.02]},
    "hood": (0.700, 0.640, 0.850, 2.500), "hole": (0.170, 1.24, 1.92),
    "door": {"front": 0.770, "rear": -0.430, "low": 0.300, "knee": 0.46},
    "lid": (0.660, 0.690, -2.060, -2.620),
    "lamps_front": [{"points": [(0.500, 0.620), (0.640, 0.620), (0.640, 0.760), (0.500, 0.760)], "name": "Headlight", "radius": 0.066}, {"points": [(0.665, 0.622), (0.800, 0.622), (0.800, 0.757), (0.665, 0.757)], "name": "Headlight", "radius": 0.064}, {"points": [(0.520, 0.545), (0.800, 0.545), (0.800, 0.580), (0.520, 0.580)], "name": "Indicator", "has_sides": True}],
    "lamps_rear": [{"points": [(0.640, 0.500), (0.815, 0.500), (0.830, 0.835), (0.690, 0.835)], "name": "TailLight", "radius": 0.020}, {"points": [(0.070, 0.640), (0.600, 0.640), (0.600, 0.665), (0.070, 0.665)], "name": "TailLight", "radius": 0.006}, {"points": [(0.530, 0.500), (0.625, 0.500), (0.625, 0.560), (0.530, 0.560)], "name": "Indicator", "has_sides": True}, {"points": [(0.420, 0.500), (0.515, 0.500), (0.515, 0.560), (0.420, 0.560)], "name": "ReverseLight"}],
    "openings": [{"points": [(-0.400, 0.480), (0.400, 0.480), (0.360, 0.835), (-0.360, 0.835)], "slats": 1, "posts": 13, "frame": "Chrome", "material": "Chrome"}, {"points": [(-0.480, 0.295), (0.480, 0.295), (0.450, 0.355), (-0.450, 0.355)], "slats": 1}],
    "panels": [], "plate": (0.440, 0.560), "back_seat": (0.430, -1.02, 0.60), "floor_y": 0.260, "handle": 0.095, "handle_material": "Chrome", "mirror_material": "Chrome",
    "extra_cut": cruiser_cut, "more": cruiser_more,
    "exhausts": {
        "exhaust.stock": {"pipes": [[(s * 0.26, 0.32, 1.45), (s * 0.24, 0.23, 0.70), (s * 0.26, 0.22, -1.10), (s * 0.52, 0.28, -2.30)] for s in (-1, 1)], "tips": [((s * 0.560, 0.285, -2.660), (s * 0.03, -0.03, -1)) for s in (-1, 1)], "tip": 0.036, "radius": 0.028},
        "exhaust.dual": {"pipes": [[(s * 0.26, 0.32, 1.45), (s * 0.24, 0.23, 0.70), (s * 0.26, 0.22, -1.10), (s * 0.52, 0.28, -2.30)] for s in (-1, 1)], "tips": [((s * x, 0.285, -2.700), (0, 0, -1)) for s in (-1, 1) for x in (0.500, 0.615)], "tip": 0.048, "radius": 0.032},
        "exhaust.side": {"pipes": [[(s * 0.30, 0.34, 1.35), (s * 0.50, 0.27, 1.15), (s * 0.93, 0.215, 0.95), (s * 0.965, 0.215, 0.50), (s * 0.965, 0.215, -0.85)] for s in (-1, 1)], "tips": [((s * 0.985, 0.215, -1.040), (s * 0.35, 0, -1)) for s in (-1, 1)], "tip": 0.050, "radius": 0.042, "material": "Chrome"},
    },
    "dash": (1.02, 0.060, 0.02), "bottles": (0, 0.52, -2.30), "drives": ("drive.all",),
    "engine": {"from": "truck", "at": (0, 0.520, 1.62), "size": 0.92}, "cool_size": 0.80, "rims": "coupe", "hitch": (0.410, -2.840), "bar_y": (0.30, 0.70), "tail_y": 0.30, "roof": False, "scoop": 0.075, "render_far": 1.22,
}


def neon_cut(g):
    for side in (-1, 1):  # a deep channel in each flank that leads the air to the back
        poly = g["rounded"]([(-0.86, 0.36), (-0.58, 0.33), (-0.40, 0.52), (-0.60, 0.66), (-0.86, 0.70)], 0.02)
        g["cut"](g["shell"], g["prism"](poly, "x", *sorted((side * 0.6, side * 2))))
        g["keep"](g["prism"](poly.buffer(0.02), "x", *sorted((side * 0.80, side * 0.81)), "Duct"), "Body", "Trim")


def neon_more(g):
    """Light in every seam."""
    np, keep = g["np"], g["keep"]
    beside, on_body, deck, on_roof = g["beside"], g["on_body"], g["deck"], g["on_roof"]
    for s in (-1, 1):
        # Low along the sill, and one that climbs over the rear wheel to the lamp.
        ribbon(g, [(s * (beside(0.205, z) + 0.001), 0.205, z) for z in np.linspace(0.90, -0.84, 25)], 0.009)
        up = lambda z: 0.450 + 0.265 * (0.5 - 0.5 * np.cos(np.clip((0.60 - z) / 1.45, 0, 1) * np.pi))
        ribbon(g, [(s * (beside(up(z), z) + 0.001), up(z), z) for z in np.linspace(0.80, -0.33, 21)], 0.006, "DoorRight" if s > 0 else "DoorLeft")
        ribbon(g, [(s * (beside(up(z), z) + 0.001), up(z), z) for z in np.linspace(-0.90, -1.90, 21)], 0.006)
        # Round the wheels.
        for zc in g["AXLES"]:
            r = g["WELL"] + 0.022
            line = []
            for t in np.radians(np.linspace(14, 166, 27)):
                y, z = g["WHEEL_Y"] + 0.012 + r * np.sin(t), zc + r * np.cos(t)
                if y < g["top_edge"](z) - 0.05:
                    line.append((s * (beside(y, z) + 0.001), y, z))
            ribbon(g, line, 0.006)
        # Down the hood, and on the deck behind the cabin.
        ribbon(g, [(s * (0.560 - 0.16 * t), deck(s * (0.560 - 0.16 * t), 1.10 + 0.80 * t) + 0.001, 1.10 + 0.80 * t) for t in np.linspace(0.05, 0.95, 17)], 0.005, "Hood")
    # Two fins that stand on the shoulders at the back, bridged by nothing at all.
    for s in (-1, 1):
        zz = [(-1.52, 0.0), (-1.80, 0.16), (-2.16, 0.215), (-2.20, 0.200), (-2.10, 0.0)]
        x = s * 0.700
        base = lambda z: deck(x, max(z, -2.06)) - 0.02
        poly = g["Polygon"]([(z, base(z) + h) for z, h in zz])
        keep(g["soft"](g["prism"](poly, "x", *sorted((x, x + s * 0.016)), "Fin"), 0.004, 1), "Body", "PlasticGloss")
        ribbon(g, [(x + s * 0.008, base(z) + h + 0.002, z) for z, h in zz[:3]], 0.005)


SPECS["neon"] = {
    "show": (24, 24, 34), "stock": "wheels.aero,exhaust.stock,air.stock,cooling.stock,tune.stock,plush.dog",
    "nose": 2.24, "tail": -2.16, "axles": (1.40, -1.32), "wheel": 0.355, "wheel_y": 0.358, "tire": 0.265, "track": 0.840, "inner": 0.710, "bottom": 0.13, "well_gap": 0.045,
    "top_center": [(-2.16, 0.760), (-1.6, 0.835), (-0.9, 0.860), (0.6, 0.790), (1.1, 0.740), (1.7, 0.600), (2.24, 0.415)],
    "top_edge": [(-2.16, 0.745), (-1.35, 0.860), (-0.7, 0.820), (0.4, 0.755), (1.40, 0.850), (1.8, 0.690), (2.24, 0.390)],
    "bottom_line": [(-2.16, 0.330), (-1.6, 0.170), (1.4, 0.130), (2.24, 0.150)],
    "width": [(-2.16, 0.900), (-1.32, 0.995), (-0.3, 0.905), (0.5, 0.905), (1.40, 0.975), (2.24, 0.860)],
    "bulge": (0.016, 0.030), "fold": (0.30, 0.36, 0.70), "wide": [0.900, 0.940, 1.0, 0.990, 0.955, 0.930, 0.860], "shoulder": 0.022,
    "nose_round": (0.40, 0.80, [0.0, 0.0, 0.03, 0.04, 0.08, 0.12, 0.16]), "tail_round": (0.06, 0.40, [0.22, 0.14, 0.03, 0.01, 0.0, 0.0, 0.02]), "corner": 0.5, "creases": {0: 0.9, 2: 0.85, 3: 0.85, 5: 0.7, 6: 0.75},
    "ridges": [(0.62, 0.014, 0.08, 0.95, 2.05)],
    "cabin": {"roof": 1.135, "base": 0.690, "front": 1.150, "rear": -1.080, "top_front": 0.020, "top_rear": -0.480, "half": 0.790, "half_top": 0.505, "sill": 0.840, "slope": 0.020, "back_power": 1.0, "c_pillar": 0.26, "rear_top": 1.060, "sill_rear": 0.955, "sill_front": 0.800, "a_pillar": 0.26, "curve": (0.27, 0.04), "quarter": False, "black": True, "rear_reach": -0.52, "crease": 0.5, "foot_in": 0.13},
    "hood": (0.640, 0.420, 1.110, 1.960), "hole": (0.165, -1.62, -1.05), "mid": True,
    "door": {"front": 0.880, "rear": -0.360, "low": 0.230, "knee": 0.40},
    "lid": (0.560, 0.600, -1.060, -2.020),
    "lamps_front": [{"points": [(0.0, 0.452), (0.620, 0.478), (0.860, 0.560), (0.860, 0.578), (0.620, 0.498), (0.0, 0.470)], "name": "Headlight", "radius": 0.004}, {"points": [(0.600, 0.330), (0.800, 0.360), (0.800, 0.385), (0.600, 0.355)], "name": "Indicator", "has_sides": True, "radius": 0.006}],
    "lamps_rear": [{"points": [(0.0, 0.668), (0.760, 0.668), (0.880, 0.560), (0.900, 0.572), (0.775, 0.692), (0.0, 0.692)], "name": "TailLight", "radius": 0.004}, {"points": [(0.480, 0.610), (0.720, 0.610), (0.700, 0.632), (0.480, 0.632)], "name": "Indicator", "has_sides": True, "radius": 0.006}, {"points": [(0.340, 0.610), (0.460, 0.610), (0.460, 0.632), (0.340, 0.632)], "name": "ReverseLight", "radius": 0.006}],
    "openings": [{"points": [(-0.420, 0.200), (0.420, 0.200), (0.360, 0.290), (-0.360, 0.290)], "slats": 2}, {"points": [(0.500, 0.200), (0.800, 0.215), (0.760, 0.300), (0.560, 0.290)], "slats": 1}, {"points": [(-0.800, 0.215), (-0.500, 0.200), (-0.560, 0.290), (-0.760, 0.300)], "slats": 1}],
    "panels": [{"points": [(-0.80, 0.13), (0.80, 0.13), (0.66, 0.400), (-0.66, 0.400)], "way": -1, "material": "PlasticGloss"}],
    "plate": (0.345, 0.480), "floor_y": 0.180, "handle": 0.085, "mirror": 0.150, "mirror_size": 0.60, "mirror_material": "PlasticGloss", "handle_material": "PlasticGloss", "extra_cut": neon_cut, "more": neon_more, "face_half": 0.74, "lip_y": 0.18,
    "exhausts": {
        "exhaust.stock": {"pipes": [[(s * 0.24, 0.38, -1.40), (s * 0.18, 0.34, -1.75), (s * 0.070, 0.32, -1.98)] for s in (-1, 1)], "tips": [((s * 0.070, 0.310, -2.120), (0, 0, -1)) for s in (-1, 1)], "tip": 0.050, "radius": 0.030, "tip_material": "PlasticGloss"},
        "exhaust.center": {"pipes": [[(s * 0.24, 0.38, -1.40), (s * 0.18, 0.34, -1.75), (s * 0.075, 0.32, -1.98)] for s in (-1, 1)], "tips": [((x, 0.310, -2.160), (0, 0.03, -1)) for x in (-0.110, 0, 0.110)], "tip": 0.050, "radius": 0.030, "tip_material": "Burnt"},
        "exhaust.high": {"pipes": [[(s * 0.24, 0.38, -1.40), (s * 0.30, 0.46, -1.75), (s * 0.24, 0.53, -1.95)] for s in (-1, 1)], "tips": [((s * 0.250, 0.545, -2.180), (0, 0.06, -1)) for s in (-1, 1)], "tip": 0.054, "radius": 0.032, "tip_material": "Burnt", "tip_long": 0.24},
    },
    "dash": (0.98, -0.125, -0.005), "inside": (0.96, 0.90, 0.95, -0.030, 0.015), "visors_off": 1.02, "bottles": (0, 0.35, 1.45), "drives": ("drive.all",),
    "engine": {"from": "truck", "at": (0, 0.410, -1.33), "size": 0.86, "backwards": True}, "cool_size": 0.60, "cooler": (0, -0.24, 1.98), "rims": "coupe", "bar_y": (0.20, 0.48), "tail_y": 0.24, "bars": False, "roof": False, "scoop": 0.055, "wing_up": 0.18, "render_far": 1.02, "render_mid": 0.48,
}


def lamp_ring(g, x, y, r, way=1, material="Chrome"):
    """A ring of chrome round a round lamp, on both sides."""
    for s in (-1, 1):
        pts = [(s * x + r * float(g["np"].cos(a)), y + r * float(g["np"].sin(a))) for a in g["np"].linspace(0, 2 * 3.14159265, 29)]
        g["keep"](g["tube"]("Ring", [(px, py, g["on_body"](px, py, way) + way * 0.002) for px, py in pts], 0.0075, 6), "Body", material)


def blades(g, front, rear, half, radius=0.022):
    """Bumpers out of round chrome, a little way round the corners."""
    np, on_body, beside = g["np"], g["on_body"], g["beside"]
    for way, y in ((1, front), (-1, rear)):
        line = []
        for t in np.linspace(-1.12, 1.12, 27):
            start, d = g["Vector"]((0.45 * half * float(np.sign(t)) * min(1, abs(t)), y, (g["NOSE"] if way > 0 else g["TAIL"]) - way * 0.45)), g["Vector"]((float(np.sin(t)), 0, way * float(np.cos(t))))
            hit = g["tree"].ray_cast(start, d)[0]
            if hit:
                line.append(tuple(hit + d * (radius * 0.9)))
        g["keep"](g["tube"]("Blade", line, radius, 10), "Body", "Chrome")


def kei_more(g):
    lamp_ring(g, 0.470, 0.650, 0.092)
    for s in (-1, 1):  # two little teeth in the bumper
        g["keep"](g["soft"](g["box"]("Tooth", (0.045, 0.11, 0.05), (s * 0.24, 0.375, g["on_body"](s * 0.24, 0.375, 1) + 0.012), 0.014, 2), 0.004, 1), "Body", "Plastic")


SPECS["kei"] = {
    "show": (142, 202, 178), "stock": "wheels.stock,exhaust.stock,intake.stock,cooling.stock,tune.stock,plush.dog",
    "nose": 1.68, "tail": -1.60, "axles": (1.14, -1.08), "wheel": 0.270, "wheel_y": 0.290, "tire": 0.165, "track": 0.625, "inner": 0.44, "bottom": 0.19, "well_gap": 0.052,
    "top_center": [(-1.60, 0.940), (0.75, 0.940), (1.10, 0.915), (1.45, 0.860), (1.68, 0.780)],
    "top_edge": [(-1.60, 0.920), (0.75, 0.915), (1.10, 0.885), (1.45, 0.820), (1.68, 0.745)],
    "bottom_line": [(-1.60, 0.260), (-1.2, 0.200), (1.2, 0.190), (1.68, 0.230)],
    "width": [(-1.60, 0.690), (-1.0, 0.725), (0.0, 0.730), (1.0, 0.725), (1.68, 0.665)],
    "bulge": (0.014, 0.014), "nose_round": (0.20, 0.45, [0.05, 0.01, 0.0, 0.0, 0.02, 0.05, 0.09]), "tail_round": (0.09, 0.34, [0.04, 0.01, 0.0, 0.0, 0.0, 0.01, 0.03]),
    "ridges": [(0.0, 0.012, 0.30, 0.85, 1.60)],
    "cabin": {"roof": 1.520, "base": 0.865, "front": 1.000, "rear": -1.575, "top_front": 0.360, "top_rear": -1.360, "half": 0.690, "half_top": 0.555, "sill": 0.965, "slope": 0.015, "back_power": 1.6, "gate_top": 1.440, "c_pillar": 0.13, "c_low": 1.5, "rear_top": 1.405, "sill_rear": 1.000, "foot_in": 0.24, "a_pillar": 0.16, "curve": (0.08, 0.03), "pillar": 0.065},
    "hood": (0.560, 0.450, 0.965, 1.560), "hole": (0.120, 1.02, 1.36),
    "door": {"front": 0.760, "rear": -0.300, "low": 0.275, "knee": 0.44},
    "gate": (0.560, 0.540, 0.500), "gate_from": -1.10, "gate_deep": 0.22, "roof_edge": 0.04,
    "lamps_front": [{"points": [(0.385, 0.565), (0.555, 0.565), (0.555, 0.735), (0.385, 0.735)], "name": "Headlight", "radius": 0.082}, {"points": [(0.480, 0.430), (0.600, 0.430), (0.600, 0.475), (0.480, 0.475)], "name": "Indicator", "has_sides": True}],
    "lamps_rear": [{"points": [(0.575, 0.690), (0.760, 0.690), (0.760, 0.830), (0.575, 0.830)], "name": "TailLight", "radius": 0.030}, {"points": [(0.575, 0.610), (0.760, 0.610), (0.760, 0.680), (0.575, 0.680)], "name": "Indicator", "has_sides": True, "radius": 0.020}, {"points": [(0.380, 0.330), (0.490, 0.330), (0.490, 0.370), (0.380, 0.370)], "name": "ReverseLight"}],
    "openings": [{"points": [(-0.200, 0.560), (0.200, 0.560), (0.170, 0.610), (-0.170, 0.610)], "slats": 1}, {"points": [(-0.320, 0.270), (0.320, 0.270), (0.290, 0.345), (-0.290, 0.345)], "slats": 2}],
    "panels": [], "plate": (0.455, 0.470), "back_seat": (0.50, -0.72, 0.50), "floor_y": 0.240, "mirror": 0.100, "mirror_size": 0.85, "driver": 0.300, "more": kei_more, "wipers": (0.46, 0.02), "bar_wide": 0.78,
    "exhausts": {
        "exhaust.stock": {"pipes": [[(0.16, 0.29, 0.85), (0.15, 0.21, 0.30), (0.17, 0.21, -0.80), (0.34, 0.25, -1.32)]], "tips": [((0.380, 0.250, -1.620), (0, -0.05, -1))], "tip": 0.024, "radius": 0.020, "silencer": (0.19, 0.235, -0.80, 0.060, 0.36)},
        "exhaust.sport": {"pipes": [[(0.16, 0.29, 0.85), (0.15, 0.21, 0.30), (0.08, 0.21, -0.80), (0.0, 0.24, -1.32)]], "tips": [((-0.045, 0.255, -1.655), (0, 0, -1)), ((0.045, 0.255, -1.655), (0, 0, -1))], "tip": 0.036, "radius": 0.024},
        "exhaust.big": {"pipes": [[(0.16, 0.29, 0.85), (0.15, 0.21, 0.30), (0.17, 0.21, -0.80), (0.36, 0.25, -1.32)]], "tips": [((0.390, 0.265, -1.760), (0.04, 0.04, -1))], "tip": 0.074, "tip_material": "Burnt", "tip_long": 0.34, "radius": 0.030},
    },
    "dash": (0.82, 0.095, 0.100), "bottles": (0, 0.42, -1.24), "drives": ("drive.all",), "cage": True,
    "engine": {"from": "coupe", "at": (0, 0.52, 1.12), "size": 0.70}, "rims": "coupe", "wing_up": 0.07, "hitch": (0.390, -1.750), "bar_y": (0.28, 0.62), "tail_y": 0.22, "render_far": 0.80, "render_mid": 0.70,
}


def wagon_cut(g):
    for s in (-1, 1):
        g["groove"]([(-0.36, 1.00), (-0.36, 0.34), (-0.41, 0.29), (-0.94, 0.29), (-1.02, 0.42), (-1.14, 0.72), (-1.14, 1.00)], s)


def wagon_more(g):
    np, keep = g["np"], g["keep"]
    for s in (-1, 1):  # rails along the roof, and a handle for the door that stays shut
        zz = np.linspace(-1.55, 0.02, 13)
        x = 0.50
        keep(g["bar"]("Rail", [(s * x, g["on_roof"](s * x, z) + (0.036 if 0 < i < 12 else -0.006), z) for i, z in enumerate(zz)], 0.012), "Body", "PlasticGloss")
        hy, hz = 0.845, -0.90
        keep(g["soft"](g["box"]("Handle", (0.018, 0.020, 0.140), (s * (g["beside"](hy, hz) + 0.008), hy, hz)), 0.006, 2), "Body", "Paint")


SPECS["wagon"] = {
    "show": (24, 74, 50), "stock": "wheels.stock,exhaust.stock,air.stock,cooling.stock,tune.stock,plush.dog",
    "nose": 2.36, "tail": -2.36, "axles": (1.46, -1.36), "wheel": 0.340, "wheel_y": 0.355, "tire": 0.235, "track": 0.775, "inner": 0.54, "bottom": 0.18,
    "top_center": [(-2.36, 0.955), (0.85, 0.960), (1.3, 0.930), (1.9, 0.850), (2.36, 0.730)],
    "top_edge": [(-2.36, 0.940), (0.85, 0.925), (1.3, 0.900), (1.9, 0.810), (2.36, 0.690)],
    "bottom_line": [(-2.36, 0.280), (-1.8, 0.200), (1.6, 0.180), (2.36, 0.215)],
    "width": [(-2.36, 0.845), (-1.4, 0.905), (0.0, 0.900), (1.45, 0.905), (2.36, 0.820)],
    "bulge": (0.020, 0.024), "fold": (0.36, 0.42, 0.78), "nose_round": (0.22, 0.62, [0.05, 0.02, 0.0, 0.0, 0.02, 0.06, 0.12]), "tail_round": (0.12, 0.40, [0.07, 0.03, 0.0, 0.0, 0.0, 0.02, 0.05]),
    "ridges": [(0.50, 0.014, 0.10, 0.90, 2.20)],
    "cabin": {"roof": 1.435, "base": 0.885, "front": 0.990, "rear": -2.330, "top_front": 0.210, "top_rear": -1.900, "half": 0.820, "half_top": 0.595, "sill": 0.980, "slope": 0.045, "back_power": 1.5, "gate_top": 1.350, "rear_top": 1.320, "sill_rear": 1.025, "a_pillar": 0.19, "c_pillar": 0.17, "c_low": 1.4, "kick": 0.03, "foot_in": 0.30, "posts": [-1.10], "curve": (0.13, 0.05)},
    "hood": (0.690, 0.580, 0.955, 2.150), "hole": (0.165, 1.14, 1.80),
    "door": {"front": 0.790, "rear": -0.270, "low": 0.270, "knee": 0.44},
    "gate": (0.660, 0.540, 0.565), "gate_from": -1.65, "gate_deep": 0.26, "roof_edge": 0.05,
    "lamps_front": [{"points": [(0.470, 0.590), (0.770, 0.625), (0.810, 0.700), (0.600, 0.680), (0.470, 0.645)], "name": "Headlight", "radius": 0.014}, {"points": [(0.600, 0.360), (0.760, 0.375), (0.760, 0.410), (0.600, 0.395)], "name": "Indicator", "has_sides": True}],
    "lamps_rear": [{"points": [(0.640, 0.740), (0.920, 0.740), (0.920, 0.880), (0.680, 0.880)], "name": "TailLight"}, {"points": [(0.640, 0.675), (0.920, 0.675), (0.920, 0.730), (0.640, 0.730)], "name": "Indicator", "has_sides": True}, {"points": [(0.480, 0.330), (0.620, 0.330), (0.620, 0.370), (0.480, 0.370)], "name": "ReverseLight"}],
    "openings": [{"points": [(-0.400, 0.555), (0.400, 0.555), (0.420, 0.640), (-0.420, 0.640)], "slats": 2, "frame": "PlasticGloss"}, {"points": [(-0.500, 0.235), (0.500, 0.235), (0.440, 0.400), (-0.440, 0.400)], "slats": 3}],
    "panels": [{"points": [(-0.70, 0.18), (0.70, 0.18), (0.62, 0.385), (-0.62, 0.385)], "way": -1, "material": "PlasticGloss"}],
    "plate": (0.455, 0.500), "back_seat": (0.46, -0.98, 0.62), "floor_y": 0.235, "extra_cut": wagon_cut, "more": wagon_more, "roof": False, "face_half": 0.72,
    "exhausts": {
        "exhaust.stock": {"pipes": [[(s * 0.24, 0.32, 1.25), (s * 0.24, 0.20, 0.55), (s * 0.24, 0.20, -1.00), (s * 0.46, 0.26, -2.00)] for s in (-1, 1)], "tips": [((s * 0.500, 0.270, -2.360), (0, -0.03, -1)) for s in (-1, 1)], "tip": 0.036, "radius": 0.026},
        "exhaust.dual": {"pipes": [[(s * 0.24, 0.32, 1.25), (s * 0.24, 0.20, 0.55), (s * 0.24, 0.20, -1.00), (s * 0.46, 0.26, -2.00)] for s in (-1, 1)], "tips": [((s * x, 0.272, -2.395), (0, 0, -1)) for s in (-1, 1) for x in (0.440, 0.555)], "tip": 0.048, "radius": 0.030},
        "exhaust.big": {"pipes": [[(0.24, 0.32, 1.25), (0.24, 0.20, 0.55), (0.24, 0.20, -1.00), (0.46, 0.26, -2.00)]], "tips": [((0.500, 0.285, -2.500), (0.04, 0.04, -1))], "tip": 0.078, "tip_material": "Burnt", "tip_long": 0.36, "radius": 0.036},
    },
    "dash": (1.0, 0.085, 0.050), "bottles": (0, 0.46, -2.00), "drives": (),
    "engine": {"from": "truck", "at": (0, 0.490, 1.42), "size": 0.88}, "cool_size": 0.60, "cooler": (0, -0.22, 2.02), "rims": "coupe", "wing_up": 0.07, "hitch": (0.410, -2.510), "bar_y": (0.26, 0.64), "tail_y": 0.23, "scoop": 0.075, "render_far": 1.08, "render_mid": 0.66,
}


def rally_more(g):
    """A pod with four lamps on the nose, a snorkel of a scoop on the roof, flaps, and tow hooks that have been used."""
    np, keep = g["np"], g["keep"]
    deck, on_roof, on_body, soft, box = g["deck"], g["on_roof"], g["on_body"], g["soft"], g["box"]
    with g["option"]("pod.four"):
        z = 1.665
        line = [(x, deck(x, z) + 0.052, z + 0.02 - 0.10 * abs(x) ** 2) for x in np.linspace(-0.50, 0.50, 11)]
        keep(g["join"]("Pod", *[g["lathe"]("shell", [(0.0005, -0.115), (0.050, -0.105), (0.088, -0.040), (0.092, 0.020), (0.084, 0.024), (0.080, 0.010)], "z", (x, deck(x, z) + 0.095, z + 0.03 - 0.10 * x * x), 24) for x in (-0.42, -0.15, 0.15, 0.42)], g["tube"]("rail", line, 0.014, 8)), "Hood", "PlasticGloss")
        keep(g["join"]("PodLens", *[g["cylinder"]("lens", 0.081, 0.030, 0.038, "z", (x, deck(x, z) + 0.095, z + 0.012 - 0.10 * x * x), 24, 0.004) for x in (-0.42, -0.15, 0.15, 0.42)]), "Hood", "Headlight")

    with g["option"]("top.scoop"):
        def scoop(a, b, c):
            t = (c + 1) / 2
            zz = -0.42 + 0.40 * t
            return a * (0.15 + 0.03 * t), on_roof(a * 0.15, zz) - 0.012 + b * (0.012 + 0.090 * t ** 0.8), zz
        keep(g["cage"]("RoofScoop", 7, [0, 0.5, 1], [-1, -0.4, 0.3, 1], scoop, 2), "Body", "Paint")
        keep(box("ScoopMouth", (0.29, 0.050, 0.010), (0, on_roof(0, -0.02) + 0.052, -0.018), 0.008, 2), "Body", "Trim")
    for zc in g["AXLES"]:
        zf = zc - g["R"] - 0.055
        for s in (-1, 1):
            x = g["beside"](0.32, zc - g["R"] - 0.20) - 0.02
            keep(soft(box("Flap", (0.235, 0.26, 0.007), (s * (x - 0.1175), 0.225, zf), 0.003, 1, rotate_x=0.10), 0.001, 1), "Body", "Accent")
    for s, zz, way in ((0.42, 1, 1), (-0.42, -1, -1)):
        zb = on_body(s, 0.335, way)
        ring = [(s + 0.034 * float(np.cos(a)), 0.320 + 0.034 * float(np.sin(a)), zb + way * 0.030) for a in np.linspace(0, 6.2832, 19)]
        keep(g["join"]("Hook", g["tube"]("ring", ring, 0.009, 7), box("tab", (0.018, 0.018, 0.06), (s, 0.350, zb), 0.003, 1)), "Body", "Accent")


SPECS["rally"] = {
    "show": (28, 72, 160), "stock": "wheels.stock,exhaust.stock,intake.stock,cooling.stock,tune.stock,plush.dog,pod.four,top.scoop",
    "nose": 2.06, "tail": -1.86, "axles": (1.30, -1.22), "wheel": 0.335, "wheel_y": 0.375, "tire": 0.235, "track": 0.780, "inner": 0.52, "bottom": 0.235, "well_gap": 0.070,
    "top_center": [(-1.86, 0.985), (0.70, 0.985), (1.20, 0.960), (1.70, 0.900), (2.06, 0.805)],
    "top_edge": [(-1.86, 0.965), (0.70, 0.955), (1.20, 0.925), (1.70, 0.860), (2.06, 0.770)],
    "bottom_line": [(-1.86, 0.320), (-1.4, 0.250), (1.4, 0.235), (2.06, 0.280)],
    "width": [(-1.86, 0.800), (-1.2, 0.870), (0.0, 0.850), (1.3, 0.870), (2.06, 0.800)],
    "bulge": (0.055, 0.065), "fold": (0.40, 0.45, 0.76), "wide": [0.930, 0.965, 0.990, 1.0, 0.990, 0.965, 0.920], "shoulder": 0.024, "corner": 0.45, "creases": {0: 0.9, 2: 0.7, 3: 0.7, 5: 0.6, 6: 0.65},
    "nose_round": (0.12, 0.50, [0.12, 0.06, 0.0, 0.0, 0.01, 0.03, 0.06]), "tail_round": (0.09, 0.40, [0.08, 0.04, 0.0, 0.0, 0.0, 0.01, 0.03]),
    "cabin": {"roof": 1.440, "base": 0.920, "front": 0.880, "rear": -1.830, "top_front": 0.180, "top_rear": -1.270, "half": 0.800, "half_top": 0.600, "sill": 1.010, "slope": 0.035, "back_power": 1.35, "gate_top": 1.365, "c_pillar": 0.30, "c_low": 1.05, "rear_top": 1.335, "sill_rear": 1.045, "foot_in": 0.24, "a_pillar": 0.17, "curve": (0.09, 0.03), "crease": 0.5},
    "hood": (0.690, 0.620, 0.845, 1.900), "hole": (0.150, 1.00, 1.42),
    "door": {"front": 0.690, "rear": -0.450, "low": 0.310, "knee": 0.47},
    "gate": (0.640, 0.590, 0.555), "gate_from": -1.20, "gate_deep": 0.24, "roof_edge": 0.05,
    "lamps_front": [{"points": [(0.500, 0.610), (0.780, 0.610), (0.780, 0.730), (0.500, 0.730)], "name": "Headlight", "radius": 0.016}, {"points": [(0.500, 0.550), (0.780, 0.550), (0.780, 0.595), (0.500, 0.595)], "name": "Indicator", "has_sides": True, "radius": 0.008}],
    "lamps_rear": [{"points": [(0.660, 0.720), (0.900, 0.720), (0.900, 0.880), (0.660, 0.880)], "name": "TailLight", "radius": 0.012}, {"points": [(0.660, 0.650), (0.900, 0.650), (0.900, 0.710), (0.660, 0.710)], "name": "Indicator", "has_sides": True, "radius": 0.010}, {"points": [(0.480, 0.420), (0.600, 0.420), (0.600, 0.460), (0.480, 0.460)], "name": "ReverseLight"}],
    "openings": [{"points": [(-0.460, 0.610), (0.460, 0.610), (0.460, 0.725), (-0.460, 0.725)], "slats": 3, "frame": "PlasticGloss"}, {"points": [(-0.560, 0.330), (0.560, 0.330), (0.520, 0.480), (-0.520, 0.480)], "slats": 2, "posts": 2}],
    "panels": [{"points": [(-0.70, 0.22), (0.70, 0.22), (0.64, 0.430), (-0.64, 0.430)], "way": -1, "material": "Plastic"}],
    "plate": (0.520, 0.550), "back_seat": (0.52, -0.86, 0.58), "floor_y": 0.290, "roof": False, "bars": False, "more": rally_more,
    "exhausts": {
        "exhaust.stock": {"pipes": [[(0.20, 0.34, 0.95), (0.18, 0.26, 0.30), (0.20, 0.26, -0.90), (0.42, 0.31, -1.55)]], "tips": [((0.470, 0.310, -1.890), (0, -0.03, -1))], "tip": 0.044, "radius": 0.026, "silencer": (0.24, 0.285, -0.95, 0.070, 0.40)},
        "exhaust.sport": {"pipes": [[(0.20, 0.34, 0.95), (0.18, 0.26, 0.30), (0.10, 0.26, -0.90), (0.0, 0.30, -1.55)]], "tips": [((-0.055, 0.315, -1.920), (0, 0, -1)), ((0.055, 0.315, -1.920), (0, 0, -1))], "tip": 0.046, "radius": 0.028},
        "exhaust.big": {"pipes": [[(0.20, 0.34, 0.95), (0.18, 0.26, 0.30), (0.20, 0.26, -0.90), (0.44, 0.31, -1.55)]], "tips": [((0.480, 0.325, -2.020), (0.04, 0.05, -1))], "tip": 0.074, "tip_material": "Burnt", "tip_long": 0.34, "radius": 0.034},
    },
    "dash": (0.99, 0.110, -0.030), "bottles": (0, 0.50, -1.45), "drives": (),
    "engine": {"from": "coupe", "at": (0, 0.57, 1.27), "size": 0.92}, "rims": "coupe", "wing_up": 0.08, "hitch": (0.460, -2.010), "bar_y": (0.30, 0.68), "tail_y": 0.28, "render_far": 0.94, "render_mid": 0.66,
}


def sedan_cut(g):
    for s in (-1, 1):
        g["groove"]([(-0.36, 0.96), (-0.36, 0.34), (-0.41, 0.29), (-0.90, 0.29), (-0.97, 0.42), (-1.07, 0.70), (-1.07, 0.96)], s)


def sedan_more(g):
    np, keep, beside = g["np"], g["keep"], g["beside"]
    for s in (-1, 1):
        door = "DoorRight" if s > 0 else "DoorLeft"
        for z1, z0, group in ((1.02, 0.748, "Body"), (0.732, -0.262, door), (-0.278, -0.90, "Body")):  # a rubber strip against other people's doors
            keep(g["tube"]("Strip", [(s * (beside(0.560, z) + 0.001), 0.560, z) for z in np.linspace(z1, z0, 13)], 0.013, 6), group, "Plastic")
        hy, hz = 0.815, -0.86
        keep(g["soft"](g["box"]("Handle", (0.018, 0.020, 0.140), (s * (beside(hy, hz) + 0.008), hy, hz)), 0.006, 2), "Body", "Plastic")


SPECS["sedan"] = {
    "show": (208, 206, 200), "stock": "wheels.stock,exhaust.stock,intake.stock,cooling.stock,tune.stock,plush.dog",
    "nose": 2.24, "tail": -2.26, "axles": (1.38, -1.28), "wheel": 0.320, "wheel_y": 0.340, "tire": 0.215, "track": 0.735, "inner": 0.51, "bottom": 0.18,
    "top_center": [(-2.26, 0.905), (-1.9, 0.935), (-1.1, 0.945), (0.8, 0.935), (1.4, 0.900), (1.95, 0.840), (2.24, 0.775)],
    "top_edge": [(-2.26, 0.890), (-1.9, 0.915), (-1.1, 0.920), (0.8, 0.905), (1.4, 0.875), (1.95, 0.810), (2.24, 0.745)],
    "bottom_line": [(-2.26, 0.285), (-1.7, 0.200), (1.5, 0.180), (2.24, 0.215)],
    "width": [(-2.26, 0.810), (-1.3, 0.850), (0.0, 0.850), (1.35, 0.850), (2.24, 0.800)],
    "bulge": (0.010, 0.014), "fold": (0.40, 0.45, 0.80), "wide": [0.930, 0.965, 0.995, 1.0, 0.990, 0.970, 0.925], "shoulder": 0.022, "corner": 0.5, "creases": {0: 0.9, 2: 0.75, 3: 0.75, 5: 0.65, 6: 0.7},
    "nose_round": (0.09, 0.45, [0.10, 0.05, 0.0, 0.0, 0.01, 0.03, 0.05]), "tail_round": (0.07, 0.40, [0.09, 0.05, 0.0, 0.0, 0.0, 0.01, 0.03]),
    "ridges": [(0.46, 0.010, 0.09, 0.85, 2.10)],
    "cabin": {"roof": 1.360, "base": 0.875, "front": 0.900, "rear": -1.620, "top_front": 0.170, "top_rear": -1.010, "half": 0.770, "half_top": 0.575, "sill": 0.965, "slope": 0.030, "back_power": 1.15, "c_pillar": 0.26, "c_low": 0.95, "rear_top": 1.265, "sill_rear": 0.985, "a_pillar": 0.17, "rear_reach": -1.02, "kick": 0.02, "foot_in": 0.16, "posts": [-0.95], "curve": (0.08, 0.03), "crease": 0.45},
    "hood": (0.680, 0.620, 0.865, 2.090), "hole": (0.150, 1.04, 1.55),
    "door": {"front": 0.740, "rear": -0.270, "low": 0.275, "knee": 0.44},
    "lid": (0.640, 0.660, -1.650, -2.190),
    "lamps_front": [{"points": [(0.440, 0.590), (0.770, 0.590), (0.770, 0.690), (0.440, 0.690)], "name": "Headlight", "radius": 0.010}, {"points": [(0.560, 0.380), (0.760, 0.380), (0.760, 0.425), (0.560, 0.425)], "name": "Indicator", "has_sides": True, "radius": 0.008}],
    "lamps_rear": [{"points": [(0.340, 0.680), (0.655, 0.680), (0.655, 0.810), (0.340, 0.810)], "name": "TailLight", "radius": 0.010}, {"points": [(0.665, 0.680), (0.830, 0.680), (0.830, 0.810), (0.665, 0.810)], "name": "Indicator", "has_sides": True, "radius": 0.010}, {"points": [(0.200, 0.700), (0.330, 0.700), (0.330, 0.790), (0.200, 0.790)], "name": "ReverseLight", "radius": 0.008}],
    "openings": [{"points": [(-0.400, 0.595), (0.400, 0.595), (0.400, 0.685), (-0.400, 0.685)], "slats": 3, "frame": "PlasticGloss"}, {"points": [(-0.480, 0.255), (0.480, 0.255), (0.440, 0.360), (-0.440, 0.360)], "slats": 2}],
    "panels": [], "plate": (0.470, 0.540), "back_seat": (0.38, -0.74, 0.56), "floor_y": 0.235, "handle_material": "Plastic", "extra_cut": sedan_cut, "more": sedan_more,
    "exhausts": {
        "exhaust.stock": {"pipes": [[(0.20, 0.32, 1.10), (0.20, 0.20, 0.45), (0.22, 0.20, -0.95), (0.44, 0.26, -1.90)]], "tips": [((0.480, 0.265, -2.270), (0, -0.04, -1))], "tip": 0.030, "radius": 0.024, "silencer": (0.26, 0.225, -1.05, 0.075, 0.45)},
        "exhaust.sport": {"pipes": [[(0.20, 0.32, 1.10), (0.20, 0.20, 0.45), (0.22, 0.20, -0.95), (0.44, 0.26, -1.90)]], "tips": [((x, 0.270, -2.300), (0, 0, -1)) for x in (0.420, 0.525)], "tip": 0.044, "radius": 0.028},
        "exhaust.big": {"pipes": [[(0.20, 0.32, 1.10), (0.20, 0.20, 0.45), (0.22, 0.20, -0.95), (0.44, 0.26, -1.90)]], "tips": [((0.480, 0.285, -2.420), (0.05, 0.06, -1))], "tip": 0.080, "tip_material": "Burnt", "tip_long": 0.38, "radius": 0.036},
    },
    "dash": (0.97, 0.045, -0.010), "bottles": (0, 0.48, -1.88), "drives": ("drive.all",),
    "engine": {"from": "coupe", "at": (0, 0.52, 1.36), "size": 0.95}, "rims": "coupe", "hitch": (0.400, -2.410), "bar_y": (0.26, 0.62), "tail_y": 0.24, "roof": False, "render_far": 1.02,
}


def roadster_more(g):
    """Behind each seat a hump in the deck and a hoop, a mirror, and a folded cover."""
    np, keep = g["np"], g["keep"]
    z = g["FOOT_REAR"] + 0.02
    for s in (-1, 1):
        x = s * 0.355
        y = g["deck"](x, z - 0.06)
        hoop = [(x + 0.150 * float(np.cos(a)) * (1.0 if 0.35 < a < 2.79 else 1.02), y - 0.06 + (0.255 * float(np.sin(a)) ** 0.75 if float(np.sin(a)) > 0 else 0), z - 0.02) for a in np.linspace(0, 3.14159, 21)]
        keep(g["tube"]("Hoop", hoop, 0.017, 10), "Body", "Chrome")

        def hump(a, b, c, x=x):
            t = (c + 1) / 2  # 1 in front
            zz = z - 0.62 + 0.55 * t
            return x + a * 0.155 * (0.35 + 0.65 * t), g["deck"](x + a * 0.12, zz) - 0.012 + b * (0.008 + 0.075 * t ** 1.3) * (1 - 0.35 * a * a), zz
        keep(g["cage"]("Hump", 7, [0, 0.6, 1], [-1, -0.4, 0.3, 1], hump, 2), "Body", "Paint")
    keep(g["soft"](g["box"]("Cover", (1.06, 0.050, 0.11), (0, g["deck"](0, z - 0.05) + 0.012, z - 0.02), 0.020, 3), 0.006, 1), "Body", "Seat")
    top = g["ROOF"] - 0.075
    zt = g["on_cabin"](0, top, 1) - 0.070
    keep(g["join"]("Mirror", g["soft"](g["box"]("m", (0.20, 0.055, 0.022), (0, top, zt)), 0.010, 2), g["box"]("arm", (0.014, 0.05, 0.05), (0, top + 0.02, zt + 0.028), 0.003, 1)), "Body", "PlasticGloss")


SPECS["roadster"] = {
    "show": (178, 26, 26), "stock": "wheels.stock,exhaust.stock,intake.stock,cooling.stock,tune.stock,plush.dog", "open": (0.17, 0.045),
    "nose": 1.98, "tail": -1.92, "axles": (1.22, -1.12), "wheel": 0.310, "wheel_y": 0.325, "tire": 0.205, "track": 0.725, "inner": 0.49, "bottom": 0.16,
    "top_center": [(-1.92, 0.800), (-1.4, 0.875), (-0.8, 0.890), (0.6, 0.865), (1.1, 0.830), (1.6, 0.735), (1.98, 0.590)],
    "top_edge": [(-1.92, 0.785), (-1.15, 0.885), (-0.5, 0.835), (0.5, 0.820), (1.22, 0.855), (1.6, 0.740), (1.98, 0.560)],
    "bottom_line": [(-1.92, 0.290), (-1.4, 0.180), (1.3, 0.160), (1.98, 0.210)],
    "width": [(-1.92, 0.770), (-1.1, 0.845), (-0.2, 0.810), (1.2, 0.840), (1.98, 0.740)],
    "bulge": (0.020, 0.028), "nose_round": (0.30, 0.66, [0.08, 0.02, 0.0, 0.01, 0.04, 0.08, 0.13]), "tail_round": (0.20, 0.50, [0.12, 0.05, 0.0, 0.0, 0.01, 0.04, 0.08]),
    "ridges": [(0.0, 0.018, 0.22, 0.70, 1.80)],
    "cabin": {"roof": 1.205, "base": 0.790, "front": 0.860, "rear": -0.780, "top_front": 0.300, "top_rear": -0.560, "half": 0.720, "half_top": 0.590, "sill": 0.905, "slope": 0.0, "back_power": 1.0, "a_pillar": 0.16, "quarter": False, "black": True, "curve": (0.07, 0.02), "foot_in": 0.02, "top": 1.150, "pillar": 0.060},
    "hood": (0.620, 0.480, 0.830, 1.720), "hole": (0.140, 0.96, 1.36),
    "door": {"front": 0.690, "rear": -0.440, "low": 0.255, "knee": 0.42},
    "lid": (0.540, 0.560, -1.260, -1.800),
    "lamps_front": [{"points": [(0.440, 0.540), (0.600, 0.540), (0.600, 0.690), (0.440, 0.690)], "name": "Headlight", "radius": 0.072}, {"points": [(0.480, 0.400), (0.590, 0.400), (0.590, 0.440), (0.480, 0.440)], "name": "Indicator", "has_sides": True, "radius": 0.016}],
    "lamps_rear": [{"points": [(0.470, 0.610), (0.590, 0.610), (0.590, 0.725), (0.470, 0.725)], "name": "TailLight", "radius": 0.054}, {"points": [(0.615, 0.620), (0.715, 0.620), (0.715, 0.715), (0.615, 0.715)], "name": "Indicator", "has_sides": True, "radius": 0.044}, {"points": [(0.360, 0.390), (0.460, 0.390), (0.460, 0.425), (0.360, 0.425)], "name": "ReverseLight"}],
    "openings": [{"points": [(-0.330, 0.290), (0.330, 0.290), (0.250, 0.430), (-0.250, 0.430)], "slats": 0, "posts": 0, "frame": "Chrome"}],
    "panels": [], "plate": (0.480, 0.540), "floor_y": 0.215, "handle": 0.080, "mirror": 0.115, "mirror_size": 0.80, "mirror_up": 0.004, "handle_material": "Chrome", "mirror_material": "Chrome", "more": roadster_more, "cage": False, "roof": False, "face_half": 0.60, "wipers": (0.44, 0.02),
    "exhausts": {
        "exhaust.stock": {"pipes": [[(0.20, 0.30, 0.95), (0.18, 0.18, 0.30), (0.20, 0.18, -0.85), (0.38, 0.24, -1.55)]], "tips": [((0.400, 0.250, -1.930), (0, -0.03, -1)), ((0.475, 0.250, -1.925), (0, -0.03, -1))], "tip": 0.030, "radius": 0.022, "silencer": (0.23, 0.205, -0.95, 0.065, 0.40)},
        "exhaust.sport": {"pipes": [[(0.20, 0.30, 0.95), (0.18, 0.18, 0.30), (0.10, 0.18, -0.85), (0.0, 0.23, -1.55)]], "tips": [((-0.050, 0.250, -1.960), (0, 0, -1)), ((0.050, 0.250, -1.960), (0, 0, -1))], "tip": 0.042, "radius": 0.026},
        "exhaust.big": {"pipes": [[(0.20, 0.30, 0.95), (0.18, 0.18, 0.30), (0.20, 0.18, -0.85), (0.40, 0.24, -1.55)]], "tips": [((0.430, 0.265, -2.060), (0.04, 0.04, -1))], "tip": 0.070, "tip_material": "Burnt", "tip_long": 0.32, "radius": 0.032},
    },
    "dash": (0.95, -0.030, -0.010), "visors_off": 1.06, "bottles": (0, 0.43, -1.50), "drives": (), "seat": 0.94,
    "engine": {"from": "coupe", "at": (0, 0.47, 1.18), "size": 0.86}, "rims": "coupe", "hitch": (0.380, -2.070), "bar_y": (0.24, 0.56), "tail_y": 0.22, "bar_wide": 0.86, "scoop": 0.060, "render_far": 0.90, "render_mid": 0.50,
}


def taxi_cut(g):
    for s in (-1, 1):
        g["groove"]([(-0.40, 1.02), (-0.40, 0.38), (-0.45, 0.33), (-0.98, 0.33), (-1.06, 0.46), (-1.18, 0.74), (-1.18, 1.02)], s)


def taxi_more(g):
    np, keep, beside, soft, box = g["np"], g["keep"], g["beside"], g["soft"], g["box"]
    lamp_ring(g, 0.600, 0.700, 0.098)
    blades(g, 0.420, 0.440, 0.86, 0.026)
    for s in (-1, 1):
        door = "DoorRight" if s > 0 else "DoorLeft"
        # Two rows of squares along the sides, which can come off.
        with g["option"]("band.squares"):
            spans = ((1.05, 0.778, "Body"), (0.762, -0.302, door), (-0.318, -1.10, "Body"))
            for first, last, group in spans:
                made = []
                for k in range(60):
                    z0 = 1.05 - 0.065 * k
                    z1 = z0 - 0.065
                    if z0 > first + 1e-6 or z1 < last - 1e-6:
                        z0, z1 = min(z0, first), max(z1, last)
                        if z0 - z1 < 0.010:
                            continue
                    y = 0.655 + (0.0325 if k % 2 else -0.0325)
                    rows = [(yy, zz) for yy in (y - 0.0325, y, y + 0.0325) for zz in (z0, (z0 + z1) / 2, z1)]
                    verts = [(s * (beside(yy, zz) + (0.0022 if group != "Body" or zz > 0 else 0.006)), yy, zz) for yy, zz in rows]
                    quad = [(r * 3 + c, r * 3 + c + 1, r * 3 + c + 4, r * 3 + c + 3) for r in (0, 1) for c in (0, 1)]
                    made.append(g["add_mesh"]("sq", verts, quad))
                obj = g["join"]("Squares", *made)
                if sum(p.normal.x * s for p in obj.data.polygons) < 0:
                    obj.data.flip_normals()
                keep(obj, group, "PlasticGloss")
        hy, hz = 0.865, -0.94
        keep(soft(box("Handle", (0.018, 0.020, 0.150), (s * (beside(hy, hz) + 0.008), hy, hz)), 0.006, 2), "Body", "Chrome")
    # The sign, which makes room for a duck if somebody wants one.
    import lettering
    with g["option"]("top.taxi"):
        z = -0.32
        y = g["on_roof"](0, z)
        keep(soft(box("SignFoot", (0.54, 0.030, 0.15), (0, y + 0.006, z)), 0.008, 2), "Body", "PlasticGloss")
        keep(g["cage"]("Sign", 7, [0, 1], [-1, 0, 1], lambda a, b, c: (a * 0.255 * (1 - 0.08 * b), y + 0.020 + 0.130 * b, z + c * 0.056 * (1 - 0.45 * b)), 1), "Body", "Screen2")
        for way in (-1, 1):
            text = g["join"]("Letters", *[g["prism"](p.simplify(0.0006), "z", -0.002, 0.002, "l") for l in lettering.words("TAXI", 0.074, "dela", 1.0, 0.03) for p in lettering.whole(l)])
            for v in text.data.vertices:
                if way > 0:
                    v.co.x = -v.co.x
                v.co.z += z + way * 0.0565 * (1 - 0.45 * (v.co.y + 0.063) / 0.130)
                v.co.y += y + 0.083
            keep(g["fix_normals"](text), "Body", "Trim")


SPECS["taxi"] = {
    "show": (236, 184, 28), "stock": "wheels.stock,exhaust.stock,air.stock,cooling.stock,tune.stock,plush.dog,top.taxi,band.squares",
    "nose": 2.36, "tail": -2.40, "axles": (1.50, -1.40), "wheel": 0.350, "wheel_y": 0.370, "tire": 0.215, "track": 0.775, "inner": 0.54, "bottom": 0.23,
    "top_center": [(-2.40, 0.870), (-1.9, 0.970), (-1.1, 1.010), (0.8, 1.020), (1.4, 1.010), (2.0, 0.965), (2.36, 0.880)],
    "top_edge": [(-2.40, 0.840), (-1.9, 0.945), (-1.1, 0.975), (0.8, 0.965), (1.5, 0.965), (2.0, 0.920), (2.36, 0.835)],
    "bottom_line": [(-2.40, 0.340), (-1.8, 0.250), (1.6, 0.230), (2.36, 0.290)],
    "width": [(-2.40, 0.800), (-1.4, 0.900), (0.0, 0.905), (1.5, 0.900), (2.36, 0.820)],
    "bulge": (0.026, 0.030), "fold": (0.34, 0.42, 0.74), "wide": [0.920, 0.960, 0.990, 1.0, 0.985, 0.945, 0.860], "shoulder": 0.045,
    "nose_round": (0.20, 0.55, [0.08, 0.02, 0.0, 0.0, 0.01, 0.04, 0.09]), "tail_round": (0.22, 0.60, [0.10, 0.03, 0.0, 0.0, 0.02, 0.07, 0.13]),
    "ridges": [(0.0, 0.026, 0.20, 0.80, 2.25)],
    "cabin": {"roof": 1.540, "base": 0.930, "front": 0.900, "rear": -1.760, "top_front": 0.330, "top_rear": -1.260, "half": 0.790, "half_top": 0.590, "sill": 1.045, "slope": 0.055, "back_power": 1.5, "c_pillar": 0.26, "c_low": 1.15, "rear_top": 1.430, "sill_rear": 1.085, "a_pillar": 0.16, "rear_reach": -1.10, "kick": 0.03, "foot_in": 0.20, "posts": [-1.02], "curve": (0.12, 0.07)},
    "hood": (0.640, 0.540, 0.870, 2.180), "hole": (0.160, 1.14, 1.72),
    "door": {"front": 0.770, "rear": -0.310, "low": 0.320, "knee": 0.48},
    "lid": (0.560, 0.580, -1.800, -2.280),
    "lamps_front": [{"points": [(0.508, 0.608), (0.692, 0.608), (0.692, 0.792), (0.508, 0.792)], "name": "Headlight", "radius": 0.090}, {"points": [(0.545, 0.500), (0.655, 0.500), (0.655, 0.545), (0.545, 0.545)], "name": "Indicator", "has_sides": True, "radius": 0.020}],
    "lamps_rear": [{"points": [(0.600, 0.640), (0.720, 0.640), (0.740, 0.830), (0.640, 0.830)], "name": "TailLight", "radius": 0.030}, {"points": [(0.590, 0.555), (0.720, 0.555), (0.720, 0.625), (0.590, 0.625)], "name": "Indicator", "has_sides": True, "radius": 0.020}, {"points": [(0.440, 0.555), (0.550, 0.555), (0.550, 0.610), (0.440, 0.610)], "name": "ReverseLight", "radius": 0.016}],
    "openings": [{"points": [(-0.400, 0.520), (0.400, 0.520), (0.330, 0.740), (-0.330, 0.740)], "slats": 5, "frame": "Chrome", "material": "Chrome"}],
    "panels": [], "plate": (0.480, 0.580), "back_seat": (0.50, -0.98, 0.60), "floor_y": 0.285, "handle_material": "Chrome", "mirror_material": "Chrome", "extra_cut": taxi_cut, "more": taxi_more,
    "exhausts": {
        "exhaust.stock": {"pipes": [[(0.24, 0.34, 1.25), (0.24, 0.25, 0.55), (0.26, 0.25, -1.00), (0.48, 0.30, -2.05)]], "tips": [((0.520, 0.300, -2.400), (0.05, -0.06, -1))], "tip": 0.030, "radius": 0.026, "silencer": (0.30, 0.275, -1.10, 0.080, 0.50)},
        "exhaust.dual": {"pipes": [[(s * 0.24, 0.34, 1.25), (s * 0.24, 0.25, 0.55), (s * 0.26, 0.25, -1.00), (s * 0.48, 0.30, -2.05)] for s in (-1, 1)], "tips": [((s * 0.520, 0.305, -2.430), (0, 0, -1)) for s in (-1, 1)], "tip": 0.046, "radius": 0.030},
        "exhaust.big": {"pipes": [[(0.24, 0.34, 1.25), (0.24, 0.25, 0.55), (0.26, 0.25, -1.00), (0.48, 0.30, -2.05)]], "tips": [((0.520, 0.320, -2.540), (0.04, 0.05, -1))], "tip": 0.078, "tip_material": "Burnt", "tip_long": 0.36, "radius": 0.036},
    },
    "dash": (0.98, 0.145, 0.020), "card_in": 0.115, "bottles": (0, 0.52, -2.02), "drives": ("drive.all",),
    "engine": {"from": "truck", "at": (0, 0.560, 1.44), "size": 0.88}, "cool_size": 0.78, "rims": "coupe", "hitch": (0.440, -2.560), "bar_y": (0.32, 0.72), "tail_y": 0.30, "roof": False, "render_far": 1.10, "render_mid": 0.72,
}
