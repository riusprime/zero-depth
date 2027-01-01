"""Build the second, self-contained listening round from a Sound Direction Lab export."""

import base64
import json
import subprocess
import sys
import wave
from pathlib import Path

import imageio_ffmpeg
import numpy as np
from scipy import signal

here = Path(__file__).resolve().parent
repo = here.parents[4]
src, first, export, out = [Path(v).resolve() for v in sys.argv[1:]]
if (
    repo in out.parents
    or out in [repo, first, src]
    or (out.exists() and any(out.iterdir()))
):
    raise ValueError("Choose an empty review folder outside the repository")
review = json.loads(export.read_text(encoding="utf-8-sig"))
if review["session"] != "zero-depth-lab-1" or review["baseline"] != "0ba5a804":
    raise ValueError("Expected a v0.14.1 lab export")
R = 44100
ff = imageio_ffmpeg.get_ffmpeg_exe()


def n(t):
    return round(t * R)


def peak(x):
    return np.max(abs(x))


def rms(x):
    return np.sqrt(np.mean(x * x))


def load(p):
    cmd = [
        ff,
        "-v",
        "error",
        "-i",
        str(p),
        "-ac",
        "1",
        "-ar",
        str(R),
        "-f",
        "f32le",
        "-",
    ]
    return np.frombuffer(subprocess.check_output(cmd), "<f4").astype(float)


def cut(x, d, lo=0.03):
    i = np.where(abs(x) > peak(x) * lo)[0][0]
    start = max(0, i - n(0.004))
    return x[start : start + n(d)]


def clip(name, a=0, b=4):
    return cut(load(next((src / name).glob("*.wav")))[n(a) : n(b)], b - a)


def foley(name):
    return cut(load(repo / "scripts/audio/foley" / (name + ".wav")), 2.2)


def band(x, lo=32, hi=15500):
    return signal.sosfilt(
        signal.butter(2, [lo, hi], fs=R, btype="bandpass", output="sos"), x
    )


def strength(x):
    y = band(x, 75) + 0.55 * band(x, 1600)
    w = min(n(0.13), len(y))
    z = np.cumsum(np.r_[0, y * y])
    return np.sqrt(np.max(z[w:] - z[:-w]) / w)


