"""What was added later: the opening film, places, things one drives into, and small mechanical noises. Used by
tools/sounds.py, which passes itself in as s, for the tools it has."""
import numpy as np


def shutter(s, seconds=2.4):
    """A roller door on the move: a chain motor, and slats that fall into their rails one after another."""
    n = s.count(seconds)
    motor = sum(s.wave(n, round(f * seconds), p) * g for f, g, p in ((98, 0.5, 0), (196, 0.35, 0.2), (294, 0.22, 0.5), (588, 0.10, 0.1)))
    motor = np.tanh(motor * 2) * (1 + 0.15 * s.wave(n, round(12 * seconds)))
    y = motor * 0.35 + s.noise(n, s.slope(150, 1800, -0.6)) * 0.22
    slats = 26
    for i in range(slats):
        at = (i + s.rng.uniform(-0.12, 0.12)) / slats * n
        s.add(y, s.burst(0.10, s.band(500, 5200), 0.010), at, s.rng.uniform(0.5, 1.0))
        s.add(y, s.struck(s.rng.uniform(320, 760), 0.22, 0.75), at, s.rng.uniform(0.18, 0.42))
        s.add(y, s.burst(0.05, s.band(1500, 7000), 0.004), at + s.count(0.035), 0.35)
    return y


def door_end(s):
    return np.tanh(s.put(1.3, (0, 1.1, s.thump(95, 38, 1.0, 0.13)), (0, 0.7, s.burst(0.4, s.slope(150, 3000, -0.5), 0.03)), (0.005, 0.32, s.struck(236, 1.2, 0.75)), (0.02, 0.18, s.struck(431, 1.0, 0.8)),
                   *[(0.03 + 0.035 * i, 0.32 * 0.7 ** i, s.burst(0.08, s.band(700, 5000), 0.008)) for i in range(7)]) * 1.3)


def servo(s):
    """Lamps that flip up: two small motors and the stop."""
    t = s.times(0.5)
    f = 260 + 170 * np.minimum(t / 0.05, 1)
    turn = 2 * np.pi * np.cumsum(f) / s.SR
    motor = (np.sin(turn) + 0.6 * np.sin(2 * turn + 1) + 0.35 * np.sin(5 * turn)) * (t < 0.36) * np.minimum(t / 0.02, 1)
    return s.put(0.55, (0, 0.24, motor), (0, 0.10, s.noise(len(t), s.band(1200, 5000)) * (t < 0.36)), (0.36, 0.7, s.click(900)), (0.36, 0.5, s.thump(170, 90, 0.15, 0.025)))


def dash(s):
    """The key goes round: a click, the fuel pump, and one soft chime."""
    t = s.times(0.62)
    pump = (np.sin(2 * np.pi * 176 * t) + 0.5 * np.sin(2 * np.pi * 352 * t)) * np.minimum(t / 0.05, 1) * np.minimum((0.62 - t) / 0.06, 1)
    chime = s.struck(1174, 0.6, 0.35, ((1, 1), (2, 0.3), (3, 0.08)))
    return s.put(0.8, (0, 0.8, s.click(1500)), (0.03, 0.4, s.thump(200, 120, 0.1, 0.015)), (0.05, 0.10, pump), (0.10, 0.16, chime))


def relay(s):
    return s.put(0.09, (0, 0.8, s.burst(0.05, s.band(1100, 4200), 0.0025)), (0, 0.4, s.thump(420, 300, 0.05, 0.008)))


def ratchet_brake(s):
    return s.put(0.42, *[(0.030 * i + 0.002 * s.rng.random(), 0.45 + 0.06 * i, s.burst(0.03, s.band(900, 4200), 0.003)) for i in range(7)], (0.24, 0.8, s.thump(150, 80, 0.15, 0.03)))


def squeal(s, seconds=2.0):
    """Hot brakes: one high thin note with grit under it."""
    n = s.count(seconds)
    wander = np.cumsum(s.noise(n, s.band(1, 9)) * 0.006)
    wander -= np.linspace(wander[0], wander[-1], n)
    phase = 2 * np.pi * (np.round(2380 * seconds) * np.arange(n) / n + wander * 2380 / s.SR)
    return (np.sin(phase) + 0.3 * np.sin(2 * phase)) * np.clip(0.8 + 0.3 * s.noise(n, s.band(2, 20)), 0, 2) * 0.5 + s.noise(n, s.slope(700, 5000, -0.5)) * 0.6


