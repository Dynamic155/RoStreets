"""What it takes to draw a livery: a template for every car, and the cars themselves for the livery studio page.
python3 tools/livery_kit.py folder    writes templates/<car>.psd, templates/<car>.png and studio/<car>.json
Needs: pip install pillow numpy psd-tools, gcc and lune.
The sheet is laid out as Shared/Damage/Paintwork does it, except that every side is the way it is seen from outside."""
import base64
import ctypes
import json
import math
import os
import re
import struct
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

NAMES = {"coupe": "Coupe", "truck": "Pickup", "hatch": "Hatch", "muscle": "Muscle car", "super": "Supercar", "offroad": "Off-roader", "van": "Minivan", "lorry": "Lorry",
         "cruiser": "Cruiser", "neon": "Concept", "kei": "Kei car", "wagon": "Wagon", "rally": "Rally hatch", "sedan": "90s sedan", "roadster": "Roadster", "taxi": "Old taxi"}
BIG = 4  # templates are drawn at this many times the size of the sheet, then halved
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"

RASTER = r"""
#include <math.h>
// t: per triangle 3 x (u, v, depth), then shade. Keeps the nearest.
void draw(const float *t, const int *id, int n, float *depth, int *ids, float *shade, int w, int h) {
  for (int i = 0; i < n; i++) {
    const float *p = t + i * 10;
    float x0=p[0],y0=p[1],x1=p[3],y1=p[4],x2=p[6],y2=p[7];
    float d=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0);
    if (fabsf(d) < 1e-6f) continue;
    int lx=(int)floorf(fminf(x0,fminf(x1,x2))),hx=(int)ceilf(fmaxf(x0,fmaxf(x1,x2)));
    int ly=(int)floorf(fminf(y0,fminf(y1,y2))),hy=(int)ceilf(fmaxf(y0,fmaxf(y1,y2)));
    if (lx<0) lx=0; if (ly<0) ly=0; if (hx>=w) hx=w-1; if (hy>=h) hy=h-1;
    for (int y=ly;y<=hy;y++) for (int x=lx;x<=hx;x++) {
      float px=x+.5f-x0, py=y+.5f-y0;
      float b=(px*(y2-y0)-(x2-x0)*py)/d, c=((x1-x0)*py-px*(y1-y0))/d;
      if (b<-1e-4f||c<-1e-4f||b+c>1.0001f) continue;
      float z=p[2]+b*(p[5]-p[2])+c*(p[8]-p[2]);
      int k=y*w+x;
      if (z>depth[k]) { depth[k]=z; ids[k]=id[i]; shade[k]=p[9]; }
    }
  }
}
"""


def raster():
    os.makedirs("/tmp/livery_kit", exist_ok=True)
    with open("/tmp/livery_kit/r.c", "w") as f:
        f.write(RASTER)
    subprocess.run(["gcc", "-O3", "-march=native", "-shared", "-fPIC", "-o", "/tmp/livery_kit/r.so", "/tmp/livery_kit/r.c", "-lm"], check=True)
    return ctypes.CDLL("/tmp/livery_kit/r.so")


def numbers(text):
    return [float(v) for v in text.split(",")]


def box_of(car):
    where = "Cars" if car in ("coupe", "truck") else "Fleet"
    text = open(f"src/shared/Garage/{where}.luau").read()
    text = text[text.index(f'id = "{car}"' if where == "Cars" else f"Fleet.{car} = "):]
    return [numbers(re.search(key + r" = v\(([^)]+)\)", text)[1]) for key in ("low", "high")]


def wheels_of(car):
    if car == "coupe":
        return [1.51, -1.26], *spot("car_model")
    if car == "truck":
        return [1.80, -1.79], *spot("truck_model")
    text = open("src/shared/Garage/Fleet.luau").read()
    text = text[text.index(f"Fleet.{car} = "):]
    return numbers(re.search(r"axles = \{([^}]+)\}", text)[1]), float(re.search(r"track = ([\d.]+)", text)[1]), float(re.search(r"wheel_y = ([\d.]+)", text)[1])