def layer(d, *parts):
    y = np.zeros(n(d))
    for part in parts:
        x, g, s, t = (*part, *[1.0, 0.0][len(part) - 2 :])
        if s > 1:
            x = band(x, 28, 19300 / s)
        i = n(t)
        z = np.interp(
            np.arange(min(len(y) - i, int(len(x) / s))) * s, np.arange(len(x)), x
        )
        f = min(len(z) // 3, n(0.12))
        z[-f:] *= np.cos(np.linspace(0, np.pi / 2, f)) ** 2
        z[:32] *= np.linspace(0, 1, 32)
        y[i : i + len(z)] += z * g / (0.35 * peak(z) + 0.65 * strength(z))
    return y


def room(y, d=0.48, amount=0.13):
    t = np.arange(n(d)) / R
    ir = np.random.default_rng(42).standard_normal(len(t)) * np.exp(-5 * t / d)
    ir[: n(0.027)] = 0
    z = signal.fftconvolve(y, band(ir, 225, 4750))
    z *= rms(y) * amount / rms(z)
    z[: len(y)] += y
    return z


def tone(start, end, d, decay, bend=0.055):
    t = np.arange(n(d)) / R
    a = np.cumsum(end + (start - end) * np.exp(-t / bend)) * 2 * np.pi / R
    return (
        (np.sin(a) + 0.43 * np.sin(2 * a) + 0.20 * np.sin(3 * a))
        * np.exp(-t / decay)
        * np.minimum(1, t / 0.008)
    )


def polish(x):
    y = band(x, 30, 16200)
    y = np.tanh(y / peak(y) * 1.13)
    y[:48] *= np.linspace(0, 1, 48)
    y[-480:] *= np.linspace(1, 0, 480)
    return y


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
saved = {}
profile = {}
for k in keys:
    plan = review["choices"][k]
    j = plan["pick"]
    if type(j) is not int or j not in range(4):
        raise ValueError(k)
    profile[k] = {key: plan[key] for key in ("pick", "gain", "bass", "air")}
    if not all(
        type(plan[q]) is int and -9 <= plan[q] <= 6 for q in ("gain", "bass", "air")
    ):
        raise ValueError(k)
    x = load(first / "Audio" / (k + str(j) + ".wav"))
    for hz, kind in [(180, "bass"), (3300, "air")]:
        coef = np.exp(-2 * np.pi * hz / R)
        low = signal.lfilter([1 - coef], [1, -coef], x)
        x = x + (10 ** (plan[kind] / 20) - 1) * (low if kind == "bass" else x - low)
    saved[k] = x

assets = {}


def add(id, x):
    if not np.all(np.isfinite(x)) or peak(x) > 0.999 or rms(x) < 0.0008:
        raise ValueError(id)
    assets[id] = base64.b64encode(np.rint(32768 * x).astype("<i2").tobytes()).decode()


def compare(k, options, match=None):
    base = saved[k] if k in saved else load(repo / "assets/audio/sfx" / (k + ".wav"))
    versions = [base] + [polish(v) for v in options]
    target = strength(base) if match is None else match
    for i, x in enumerate(versions):
        factor = (
            1 if i == 0 and k in saved else min(0.88 / peak(x), target / strength(x))
        )
        add(k + str(i), x * factor)


for k in ("score", "foe0", "foe1", "foe2", "foe3"):
    add(k, load(first / "Audio" / (k + ".wav")))

# The six A selections stay intact for comparison. Add subtle, event-specific detail.
for k in ["blade_slash_1", "blade_hit", "bolt_fire", "void_hum", "dash", "chest_open"]:
    x = saved[k]
    if k == "blade_slash_1":
        y = x - 0.24 * band(x, 5100) + 0.16 * band(x, 205, 850)
    if k == "blade_hit":
        y = layer(
            0.16,
            (x, 1),
            (band(clip("lab_strike", 0.57, 0.95), 80, 380), 0.26, 1.2, 0.007),
        )
    if k == "bolt_fire":
        y = x - 0.36 * band(x, 3500) + 0.18 * band(x, 190, 500)
    if k == "void_hum":
        y = x + 0.17 * band(x, 60, 205) + 0.2 * band(np.tanh(x * 4), 150, 430)
    if k == "dash":
        y = layer(
            0.24, (x, 1), (band(clip("lab_evade", 0.88, 1.27), 190, 1700), 0.28, 0.97)
        )
    if k == "chest_open":
        y = layer(
            0.79, (x, 1), (band(clip("ii_trade", 0.87), 500, 6700), 0.21, 1.16, 0.19)
        )
    compare(k, [y])
compare("laser_fire", [])

# Two different shapes for each low end. Upper partials also carry weight on small speakers.
blast_body = band(clip("mass", 14.97, 17.45), 60, 340)
stone_body = band(clip("mass", 0.02, 2.45), 51, 305)
boom = band(clip("ii_pressure"), 31, 245)
floor = band(clip("ii_foundation"), 34, 460)
bomb = saved["bomb_blast"]
slam = saved["boss_slam"]
compare(
    "bomb_blast",
    [
        layer(
            1.19,
            (bomb, 1),
            (boom, 0.84, 1.24),
            (blast_body, 0.52, 1.37),
            (tone(133, 52, 0.58, 0.18), 0.64, 1, 0.009),
        ),
        layer(
            1.39,
            (bomb, 1),
            (boom, 1.27, 0.96),
            (blast_body, 1.05, 0.95, 0.012),
            (tone(115, 47, 1.04, 0.34), 1.12, 1, 0.014),
        ),
    ],
)
compare(
    "boss_slam",
    [
        layer(
            1.4,
            (slam, 1),
            (floor, 1.24, 0.94),
            (stone_body, 0.61, 1.06, 0.023),
            (tone(111, 55, 0.74, 0.28), 1.18, 1, 0.04),
        ),
        layer(
            1.57,
            (slam, 1),
            (floor, 1.39, 0.76),
            (stone_body, 0.8, 0.83, 0.016),
            (boom, 0.97, 1.09, 0.1),
            (tone(86, 44, 1.18, 0.43), 1.24),
            (tone(122, 51, 0.87, 0.32), 1.03, 0.96, 0.177),
        ),
    ],
)
call = clip("ii_clarion")
chord = clip("ii_horns")
hunt = clip("ii_hunt")
compare(
    "boss_telegraph",
    [
        room(
            layer(0.57, (band(call, 320, 5200), 0.94, 0.83), (chord, 0.36, 0.78)),
            0.34,
            0.16,
        ),
        layer(
            0.83, (chord, 1, 1.13), (chord, 0.47, 0.86, 0.165), (call, 0.34, 0.64, 0.19)
        ),
        room(layer(0.76, (hunt, 1, 1.68), (chord, 0.54, 0.91, 0.205)), 0.28, 0.12),
    ],
    0.19,
)

# Fresh A / C studies, each with a common material anchor.
frost = clip("ii_ice", 0.71, 1.83)
zap = clip("ii_field")
water = clip("ii_surge", 2.26, 3.8)
glass = clip("ii_shards", 0.167, 0.78)
pulse = clip("ii_spring", 0.055, 0.23)
coins = clip("ii_trade", 0.83, 1.4)
ring = clip("ritual", 0.015, 0.65)
crack = clip("steel", 17.97, 18.55)
compare(
    "frost_nova",
    [
        layer(0.55, (frost, 1, 1.76), (crack, 0.49, 1.11), (water, 0.24, 2.1)),
        room(
            layer(
                0.77,
                (frost, 0.88, 1.16),
                (glass, 0.27, 0.87, 0.084),
                (water, 0.43, 1.63),
            ),
            0.52,
            0.23,
        ),
    ],
    0.157,
)
compare(
    "arc_field",
    [
        layer(
            0.31,
            (zap, 1, 1.67),
            (foley("metalLatch"), 0.28, 1.6),
            (tone(407, 138, 0.21, 0.076), 0.31),
        ),
        room(
            layer(
                0.45,
                (band(zap, 200, 6500), 0.82, 0.97),
                (glass, 0.23, 0.55, 0.084),
                (tone(184, 87, 0.41, 0.13), 0.44),
            ),
            0.4,
            0.15,
        ),
    ],
    0.142,
)
compare(
    "wave_fire",
    [
        layer(
            0.61,
            (water, 1, 2.22),
            (clip("lab_evade", 3.17, 3.56), 0.55, 1.04),
            (tone(106, 64, 0.28, 0.086), 0.4),
        ),
        room(
            layer(
                0.89,
                (water, 1, 1.35),
                (clip("ii_spring", 0.3, 0.75), 0.36, 0.71, 0.24),
                (pulse, 0.17, 0.59, 0.11),
            ),
            0.57,
            0.19,
        ),
    ],
    0.158,
)
compare(
    "rune_eclipse",
    [
        layer(
            0.76,
            (crack, 0.69, 0.79),
            (foley("bellheavy1"), 0.71, 1.32),
            (tone(194, 79, 0.48, 0.126), 0.78),
        ),
        room(
            layer(
                0.97,
                (foley("bellheavy1"), 0.85, 0.85),
                (glass, 0.3, 0.38, 0.068),
                (boom, 0.38, 1.15),
            ),
            0.86,
            0.24,
        ),
    ],
    0.163,
)
compare(
    "shard_collect",
    [
        layer(
            0.175,
            (glass, 0.71, 1.62),
            (coins, 0.5, 2.19),
            (cut(foley("coin2"), 0.085), 0.49, 1.33),
        ),
        room(layer(0.195, (glass, 1, 1.24), (pulse, 0.27, 1.61)), 0.176, 0.09),
    ],
    0.12,
)
compare(
    "shop_buy",
    [
        layer(0.46, (coins, 1, 1.57), (foley("metalLatch"), 0.41, 1.42, 0.155)),
        room(layer(0.55, (coins, 1, 0.95), (ring, 0.27, 0.81, 0.21)), 0.33, 0.115),
    ],
    0.135,
)
compare(
    "fountain_heal",
    [
        layer(
            0.76,
            (pulse, 0.53, 0.74),
            (clip("liquid", 0.24, 1.46), 0.83, 1.68),
            (ring, 0.54, 1.32, 0.11),
        ),
        room(
            layer(
                0.96,
                (clip("ii_spring", 0.3, 1.18), 1, 0.86),
                (pulse, 0.37, 0.67, 0.085),
                (glass, 0.16, 0.53, 0.29),
            ),
            0.73,
            0.23,
        ),
    ],
    0.14,
)
compare(
    "portal_open",
    [
        layer(
            1.28,
            (clip("ritual", 18.98, 21.28), 0.88, 1.81),
            (ring, 0.54, 1.15, 0.22),
            (tone(107, 55, 0.71, 0.17), 0.47),
        ),
        room(
            layer(
                1.66,
                (clip("ritual", 18.17, 20.78), 1, 1.46),
                (glass, 0.21, 0.41, 0.69),
                (band(clip("ii_surge", 1.33, 3.77), 65, 720), 0.44, 1.23),
            ),
            1,
            0.25,
        ),
    ],
    0.154,
)

out.mkdir(parents=True, exist_ok=True)
folder = out / "Audio"
folder.mkdir()
for name, data in assets.items():
    if name.startswith("foe") or name == "score":
        continue
    dest = folder / (name + ".wav")
    payload = base64.b64decode(data)
    with wave.open(str(dest), "wb") as f:
        f.setparams((1, 2, R, 0, "NONE", ""))
        f.writeframes(payload)
    copy = dest.with_suffix(".mp3")
    subprocess.run(
        [
            ff,
            "-v",
            "error",
            "-n",
            "-i",
            str(dest),
            "-c:a",
            "libmp3lame",
            "-q:a",
            "2",
            str(copy),
        ],
        check=True,
    )
    assert abs(len(load(copy)) - len(payload) // 2) < 1200
assert len(assets) == len(set(assets.values())) == 52
(out / "bank.js").write_text(
    "const audioData=" + json.dumps(assets) + ", profile=" + json.dumps(profile) + ";",
    encoding="utf8",
)
for name in ["index.html", "session.js", "session.css"]:
    if (here / name).exists():
        (out / name).write_bytes((here / name).read_bytes())
