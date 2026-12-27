"""Cleans a livery that was painted over a flat template: takes out the template's lines, labels, glass and tires.
python3 tools/livery_clean.py <car> <picture> <sheet.png> [x0,y0,x1,y1 ...]
Boxes are on the 2048 template: the dark marks inside them, such as logos, are painted out as well. A box with "words:" in
front has lettering that a line runs through: there the line gets the plain colour behind it, so that no ink is smeared."""
import os
import sys

import cv2
import numpy as np
from PIL import Image

import livery_kit as kit

SIZE = 2048


def grow(mask, by):
    return cv2.dilate(mask.astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (by * 2 + 1, by * 2 + 1))) > 0


def clean(car, picture, boxes, words=()):
    art = np.array(Image.open(picture).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS))
    folder = "/tmp/livery_kit"
    for name in ("templates", "studio"):
        os.makedirs(f"{folder}/{name}", exist_ok=True)
    kit.template(car, folder, kit.raster())
    guide = np.array(Image.open(f"{folder}/studio/{car}_guide.png").convert("RGBA")).astype(int)
    dark = guide[..., :3].max(-1) < 90
    solid = dark & (guide[..., 3] > 150)
    # Lines are thin, glass and tires are not.
    bare = cv2.morphologyEx(solid.astype(np.uint8), cv2.MORPH_OPEN, np.ones((9, 9), np.uint8)) > 0
    line = solid & ~bare
    bare = grow(bare, 7)
    small = grow(line, 4)
    for x0, y0, x1, y1 in boxes:
        part = art[y0:y1, x0:x1].astype(int)
        small[y0:y1, x0:x1] |= grow(part.max(-1) < 175, 5)
    for x0, y0, x1, y1 in words:
        part, gap = art[y0:y1, x0:x1], grow(line, 3)[y0:y1, x0:x1]
        part[gap] = np.median(part[part.min(-1) > 190], axis=0)
        small[y0:y1, x0:x1] = False
    # Far from any paint: the colour of the nearest paint, so that nothing dark creeps in at the edges.
    _, near = cv2.distanceTransformWithLabels((bare | small).astype(np.uint8), cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
    colors = np.zeros((near.max() + 1, 3), np.uint8)
    good = ~(bare | small)
    colors[near[good]] = art[good]
    out = np.where(bare[..., None], colors[near], art).astype(np.uint8)
    return cv2.inpaint(out, (small & ~bare).astype(np.uint8), 5, cv2.INPAINT_TELEA)


if __name__ == "__main__":
    read = lambda box: [int(v) for v in box.split(",")]
    boxes = [read(box) for box in sys.argv[4:] if not box.startswith("words:")]
    words = [read(box[6:]) for box in sys.argv[4:] if box.startswith("words:")]
    sheet = clean(sys.argv[1], sys.argv[2], boxes, words)
    Image.fromarray(sheet).resize((1024, 1024), Image.BOX).save(sys.argv[3])
