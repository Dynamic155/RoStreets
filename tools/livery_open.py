"""Finds the black that is only background in a finished livery and makes it see-through, so that its colour can be chosen
in the game. Black that belongs to the drawing stays: outlines, lettering, and whatever is inside a box of KEEP.
python3 tools/livery_open.py <Name> <sheet.png> <preview.png> [r,g,b]   shows it with another colour underneath"""
import cv2
import numpy as np

SMALL = 260  # pixels; black islands smaller than this are part of the drawing
CLEAR, SOLID = 10, 62  # how much brighter than the black a pixel may be to vanish altogether, and to stay as it is
SOFT = 9  # pixels over which the edge of a box of KEEP fades

# dark: the brightest channel below which it is black. thick: half of how wide a black field is at least. reach: how far
# from there, along black, its corners may be; 0 for all the way.
HOW = {
    "Sakura": dict(dark=66, thick=3, reach=9), "Neko": dict(dark=60, thick=3, reach=9), "Hazard": dict(dark=48, thick=3, reach=10),
    "Slash": dict(dark=48, thick=2, reach=0), "Royal": dict(dark=46, thick=2, reach=0), "Samurai": dict(dark=46, thick=3, reach=12),
    "Dragon": dict(dark=40, thick=3, reach=8), "Butterfly": dict(dark=44, thick=3, reach=9),
    # small: as SMALL, for this one alone. Every block between the streets counts as background here.
    "TaxiPanelled": dict(dark=44, thick=1, reach=9, small=4),
}
# For all others.
USUAL = dict(dark=44, thick=3, reach=9)
# On the 1024 sheet: x0, y0, x1, y1. Faces, hair, clothes, lettering, cats and paws.
KEEP = {
    "Sakura": [(225, 0, 650, 246), (150, 236, 470, 446), (300, 88, 405, 158), (448, 308, 560, 378), (695, 582, 768, 652)],
    "Neko": [(318, 0, 596, 246), (232, 200, 488, 446), (720, 112, 784, 180), (30, 328, 98, 388), (458, 586, 536, 676), (728, 645, 784, 710), (160, 582, 220, 642)],
    "Hazard": [(280, 24, 566, 246), (268, 236, 566, 446)],
    "Samurai": [(360, 312, 452, 446), (540, 86, 664, 246), (136, 566, 236, 694), (432, 132, 526, 190), (296, 322, 362, 392), (236, 328, 280, 372)],
}
# The same for figures with dark hair or clothes, but only what is inside their outline stays.
FIGURES = {
    "RoadsterStripes": [(300, 40, 475, 210), (365, 235, 545, 425)],
    "TaxiStripes": [(250, 70, 545, 234), (246, 290, 553, 469)],
    "CruiserHockey": [(430, 60, 770, 226), (300, 290, 650, 455)],
    "RallyBlades": [(225, 85, 440, 235), (225, 290, 440, 450)],
    "SedanBlades": [(250, 60, 560, 224), (300, 290, 590, 447)],
    "TruckDesert": [(280, 110, 450, 246), (405, 350, 580, 462)],
    "CoupeAnime": [(230, 60, 520, 232), (250, 240, 560, 432)],
    "HatchAnime": [(170, 60, 420, 236), (300, 290, 480, 440)],
    "OffroadAnime": [(210, 110, 520, 250), (180, 380, 450, 500)],
    "TaxiAnime": [(250, 60, 470, 236), (290, 290, 530, 474)],
    "WagonAnime": [(210, 80, 420, 240), (330, 290, 560, 460)],
    "MuscleHockey": [(300, 40, 620, 246), (235, 250, 555, 446)],
}


def ellipse(r):
    return cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (r * 2 + 1, r * 2 + 1))


def opacity(name, art):
    """How much of each pixel is paint of the livery, 0 to 1, and its colour once the black is taken out of it."""
    how = HOW.get(name, USUAL)
    light = art.max(-1).astype(np.uint8)
    black = (light < how["dark"]).astype(np.uint8)
    field = cv2.morphologyEx(black, cv2.MORPH_OPEN, ellipse(how["thick"]))
    n, label, stats, _ = cv2.connectedComponentsWithStats(field)
    small = np.array([i > 0 and s[cv2.CC_STAT_AREA] < how.get("small", SMALL) for i, s in enumerate(stats)])
    field[small[label]] = 0
    ink = np.median(art[field > 0], axis=0)
    # Back out to the edges of the black.
    if how["reach"]:
        for _ in range(how["reach"]):
            field = cv2.dilate(field, ellipse(1)) & black
    else:
        n, label = cv2.connectedComponents(black)
        hit = np.zeros(n, bool)
        hit[np.unique(label[field > 0])] = True
        hit[0] = False
        field = hit[label].astype(np.uint8)
    # And over the soft rim around it.
    open_ = (cv2.dilate(field, ellipse(2)) > 0).astype(np.float32)
    keep = np.zeros_like(open_)
    for x0, y0, x1, y1 in KEEP.get(name, ()):
        keep[y0:y1, x0:x1] = 1
    for x0, y0, x1, y1 in FIGURES.get(name, ()):
        # Dark hair is still a little lighter than the black behind it, and has lighter strands.
        lit = (light[y0:y1, x0:x1] > ink.max() + 9).astype(np.uint8)
        lit = cv2.morphologyEx(cv2.copyMakeBorder(lit, 12, 12, 12, 12, cv2.BORDER_REPLICATE), cv2.MORPH_CLOSE, ellipse(6))[12:-12, 12:-12]
        edges, _ = cv2.findContours(lit, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
        cv2.drawContours(lit, edges, -1, 1, cv2.FILLED)
        lit = cv2.morphologyEx(lit, cv2.MORPH_OPEN, ellipse(4))
        keep[y0:y1, x0:x1] = np.maximum(keep[y0:y1, x0:x1], lit)
    open_ *= 1 - np.clip(cv2.GaussianBlur(keep, (0, 0), 1.2 if name in FIGURES else SOFT / 2) * 2, 0, 1) if keep.any() else 1
    share = np.clip((light.astype(np.float32) - ink.max() - CLEAR) / (SOLID - CLEAR), 0, 1)
    share = 1 - open_ * (1 - share)
    color = (art - ink * (1 - share[..., None])) / np.maximum(share, 0.08)[..., None]
    return share, np.where(open_[..., None] > 0, np.clip(color, 0, 255), art).astype(np.uint8)


if __name__ == "__main__":
    import sys
    from PIL import Image
    name, sheet, out = sys.argv[1:4]
    art = np.array(Image.open(sheet).convert("RGB"))
    share, color = opacity(name, art)
    base = np.array([40, 220, 90] if len(sys.argv) < 5 else [int(v) for v in sys.argv[4].split(",")])
    Image.fromarray((color * share[..., None] + base * (1 - share[..., None])).astype(np.uint8)).save(out)
