"""Draws the 16 badge pictures into art/badges. Needs cairosvg. Run from the repo root: python3 tools/badges.py"""
import math
import os
import cairosvg

INK, PAPER, TAPE, RED, BLUE, CHALK, GREEN = "#181715", "#ece5d3", "#e0b95a", "#cc2b22", "#2f6fc4", "#f4f1ea", "#2f8f6b"


def tail(x, y, s, color):
    """A car from behind. x, y: the middle of it. s: how wide."""
    return f'''<g transform="translate({x} {y}) scale({s / 200})">
<rect x="-88" y="40" width="34" height="42" rx="9" fill="{INK}"/><rect x="54" y="40" width="34" height="42" rx="9" fill="{INK}"/>
<path d="M-66 -14 L-46 -66 Q-42 -74 -32 -74 L32 -74 Q42 -74 46 -66 L66 -14Z" fill="{color}"/>
<path d="M-52 -16 L-37 -58 L37 -58 L52 -16Z" fill="{INK}"/>
<path d="M-100 8 Q-100 -16 -76 -18 L76 -18 Q100 -16 100 8 L100 48 Q100 60 88 60 L-88 60 Q-100 60 -100 48Z" fill="{color}"/>
<rect x="-88" y="2" width="44" height="17" rx="5" fill="{RED if color != RED else TAPE}"/><rect x="44" y="2" width="44" height="17" rx="5" fill="{RED if color != RED else TAPE}"/>
<rect x="-27" y="20" width="54" height="22" rx="3" fill="{PAPER}" stroke="{INK}" stroke-width="4"/></g>'''


def top(x, y, s, color, turn=0):
    """A car from above, nose up."""
    return f'''<g transform="translate({x} {y}) rotate({turn}) scale({s / 200})">
<rect x="-52" y="-72" width="104" height="30" rx="8" fill="{INK}"/><rect x="-52" y="42" width="104" height="30" rx="8" fill="{INK}"/>
<path d="M-44 -78 Q-40 -100 0 -100 Q40 -100 44 -78 L46 82 Q46 100 28 100 L-28 100 Q-46 100 -46 82Z" fill="{color}"/>
<path d="M-34 -34 Q0 -48 34 -34 L28 -8 L-28 -8Z" fill="{INK}"/><path d="M-28 52 L28 52 L34 72 L-34 72Z" fill="{INK}"/></g>'''


def words(text, x, y, size, color, turn=0, weight=900):
    return f'<text x="{x}" y="{y}" font-family="Titillium Web, DejaVu Sans" font-weight="{weight}" font-size="{size}" text-anchor="middle" fill="{color}" transform="rotate({turn} {x} {y})">{text}</text>'


def line(d, color, wide, more=""):
    return f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{wide}" stroke-linecap="round" stroke-linejoin="round" {more}/>'


def key(x, y, turn, color):
    return f'<g transform="translate({x} {y}) rotate({turn})"><circle r="44" fill="none" stroke="{color}" stroke-width="24"/><path d="M0 44 V170 M0 160 H36 M0 124 H28" stroke="{color}" stroke-width="24" fill="none" stroke-linecap="round"/></g>'


def crate(x, y, s, color=TAPE):
    return f'<g transform="translate({x} {y}) scale({s / 100})"><rect x="-50" y="-50" width="100" height="100" rx="6" fill="{color}" stroke="{INK}" stroke-width="7"/><path d="M-50 -22 H50 M-50 22 H50 M-40 18 L40 -18" stroke="{INK}" stroke-width="7"/></g>'


