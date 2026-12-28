"""Puts finished liveries into the game itself, so that nothing has to be uploaded.
python3 tools/livery_pack.py <Name> <sheet.png> <car>
Writes src/art/<Name>.luau and its pieces. The shop's line for it is in Shared/Garage/Catalog (wraps and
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
import livery_open

PIECE = 170000  # letters; Studio does not take a script of more than 200,000
OUT = "src/art"  # ServerStorage in the game, see src/server/Art.luau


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
    # The black behind the drawing lets the paint through. 256 colours in all, each with an opacity of its own: one that
    # is nothing at all, some for soft edges, and the rest for what is solid.
    share, color = livery_open.opacity(name, art)
    share[~near] = 1
    clear, solid = share < 0.03, share > 0.97
    soft = ~clear & ~solid
    edges = 48 if soft.any() else 0
    many = 255 - edges
    index, palette = np.zeros(share.shape, np.uint8), np.zeros((256, 4), np.uint8)
    few = Image.fromarray(color[solid][None]).quantize(many, method=Image.MEDIANCUT, kmeans=3, dither=Image.NONE)
    index[solid] = np.array(few, np.uint8)[0] + 1
    found = np.array(few.getpalette(), np.uint8).reshape(-1, 3)[:many]
    palette[1:1 + len(found), :3], palette[1:1 + many, 3] = found, 255
    if edges:
        # What counts is how they look, so a faint one may be further off in colour.
        put = np.concatenate([color[soft] * share[soft][:, None], share[soft][:, None] * 255], 1).astype(np.float32)
        _, which, middle = cv2.kmeans(put, edges, None, (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 30, 0.5), 1, cv2.KMEANS_PP_CENTERS)
        index[soft] = which[:, 0] + 1 + many
        palette[1 + many:, 3] = np.clip(middle[:, 3], 1, 255)
        palette[1 + many:, :3] = np.clip(middle[:, :3] / np.maximum(middle[:, 3:], 1) * 255, 0, 255)
    print(f"{name}: {(clear & (paint > 0)).sum() / (paint > 0).sum():.0%} of the car takes the colour underneath")
    data = lz4.block.compress(index.tobytes(), mode="high_compression", compression=12, store_size=False)
    text = base64.b64encode(palette.tobytes() + data).decode()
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
