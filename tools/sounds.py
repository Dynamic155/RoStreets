"""Makes every sound of the game from nothing: python3 tools/sounds.py [folder]

Writes a few .ogg files (each holds many sounds, because Roblox limits how many files one may upload in a month) and
src/shared/Sounds/Pack.luau, which says where in which file each sound lies. Nothing here is a recording.

Loops are built from spectra, so they repeat without a seam, and a bit of the loop is written before its start and
after its end in case a device is not exact about where to jump."""
import os
import sys

import numpy as np
import soundfile

import engines
import more_sounds

SR = 44100
OUT = sys.argv[1] if len(sys.argv) > 1 else "sounds"
rng = np.random.default_rng(5)
SPARE = 0.12  # s of a loop before and after it


def count(seconds):
    return int(round(seconds * SR))


def noise(n, shape):
    """Noise that repeats after n samples. shape: gain for frequencies in Hz."""
    f = np.fft.rfftfreq(n, 1 / SR)
    spectrum = (rng.normal(size=len(f)) + 1j * rng.normal(size=len(f))) * shape(np.maximum(f, 1))
    spectrum[0] = 0
    x = np.fft.irfft(spectrum, n)
    return x / (np.sqrt(np.mean(x * x)) + 1e-12)


def band(low, high, soft=0.35):
    return lambda f: 1 / (1 + (low / f) ** (2 / soft)) / (1 + (f / high) ** (2 / soft))


def slope(low, high, tilt):
    gate = band(low, high)
    return lambda f: gate(f) * (f / 500) ** tilt


def wave(n, turns, start=0.0):
    """A sine that fits exactly `turns` times."""
    return np.sin(2 * np.pi * (np.arange(n) / n * turns + start))


def resonate(x, peaks, dry=0.0):
    """Circular resonators: (Hz, sharpness, gain)."""
    n = len(x)
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1)
    h = np.full(len(f), dry, complex)
    for at, sharp, gain in peaks:
        h += gain / (1 + 1j * sharp * (f / at - at / f))
    return np.fft.irfft(np.fft.rfft(x) * h, n)


def shaped(x, gain):
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 1)
    return np.fft.irfft(np.fft.rfft(x) * gain(f), len(x))


def level(x, rms=None, peak=None):
    if rms:
        x = x * rms / (np.sqrt(np.mean(x * x)) + 1e-12)
        x = np.tanh(x / 0.95) * 0.95
    if peak:
        x = x * peak / (np.abs(x).max() + 1e-12)
    return x


# ------------------------------------------------------------------ The engine
def engine(rpm, load, seconds=2.4, rough=1.0, wide=1.0):
    """A four cylinder. load: 1 with the foot down, 0 rolling on a closed throttle."""
    cycles = max(int(round(rpm / 120 * seconds)), 4)
    n = int(round(cycles * 120 / rpm * SR))
    x, hiss = np.zeros(n), np.zeros(n)
    fires = cycles * 4
    uneven = np.array([1.0, 0.86, 0.95, 0.80])
    late = np.array([0.0, 0.012, -0.008, 0.010])
    length = 0.0036 + 0.9 / (rpm + 500) * (0.5 + 0.5 * load)
    m = count(min(length * 6, 0.09))
    t = np.arange(m) / SR
    for i in range(fires):
        at = (i + late[i % 4] * rough + rng.normal() * 0.010 * rough * (1.6 - load)) / fires * n
        k = (int(round(at)) + np.arange(m)) % n
        size = uneven[i % 4] ** rough * (1 + rng.normal() * (0.05 + 0.10 * (1 - load)) * rough)
        # The valve opens: a push, then the suck that follows it.
        pulse = np.exp(-t / length) * np.sin(np.pi * np.minimum(t / (length * 1.7), 2)) * (t / (length * 0.25) < 40)
        x[k] += pulse * size
        hiss[k] += np.exp(-t / (length * 1.6)) * size
    x -= x.mean()
    # Pipe, box and tail: fixed in Hz, which is what makes an engine sound like itself at any speed.
    pipe = [(82 * wide, 2.2, 1.0), (168 * wide, 2.6, 1.0), (265, 3.0, 0.85), (430, 3.2, 0.62 + 0.2 * load), (690, 3.4, 0.30 + 0.35 * load),
            (1080, 3.0, 0.12 + 0.34 * load), (1750, 2.6, 0.05 + 0.22 * load), (2900, 2.0, 0.02 + 0.10 * load)]
    y = resonate(x / np.sqrt(np.mean(x * x)), pipe, 0.10)
    y /= np.sqrt(np.mean(y * y))
    # Hard driven air clips.
    drive = 0.7 + 1.5 * load
    y = np.tanh(y * drive + 0.18 * load) / np.tanh(drive)
    air = noise(n, slope(300, 5200, -0.55)) * hiss / (hiss.max() + 1e-9)
    intake = resonate(noise(n, slope(150, 2600, -0.3)) * hiss / hiss.max(), [(310, 4, 1), (520, 4, 0.7)])
    top = min(rpm / 6500, 1)
    y += air * (0.10 + 0.34 * load * top) + intake * 0.5 * load
    # Chain, valves and gears: thin, and louder the faster it turns.
    for order, gain in ((8, 0.030), (12, 0.022), (17, 0.018), (23, 0.012), (31, 0.008)):
        y += wave(n, order * cycles, rng.random()) * gain * top * (1 + 0.4 * noise(n, band(1, 14)))
    # Slow life in it.
    y *= 1 + 0.045 * noise(n, band(0.6, 9)) * (1.5 - load)
    # Lifted towards the middle, or small speakers would play nothing but a hum.
    lift = 0.72 + 0.16 * load * top + 0.25 * (1 - load) * top
    y = shaped(y, lambda f: (np.clip(f, 60, 1400) / 200) ** lift / (1 + (55 / f) ** 4) / (1 + (f / (3200 + 5200 * load)) ** 2))
    return y


