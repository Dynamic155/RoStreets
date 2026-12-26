"""Words as outlines, in two free typefaces (see tools/fonts). Needs: pip install fonttools brotli shapely"""
import glob
import os

from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib import TTFont
from shapely.affinity import scale, translate
from shapely.geometry import Polygon, box
from shapely.ops import unary_union

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fonts")
opened = {}


def fonts(face):
    if face not in opened:
        opened[face] = [TTFont(p) for p in sorted(glob.glob(f"{HERE}/{face}-*.woff2"), key=lambda p: "latin" not in p)]
    return opened[face]


def glyph(face, letter):
    for font in fonts(face):
        name = font.getBestCmap().get(ord(letter))
        if name:
            break
    else:
        raise ValueError(f"no {letter} in {face}")
    unit = font["head"].unitsPerEm
    pen = DecomposingRecordingPen(font.getGlyphSet())
    font.getGlyphSet()[name].draw(pen)
    rings, ring = [], []

    def quad(a, b, c):
        return [tuple((1 - t) ** 2 * a[i] + 2 * t * (1 - t) * b[i] + t * t * c[i] for i in (0, 1)) for t in (0.25, 0.5, 0.75, 1)]

    def cubic(a, b, c, d):
        return [tuple((1 - t) ** 3 * a[i] + 3 * t * (1 - t) ** 2 * b[i] + 3 * t * t * (1 - t) * c[i] + t ** 3 * d[i] for i in (0, 1)) for t in (0.2, 0.4, 0.6, 0.8, 1)]

    for what, args in pen.value:
        if what == "moveTo":
            ring = [args[0]]
        elif what == "lineTo":
            ring.append(args[0])
        elif what == "qCurveTo":
            offs, end = list(args[:-1]), args[-1]
            for i, off in enumerate(offs):
                stop = end if i == len(offs) - 1 else ((off[0] + offs[i + 1][0]) / 2, (off[1] + offs[i + 1][1]) / 2)
                ring += quad(ring[-1], off, stop)
        elif what == "curveTo":
            ring += cubic(ring[-1], *args)
        elif what in ("closePath", "endPath") and len(ring) > 2:
            rings.append(Polygon(ring).buffer(0))
    out = Polygon()
    for r in sorted(rings, key=lambda r: -r.area):
        out = out.symmetric_difference(r) if out.contains(r.representative_point()) else out.union(r)
    return scale(out, 1 / unit, 1 / unit, origin=(0, 0)), font["hmtx"][name][0] / unit


def whole(shape):
    """The same area in pieces without holes, for whoever only looks at outlines."""
    done = []
    todo = list(getattr(shape, "geoms", [shape]))
    while todo:
        p = todo.pop()
        if p.is_empty or p.geom_type != "Polygon":
            continue
        if not p.interiors:
            done.append(p)
            continue
        x = Polygon(p.interiors[0]).centroid.x
        x0, y0, x1, y1 = p.bounds
        for half in (box(x0 - 1, y0 - 1, x, y1 + 1), box(x, y0 - 1, x1 + 1, y1 + 1)):
            todo += list(getattr(p.intersection(half), "geoms", [p.intersection(half)]))
    return done


def words(text, height, face="dela", wide=1.0, space=0.02, lean=0.0):
    """One piece of outline per letter, around 0, 0. height: of the letters themselves. wide: stretches them."""
    letters, x = [], 0
    for letter in text:
        if letter == " ":
            x += 0.32
            continue
        shape, step = glyph(face, letter)
        letters.append(translate(shape, x, 0))
        x += step + space
    x0, y0, x1, y1 = unary_union(letters).bounds
    k = height / (y1 - y0)
    out = []
    for shape in letters:
        shape = scale(translate(shape, -(x0 + x1) / 2, -(y0 + y1) / 2), k * wide, k, origin=(0, 0))
        if lean:
            from shapely.affinity import affine_transform
            shape = affine_transform(shape, [1, lean, 0, 1, 0, 0])
        out.append(shape)
    return out
