"""Packs a small picture of every wrap on its car for the cards in the booth: one sheet for each car in
src/shared/Interface/Wraps, and where each is in WrapPlaces.luau.
python3 tools/ui_wraps.py <folder with a <Name>.png of each, cut out> <file with a line "car Name" for each>
The pictures come from tools/fleet_render.py with CUTOUT=1, SHOTS=side and WRAP."""
import base64, os, sys
import lz4.block
import numpy as np
from PIL import Image

W, H, ACROSS = 144, 58, 4
OUT = "src/shared/Interface"


def small(picture, box, k):
    a = np.array(picture.crop(box)).astype(np.float32)
    a[..., :3] *= a[..., 3:] / 255
    size = (round((box[2] - box[0]) * k), round((box[3] - box[1]) * k))
    a = np.stack([np.array(Image.fromarray(a[..., c]).resize(size, Image.LANCZOS)) for c in range(4)], -1)
    a[..., :3] = a[..., :3] / np.maximum(a[..., 3:], 1) * 255
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def main(folder, names):
    cars = {}
    for line in open(names):
        car, name = line.split()
        cars.setdefault(car, []).append(name)
    os.makedirs(f"{OUT}/Wraps", exist_ok=True)
    places = []
    for car in sorted(cars):
        pictures = [Image.open(f"{folder}/{n}.png").convert("RGBA") for n in cars[car]]
        boxes = [p.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox() for p in pictures]
        box = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
        k = min((W - 4) / (box[2] - box[0]), (H - 2) / (box[3] - box[1]))
        rows = (len(pictures) + ACROSS - 1) // ACROSS
        sheet = Image.new("RGBA", (W * ACROSS, H * rows))
        for i, picture in enumerate(pictures):
            one = small(picture, box, k)
            sheet.paste(one, (i % ACROSS * W + (W - one.width) // 2, i // ACROSS * H + (H - one.height) // 2))
            places.append(f'["wrap.{cars[car][i]}"] = {{ "{car}", {i} }},')
        few = sheet.quantize(256, method=Image.FASTOCTREE, dither=Image.NONE)
        palette = np.array(few.getpalette("RGBA"), np.uint8).reshape(-1, 4)
        palette = np.concatenate([palette, np.zeros((256 - len(palette), 4), np.uint8)])
        data = lz4.block.compress(np.array(few).tobytes(), mode="high_compression", compression=12, store_size=False)
        text = base64.b64encode(palette.tobytes() + data).decode()
        with open(f"{OUT}/Wraps/{car}.luau", "w") as f:
            f.write(f'-- Written by tools/ui_wraps.py\nreturn {{ wide = {sheet.width}, tall = {sheet.height}, data = "{text}" }}\n')
        few.convert("RGBA").save(f"{folder}/_{car}.png")
        print(car, len(pictures), len(text) // 1024, "KB")
    with open(f"{OUT}/WrapPlaces.luau", "w") as f:
        f.write(f"-- Written by tools/ui_wraps.py: on whose sheet each wrap is, and as which one.\nreturn {{ w = {W}, h = {H}, across = {ACROSS}, at = {{\n\t" + "\n\t".join(places) + "\n} }\n")


main(*sys.argv[1:3])