# ------------------------------------------------------------------ Tires, wind and road
def screech(seconds=3.2):
    """Rubber that sticks and slips many hundred times a second: a few wandering tones, and grit."""
    n = count(seconds)
    y = np.zeros(n)
    for base, gain in ((742, 1.0), (905, 0.75), (1130, 0.45), (1490, 0.22)):
        # Whole turns in the loop, with a wandering pitch that comes back to where it began.
        wander = noise(n, band(0.8, 7)) * 0.022 + noise(n, band(18, 70)) * 0.010
        wander -= wander.mean()
        phase = 2 * np.pi * (np.round(base * seconds) * np.arange(n) / n + np.cumsum(wander) * base / SR)
        strength = np.clip(0.72 + 0.34 * noise(n, band(0.7, 11)), 0.05, 2)
        tone = np.sin(phase) + 0.42 * np.sin(2 * phase + 0.6) + 0.22 * np.sin(3 * phase + 1.1) + 0.10 * np.sin(4 * phase)
        y += tone * gain * strength
    y /= np.sqrt(np.mean(y * y))
    grit = noise(n, slope(500, 4200, -0.4)) * np.clip(1 + 0.5 * noise(n, band(20, 120)), 0, 3)
    return y * 0.8 + grit * 0.42 + noise(n, band(90, 380)) * 0.30


def scrub(seconds=3.0):
    n = count(seconds)
    rumble = noise(n, slope(70, 900, -0.7)) * np.clip(1 + 0.45 * noise(n, band(14, 60)), 0, 3)
    return rumble + noise(n, slope(900, 3600, -0.9)) * 0.28


def road(seconds=4.0):
    n = count(seconds)
    hum = resonate(noise(n, slope(40, 1500, -0.75)), [(92, 3, 1.0), (215, 4, 0.8), (780, 2.2, 0.28)], 0.30)
    hum /= np.sqrt(np.mean(hum * hum))
    grain = noise(n, slope(1200, 6000, -0.8)) * 0.16
    return hum * (1 + 0.10 * noise(n, band(1, 12))) + grain


def grains(n, rate, low, high, short, long):
    """Many tiny knocks: gravel, twigs, glass."""
    y = np.zeros(n)
    for _ in range(int(n / SR * rate)):
        m = count(rng.uniform(short, long))
        t = np.arange(m) / SR
        f = rng.uniform(low, high)
        bit = np.exp(-t * 5 / (m / SR)) * np.sin(2 * np.pi * f * t + rng.random() * 6) * rng.random() ** 2
        k = (rng.integers(n) + np.arange(m)) % n
        y[k] += bit
    return y / (np.sqrt(np.mean(y * y)) + 1e-9)


def dirt(seconds=3.0):
    n = count(seconds)
    return noise(n, slope(50, 700, -0.8)) + grains(n, 900, 900, 5200, 0.001, 0.007) * 0.55 + noise(n, slope(1500, 7000, -0.5)) * 0.25


