"""Shards of colour that run back from the nose, for any car: a base to put a character or a sponsor of your own on.
python3 tools/shard_livery.py <car> <sheet.png> [words]
Every shard crosses the waist of the car at a place of its own, so the sides and the top line up."""
import io
import sys

import cv2
import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

import livery_kit as kit

BIG = 4
WHITE, NAVY, SKY, ICE = (238, 242, 250), (20, 29, 54), (38, 168, 240), (164, 218, 250)
FONT = "tools/fonts/dela-latin.woff2"

# Where it crosses the waist (0 nose, 1 tail), how wide it is there, how wide at the sill and at the middle of the
# roof, and its colour. Painted in this order.
SHARDS = [
    (-0.13, 0.07, 0.02, 0.05, NAVY), (-0.045, 0.025, 0.0, 0.03, SKY), (0.0, 0.055, 0.02, 0.01, NAVY),
    (0.10, 0.10, 0.02, 0.03, ICE), (0.17, 0.09, 0.15, 0.02, NAVY), (0.275, 0.025, 0.05, 0.0, SKY),
    (0.36, 0.05, 0.02, 0.08, ICE), (0.40, 0.20, 0.36, 0.05, NAVY), (0.615, 0.045, 0.10, 0.01, SKY),
    (0.70, 0.02, 0.0, 0.05, NAVY), (0.75, 0.12, 0.05, 0.16, ICE), (0.80, 0.13, 0.22, 0.07, NAVY),
    (0.945, 0.03, 0.06, 0.0, SKY), (0.985, 0.05, 0.02, 0.04, NAVY),
]
LEAN_DOWN, LEAN_UP = -0.20, 0.17  # how far a shard has moved along the car by the sill, and by the middle of the top


def poly(picture, points, color):
    cv2.fillPoly(picture, [np.round(np.array(points) * 16).astype(np.int32)], color, cv2.LINE_AA, 4)


def lettering():
    """The typeface, unpacked."""
    font = TTFont(FONT)
    font.flavor = None
    data = io.BytesIO()
    font.save(data)
    data.seek(0)
    return data


def draw(car, words):
    sheet = kit.Sheet(*kit.box_of(car))
    out = np.empty((1024 * BIG, 1024 * BIG, 3), np.uint8)
    out[:] = WHITE
    rng = np.random.default_rng(7)
    for view, box in sheet.views.items():
        u, v, w, h = [n * BIG for n in box]
        art = np.empty((h, w, 3), np.uint8)
        art[:] = WHITE
        if view in ("left", "right"):
            waist = h * 0.36
            for at, wide, low, _, color in SHARDS:
                a, b, down = at * w, (at + wide) * w, (at + LEAN_DOWN) * w
                # A broken edge, as if it was torn off: a notch on the way down.
                poly(art, [(a, waist), (b, waist), (b - 0.09 * w, h * 0.66), (b - 0.075 * w, h * 0.67), (down + low * w, h), (down, h), (a - 0.11 * w, h * 0.70), (a - 0.095 * w, h * 0.68)], color)
                up = LEAN_UP * 0.35 * w
                poly(art, [(a, waist + 1), (b, waist + 1), (b + up, 0), (a + up, 0)], color)
        elif view == "top":
            for side in (0, 1):
                y = lambda t: h * t * 0.5 if side == 0 else h - h * t * 0.5
                for at, wide, _, mid, color in SHARDS:
                    a, b, up = at * w, (at + wide) * w, (at + LEAN_UP) * w
                    poly(art, [(a, y(0)), (b, y(0)), (b + 0.09 * w, y(0.6)), (b + 0.08 * w, y(0.62)), (up + mid * w, y(1)), (up, y(1)), (a + 0.10 * w, y(0.55)), (a + 0.085 * w, y(0.53))], color)
        else:
            for side in (0, 1):
                x = lambda t: w * t if side == 0 else w - w * t
                for at, wide, lean, color in ((0.0, 0.17, -0.12, NAVY), (0.20, 0.035, -0.12, SKY), (0.26, 0.07, -0.12, ICE), (0.37, 0.03, -0.12, NAVY)):
                    poly(art, [(x(at), h), (x(at + wide), h), (x(at + wide + lean), h * 0.45), (x(at + lean), h * 0.45)], color)
        # Splinters that came off.
        for _ in range(16 if view in ("left", "right", "top") else 0):
            x, y, size = rng.uniform(0.05, 0.95) * w, rng.uniform(0.1, 0.9) * h, rng.uniform(0.02, 0.05) * h
            color = (SKY, ICE, NAVY)[rng.integers(3)]
            lean = -1 if view != "top" or y > h / 2 else 1
            poly(art, [(x, y), (x + size * 2.6, y - lean * -size * 1.8), (x + size * 0.9, y - lean * -size * 0.2)], color)
        if view == "right":
            art = art[:, ::-1].copy()
        out[v:v + h, u:u + w] = art
        if words and view in ("left", "right"):
            pen = ImageFont.truetype(lettering(), int(h * 0.15))
            wide = int(pen.getlength(words)) + 40
            tall = int(h * 0.22)
            text = Image.new("L", (wide + tall, tall), 0)
            ImageDraw.Draw(text).text((20, tall // 2), words, font=pen, fill=255, anchor="lm")
            text = text.transform(text.size, Image.AFFINE, (1, 0.25, -tall * 0.25, 0, 1, 0), Image.BICUBIC)
            k = min(1, w * 0.165 / wide)
            text = text.resize((int(text.width * k), int(tall * k)), Image.LANCZOS)
            x = int(w * 0.34) if view == "left" else int(w * 0.66) - text.width
            y = int(h * 0.555)
            mask = np.array(text)[..., None] / 255
            place = out[v + y:v + y + text.height, u + x:u + x + text.width]
            place[:] = place * (1 - mask) + np.array((255, 255, 255)) * mask
    return Image.fromarray(out).resize((1024, 1024), Image.BOX)


if __name__ == "__main__":
    draw(sys.argv[1], sys.argv[3] if len(sys.argv) > 3 else None).save(sys.argv[2])
