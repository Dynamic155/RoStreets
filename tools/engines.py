"""The engines. Each is built from how it really fires: which cylinder, when, and through which pipe. That order is what
makes a V8 burble, a boxer rumble and a straight six sing. Used by tools/sounds.py."""
import numpy as np

SR = 44100
rng = np.random.default_rng(77)

# banks: for each exhaust pipe the crank angles at which it is fired into, of 720.
# pipe: length of each bank's pipe in m. push: how long one push lasts in ms. tail: the pipe to the back in m.
# box: Hz the silencer lets through. rough: how uneven it runs. drive: how hard it is played. tick: valves and chain.
# intake: Hz of the air going in, and how much. revs: from idle to the end.
VOICES = {
    "kei": dict(revs=(1000, 8200), banks=[[0, 240, 480]], pipe=[0.34], tail=1.5, push=2.0, box=2600, rough=1.1, drive=1.0, tick=0.10, intake=(620, 0.30), low=150),
    "hot": dict(revs=(900, 7600), banks=[[0, 180, 360, 540]], pipe=[0.46], tail=2.0, push=2.2, box=5400, rough=0.8, drive=1.7, tick=0.05, intake=(430, 0.60), low=110),
    "boxer": dict(revs=(1000, 7400), banks=[[0, 180], [360, 540]], pipe=[0.42, 1.25], tail=2.3, push=3.0, box=2800, rough=1.5, drive=1.6, tick=0.05, intake=(300, 0.30), low=80, lean=0.62),
    "six": dict(revs=(900, 7300), banks=[[0, 240, 480], [120, 360, 600]], pipe=[0.62, 0.62], tail=2.4, push=2.3, box=5000, rough=0.45, drive=1.5, tick=0.045, intake=(360, 0.42), low=95),
    "vee": dict(revs=(700, 6300), banks=[[0, 270, 450, 540], [90, 180, 360, 630]], pipe=[0.66, 1.05], tail=2.9, push=3.4, box=3000, rough=1.5, drive=1.7, tick=0.03, intake=(240, 0.34), low=55, lean=0.7),
    "flat": dict(revs=(1000, 8400), banks=[[0, 180, 360, 540], [90, 270, 450, 630]], pipe=[0.40, 0.43], tail=1.3, push=1.6, box=8500, rough=0.6, drive=2.1, tick=0.05, intake=(520, 0.55), low=130),
    "future": dict(revs=(900, 8000), banks=[[0, 120, 240, 360, 480, 600], [60, 180, 300, 420, 540, 660]], pipe=[0.36, 0.36], tail=1.1, push=1.4, box=7500, rough=0.25, drive=1.4, tick=0.02, intake=(700, 0.30), low=140, electric=0.55),
    "vsix": dict(revs=(750, 6600), banks=[[0, 240, 480], [120, 360, 600]], pipe=[0.52, 0.95], tail=2.6, push=3.3, box=2500, rough=0.9, drive=1.2, tick=0.05, intake=(280, 0.36), low=75, lean=0.86),
    "diesel": dict(revs=(600, 2600), banks=[[0, 120, 240, 360, 480, 600]], pipe=[1.10], tail=3.4, push=7.0, box=900, rough=0.7, drive=1.3, tick=0.10, intake=(190, 0.20), low=45, knock=1.0),
}
ON = (0.0, 0.18, 0.42, 0.68, 0.93)  # where along the revs each recording is made
OFF = (0.0, 0.32, 0.70)


def bands(name):
    """What is recorded: with the foot down, and off it. rpm of each."""
    low, high = VOICES[name]["revs"]
    return [round(low + (high - low) * s) for s in ON], [round(low + (high - low) * s) for s in OFF]


def noise(n, low, high, tilt=0.0):
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1)
    gain = (f / 500) ** tilt / (1 + (low / f) ** 4) / (1 + (f / high) ** 4)
    x = np.fft.irfft((rng.normal(size=len(f)) + 1j * rng.normal(size=len(f))) * gain, n)
    return x / np.sqrt(np.mean(x * x))


def unit(x):
    return x / (np.sqrt(np.mean(x * x)) + 1e-12)


