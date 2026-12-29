"""Takes a small picture of every car from the side, for the list in the menu, and writes src/shared/Interface/CarPictures.luau.
python3 tools/ui_cars.py <folder with a <car>_side.png of each, cut out>   See tools/fleet_render.py, CUTOUT=1 SHOTS=side."""
import base64, glob, os, re, sys
import lz4.block
import numpy as np
from PIL import Image

CW, CH, ACROSS = 160, 64, 4


def main(folder):
    text = open("src/shared/Garage/Cars.luau").read() + open("src/shared/Garage/Fleet.luau").read()
    names = [n for n in sorted(os.path.basename(f)[:-9] for f in glob.glob(f"{folder}/*_side.png"))]
    rows = (len(names) + ACROSS - 1) // ACROSS
    sheet = Image.new("RGBA", (CW * ACROSS, CH * rows))
    for i, name in enumerate(names):
        car = Image.open(f"{folder}/{name}_side.png").convert("RGBA")
        car = car.crop(car.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())
        k = min((CW - 6) / car.width, (CH - 4) / car.height)
        # Colours weighed by how solid they are, so that no dark rim appears.
        a = np.array(car).astype(np.float32); a[..., :3] *= a[..., 3:] / 255
        small = [np.array(Image.fromarray(a[..., c]).resize((round(car.width * k), round(car.height * k)), Image.LANCZOS)) for c in range(4)]
        a = np.stack(small, -1); a[..., :3] = a[..., :3] / np.maximum(a[..., 3:], 1) * 255
        car = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
        sheet.paste(car, (i % ACROSS * CW + (CW - car.width) // 2, i // ACROSS * CH + CH - 2 - car.height))
    few = sheet.quantize(256, method=Image.FASTOCTREE, dither=Image.NONE)
    palette = np.array(few.getpalette("RGBA"), np.uint8).reshape(-1, 4)
    palette = np.concatenate([palette, np.zeros((256 - len(palette), 4), np.uint8)])
    data = lz4.block.compress(np.array(few).tobytes(), mode="high_compression", compression=12, store_size=False)
    with open("src/shared/Interface/CarPictures.luau", "w") as f:
        f.write("-- Written by tools/ui_cars.py: every car from the side. 256 colours, then a number for each pixel.\n")
        f.write(f"return {{ wide = {sheet.width}, tall = {sheet.height}, w = {CW}, h = {CH}, across = {ACROSS}, names = {{ {', '.join(chr(34) + n + chr(34) for n in names)} }},\n")
        f.write(f'data = "{base64.b64encode(palette.tobytes() + data).decode()}" }}\n')
    print(len(names), "cars", len(data) // 1024, "KB")
    few.convert("RGBA").save(f"{folder}/_cars.png")


main(sys.argv[1])
