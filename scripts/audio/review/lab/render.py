"""Build the stand-alone direction session from private Sound takes and game sources."""

import base64
import json
import subprocess
import sys
import wave
from functools import lru_cache
from pathlib import Path

import imageio_ffmpeg
import numpy as np
from scipy import signal

R = 44100
here = Path(__file__).resolve().parent
repo = here.parents[3]
sources = Path(sys.argv[1]).resolve()
dest = Path(sys.argv[2]).resolve()
if (
    repo in dest.parents
    or dest == repo
    or dest == sources
    or (dest.exists() and any(dest.iterdir()))
):
    raise ValueError(
        "Choose an empty directory outside the game and recording folders."
    )
dest.mkdir(parents=True, exist_ok=True)
ff = imageio_ffmpeg.get_ffmpeg_exe()
keys = [
    "blade_slash_1",
    "blade_hit",
    "bolt_fire",
    "void_hum",
    "laser_fire",
    "bomb_blast",
    "dash",
    "chest_open",
    "boss_telegraph",
    "boss_slam",
]


def samples(t):
    return round(R * t)


def rms(x):
    return np.sqrt(np.mean(x * x))


def peak(x):
    return np.max(np.abs(x))


def band(x, lo=35, hi=17000):
    return signal.sosfilt(
        signal.butter(2, [lo, hi], fs=R, btype="bandpass", output="sos"), x
    )


def strength(x):
    z = band(x, 75) + 0.55 * band(x, 1600)
    w = min(samples(0.13), len(z))
    p = np.cumsum(np.r_[0, z * z])
    return np.sqrt(np.max(p[w:] - p[:-w]) / w)


@lru_cache(None)
def read(p):
    cmd = [
        ff,
        "-v",
        "error",
        "-i",
        str(p),
        "-t",
        "40",
        "-ar",
        str(R),
        "-ac",
        "1",
        "-f",
        "f32le",
        "-",
    ]
    return np.frombuffer(subprocess.check_output(cmd), "<f4").astype(float)


def clean(y):
    start = np.where(abs(y) > peak(y) * 0.024)[0][0]
    return y[max(0, start - 92) :]


def crop(k, a, b):
    return clean(read(next((sources / k).glob("*.wav")))[samples(a) : samples(b)])


def orig(k):
    return read(repo / "assets/audio/sfx" / (k + ".wav"))


def field(k):
    return clean(read(repo / "scripts/audio/foley" / (k + ".wav")))


def unit(x):
    return x / (0.38 * peak(x) + 0.62 * strength(x))