def wind(seconds=6.0):
    n = count(seconds)
    gust = 1 + 0.20 * noise(n, band(0.3, 2.5)) + 0.10 * noise(n, band(3, 14))
    whistle = resonate(noise(n, band(200, 3000)), [(640, 9, 1), (1180, 12, 0.6)]) * np.clip(noise(n, band(0.3, 1.5)), 0, 3)
    return noise(n, slope(90, 2600, -0.85)) * gust + whistle * 0.10 + noise(n, slope(2500, 9000, -0.7)) * 0.12


def nitrous(seconds=2.4):
    n = count(seconds)
    jet = noise(n, slope(1800, 12000, 0.1)) * (1 + 0.12 * noise(n, band(20, 90)))
    roar = resonate(noise(n, slope(60, 900, -0.6)), [(120, 3, 1), (330, 3, 0.7)], 0.2)
    return jet * 0.5 + roar / np.sqrt(np.mean(roar * roar)) * 0.8


def spool(seconds=2.4):
    """A turbo wheel at full song: a thin whistle that is never quite still, in a rush of air."""
    n = count(seconds)
    turn = 2 * np.pi * np.cumsum(np.full(n, round(3150 * seconds) / seconds) + 9 * noise(n, band(0.4, 5))) / SR
    turn -= (turn[-1] - 2 * np.pi * round(turn[-1] / (2 * np.pi))) * np.arange(1, n + 1) / n
    tone = np.sin(turn) + 0.30 * np.sin(2 * turn + 0.4) + 0.10 * np.sin(3 * turn)
    return tone * (1 + 0.10 * noise(n, band(5, 40))) * 0.5 + noise(n, slope(1500, 9000, -0.2)) * 0.45


def whine(seconds=2.4):
    """Two rotors and a toothed belt: a hollow chord that rises with the revs."""
    n = count(seconds)
    out = sum(g * wave(n, round(f * seconds), p) for f, g, p in ((620, 1.0, 0), (1240, 0.75, 0.3), (1860, 0.55, 1.1), (2480, 0.30, 0.7), (3720, 0.16, 2.0)))
    beat = 1 + 0.16 * wave(n, round(41 * seconds)) + 0.08 * noise(n, band(6, 60))
    return out * beat + noise(n, slope(500, 5000, -0.4)) * 0.35


def let_go(seconds, beats):
    """The valve on the charge pipe. beats: how often the air slams back instead of leaving."""
    n = count(seconds)
    t = times(seconds)
    air = resonate(noise(n, slope(700, 9000, -0.35)), [(1500, 3, 1), (2900, 4, 0.7), (5200, 5, 0.4)], 0.5)
    shape = np.minimum(t / 0.006, 1) * np.exp(-t / (seconds * 0.30))
    if beats:
        shape *= 0.12 + 0.88 * np.clip(np.sin(2 * np.pi * beats * t ** 0.92), 0, 1) ** 0.6
    return fade(air / np.max(np.abs(air)) * shape, 0.001, 0.05)


def scrape(seconds=2.4):
    n = count(seconds)
    shake = np.clip(1 + 0.8 * noise(n, band(12, 70)), 0, 4)
    rough = resonate(noise(n, slope(300, 9000, -0.3)) * shake, [(1230, 14, 1), (1910, 16, 0.9), (2740, 18, 0.8), (4050, 18, 0.6), (610, 8, 0.6)], 0.10)
    return rough / np.sqrt(np.mean(rough * rough)) + grains(n, 260, 1500, 6000, 0.002, 0.02) * 0.35


# ------------------------------------------------------------------ Places
def far(x, top=900):
    return shaped(x, lambda f: 1 / (1 + (f / top) ** 2))


def add(y, bit, at, gain=1.0):
    k = (int(at) + np.arange(len(bit))) % len(y)
    y[k] += bit * gain


def city(seconds=24.0):
    n = count(seconds)
    y = noise(n, slope(35, 700, -0.9)) * (1 + 0.22 * noise(n, band(0.05, 0.5)))
    for _ in range(9):  # cars a few streets away
        m = count(rng.uniform(3, 6))
        swell = np.sin(np.pi * np.arange(m) / m) ** 2
        add(y, noise(m, slope(80, 900, -0.6)) * swell, rng.integers(n), rng.uniform(0.35, 0.8))
    for f in (395, 466, 352):  # and somebody who is late
        m = count(rng.uniform(0.25, 0.7))
        t = np.arange(m) / SR
        horn = sum(np.sin(2 * np.pi * f * k * t) / k + np.sin(2 * np.pi * f * 1.26 * k * t) / k for k in range(1, 7))
        add(y, far(horn * np.minimum(1, np.minimum(t, t[::-1]) * 40)), rng.integers(n), 0.10)
    return y + noise(n, slope(700, 5000, -1.0)) * 0.10