def spot(tool):
    text = open(f"tools/{tool}.py").read()
    return tuple(float(re.search(rf"^{key}[^=]*= ([\d.]+)", text, re.M)[1]) for key in ("HALF_TRACK", "WHEEL_Y"))


def options_of(car):
    """What is on the car as it comes."""
    out = subprocess.run(["lune", "run", "tools/stock_parts", car], capture_output=True, text=True, check=True).stdout
    return set(out.split()) - {"band.squares"}  # the band of the taxi comes off when there is art


def decode(folder, name):
    data = base64.b64decode(open(f"src/shared/{folder}/{name}.luau").read().split('"')[1])
    n, count, *box = struct.unpack_from("<II6f", data)
    points = np.frombuffer(data, "<u2", n * 3, 32).reshape(-1, 3) / 65535 * box[3:] + box[:3]
    normals = np.frombuffer(data, "i1", n * 3, 32 + n * 6).reshape(-1, 3).astype(float)
    faces = np.frombuffer(data, "<u2", count * 3, 32 + n * 9).reshape(-1, 3)
    return points, normals, faces


def meshes(car):
    """Everything that shows on a stock car: name, group, material, points, normals, faces. Roblox axes, in metres."""
    folder = car.capitalize() + "Mesh" if car != "coupe" else "CarMesh"
    on = options_of(car)
    axles, track, high = wheels_of(car)
    for m in re.finditer(r'\{ name = "([^"]+)", group = "([^"]+)", material = "([^"]+)"([^\n]*?) \},?\n', open(f"src/shared/{folder}/Manifest.luau").read()):
        name, group, material, rest = m.groups()
        option = re.search(r'option = "([^"]+)"', rest)
        if (option and option[1] not in on) or group.startswith("Needle") or group in ("SteeringWheel", "Driver", "Caliper"):
            continue
        source, mesh = re.search(r'from = "([^"]+)"', rest), re.search(r'mesh = "([^"]+)"', rest)
        points, normals, faces = decode(source[1] if source else folder, mesh[1] if mesh else name)
        size, move = re.search(r"size = vector.create\(([^)]+)\)", rest), re.search(r"move = vector.create\(([^)]+)\)", rest)
        if size:
            points = points * numbers(size[1])
        if "turned = true" in rest:
            points, normals = points * [-1, 1, -1], normals * [-1, 1, -1]
        if move:
            x, y, z = numbers(move[1])
            points = points + [x, y, -z]
        if group == "Wheel":
            for z in axles:
                for side in (1, -1):
                    yield name, group, material, points * [side, 1, side] + [side * track, high, -z], normals * [side, 1, side], faces
        else:
            yield name, group, material, points, normals, faces


class Sheet:
    def __init__(self, low, high):
        span = [h - l for l, h in zip(low, high)]
        s = min(1024 / span[2], 1024 / (span[1] * 3 + span[0]), 1024 / (span[0] * 2)) * 0.985
        long, wide, tall = (int(math.floor(v * s)) for v in (span[2], span[0], span[1]))
        self.low, self.high, self.scale = low, high, s
        self.views = {
            "left": (1, 1, long, tall), "right": (1, tall + 3, long, tall), "top": (1, tall * 2 + 5, long, wide),
            "front": (1, tall * 2 + wide + 7, wide, tall), "rear": (wide + 3, tall * 2 + wide + 7, wide, tall),
        }

    def owner(self, n):
        """Which side a face is painted from: 0 to 4, in the order of the views."""
        return np.where(n[:, 1] > 0.62, 2, np.where(np.abs(n[:, 0]) * 1.15 > np.abs(n[:, 2]), np.where(n[:, 0] < 0, 0, 1), np.where(n[:, 2] < 0, 3, 4)))

    def place(self, view, p):
        """Points to pixels of the sheet, and how near they are to whoever looks at that side."""
        u, v, w, h = self.views[view]
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        s, low, high = self.scale, self.low, self.high
        if view == "left":
            return u + (z - low[2]) * s, v + (high[1] - y) * s, -x
        if view == "right":
            return u + w - (z - low[2]) * s, v + (high[1] - y) * s, x
        if view == "top":
            return u + (z - low[2]) * s, v + h - (x - low[0]) * s, y
        if view == "front":
            return u + w - (x - low[0]) * s, v + (high[1] - y) * s, -z
        return u + (x - low[0]) * s, v + (high[1] - y) * s, z