def engine(name, rpm, load, seconds):
    """A loop. load: 1 with the foot down, 0 on a closed throttle."""
    v = VOICES[name]
    cycles = max(int(round(rpm / 120 * seconds)), 6)
    n = int(round(cycles * 120 / rpm * SR))
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1)
    turn = 2j * np.pi * f
    top = (rpm - v["revs"][0]) / (v["revs"][1] - v["revs"][0])
    gas = 460 + 110 * load  # m/s: sound in hot gas
    out = np.zeros(n)
    gate = np.zeros(n)  # when gas is rushing
    knocks = np.zeros(n)
    push = v["push"] / 1000 * (0.75 + 0.35 * load) * (1.25 - 0.5 * top)
    m = int(min(push * 9, 0.12) * SR)
    t = np.arange(m) / SR
    # The valve opens, the pressure leaves in a crack, and what follows it is sucked back.
    pulse = np.minimum(t / (push * 0.12), 1) * np.exp(-t / (push * 0.55)) - 0.42 * np.exp(-((t - push * 2.4) / (push * 1.0)) ** 2)
    unevenness = v["rough"] * (1.7 - load) * (1.25 - 0.8 * top)
    for b, angles in enumerate(v["banks"]):
        x = np.zeros(n)
        lean = v.get("lean", 1.0) if b == 1 else 1.0
        for i, angle in enumerate(angles):
            own, late = rng.uniform(0.86, 1.10), rng.normal() * 2.5 * v["rough"]  # no two cylinders are alike
            for c in range(cycles):
                at = (c + (angle + late + rng.normal() * 1.6 * unevenness) / 720) / cycles * n
                size = own * lean * (1 + rng.normal() * 0.085 * unevenness)
                k = (int(round(at)) + np.arange(m)) % n
                x[k] += pulse * size
                gate[k] += np.exp(-t / (push * 1.2)) * size
                if "knock" in v:
                    j = int(0.012 * SR)
                    k = (int(round(at)) + np.arange(j)) % n
                    knocks[k] += np.exp(-np.arange(j) / SR / 0.0022) * rng.uniform(0.6, 1.2)
        # Its own pipe, open at one end: what comes back turned over makes it ring at odd steps.
        long = 2 * v["pipe"][b] / gas
        out += np.fft.irfft(np.fft.rfft(x - x.mean()) / (1 + 0.62 * np.exp(-turn * long) / (1 + f / 3500)), n)
    y = unit(out)
    # A hard push steepens into a crack on its way.
    drive = v["drive"] * (0.45 + 0.85 * load)
    y = np.tanh(y * drive + 0.25 * load) - np.tanh(0.25 * load)
    long = 2 * v["tail"] / gas
    box = v["box"] * (0.55 + 0.75 * load) * (0.75 + 0.5 * top)
    shape = 1 / (1 + 0.45 * np.exp(-turn * long) / (1 + f / 900)) / (1 + (f / box) ** 2) / (1 + (v["low"] * 0.55 / f) ** 4)
    y = unit(np.fft.irfft(np.fft.rfft(y) * shape, n))
    gate /= gate.max()
    y += noise(n, 350, 7500, -0.45) * gate * (0.12 + 0.38 * load) * (0.6 + 0.6 * top)
    # What the engine breathes in, only heard with the foot down.
    at, much = v["intake"]
    throat = 1 / (1 + 1j * 2.6 * (f / at - at / f)) + 0.5 / (1 + 1j * 4 * (f / (at * 2.3) - at * 2.3 / f))
    y += unit(np.fft.irfft(np.fft.rfft(out) * throat, n)) * much * load * (0.5 + 0.7 * top)
    # Valves, chain and gears.
    ticks = noise(n, 1900, 8000) * np.clip(np.sin(2 * np.pi * np.arange(n) / n * cycles * 8), 0, 1) ** 8
    y += unit(ticks) * v["tick"] * (0.7 + 0.9 * top) * (1.5 - 0.7 * load)
    for order, gain in ((17, 0.018), (23, 0.014), (31, 0.010)):
        y += np.sin(2 * np.pi * np.arange(n) / n * order * cycles + rng.random() * 6) * gain * (0.3 + top)
    if "knock" in v:
        y += np.tanh(unit(noise(n, 600, 2600, -0.4) * knocks) * 0.6) * 0.42 * v["knock"] * (1.1 - 0.4 * top)
        y += unit(noise(n, 1500, 6000)) * 0.05 * (0.4 + load)
    if "electric" in v:
        # Two motors that help: a clean chord far above the engine.
        for order, gain in ((36, 1.0), (54, 0.55), (72, 0.35), (108, 0.14)):
            wobble = 0.35 * np.sin(2 * np.pi * np.arange(n) / n * 3 + order)
            y += np.sin(2 * np.pi * np.arange(n) / n * order * cycles + wobble) * gain * v["electric"] * (0.25 + 0.75 * load) * 0.55
    # It breathes a little.
    y *= 1 + 0.035 * noise(n, 0.6, 9) * (1.6 - load)
    # Small speakers have no bottom: lift what carries.
    y = np.fft.irfft(np.fft.rfft(y) * (np.clip(f, 70, 1500) / 200) ** (0.50 + 0.12 * load) / (1 + (42 / f) ** 4) / (1 + (f / 11000) ** 4), n)
    return y


def start(name):
    """The starter turns it, it catches, flares up and settles."""
    v = VOICES[name]
    low, high = v["revs"]
    s = 1.9
    n = int(s * SR)
    t = np.arange(n) / SR
    beat = 5.0 if name in ("diesel", "vee") else 7.0 if name != "kei" else 9.0
    turn = np.clip(np.sin(2 * np.pi * beat * t) + 0.35, 0, 1.35) * (t < 0.74) * np.minimum(t / 0.01, 1)
    f0 = 300 if name == "diesel" else 420
    whine = sum(np.sin(2 * np.pi * f0 * k * t + 2.2 * np.sin(2 * np.pi * beat * t)) * g for k, g in ((1, 0.5), (2, 0.35), (4, 0.15)))
    y = (whine * 0.30 + noise(n, 150, 2500, -0.4) * 0.30) * turn * 0.55
    # The flare: one recording read faster and slower.
    flare = 0.30 * high if name != "diesel" else 0.5 * high
    base = unit(engine(name, flare, 0.75, 1.6))
    rate = np.interp(t, [0, 0.70, 0.84, 1.05, 1.9], [0.5, 0.5, 1.25, 1.1, low / flare * 1.15])
    at = np.cumsum(rate) % (len(base) - 1)
    loud = np.interp(t, [0, 0.70, 0.76, 0.95, 1.55, 1.9], [0, 0, 1.0, 0.85, 0.35, 0])
    y += np.interp(at, np.arange(len(base)), base) * loud * 0.42
    y[-400:] *= np.linspace(1, 0, 400)
    return np.tanh(y * 1.2)