def chirp(f0, f1, seconds, trill=0.0):
    m = count(seconds)
    t = np.arange(m) / m
    f = f0 + (f1 - f0) * t + trill * np.sin(2 * np.pi * 26 * t * seconds)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t) ** 1.4


def country(seconds=28.0):
    n = count(seconds)
    leaves = noise(n, slope(500, 6500, -0.55)) * (0.55 + 0.30 * np.clip(noise(n, band(0.05, 0.5)), -1.6, 3))
    y = leaves * 0.5 + noise(n, slope(50, 400, -0.8)) * 0.35
    for _ in range(12):
        kind, at, gain = rng.integers(4), rng.integers(n), rng.uniform(0.10, 0.45)
        if kind == 0:
            for i in range(rng.integers(3, 7)):
                add(y, chirp(3900, 3300, 0.09), at + i * count(0.15), gain)
        elif kind == 1:
            for i, (a, b) in enumerate(((2600, 3100), (3100, 2700), (2900, 3500))):
                add(y, chirp(a, b, 0.17, 160), at + i * count(0.22), gain)
        elif kind == 2:
            add(y, chirp(4600, 4300, 0.6, 520), at, gain * 0.7)
        else:  # a dove
            for i, s in enumerate((0.22, 0.42, 0.22, 0.22)):
                add(y, chirp(560, 520, s), at + count(sum((0.22, 0.42, 0.22, 0.22)[:i]) + i * 0.12), gain * 0.8)
    return y


def night(seconds=20.0):
    n = count(seconds)
    y = noise(n, slope(45, 420, -0.8)) * 0.30 + noise(n, slope(900, 5000, -0.9)) * 0.08
    for f, beat, gain in ((4180, 3.1, 0.20), (4520, 2.4, 0.14), (3860, 1.7, 0.12)):
        at = rng.random() * SR
        while at < n:
            for i in range(3):
                m = count(0.028)
                add(y, np.sin(2 * np.pi * f * np.arange(m) / SR) * np.sin(np.pi * np.arange(m) / m), at + i * count(0.047), gain)
            at += SR / beat * rng.uniform(0.94, 1.08)
    return y


def workshop(seconds=20.0):
    n = count(seconds)
    y = noise(n, slope(40, 300, -0.9)) * 0.35
    for k, gain in ((2, 0.30), (4, 0.12), (6, 0.05), (12, 0.03)):  # the tubes, at mains frequency
        y += wave(n, round(50 * k * seconds)) * gain
    for _ in range(4):
        add(y, far(struck(rng.uniform(500, 1500), 0.9, 0.5), 1600), rng.integers(n), rng.uniform(0.10, 0.25))
    return y


# ------------------------------------------------------------------ Single sounds
def times(seconds):
    return np.arange(count(seconds)) / SR


def fade(x, inn=0.002, out=0.02):
    a, b = count(inn), count(out)
    x = x.copy()
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b)
    return x


def struck(f, seconds, bright=1.0, parts=((1, 1), (2.32, 0.7), (3.86, 0.5), (5.21, 0.42), (7.9, 0.3), (10.4, 0.2))):
    """A piece of metal that is hit."""
    t = times(seconds)
    y = sum(g * bright ** i * np.exp(-t * (4 + 2.6 * i) / seconds) * np.sin(2 * np.pi * f * k * rng.uniform(0.985, 1.015) * t) for i, (k, g) in enumerate(parts))
    return y


def burst(seconds, shape, decay, attack=0.001):
    t = times(seconds)
    return noise(len(t), shape) * np.exp(-t / decay) * np.minimum(t / attack, 1)


def thump(f0, f1, seconds, decay):
    t = times(seconds)
    f = f1 + (f0 - f1) * np.exp(-t * 28)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / decay)


def put(seconds, *layers):
    y = np.zeros(count(seconds))
    for at, gain, x in layers:
        a = count(at)
        m = min(len(x), len(y) - a)
        y[a:a + m] += x[:m] * gain
    return fade(y)


def crash(size):
    """size 0 to 1: from a knock to the end of a car."""
    s = 0.5 + 1.7 * size
    layers = [(0, 1.0, thump(150 - 60 * size, 42, s, 0.07 + 0.12 * size)), (0, 0.55 + 0.3 * size, burst(s, slope(120, 3800, -0.5), 0.03 + 0.10 * size)),
              (0.002, 0.30, struck(rng.uniform(210, 300), s, 0.8)), (0.010, 0.18, struck(rng.uniform(480, 700), s * 0.8, 0.9))]
    for i in range(int(3 + 16 * size)):  # sheet metal folding
        at = rng.uniform(0.01, 0.10 + 0.55 * size)
        layers.append((at, rng.uniform(0.10, 0.34) * (1 - at / (s * 1.2)), burst(0.16, slope(rng.uniform(300, 900), rng.uniform(2500, 7000), -0.3), rng.uniform(0.008, 0.035))))
        if i % 2 == 0:
            layers.append((at, rng.uniform(0.04, 0.12), struck(rng.uniform(600, 2600), 0.4, 0.8)))
    return np.tanh(put(s, *layers) * 1.5)