def lines(ids, depth, shade):
    """Where one panel meets another."""
    out = np.zeros(ids.shape, bool)
    near = np.where(np.isfinite(depth), depth, -9)
    for axis in (0, 1):
        jump = (np.diff(ids, axis=axis) != 0) | (np.abs(np.diff(near, axis=axis)) > 0.035) | (np.abs(np.diff(shade, axis=axis)) > 0.22)
        here = [slice(None), slice(None)]
        here[axis] = slice(0, -1)
        out[tuple(here)] |= jump
    return out


def template(car, folder, lib):
    low, high = box_of(car)
    sheet = Sheet(low, high)
    big = 1024 * BIG
    parts = [(g, m, p, n, f) for _, g, m, p, n, f in meshes(car)]
    ids_at = {}
    look = np.zeros((big, big, 4), np.uint8)
    line = np.zeros((big, big), bool)
    for k, (view, (u, v, w, h)) in enumerate(sheet.views.items()):
        w, h = w * BIG, h * BIG
        depth, ids, shade = np.full((h, w), -np.inf, np.float32), np.zeros((h, w), np.int32), np.zeros((h, w), np.float32)
        for group, material, p, n, f in parts:
            a, b, d = sheet.place(view, p)
            t = np.stack([(a - u) * BIG, (b - v) * BIG, d], -1)[f].reshape(-1, 9)
            face = n[f].sum(1)
            face /= np.maximum(np.linalg.norm(face, axis=1, keepdims=True), 1e-6)
            toward = [-face[:, 0], face[:, 0], face[:, 1], -face[:, 2], face[:, 2]][k]
            own = sheet.owner(face) == k
            # 1 to 999: paint of this side. 1000 on: paint that belongs to another side. 2000 on: no paint at all.
            number = ids_at.setdefault((group, "Paint" if material == "Paint" else material), len(ids_at) + 1)
            code = np.where(own, number, 1000) if material == "Paint" else np.full(len(f), 2000 + number)
            keep = toward > 0
            t10 = np.concatenate([t, toward[:, None]], 1)[keep].astype(np.float32)
            code = code[keep].astype(np.int32)
            lib.draw(t10.ctypes.data_as(ctypes.c_void_p), code.ctypes.data_as(ctypes.c_void_p), len(code), depth.ctypes.data_as(ctypes.c_void_p), ids.ctypes.data_as(ctypes.c_void_p), shade.ctypes.data_as(ctypes.c_void_p), w, h)
        area = np.zeros((h, w, 4), np.uint8)
        paint, other, bare = (ids > 0) & (ids < 1000), ids == 1000, ids >= 2000
        area[paint] = (0, 0, 0, 0)
        yy, xx = np.mgrid[0:h, 0:w]
        area[other] = (70, 110, 190, 70)
        area[other & ((xx + yy) % 40 < 8)] = (70, 110, 190, 150)
        area[bare] = (58, 60, 66, 215)
        area[ids == 0] = (24, 25, 28, 255)
        look[v * BIG:v * BIG + h, u * BIG:u * BIG + w] = area
        line[v * BIG:v * BIG + h, u * BIG:u * BIG + w] = lines(ids, depth, shade)
    outside = np.ones((big, big), bool)
    for u, v, w, h in sheet.views.values():
        outside[v * BIG:(v + h) * BIG, u * BIG:(u + w) * BIG] = False
    look[outside] = (24, 25, 28, 255)
    # Two pixels thick.
    thick = line.copy()
    thick[1:] |= line[:-1]
    thick[:, 1:] |= line[:, :-1]
    thick[1:, 1:] |= line[:-1, :-1]
    look[thick & ~outside] = (12, 12, 14, 255)
    size = 1024 * 2
    guide = Image.fromarray(look).resize((size, size), Image.BOX)
    words = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    pen = ImageDraw.Draw(words)
    small = ImageFont.truetype(FONT, 19)

    def label(text, x, y):
        box = pen.textbbox((x, y), text, font=small)
        pen.rectangle((box[0] - 6, box[1] - 4, box[2] + 6, box[3] + 4), fill=(255, 214, 10, 255))
        pen.text((x, y), text, font=small, fill=(20, 20, 20, 255))

    says = {"left": "LEFT SIDE   nose <", "right": "RIGHT SIDE   > nose", "top": "TOP   nose <   (right side of the car is up)", "front": "FRONT", "rear": "BACK"}
    for view, (u, v, w, h) in sheet.views.items():
        x = u * 2 + 12
        if view == "right":
            x = (u + w) * 2 - 12 - int(pen.textlength(says[view], font=small))
        label(says[view], x, v * 2 + 8)
    # Notes in the corner that nothing uses.
    u, v, w, h = sheet.views["rear"]
    x, y = (u + w) * 2 + 30, v * 2 + 16
    if size - x > 330:
        for k, text in enumerate([f"{NAMES[car]}", "Slipstream Streets", "", "Clear: your art shows here", "Striped: painted from", "  another side", "Grey: glass, lamps, tires", "", "Hide the guide layers,", "then save a PNG,", "1024 x 1024"]):
            pen.text((x, y + k * 27), text, font=small, fill=(255, 214, 10, 255) if k == 0 else (225, 226, 230, 255))
    guide.save(f"{folder}/studio/{car}_guide.png")
    back = Image.new("RGBA", (size, size), (222, 222, 218, 255))
    flat = Image.alpha_composite(Image.alpha_composite(back, guide), words)
    flat.save(f"{folder}/templates/{car}.png")
    from psd_tools import PSDImage
    psd = PSDImage.new("RGB", (size, size), depth=8)
    for name, picture in (("Car colour (hide before saving)", back), ("YOUR ART GOES HERE", Image.new("RGBA", (size, size), (0, 0, 0, 0))), ("Guide (hide before saving)", guide), ("Labels (hide before saving)", words)):
        psd.append(psd.create_pixel_layer(picture, name=name, top=0, left=0))
    psd.save(f"{folder}/templates/{car}.psd")
    return sheet, parts