def mix(t, *layers):
    y = np.zeros(samples(t))
    for layer in layers:
        x, g, speed, at = (*layer, *[1.0, 0.0][len(layer) - 2 :])
        at = samples(at)
        if speed > 1:
            x = band(x, 32, 19500 / speed)
        z = np.interp(
            np.arange(min(len(y) - at, int(len(x) / speed))) * speed,
            np.arange(len(x)),
            x,
        )
        z[:32] *= np.linspace(0, 1, 32)
        f = min(len(z) // 3, samples(0.19))
        z[-f:] *= np.cos(np.linspace(0, np.pi / 2, f)) ** 2
        y[at : at + len(z)] += unit(z) * g
    return y


def room(y, fall, wet):
    # Sparse decaying early reflections into a short diffuse space.
    t = np.arange(samples(fall)) / R
    impulse = np.random.default_rng(515).normal(size=len(t)) * np.exp(-5 * t / fall)
    impulse[: samples(0.017)] = 0
    impulse = band(impulse, 220, 5600)
    z = signal.fftconvolve(y, impulse)
    z *= wet * rms(y) / rms(z)
    z[: len(y)] += y
    return z


def resonator(d, f0, f1, tau, decay, spectrum, attack=0.002):
    t = np.arange(samples(d)) / R
    phase = np.cumsum(2 * np.pi / R * (f1 + (f0 - f1) * np.exp(-t / tau)))
    return (
        sum(a * np.sin(phase * r) for r, a in spectrum)
        * np.exp(-t / decay)
        * np.minimum(1, t / attack)
    )


def note(d, f, decay):
    return resonator(
        d, f, f, 0.01, decay, [(1, 1), (2.01, 0.26), (3.89, 0.12), (6.1, 0.07)]
    )


def tail(x):
    return x[::-1].copy()


# Actual, individually cut recording regions.
cut = crop("lab_cut", 0.9, 1.22)
cut2 = crop("lab_cut", 3.65, 4.1)
gravity_air = band(crop("mass", 27.91, 29.09), 230, 2400)
gravity_air = tail(gravity_air[-samples(0.68) :])
gravity_air *= np.sin(np.linspace(0, np.pi, len(gravity_air))) ** 1.5
body = crop("lab_strike", 0.56, 0.94)
drop = crop("lab_bolt", 0.68, 1.04)
pull = crop("lab_gravity", 0.16, 2.1)
ray = crop("lab_beam", 0.04, 0.92)
shot = crop("lab_detonate", 0.17, 1.47)
cloth = crop("lab_evade", 0.88, 1.28)
leap = crop("lab_evade", 3.16, 3.55)
box = crop("lab_coffer", 0.72, 1.65)
horn = crop("lab_tell", 1.73, 3.2)
stone = crop("lab_quake", 0.09, 1.65)
glass = crop("ritual", 0, 0.63)
swish = crop("edge", 3.3, 3.76)
rumble = crop("mass", 0, 2.56)
vacuum = orig("void_hum")
weight = resonator(0.52, 146, 56, 0.042, 0.144, [(1, 1), (2, 0.4), (3, 0.22)])
wind = band(cloth, 190, 3600)
coil = field("metal-ringing")


# For Void the source gesture is the instrument. Retain its glide in all three treatments.
def void(dark, detail):
    low = band(vacuum, 35, 135)
    u = low / peak(low)
    overtones = band(0.51 * (2 * u * u - 1) + 0.52 * (4 * u**3 - 3 * u), 126, 505)
    return vacuum - dark * band(vacuum, 1250) + detail * overtones * peak(vacuum)


def build():
    # A: speed, clearly marked leading edges, clipped decays.
    # B: body, weight, mechanically distinct second events.
    # C: minimal foreground, selective tonal reflections.
    yield [
        mix(0.245, (cut, 1, 1.18), (swish, 0.48, 1.4, 0.015), (wind, 0.42, 1.45)),
        mix(
            0.36,
            (field("swing2"), 0.95, 0.86),
            (cut2, 0.65, 0.76, 0.045),
            (cloth, 0.38, 0.9),
        ),
        room(
            mix(
                0.24, (swish, 0.85, 0.85), (cut, 0.38, 1.15), (coil, 0.13, 1.53, 0.055)
            ),
            0.32,
            0.11,
        ),
    ]
    yield [
        mix(
            0.14,
            (field("knifeSlice"), 0.84, 1.47),
            (body, 0.9, 1.45),
            (field("bite-small"), 0.28, 1.2, 0.01),
        ),
        mix(
            0.24,
            (body, 1, 0.95),
            (field("chop"), 0.68, 0.78, 0.008),
            (weight, 0.39),
            (field("plankmedium1"), 0.21, 1.7, 0.02),
        ),
        room(
            mix(
                0.17,
                (field("metallight1"), 0.7, 1.66),
                (field("punchmedium1"), 0.88, 1.08),
                (note(0.12, 780, 0.027), 0.2),
            ),
            0.24,
            0.105,
        ),
    ]
    yield [
        mix(
            0.18,
            (drop, 0.18, 1.37),
            (crop("edge", 0.24, 0.56), 0.68, 1.57),
            (cut, 0.75, 1.75),
            (resonator(0.15, 872, 343, 0.022, 0.057, [(1, 1), (2, 0.23)]), 0.37),
        ),
        mix(
            0.23,
            (field("Bow"), 0.36, 1.27),
            (crop("arc", 1.979, 2.38), 0.83, 1.45),
            (drop, 0.34, 0.78, 0.011),
            (weight, 0.5, 1.71),
        ),
        room(
            mix(
                0.155,
                (drop, 0.3, 0.9),
                (note(0.14, 885, 0.049), 0.43),
                (glass, 0.2, 2.2, 0.008),
                (cut, 0.38, 1.56),
            ),
            0.17,
            0.085,
        ),
    ]
    yield [
        mix(0.83, (void(0.31, 0.19), 1), (gravity_air, 0.49, 2.1, 0.01)),
        mix(
            1.02,
            (void(0.66, 0.34), 0.85),
            (pull, 1.08, 1.24, 0.01),
            (gravity_air, 0.56, 1.43),
            (tail(wind), 0.33, 1.4, 0.061),
        ),
        room(
            mix(
                0.96,
                (void(0.95, 0.39), 0.72),
                (tail(band(pull, 165, 1900)[: samples(0.44)]), 0.62, 1.33),
                (note(0.59, 184, 0.17), 0.21, 1, 0.25),
            ),
            0.43,
            0.09,
        ),
    ]
    beam = resonator(
        0.62, 492, 322, 0.12, 0.29, [(1, 1), (2.005, 0.34), (3.98, 0.16)], 0.014
    )
    yield [
        mix(0.53, (ray, 1, 1.23), (beam, 0.33, 1.15), (field("glasslight0"), 0.2, 2)),
        mix(
            0.76,
            (ray, 1, 0.76),
            (orig("laser_fire"), 0.43, 0.82),
            (body, 0.37, 1.12),
            (beam, 0.4, 0.65),
        ),
        room(
            mix(
                0.59,
                (beam, 0.22, 0.93),
                (note(0.6, 624, 0.18), 0.28, 0.96, 0.04),
                (field("sword-unsheathe2"), 0.56, 1.32),
                (ray, 0.53, 0.9),
            ),
            0.39,
            0.13,
        ),
    ]
    yield [
        mix(
            0.66,
            (shot, 1, 1.52),
            (field("field_crack"), 0.51, 1.25),
            (field("field_pebble2"), 0.21, 1.72, 0.09),
        ),
        mix(
            1.16,
            (shot, 1, 0.85),
            (field("field_blast1"), 0.68, 0.87, 0.018),
            (weight, 0.69),
            (field("field_rubble"), 0.36, 1.18, 0.16),
        ),
        room(
            mix(
                0.59,
                (shot, 0.87, 1.25),
                (field("glassheavy0"), 0.48, 1.26, 0.055),
                (field("stone01"), 0.26, 0.88, 0.12),
            ),
            0.7,
            0.24,
        ),
    ]
    yield [
        mix(0.22, (leap, 1, 1.28), (cut, 0.35, 1.8, 0.008)),
        mix(
            0.35,
            (cloth, 1, 0.97),
            (field("clothBelt"), 0.57, 0.82),
            (field("dropLeather"), 0.52, 1.26, 0.12),
        ),
        room(
            mix(
                0.3,
                (wind, 1, 0.92),
                (tail(wind), 0.46, 1.37),
                (glass, 0.12, 1.25, 0.09),
            ),
            0.36,
            0.16,
        ),
    ]
    yield [
        mix(
            0.72,
            (box, 1, 1.52),
            (field("coin2"), 0.51, 1.56, 0.14),
            (glass, 0.56, 1.19, 0.25),
        ),
        mix(
            1.24,
            (box, 0.95, 0.93),
            (crop("foley", 0.62, 1.42), 0.45, 0.85, 0.16),
            (body, 0.45, 0.65, 0.59),
            (field("handleCoins"), 0.31, 1, 0.63),
        ),
        room(
            mix(
                0.97,
                (field("metalLatch"), 0.67, 0.9),
                (field("woodlight1"), 0.51, 0.91, 0.165),
                (note(0.7, 522, 0.22), 0.29, 1, 0.24),
                (note(0.6, 781, 0.19), 0.26, 1, 0.42),
            ),
            0.55,
            0.18,
        ),
    ]
    yield [
        mix(
            0.79,
            (horn, 0.63, 1.1),
            (field("bellheavy1"), 0.62, 1.28),
            (note(0.4, 587, 0.12), 0.44, 1, 0.19),
        ),
        mix(
            0.94,
            (horn, 1, 0.58),
            (field("metalheavy0"), 0.51, 0.76),
            (rumble, 0.4, 1.33, 0.012),
        ),
        room(
            mix(
                0.74,
                (field("bellheavy1"), 1, 0.68),
                (note(0.6, 293, 0.23), 0.23),
                (note(0.42, 310, 0.17), 0.34, 1, 0.14),
            ),
            0.49,
            0.18,
        ),
    ]
    yield [
        mix(
            0.78,
            (stone, 0.91, 1.38),
            (field("field_crack"), 0.62, 1.02),
            (weight, 0.48, 1.25),
        ),
        mix(
            1.28,
            (stone, 1, 0.79),
            (rumble, 0.69, 1.16, 0.038),
            (field("field_fall1"), 0.4, 0.89, 0.16),
            (weight, 0.7, 0.87),
        ),
        room(
            mix(
                0.73,
                (field("mining1"), 0.67, 0.67),
                (stone, 0.74, 1.12),
                (field("field_pebble1"), 0.33, 0.87, 0.2),
                (note(0.55, 79, 0.16), 0.49),
            ),
            0.89,
            0.26,
        ),
    ]


assets = {}
paths = dest / "Audio"
paths.mkdir()


def pack(id, x):
    payload = x if isinstance(x, bytes) else np.rint(x * 32767).astype("<i2").tobytes()
    with wave.open(str(paths / (id + ".wav")), "wb") as f:
        f.setparams((1, 2, R, 0, "NONE", ""))
        f.writeframes(payload)
    assets[id] = base64.b64encode(payload).decode("ascii")


for k, versions in zip(keys, build(), strict=True):
    processed = []
    for x in versions:
        y = band(x, 38, 15100)
        y = np.tanh(y * 1.15 / peak(y))
        y[:46] *= np.linspace(0, 1, 46)
        y[-560:] *= np.linspace(1, 0, 560)
        processed.append(y)
    items = [orig(k)] + processed
    target = min(0.177, min(0.85 * strength(x) / peak(x) for x in items))
    for index, x in enumerate(items):
        pack(k + str(index), x * target / strength(x))
for i, k in enumerate(
    ["enemy_death_charger", "enemy_death_needle", "enemy_death_swarmer", "enemy_fire"]
):
    x = orig(k)
    pack("foe" + str(i), x * 0.085 / strength(x))
score = read(repo / "assets/audio/music/iron.ogg")[samples(1) : samples(13)].copy()
score[: samples(0.22)] *= np.linspace(0, 1, samples(0.22))
score[-samples(0.68) :] *= np.linspace(1, 0, samples(0.68))
pack("score", score * 0.032 / rms(score))
for p in paths.glob("*.wav"):
    with wave.open(str(p)) as f:
        x = np.frombuffer(f.readframes(f.getnframes()), "<i2") / 32768
    assert rms(x) > 0.003 and peak(x) < 0.93, p
    mp3 = p.with_suffix(".mp3")
    subprocess.run(
        [
            ff,
            "-v",
            "error",
            "-n",
            "-i",
            str(p),
            "-codec:a",
            "libmp3lame",
            "-q:a",
            "2",
            str(mp3),
        ],
        check=True,
    )
    assert abs(len(x) - len(read(mp3))) < 1200
assert len(set(assets.values())) == 45
for filename in ("index.html", "lab.css", "lab.js"):
    (dest / filename).write_bytes((here / filename).read_bytes())
(dest / "audio.js").write_text("const pcm=" + json.dumps(assets), encoding="utf8")