def glass():
    return put(1.5, (0, 0.7, burst(0.3, band(2200, 12000), 0.03)), *[(rng.uniform(0, 0.75) ** 1.3, rng.uniform(0.05, 0.30), struck(rng.uniform(2300, 6400), rng.uniform(0.08, 0.35), 0.8, ((1, 1), (1.52, 0.6), (2.31, 0.4)))) for _ in range(46)])


def pop(deep):
    s = 0.42
    return np.tanh(put(s, (0, 1.2, burst(s, slope(60, 1500 + 1500 * (1 - deep), -0.5), 0.018 + 0.02 * deep)), (0, 0.9, thump(190 - 60 * deep, 60, s, 0.045)), (0.03, 0.3, burst(0.3, slope(200, 1400, -0.4), 0.07))) * 1.8)


def shift():
    return put(0.30, (0, 0.5, thump(170, 80, 0.2, 0.025)), (0.0, 0.35, burst(0.1, band(700, 4200), 0.006)), (0.055, 0.45, burst(0.1, band(350, 2600), 0.010)), (0.055, 0.35, thump(130, 70, 0.2, 0.03)))


def horn(notes, seconds):
    """Loops: two discs that buzz against each other."""
    n = count(seconds)
    y = np.zeros(n)
    for f in notes:
        turns = round(f * seconds)
        for k in range(1, 22):
            y += wave(n, turns * k, 0.13 * k) / k ** 0.75 * (1.0 if 2 <= k <= 9 else 0.5)
    y /= np.abs(y).max()
    return resonate(np.tanh(y * 2.2), [(620, 1.5, 1), (1500, 1.8, 0.9), (2600, 2, 0.6)], 0.35)


def whoosh(seconds, low, high, peak=0.5):
    t = times(seconds) / seconds
    n = len(t)
    env = np.where(t < peak, (t / peak) ** 2.2, ((1 - t) / (1 - peak)) ** 1.8)
    a, b = noise(n, slope(low, high, -0.4)), noise(n, slope(low * 0.6, high * 0.45, -0.5))
    return fade((a * np.clip(1 - t, 0, 1) + b * t) * env)


def passing(seconds=1.1):
    t = times(seconds)
    near = np.exp(-((t - 0.40) / 0.17) ** 2)
    f = 150 * (0.86 + 0.28 / (1 + np.exp((t - 0.40) * 26)))
    hum = sum(np.sin(2 * np.pi * np.cumsum(f * k) / SR) / k for k in (1, 2, 3, 4, 6))
    return fade(noise(len(t), slope(120, 3800, -0.6)) * near + 0.30 * hum * near)


def click(f=1900, soft=0.004):
    return put(0.09, (0, 0.8, burst(0.08, band(f * 0.6, f * 2.6), soft)), (0, 0.5, thump(f * 0.24, f * 0.16, 0.08, 0.012)))


def latch():
    return put(0.4, (0, 0.6, burst(0.1, band(900, 5000), 0.006)), (0.05, 0.8, thump(120, 70, 0.3, 0.05)), (0.05, 0.5, burst(0.2, band(250, 2200), 0.018)))


def unlatch():
    return put(0.4, (0, 0.6, burst(0.1, band(1300, 6000), 0.004)), (0.07, 0.5, burst(0.1, band(700, 3500), 0.009)), (0.08, 0.10, noise(count(0.25), band(300, 900)) * np.exp(-times(0.25) / 0.08)))


def ratchet():
    return put(1.0, *[(0.06 * i + 0.002 * rng.random(), 0.5 + 0.3 * rng.random(), burst(0.05, band(1700, 6500), 0.004)) for i in range(9)], (0.66, 0.9, put(0.3, (0, 0.8, thump(210, 110, 0.2, 0.03)), (0, 0.30, struck(840, 0.3, 0.7)))))


def spray():
    t = times(1.5)
    env = np.minimum(t / 0.05, 1) * np.where(t < 1.15, 1, np.exp(-(t - 1.15) / 0.05))
    return fade(noise(len(t), slope(2200, 13000, 0.15)) * env * (1 + 0.12 * noise(len(t), band(3, 20))) + 0.0)