def studio(car, folder, sheet, parts):
    """The car for the page: whole numbers of a millimetre, joined by material."""
    out = {}
    for group, material, p, n, f in parts:
        if material in ("Gauge", "GaugeMark", "Carpet", "Bottle", "Plush", "Screen"):
            continue
        points, normals, faces, count = out.setdefault(material, [[], [], [], 0])
        n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)
        points.append(np.round(p * 2000).astype("<i2"))
        normals.append(np.round(n * 127).astype("i1"))
        faces.append(f.astype("<u4") + count)
        out[material][3] += len(p)
    text = lambda a: base64.b64encode(np.concatenate(a).tobytes()).decode()
    with open(f"{folder}/studio/{car}.json", "w") as file:
        json.dump({"name": NAMES[car], "low": sheet.low, "high": sheet.high, "scale": sheet.scale, "views": sheet.views, "meshes": [{"material": m, "points": text(a[0]), "normals": text(a[1]), "faces": base64.b64encode(np.concatenate(a[2]).astype("<u2" if a[3] < 65536 else "<u4").tobytes()).decode(), "count": a[3]} for m, a in out.items()]}, file, separators=(",", ":"))


if __name__ == "__main__":
    folder = sys.argv[1]
    for name in ("templates", "studio"):
        os.makedirs(f"{folder}/{name}", exist_ok=True)
    lib = raster()
    for car in sys.argv[2:] or NAMES:
        sheet, parts = template(car, folder, lib)
        studio(car, folder, sheet, parts)
        print(car, sheet.views, os.path.getsize(f"{folder}/studio/{car}.json") // 1024, "KB")