def air_brake(s):
    t = s.times(0.9)
    return s.fade(s.noise(len(t), s.slope(900, 9000, -0.2)) * np.minimum(t / 0.008, 1) * (np.exp(-t / 0.05) + 0.35 * np.exp(-t / 0.22)) + s.put(0.9, (0.0, 0.8, s.thump(160, 90, 0.1, 0.02))), 0.001, 0.1)


def tunnel(s, seconds=5.0):
    """Everything at once, sent back by concrete."""
    n = s.count(seconds)
    low = s.resonate(s.noise(n, s.slope(35, 900, -0.7)), [(58, 3, 1), (121, 4, 0.9), (187, 5, 0.6), (330, 4, 0.3)], 0.25)
    return low / np.sqrt(np.mean(low * low)) * (1 + 0.16 * s.noise(n, s.band(0.3, 3))) + s.noise(n, s.slope(600, 3500, -0.9)) * 0.10


def sea(s, seconds=16.0):
    n = s.count(seconds)
    y = s.noise(n, s.slope(50, 700, -0.8)) * 0.30
    for i in range(3):
        m = s.count(6.5)
        k = np.arange(m) / m
        swell = np.where(k < 0.42, (k / 0.42) ** 2.4, np.maximum(0, (1 - k) / 0.58) ** 1.7)
        s.add(y, s.noise(m, s.slope(180, 5200, -0.45)) * swell, (i + 0.1 * s.rng.random()) / 3 * n, s.rng.uniform(0.75, 1.05))
    for _ in range(3):  # gulls
        at = s.rng.integers(n)
        for i in range(int(s.rng.integers(2, 5))):
            s.add(y, s.far(s.chirp(1500, 1050, 0.30, 60), 2600), at + i * s.count(0.38), 0.16)
    return y


def works(s, seconds=14.0):
    """Behind a factory wall: fans, a compressor, and somebody who drops things."""
    n = s.count(seconds)
    y = s.noise(n, s.slope(40, 600, -0.8)) * 0.5
    for f, g in ((50, 0.30), (100, 0.20), (147, 0.13), (295, 0.06)):
        y += s.wave(n, round(f * seconds)) * g
    for i in range(int(seconds * 2)):
        s.add(y, s.far(s.burst(0.22, s.slope(100, 1300, -0.5), 0.05)), i / 2 * s.SR, 0.55)
    for _ in range(5):
        s.add(y, s.far(s.struck(s.rng.uniform(260, 900), 1.3, 0.6), 1500), s.rng.integers(n), s.rng.uniform(0.15, 0.4))
    return y


def heights(s, seconds=12.0):
    n = s.count(seconds)
    gust = np.clip(1 + 0.6 * s.noise(n, s.band(0.08, 0.6)), 0.1, 3)
    sing = s.resonate(s.noise(n, s.band(150, 1500)), [(410, 14, 1), (560, 16, 0.6)]) * np.clip(s.noise(n, s.band(0.1, 0.6)), 0, 3)
    return s.noise(n, s.slope(70, 1500, -0.8)) * gust + sing * 0.25


def flyby(s):
    """Something big goes by very close: air that hits, and its engine falling in pitch."""
    t = s.times(1.9)
    near = np.exp(-np.abs((t - 0.62) / np.where(t < 0.62, 0.17, 0.40)) ** 1.5)
    f = 74 * (0.84 + 0.36 / (1 + np.exp((t - 0.62) * 16)))
    hum = sum(np.sin(2 * np.pi * np.cumsum(f * k) / s.SR) / k ** 0.7 for k in (1, 2, 3, 4, 5, 6, 8))
    return np.tanh(s.fade((s.noise(len(t), s.slope(60, 2600, -0.7)) + 0.35 * hum) * near + s.put(1.9, (0.55, 0.7, s.thump(70, 34, 0.8, 0.16))), 0.02, 0.2) * 1.2)


def swell(s):
    """The city opens up: air that rises, and lets go into the open."""
    t = s.times(4.2)
    n = len(t)
    up = np.where(t < 0.55, (t / 0.55) ** 2.6, np.exp(-(t - 0.55) / 1.15))
    air = s.noise(n, s.slope(120, 6500, -0.55)) * up
    low = sum(np.sin(2 * np.pi * f * t + p) * g for f, g, p in ((49, 1.0, 0), (73.5, 0.6, 1), (98, 0.5, 2), (147, 0.28, 0.4), (196, 0.18, 1.2), (294, 0.08, 0.2)))
    return s.fade(air * 0.5 + low * 0.30 * np.where(t < 0.55, (t / 0.55) ** 3, np.exp(-(t - 0.55) / 1.4)), 0.02, 0.6)