def till():
    """Coins on a steel bench."""
    return put(1.0, *[(a, g, struck(f, 0.5, 0.85, ((1, 1), (1.51, 0.7), (2.42, 0.55), (3.1, 0.3)))) for a, g, f in ((0, 0.5, 2950), (0.06, 0.45, 3420), (0.11, 0.5, 3100), (0.19, 0.35, 3900), (0.30, 0.22, 3300))], (0, 0.35, burst(0.1, band(900, 5000), 0.006)))


def stamp():
    return np.tanh(put(0.6, (0, 1.0, thump(120, 48, 0.5, 0.07)), (0, 0.6, burst(0.2, slope(150, 2400, -0.5), 0.014)), (0.16, 0.18, burst(0.2, band(500, 2600), 0.02))) * 1.4)


def bank():
    """A chain that pays out: two short notes from a spring, not a jingle."""
    return put(0.7, (0, 0.5, struck(622, 0.6, 0.5, ((1, 1), (2.0, 0.35), (3.01, 0.2)))), (0.085, 0.6, struck(932, 0.6, 0.5, ((1, 1), (2.0, 0.35), (3.01, 0.2)))), (0, 0.2, burst(0.05, band(2000, 6000), 0.004)))


def tick():
    return put(0.12, (0, 0.6, struck(1245, 0.11, 0.4, ((1, 1), (2.0, 0.3)))), (0, 0.2, burst(0.03, band(2500, 7000), 0.003)))


def drop():
    layers, at, gap, g = [], 0.0, 0.26, 0.8
    while gap > 0.03:
        layers += [(at, g, struck(rng.uniform(700, 1100), 0.3, 0.7)), (at, g * 0.8, burst(0.1, band(500, 5000), 0.012))]
        at, gap, g = at + gap, gap * 0.66, g * 0.62
    return put(1.2, *layers)


def starter():
    s = 1.7
    t = times(s)
    turn = np.clip((np.sin(2 * np.pi * 6.4 * t) + 0.3), 0, 1.3) * (t < 0.72)
    whine = sum(np.sin(2 * np.pi * f * t + 2 * np.sin(2 * np.pi * 6.4 * t)) * g for f, g in ((410, 0.5), (820, 0.35), (1640, 0.16)))
    crank = (whine * 0.4 + noise(len(t), slope(150, 2500, -0.4)) * 0.5) * turn * 0.7
    catch = engine(1700, 0.8, 1.2)
    m = count(1.0)
    k = np.arange(m) / m
    y = crank.copy()
    y[count(0.68):count(0.68) + m] += catch[:m] * np.minimum(k * 14, 1) * (1 - k) ** 0.9 * 0.7
    return fade(np.tanh(y), 0.004, 0.2)


def die():
    s = 1.6
    n = count(s)
    x = engine(1500, 0.3, 2.4, 1.6)
    # Slows down as it is read.
    at = np.cumsum(np.linspace(1, 0.25, n))
    y = np.interp(at, np.arange(len(x)), x) * np.linspace(1, 0.0, n) ** 1.2
    return fade(y + np.concatenate([np.zeros(n - count(0.4)), thump(90, 40, 0.4, 0.06)]) * 0.5)


def rain(seconds=6.0):
    """Many small drops on asphalt, a wide soft hiss with single ones standing out of it."""
    n = count(seconds)
    bed = noise(n, slope(900, 9500, -0.25)) * (1 + 0.08 * noise(n, band(0.3, 2)))
    near = np.zeros(n)
    for _ in range(int(230 * seconds)):
        size = count(rng.uniform(0.002, 0.007))
        drop_ = np.sin(2 * np.pi * rng.uniform(1800, 6500) * np.arange(size) / SR) * np.exp(-np.arange(size) / (size * 0.25))
        at = rng.integers(0, n)
        near[(at + np.arange(size)) % n] += drop_ * rng.uniform(0.2, 1.0) ** 2
    return bed * 0.8 + near * 0.9


def roof(seconds=5.0):
    """The same from inside: drops drumming on sheet metal overhead."""
    n = count(seconds)
    out = noise(n, slope(200, 2600, -0.5)) * 0.35
    for _ in range(int(75 * seconds)):
        size = count(rng.uniform(0.02, 0.05))
        t = np.arange(size) / SR
        f = rng.uniform(230, 900)
        tap = (np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * f * 2.7 * t)) * np.exp(-t / rng.uniform(0.004, 0.011))
        at = rng.integers(0, n)
        out[(at + np.arange(size)) % n] += tap * rng.uniform(0.2, 1.0) ** 1.5 * 1.6
    return out


