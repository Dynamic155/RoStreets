"""Puts finished liveries into the game itself, so that nothing has to be uploaded.
python3 tools/livery_pack.py <Name> <sheet.png> <car>
Writes src/shared/LiveryArt/<Name>.luau and its pieces. The shop's line for it is in Shared/Garage/Catalog (wraps and
printed). Needs: pip install pillow numpy opencv-python lz4."""
import base64
import glob
import os
import sys

import cv2
import lz4.block
import numpy as np
from PIL import Image

import livery_kit as kit

PIECE = 170000  # letters; Studio does not take a script of more than 200,000
OUT = "src/shared/LiveryArt"


def pack(name, sheet, car):
    art = np.array(Image.open(sheet).convert("RGB"))
    assert art.shape == (1024, 1024, 3), "a sheet is 1024 x 1024"
    # What no paint is near is left plain, which makes it smaller.
    os.makedirs("/tmp/livery_kit/templates", exist_ok=True)
    os.makedirs("/tmp/livery_kit/studio", exist_ok=True)
    kit.template(car, "/tmp/livery_kit", kit.raster())
    guide = np.array(Image.open(f"/tmp/livery_kit/studio/{car}_guide.png").resize((1024, 1024), Image.BOX))
    paint = (guide[..., 3] < 200).astype(np.uint8)
    near = cv2.dilate(paint, np.ones((25, 25), np.uint8)) > 0
    light = art[(paint > 0) & (art.min(-1) > 200)]
    plain = np.median(light if len(light) > 20000 else art[paint > 0], axis=0)
    art[~near] = plain
    few = Image.fromarray(art).quantize(256, method=Image.MEDIANCUT, kmeans=3, dither=Image.NONE)
    palette = bytes(few.getpalette()[:768]).ljust(768, b"\0")
    data = lz4.block.compress(np.array(few, np.uint8).tobytes(), mode="high_compression", compression=12, store_size=False)
    text = base64.b64encode(palette + data).decode()
    pieces = [text[i:i + PIECE] for i in range(0, len(text), PIECE)]
    os.makedirs(OUT, exist_ok=True)
    for old in glob.glob(f"{OUT}/{name}*.luau"):
        if os.path.basename(old)[len(name):-5].strip("0123456789") == "":
            os.remove(old)
    for i, piece in enumerate(pieces, 1):
        with open(f"{OUT}/{name}{i}.luau", "w") as f:
            f.write(f'-- Written by tools/livery_pack.py\nreturn "{piece}"\n')
    with open(f"{OUT}/{name}.luau", "w") as f:
        f.write(f"-- Written by tools/livery_pack.py. A livery in full colour, in pieces.\nreturn {{ pieces = {len(pieces)}, letters = {len(text)} }}\n")
    print(name, len(text) // 1024, "KB in", len(pieces), "pieces")


if __name__ == "__main__":
    pack(*sys.argv[1:4])