ROAD = f'<path d="M206 130 L306 130 L420 470 L92 470Z" fill="#3a3936"/>' + line("M256 150 V180 M256 215 V255 M256 300 V350 M256 400 V460", PAPER, 10)
CUP = f'<path d="M166 130 H346 V210 Q346 306 256 312 Q166 306 166 210Z" fill="{TAPE}"/>' + line("M166 156 H118 Q112 238 184 250 M346 156 H394 Q400 238 328 250", TAPE, 20) + f'<rect x="238" y="306" width="36" height="52" fill="{TAPE}"/><rect x="182" y="352" width="148" height="34" rx="6" fill="{PAPER}"/>'
DROPS = "".join(f'<path d="M{x} {y} q-15 32 0 40 q15 -8 0 -40Z" fill="{CHALK}"/>' for x, y in [(120, 190), (180, 110), (250, 150), (320, 96), (392, 176), (100, 300), (412, 300)])
CROWN = f'<path d="M150 214 L132 104 L198 152 L256 78 L314 152 L380 104 L362 214Z" fill="{TAPE}" stroke="{INK}" stroke-width="10" stroke-linejoin="round"/>' + "".join(f'<circle cx="{x}" cy="{y}" r="15" fill="{CHALK}" stroke="{INK}" stroke-width="8"/>' for x, y in [(132, 100), (256, 74), (380, 100)]) + f'<circle cx="256" cy="182" r="13" fill="{RED}"/>'
RAYS = "".join(f'<path d="M256 300 L{256 + 420 * math.cos(math.radians(a - 5)):.0f} {300 + 420 * math.sin(math.radians(a - 5)):.0f} L{256 + 420 * math.cos(math.radians(a + 5)):.0f} {300 + 420 * math.sin(math.radians(a + 5)):.0f}Z" fill="#3f6fae"/>' for a in range(0, 360, 24))
PICTURES = {
    "first": (RED, ROAD + tail(256, 300, 190, CHALK)),
    "shave": (BLUE, top(186, 270, 290, CHALK, 4) + top(330, 240, 290, RED, 0) + line("M258 120 V160 M258 200 V240 M258 280 V320 M258 360 V400", TAPE, 10)),
    "sling": (TAPE, top(256, 150, 170, RED) + top(330, 330, 190, INK.replace("181715", "3c5a8c"), 28) + line("M190 400 Q170 300 200 240 M150 380 Q130 300 158 250", CHALK, 14)),
    "combo": (RED, words("x8", 256, 334, 230, CHALK, -6)),
    "fifty": (INK, words("50K", 256, 316, 178, TAPE, -6) + line("M130 366 L386 342", RED, 16)),
    "far": (GREEN, line("M150 420 C420 400 110 300 300 250 C420 215 250 170 330 110", "#3a3936", 64) + line("M150 420 C420 400 110 300 300 250 C420 215 250 170 330 110", PAPER, 7, 'stroke-dasharray="22 26"') + words("20", 156, 210, 110, CHALK)),
    "drift": (TAPE, line("M110 390 Q150 220 330 190 M170 420 Q210 270 372 262", INK, 26) + top(320, 214, 220, RED, 108)),
    "wrong": (RED, f'<rect x="112" y="216" width="288" height="80" rx="10" fill="{CHALK}"/>'),
    "rain": ("#4d6076", DROPS + tail(256, 330, 220, TAPE)),
    "carrier": (GREEN, crate(256, 262, 210) + line("M190 262 L240 312 L334 200", CHALK, 34)),
    "haulier": (BLUE, crate(196, 320, 124) + crate(326, 320, 124) + crate(261, 190, 124)),
    "winner": (INK, CUP + words("1", 256, 268, 130, INK)),
    "pair": (TAPE, key(196, 176, 18, INK) + key(316, 176, -18, RED)),
    "collector": (RED, f'<path d="M96 236 L256 116 L416 236 V400 H96Z" fill="{PAPER}"/><rect x="136" y="262" width="240" height="138" fill="{INK}"/>' + tail(256, 346, 170, TAPE)),
    "owner": ("#2b4f85", RAYS + tail(256, 326, 230, RED) + CROWN),
    "week": (BLUE, f'<rect x="126" y="136" width="260" height="250" rx="14" fill="{PAPER}"/><rect x="126" y="136" width="260" height="64" rx="14" fill="{RED}"/>' + line("M186 116 V156 M326 116 V156", INK, 18) + words("7", 256, 364, 180, INK)),
}

os.makedirs("art/badges", exist_ok=True)
for name, (back, inside) in PICTURES.items():
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><defs><clipPath id="c"><circle cx="256" cy="256" r="222"/></clipPath></defs>
<rect width="512" height="512" fill="{INK}"/><circle cx="256" cy="256" r="246" fill="{PAPER}"/><circle cx="256" cy="256" r="228" fill="{back}"/>
<circle cx="256" cy="256" r="228" fill="none" stroke="{INK}" stroke-width="10"/><g clip-path="url(#c)">{inside}</g></svg>'''
    cairosvg.svg2png(bytestring=svg.encode(), write_to=f"art/badges/{name}.png", output_width=512, output_height=512)