def wet_road(seconds=4.0):
    """Tires on a wet road: water torn off the tread, brighter than a dry one."""
    n = count(seconds)
    return noise(n, slope(1300, 10000, 0.05)) * (1 + 0.14 * noise(n, band(3, 18))) + noise(n, band(180, 700)) * 0.25


def thunder(seconds=5.0):
    """Far off: a soft crack, then a long roll that comes and goes."""
    n = count(seconds)
    t = times(seconds)
    roll = noise(n, slope(28, 260, -0.7)) * np.maximum(0, 1 + 0.9 * noise(n, band(0.8, 4))) * np.minimum(t / 0.05, 1) * np.exp(-t / 1.5)
    crack = noise(n, slope(150, 1800, -0.8)) * np.exp(-t / 0.18) * np.minimum(t / 0.01, 1)
    return fade(roll + 0.35 * crack, 0.01, 0.8)


def siren(seconds=2.0):
    """One steady note, reedy and a little hoarse. The game slides it up and down."""
    t = times(seconds)
    f = 640
    out = sum(np.sin(2 * np.pi * f * k * t) * a for k, a in ((1, 1.0), (2, 0.55), (3, 0.5), (4, 0.22), (5, 0.24), (7, 0.1)))
    return out * (1 + 0.05 * noise(count(seconds), band(20, 60)))


# name: (kind, sound, loudness). Loops go by average level, single sounds by their peak.
FILES = {
    "engine": {
        "on1": ("loop", lambda: engine(1000, 0.35, 3.0, 1.3), 0.20), "on2": ("loop", lambda: engine(2200, 0.85), 0.22), "on3": ("loop", lambda: engine(3600, 1.0), 0.23),
        "on4": ("loop", lambda: engine(5000, 1.0), 0.24), "on5": ("loop", lambda: engine(6500, 1.0), 0.24),
        "off1": ("loop", lambda: engine(1000, 0.05, 3.0, 1.5), 0.18), "off2": ("loop", lambda: engine(2600, 0.0, 2.4, 1.2), 0.17), "off3": ("loop", lambda: engine(4600, 0.0, 2.4, 1.1), 0.16),
        "start": ("once", starter, 0.8), "die": ("once", die, 0.6),
    },
    "road": {
        "screech": ("loop", screech, 0.20), "scrub": ("loop", scrub, 0.20), "road": ("loop", road, 0.18), "dirt": ("loop", dirt, 0.20), "wind": ("loop", wind, 0.18),
        "nitrous": ("loop", nitrous, 0.20), "scrape": ("loop", scrape, 0.18),
    },
    "hits": {
        "crash1": ("once", lambda: crash(0.12), 0.75), "crash2": ("once", lambda: crash(0.35), 0.85), "crash3": ("once", lambda: crash(0.65), 0.95), "crash4": ("once", lambda: crash(1.0), 0.98),
        "glass": ("once", glass, 0.7), "drop": ("once", drop, 0.55), "pop1": ("once", lambda: pop(0.2), 0.8), "pop2": ("once", lambda: pop(0.6), 0.85), "pop3": ("once", lambda: pop(1.0), 0.9),
        "bump": ("once", lambda: put(0.35, (0, 1.0, thump(125, 46, 0.3, 0.05)), (0, 0.35, burst(0.1, slope(150, 1300, -0.5), 0.012)), (0.03, 0.2, burst(0.1, band(400, 2500), 0.008))), 0.7),
        "shift": ("once", shift, 0.5), "latch": ("once", latch, 0.6), "unlatch": ("once", unlatch, 0.5), "passing": ("once", passing, 0.7), "gust": ("once", lambda: whoosh(0.7, 200, 3500), 0.6),
    },
    "traffic": {
        "car": ("loop", lambda: engine(1900, 0.35, 2.6, 0.6), 0.18),
        "truck": ("loop", lambda: engine(1100, 0.7, 3.0, 1.2, 0.62), 0.20),
        "tires": ("loop", lambda: road(3.0), 0.17),
        "horn1": ("loop", lambda: horn((415, 523), 1.2), 0.20), "horn2": ("loop", lambda: horn((349, 440), 1.2), 0.20), "horn3": ("loop", lambda: horn((185, 233, 277), 1.2), 0.22),
    },
    "boost": {"spool": ("loop", spool, 0.16), "whine": ("loop", whine, 0.18), "blowoff": ("once", lambda: let_go(0.55, 0), 0.7), "flutter": ("once", lambda: let_go(0.42, 26), 0.7)},
    "places": {"city": ("loop", city, 0.12), "country": ("loop", country, 0.09), "night": ("loop", night, 0.08), "workshop": ("loop", workshop, 0.09)},
    "screens": {
        "click": ("once", lambda: click(1900), 0.45), "hover": ("once", lambda: click(2900, 0.002), 0.18), "back": ("once", lambda: click(1200, 0.006), 0.42), "swipe": ("once", lambda: whoosh(0.42, 350, 4200, 0.4), 0.30),
        "buy": ("once", till, 0.55), "fit": ("once", ratchet, 0.55), "spray": ("once", spray, 0.35), "stamp": ("once", stamp, 0.8), "bank": ("once", bank, 0.45), "tick": ("once", tick, 0.35), "no": ("once", lambda: put(0.3, (0, 0.6, thump(150, 110, 0.12, 0.04)), (0.11, 0.6, thump(130, 90, 0.15, 0.05))), 0.45),
    },
    "weather": {"rain": ("loop", rain, 0.16), "roof": ("loop", roof, 0.15), "wetroad": ("loop", wet_road, 0.16), "thunder": ("once", thunder, 0.9)},
    "chase": {"siren": ("loop", siren, 0.16)},
}
FILES["engines"], FILES["extras"] = more_sounds.tables(sys.modules[__name__], engines)
# These share one file, so that there is less to upload. They are still made in the order above, which decides what the
# noise in all of them looks like: the files that are on Roblox already have to come out the same every time.
TOGETHER = {"boost": "extras", "weather": "extras", "chase": "extras"}