def word(s):
    """A heavy thing lands, and the room answers."""
    return np.tanh(s.put(1.2, (0, 1.2, s.thump(140, 40, 1.0, 0.16)), (0, 0.7, s.burst(0.3, s.slope(140, 4200, -0.4), 0.018)), (0.004, 0.22, s.struck(196, 1.1, 0.6)), (0.05, 0.22, s.burst(1.0, s.slope(200, 1800, -0.7), 0.22, 0.03))) * 1.3)


def settle(s):
    """And it all stands: a deep hit with a bright ring over it that takes its time."""
    ring = ((1, 1), (1.5, 0.7), (2.0, 0.5), (3.0, 0.3), (4.0, 0.16), (6.0, 0.07))
    tone = sum(g * np.exp(-s.times(3.4) * (1.1 + 0.35 * i)) * np.sin(2 * np.pi * 196 * k * s.times(3.4) + i) for i, (k, g) in enumerate(ring))
    return np.tanh(s.fade(s.put(3.4, (0, 1.2, s.thump(110, 36, 2.0, 0.30)), (0, 0.35, s.burst(0.4, s.slope(200, 6000, -0.4), 0.03)), (0, 0.22, tone), (0.02, 0.16, s.burst(3.0, s.slope(900, 9000, -0.4), 0.8, 0.10))), 0.001, 0.6) * 1.2)


def sling(s):
    """Out of the slipstream: the air slams in from the side and throws you on."""
    t = s.times(1.3)
    n = len(t)
    f = 190 + 640 * np.minimum(t / 0.55, 1) ** 1.6
    rise = np.sin(2 * np.pi * np.cumsum(f) / s.SR) * np.sin(np.pi * np.minimum(t / 0.75, 1)) ** 1.5
    body = s.noise(n, s.slope(140, 6500, -0.45)) * np.where(t < 0.16, (t / 0.16) ** 1.5, np.exp(-(t - 0.16) / 0.30))
    return np.tanh(s.fade(body * 0.8 + rise * 0.16 + s.put(1.3, (0.10, 0.9, s.thump(105, 42, 0.8, 0.12))), 0.004, 0.2) * 1.2)


def charge(s, seconds=2.4):
    """Air held back, humming to be let go. The game raises it as the slipstream fills."""
    n = s.count(seconds)
    tone = sum(s.wave(n, round(f * seconds), p) * g for f, g, p in ((220, 1, 0), (330, 0.6, 0.3), (440, 0.4, 0.6), (663, 0.2, 0.1)))
    return tone * (0.75 + 0.25 * s.wave(n, round(8 * seconds))) * 0.45 + s.noise(n, s.slope(700, 6000, -0.3)) * 0.4


def ready(s):
    y = [(0, 0.6, 1318), (0.07, 0.7, 1760)]
    return s.put(0.55, *[(a, g, s.struck(f, 0.42, 0.4, ((1, 1), (2, 0.3), (3, 0.12)))) for a, g, f in y])


def lose(s):
    t = s.times(0.6)
    f = 420 * np.exp(-t * 2.4) + 90
    return s.fade((np.sin(2 * np.pi * np.cumsum(f) / s.SR) + 0.4 * np.sin(4 * np.pi * np.cumsum(f) / s.SR)) * np.exp(-t / 0.18) * 0.6 + s.burst(0.6, s.slope(200, 2500, -0.5), 0.05) * 0.35, 0.002, 0.1)


def wood(s):
    return np.tanh(s.put(0.8, (0, 0.8, s.thump(210, 95, 0.3, 0.035)), *[(s.rng.uniform(0, 0.16) ** 1.1, s.rng.uniform(0.25, 0.75), s.burst(0.12, s.band(s.rng.uniform(350, 900), s.rng.uniform(1800, 4800)), s.rng.uniform(0.004, 0.016))) for _ in range(16)],
                         *[(s.rng.uniform(0.15, 0.6), s.rng.uniform(0.06, 0.2), s.struck(s.rng.uniform(420, 900), 0.12, 0.4, ((1, 1), (2.7, 0.4)))) for _ in range(6)]) * 1.4)


