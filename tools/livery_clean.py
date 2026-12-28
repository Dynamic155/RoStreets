"""Cleans a livery that was painted over a flat template: takes out the template's lines, labels, glass and tires.
A picture that came out squeezed or shifted is put back on the template first.
python3 tools/livery_clean.py <car> <picture> <sheet.png> [x0,y0,x1,y1 ...]
Boxes are on the 2048 template: the dark marks inside them, such as logos, are painted out as well. A box with "words:" in
front has lettering that a line runs through: there the line gets the plain colour behind it, so that no ink is smeared.
"trims" is for a picture that lies on the template as it is and has a bright edge along the template's lines, as dark art
often does: the edge goes as well. "stripes" is for one where the striped parts were left unpainted: they get the paint next to them,
and so do mirrors left bare. A box with "grey:" in front has parts that were taken for glass: they get it as well. A box with "keep:" in front is left as it was drawn."""
import os
import sys

import cv2
import numpy as np
from PIL import Image

import livery_kit as kit

SIZE = 2048


def grow(mask, by):
    return cv2.dilate(mask.astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (by * 2 + 1, by * 2 + 1))) > 0


def blobs(solid):
    """The five drawings on a sheet, as boxes: left, right, top, front, back."""
    solid = cv2.morphologyEx(solid.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
    solid = cv2.morphologyEx(solid, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    _, _, stats, _ = cv2.connectedComponentsWithStats(solid)
    five = [tuple(int(v) for v in s[:4]) for s in sorted(stats[1:], key=lambda s: -s[2] * s[3])[:5]]
    five.sort(key=lambda b: b[1] + b[3] / 2)
    return five[:3] + sorted(five[3:])


def fit(art, guide):
    """Puts every drawing back at its place and size, for a picture that was squeezed or moved about on the way."""
    want = blobs(~((guide[..., :3] == (24, 25, 28)).all(-1) & (guide[..., 3] == 255)))
    light = art.astype(int)
    label = (light[..., 0] > 150) & (light[..., 1] > 120) & (light[..., 2] < 90)
    have = blobs((light.max(-1) > 34) & ~grow(label, 3))
    # Left, right and top are as long as each other, front and back as well. Anything else is a wrong guess.
    pairs = list(zip(have, want))
    changes = [(a / w, b / h) for (_, _, w, h), (_, _, a, b) in pairs]
    if len(pairs) != 5 or max(max(c) for c in changes) > 1.5 or min(min(c) for c in changes) < 0.65:
        print("The five sides were not found, so the picture is used as it is.")
        return art
    if all(abs(k - 1) < 0.02 for c in changes for k in c) and all(abs(h[i] - w[i]) < 9 for h, w in pairs for i in (0, 1)):
        return art  # it fits as it is
    out = np.zeros_like(art)
    for name, (x, y, w, h), (u, v, a, b) in zip(("left", "right", "top", "front", "back"), have, want):
        print(f"{name}: moved {u - x:+d} {v - y:+d}, {a / w * 100:.0f}% as long, {b / h * 100:.0f}% as tall")
        out[v:v + b, u:u + a] = cv2.resize(art[y:y + h, x:x + w], (a, b), interpolation=cv2.INTER_AREA if a < w else cv2.INTER_CUBIC)
    return out


def clean(car, picture, boxes, words=(), trims=False, keeps=(), stripes=False, greys=()):
    art = np.array(Image.open(picture).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS))
    folder = "/tmp/livery_kit"
    for name in ("templates", "studio"):
        os.makedirs(f"{folder}/{name}", exist_ok=True)
    kit.template(car, folder, kit.raster())
    guide = np.array(Image.open(f"{folder}/studio/{car}_guide.png").convert("RGBA")).astype(int)
    if not trims:
        art = fit(art, guide)
    dark = guide[..., :3].max(-1) < 90
    solid = dark & (guide[..., 3] > 150)
    # Lines are thin, glass and tires are not.
    bare = cv2.morphologyEx(solid.astype(np.uint8), cv2.MORPH_OPEN, np.ones((9, 9), np.uint8)) > 0
    line = solid & ~bare
    bare = grow(bare, 9 if trims else 7)
    if stripes:
        # Bluish in the guide and still light blue in the picture. The gaps between the stripes go with them.
        blue = (guide[..., 2] - guide[..., 0] > 12) & (guide[..., 3] > 20) & ~dark
        art_ = cv2.GaussianBlur(art, (0, 0), 6).astype(int)
        bare |= grow(blue & (art_.min(-1) > 110) & (art_[..., 2] - art_[..., 0] > 12), 8)
        left = art.astype(int)
        scrap = blue & (left[..., 0] > 125) & (left[..., 2] - left[..., 0] > 9) & (left[..., 2] - left[..., 0] < 80) & (left[..., 1] > left[..., 0])
        bare |= grow(cv2.morphologyEx(scrap.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)) > 0, 7)
        # Small pieces that were left in the colour of the bare car, such as the mirrors.
        pale = ((art.min(-1) > 150) & (np.ptp(art.astype(int), axis=-1) < 20)).astype(np.uint8)
        _, label, stats, _ = cv2.connectedComponentsWithStats((~solid & (guide[..., 3] < 20)).astype(np.uint8))
        full = np.bincount(label.ravel(), weights=pale.ravel()) / np.maximum(stats[:, cv2.CC_STAT_AREA], 1)
        bare |= grow(((full > 0.6) & (stats[:, cv2.CC_STAT_AREA] < 12000))[label] & (label > 0), 8)
    for x0, y0, x1, y1 in greys:
        part = art[y0:y1, x0:x1].astype(int)
        bare[y0:y1, x0:x1] |= grow((np.ptp(part, axis=-1) < 14) & (part.max(-1) > 60) & (part.max(-1) < 215), 5)
    small = grow(line, 6 if trims else 4)
    for x0, y0, x1, y1 in boxes:
        part = art[y0:y1, x0:x1].astype(int)
        small[y0:y1, x0:x1] |= grow(part.max(-1) < 175, 5)
    for x0, y0, x1, y1 in words:
        part, gap = art[y0:y1, x0:x1], grow(line, 3)[y0:y1, x0:x1]
        part[gap] = np.median(part[part.min(-1) > 190], axis=0)
        small[y0:y1, x0:x1] = False
    for x0, y0, x1, y1 in keeps:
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
    boxes = [read(box) for box in sys.argv[4:] if box[0].isdigit()]
    words = [read(box[6:]) for box in sys.argv[4:] if box.startswith("words:")]
    sheet = clean(sys.argv[1], sys.argv[2], boxes, words, "trims" in sys.argv[4:], [read(box[5:]) for box in sys.argv[4:] if box.startswith("keep:")], "stripes" in sys.argv[4:], [read(box[5:]) for box in sys.argv[4:] if box.startswith("grey:")])
    Image.fromarray(sheet).resize((1024, 1024), Image.BOX).save(sys.argv[3])