def heard(x):
    """Roughly how loud the ear takes it to be: deep tones count for less."""
    return shaped(x, lambda f: 1 / (1 + (180 / f) ** 2) / (1 + (f / 9000) ** 2))


def main():
    os.makedirs(OUT, exist_ok=True)
    where, tracks = [], {}
    for file, sounds in FILES.items():
        file = TOGETHER.get(file, file)
        track = tracks.setdefault(file, [np.zeros(count(0.25))])
        at = sum(len(x) for x in track)
        for name, (kind, make, loud) in sounds.items():
            x = make()
            if kind == "tone":  # engines, all equally loud to the ear
                x = x * loud * 0.62 / (np.sqrt(np.mean(heard(x) ** 2)) + 1e-12)
                x = np.tanh(x / 0.95) * 0.95
            if kind != "once":
                if kind == "loop":
                    x = level(x, rms=loud)
                spare = count(SPARE)
                tape = fade(np.concatenate([x[-spare:], x, x[:spare]]), 0.004, 0.004)
                start = at + spare
            else:
                x = level(x, peak=loud * 0.82)
                tape, start = x, at
            assert np.isfinite(x).all(), name
            where.append((name, file, start / SR, (start + len(x)) / SR, kind != "once"))
            gap = np.zeros(count(0.25))
            track += [tape, gap]
            at += len(tape) + len(gap)
    for file, track in tracks.items():
        y = np.concatenate(track).astype(np.float32)
        path = f"{OUT}/rostreets_{file}.ogg"
        with soundfile.SoundFile(path, "w", SR, 1, format="OGG", subtype="VORBIS") as f:
            for i in range(0, len(y), 65536):
                f.write(y[i:i + 65536])
        print(f"{path}  {len(y) / SR:6.1f} s  {os.path.getsize(path) // 1024} KB")
    os.makedirs("src/shared/Sounds", exist_ok=True)
    with open("src/shared/Sounds/Pack.luau", "w") as f:
        f.write("--!strict\n-- Written by tools/sounds.py: which file each of our own sounds is in, from when to when in seconds, and whether it loops.\nreturn {\n")
        for name, file, a, b, loops in where:
            f.write(f'\t{name} = {{ file = "{file}", from = {a:.5f}, to = {b:.5f}, loops = {str(loops).lower()} }},\n')
        f.write("} :: { [string]: { file: string, from: number, to: number, loops: boolean } }\n")
    with open("src/shared/Sounds/Voices.luau", "w") as f:
        f.write("--!strict\n-- Written by tools/sounds.py: at how many turns a minute each engine was recorded, with the foot down and off it.\nreturn {\n")
        for name in engines.VOICES:
            on, off = engines.bands(name)
            f.write(f'\t{name} = {{ on = {{ {", ".join(map(str, on))} }}, off = {{ {", ".join(map(str, off))} }} }},\n')
        f.write("} :: { [string]: { on: { number }, off: { number } } }\n")


if __name__ == "__main__":
    main()