def cone(s):
    """Hollow plastic: knocked, and it tumbles."""
    hits = [(0, 1.0), (0.17, 0.5), (0.30, 0.34), (0.39, 0.22), (0.45, 0.14)]
    return s.put(0.7, *[(a, g, s.put(0.16, (0, 0.8, s.thump(330, 240, 0.12, 0.022)), (0, 0.35, s.burst(0.08, s.band(500, 2400), 0.007)), (0, 0.25, s.thump(760, 640, 0.1, 0.012)))) for a, g in hits])


def splash(s):
    t = s.times(1.1)
    return s.fade(s.noise(len(t), s.slope(500, 9000, -0.25)) * np.minimum(t / 0.012, 1) * (np.exp(-t / 0.10) + 0.25 * np.exp(-t / 0.40)) + s.burst(1.1, s.slope(80, 600, -0.4), 0.06) * 0.8, 0.002, 0.2)


def click_track(s):
    """The radio finds another station: a click, and a breath of static with a note sliding through it."""
    t = s.times(0.55)
    f = 1500 - 1000 * t / 0.55 + 260 * np.sin(2 * np.pi * 5 * t)
    hiss = s.noise(len(t), s.slope(700, 6500, -0.2)) * (1 + 0.5 * s.noise(len(t), s.band(15, 80)))
    return s.fade((hiss * 0.5 + np.sin(2 * np.pi * np.cumsum(f) / s.SR) * 0.22) * np.minimum((0.55 - t) / 0.12, 1) + s.put(0.55, (0, 1.0, s.click(1400))), 0.001, 0.05)


def tables(s, engines):
    """name: (kind, sound, loudness), as in tools/sounds.py."""
    once = lambda make, loud: ("once", lambda: make(s), loud)
    loop = lambda make, loud: ("loop", lambda: make(s), loud)
    one = {}
    for name in engines.VOICES:
        on, off = engines.bands(name)
        low = lambda rpm: max(1.7, min(2.6, 1700 / rpm * 1.4))
        for i, rpm in enumerate(on):
            one[f"{name}on{i + 1}"] = ("tone", lambda name=name, rpm=rpm, i=i: engines.engine(name, rpm, (0.35, 0.8, 1, 1, 1)[i], low(rpm)), (0.17, 0.19, 0.20, 0.205, 0.21)[i])
        for i, rpm in enumerate(off):
            one[f"{name}off{i + 1}"] = ("tone", lambda name=name, rpm=rpm: engines.engine(name, rpm, 0.05 if rpm < 1100 else 0.0, low(rpm)), (0.155, 0.145, 0.14)[i])
        one[f"{name}start"] = ("once", lambda name=name: engines.start(name), 0.8)
    two = {
        "shutter": loop(shutter, 0.17), "shutend": once(door_end, 0.9), "servo": once(servo, 0.45), "dash": once(dash, 0.45), "relay": once(relay, 0.35), "handbrake": once(ratchet_brake, 0.45),
        "squeal": loop(squeal, 0.13), "airbrake": once(air_brake, 0.55), "tunnel": loop(tunnel, 0.18), "sea": loop(sea, 0.12), "works": loop(works, 0.11), "heights": loop(heights, 0.13),
        "flyby": once(flyby, 0.85), "swell": once(swell, 0.8), "word": once(word, 0.92), "settle": once(settle, 0.92), "sling": once(sling, 0.85), "charge": loop(charge, 0.13), "ready": once(ready, 0.42), "lose": once(lose, 0.5),
        "wood": once(wood, 0.85), "cone": once(cone, 0.6), "splash": once(splash, 0.6), "station": once(click_track, 0.4),
        "horn4": ("loop", lambda: s.horn((587, 698), 1.2), 0.17), "horn5": ("loop", lambda: s.horn((311, 392, 466), 1.2), 0.21),
        "small": ("tone", lambda: engines.engine("kei", 2600, 0.45, 2.4), 0.17), "sport": ("tone", lambda: engines.engine("hot", 2900, 0.7, 2.4), 0.18), "burble": ("tone", lambda: engines.engine("vee", 1700, 0.6, 2.6), 0.19), "clatter": ("tone", lambda: engines.engine("diesel", 1500, 0.7, 2.6), 0.18),
    }
    return one, two
