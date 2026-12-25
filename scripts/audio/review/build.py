import hashlib
import json
import math
import random
import re
import subprocess
import sys
import wave
from concurrent.futures import ThreadPoolExecutor
from functools import lru_cache
from pathlib import Path

import imageio_ffmpeg as ff
import numpy as np
from scipy import signal as sig

R = 44100
repo = Path(__file__).resolve().parents[3]
src = Path(sys.argv[1]).resolve()
out = Path(sys.argv[2]).resolve()
if repo in out.parents or out == repo or src == out:
    raise ValueError(
        "Use a separate review folder outside the game and source recordings"
    )
here = Path(__file__).parent
exe = ff.get_ffmpeg_exe()


def wav(path, x):
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as f:
        f.setparams((1 if x.ndim == 1 else 2, 2, R, 0, "NONE", ""))
        f.writeframes(np.rint(np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def load(path):
    if path.suffix == ".ogg":
        return np.frombuffer(
            subprocess.check_output(
                [
                    exe,
                    "-loglevel",
                    "error",
                    "-i",
                    str(path),
                    "-ar",
                    str(R),
                    "-ac",
                    "2",
                    "-f",
                    "f32le",
                    "-",
                ]
            ),
            "<f4",
        ).reshape(-1, 2)
    with wave.open(str(path), "rb") as f:
        assert f.getsampwidth() == 2
        x = (
            np.frombuffer(f.readframes(f.getnframes()), "<i2")
            .reshape(-1, f.getnchannels())
            .astype("f")
            / 32768
        )
        if f.getframerate() != R:
            x = sig.resample_poly(x, R, f.getframerate(), axis=0)
        return x.squeeze()


def raw(name):
    return load(next((src / name).glob("*.wav")))


def filt(x, hz, mode="high"):
    return sig.sosfilt(sig.butter(2, hz, mode, fs=R, output="sos"), x, axis=0).astype(
        "f"
    )


def peak(x):
    return max(1e-8, np.max(abs(x)))


def db(x):
    return 20 * np.log10(max(1e-8, x))


def gain(v):
    return 10 ** (v / 20)


def rms(x):
    return max(1e-8, np.sqrt(np.mean(x * x)))


def level(x):
    # Strongest 100 ms of a transient, integrated for longer beds.
    y = filt(x, 80)
    y += 0.5 * filt(y, 1600)
    if len(x) > R * 4:
        return db(rms(y))
    w = min(len(y), 4410)
    z = np.cumsum(np.pad(y * y, (1, 0)), dtype=float)
    return db(np.sqrt(np.max(z[w:] - z[:-w]) / w))


def n(t):
    return round(R * t)


# Each mark is an actual region of a reviewed recording, followed by playback rate.
marks = {}


def bank(file, s):
    for line in s.strip().splitlines():
        key, a, b, *rate = line.split()
        marks[key] = (file, float(a), float(b), float(rate[0]) if rate else 1)


bank(
    "steel",
    """
coins 0 1.7
air 1.97 3.2 1.32
throw 3.98 4.65 1.7
thud 5.99 6.75
whirl 8 9.84 1.2
draw 9.99 10.96
clang 11.88 12.93
tear 13.97 15
puff 15.99 16.56 1.28
crunch 14.01 14.54 .81
crack 17.97 18.39 1.22
splinter 17.97 19.34
stone 19.99 20.86
shield 21.97 22.83
smash 23.97 24.9 .88
blade 11.67 12.61 .87
""",
)
bank(
    "arc",
    """
twang .15 1.35 1.7
shot 1.98 2.71
zap 2.98 4.24 1.8
squish 4.73 5.66
glass 5.98 7.33
vacuum 10.9 12.2
rail 12.49 13.92 1.29
dart 16.02 16.85 1.47
wave 20.55 21.93 1.15
star 22.1 23.96
rise 24.1 25.94
spray 26 26.95
""",
)
bank(
    "foley",
    """
pop 0 .25
creak .63 1.75
latch 1.99 2.42
ping 4 5.32
tile 7.97 8.19 1.35
wood 8.73 8.97 .78
gold 9.97 10.52 1.21
clasp 11.04 11.37
slam 15.98 16.56 .72
pulse 19.99 21.68
lock 22 22.69
spark 23.86 26.6
""",
)
bank(
    "mass",
    """
quake 0 2.62
thunder 2.96 5.81
grind 5.98 8.8
cannon 11.99 14.19 1.25
boom 14.99 17.45
blast 17.99 19.8
debris 18.42 19.9
burst 20.94 22.72
steam 23.96 25.65
rumble 26.97 27.96
rush 27.95 29.07 1.38
wind 30.1 32.4
howl 31.52 34.21
""",
)
bank(
    "omen",
    """
gong 0 2.96
brass 2.99 4.34 1.17
horn 4.42 5.95 .86
hive 6.19 8.97
metal 8.99 10.91
drum 11.95 14.21
gear 14.99 16.23 1.4
bell 17.39 19.3 .68
tide 21.1 22.8
beam 22.54 24.85
clock 26.98 27.3
tap 30 30.4
crystal 33.44 35.99
roar 35.98 38.41
""",
)
bank(
    "wild",
    """
growl 0 1.03 .78
dirt 1.95 2.92
wing 4 4.96
bark 5.96 6.49 .72
squeak 9.99 10.34 1.23
tick 12 12.25
shell 13.98 14.36
cloth 15.99 16.43
rattle 17.99 18.42
grit 20 22.82
string 26.54 27.27
""",
)
bank(
    "ritual",
    """
chime 0 .7
charm .72 1.55
pluck 2.98 3.64
harp 5.99 8.66
low 8.99 9.81
hum 12.25 14.83
portal 18.14 21.68
shimmer 23.99 26.42
bass 26.98 28.84
whisper 29.88 31.55
dust 32.97 35.63
""",
)
bank(
    "edge",
    """
zip .27 .55 1.25
swipe 3.34 3.76 .88
whip 6.56 6.89 .79
""",
)
bank("coil", "coil 1.02 6.37 .67\nray 2.17 4.9 .36\nhiss .1 4.21")
bank("flame", "flare .13 1.73 1.5\nfire 1.19 6.27")
bank("liquid", "water .28 2.94\nsplash .31 1.18\ndrop 3.23 3.38")
bank("bow", "snap .14 .35\nsnap2 3.25 3.41\nsnap3 5.94 6.14")
bank("chain", "chain .25 1.06\nsteel .48 1.08\nring 5.11 6.18")
bank("crush", "punch .37 .63\npunch2 2.62 2.91\npunch3 5.11 5.4")
aliases = {
    "break": "splinter",
    "rip": "tear",
    "suck": "vacuum",
    "rock": "stone",
    "shatter": "glass",
    "shard": "glass",
    "sparkle": "shimmer",
    "edge": "draw",
}


@lru_cache(None)
def mono(k):
    return raw(k).mean(axis=1)


@lru_cache(None)
def piece(key):
    k, a, b, p = marks[aliases.get(key, key)]
    y = mono(k)[n(a) : n(b)].copy()
    if key == "suck":
        y = y[::-1]
    if key == "edge":
        y = y[n(0.047) :]
    if key == "shard":
        y = y[n(0.19) :]
    if key == "shatter":
        p *= 0.68
    if key == "rock":
        p *= 0.63
    if key == "sparkle":
        p *= 1.6
    if key == "rip":
        p *= 0.71
    y = filt(y, 42)
    idx = np.where(abs(y) > peak(y) * 0.045)[0]
    return y[max(0, idx[0] - 140) :], p


def cross(x, L):
    a = np.linspace(0, np.pi / 2, L).reshape((-1,) + (1,) * (x.ndim - 1))
    return np.concatenate([x[L:-L], x[-L:] * np.cos(a) + x[:L] * np.sin(a)]).astype("f")


def music(k):
    x = filt(raw("score_" + k), 34)
    # Search for a return to the opening rhythm and harmony, skipping title attacks.
    y = x.mean(axis=1)
    w = 2205
    p = (
        np.abs(
            np.fft.rfft(y[: len(y) // w * w].reshape(-1, w) * np.hanning(w), axis=1)
        )[:, :140]
        ** 0.6
    )
    p = p / (1e-5 + np.linalg.norm(p, axis=1)[:, None])
    scores = []
    for a in range(10, 110, 5):
        for b in range(1050, 1210):
            scores.append(((p[a : a + 45] * p[b : b + 45]).sum(), a * w, b * w))
    _, i, j = max(scores)
    t = n(0.55)
    u = y[i : i + t]
    arr = y[j - 2205 : j + t + 2205]
    off = int(np.argmax(sig.correlate(arr, u, mode="valid"))) - 2205
    y = cross(x[i : j + off + t], t)
    return y * min(gain(-21) / rms(y), 0.84 / peak(y))


def ambience(k):
    x = filt(raw("bed_" + k), 52)
    y = cross(x[n(0.15) : n(17.7)], n(2))
    return y * min(gain(-28) / rms(y), 0.58 / peak(y))


def sustain(k, layers):
    y = np.zeros(n(2.4))
    rates = {
        "laser_loop": (0.79, 0.92),
        "prism_ray": (1.42, 0.84),
        "lance_draw": (0.71, 1.08),
        "heat_hiss": (0.8, 0.86),
        "prox_item": (0.67, 0.54),
        "prox_chest": (0.53, 0.61),
        "prox_enemy": (0.54, 0.65),
        "prox_crack": (0.56, 0.76),
    }
    for j, key in enumerate(layers):
        x, p = piece(key)
        speed = p * rates[k][j]
        inds = np.arange(len(y)) * speed
        z = np.interp(inds, np.arange(len(x)), x, period=len(x))
        if max(inds) >= len(x):
            z = np.interp(np.linspace(0, len(x) - 1, len(y)), np.arange(len(x)), x)
        if k in ("prism_ray", "laser_loop", "lance_draw"):
            # Prevent a steady narrow-band buzz from masking the repeating attacks.
            if key == "hum":
                z = filt(z, 620, "low")
            z *= 0.82 + 0.18 * np.sin(np.arange(len(z)) * 2 * np.pi * (5.2 + j) / R)
        y += (
            z
            / rms(z)
            * (
                [1, 0.27][j]
                if k in ("laser_loop", "prism_ray", "prox_item")
                else [1, 0.52][j]
            )
        )
    y = cross(y, n(0.4))
    return y * min(0.65 / peak(y), gain(-22) / rms(y))


def effect(k, cat, layers, secs, take, repeat):
    death = cat == "Enemy deaths"
    boss = cat == "Bosses"
    hit = cat == "Impacts"
    player = cat == "Player attacks"
    rng = random.Random(k + str(take))
    rand = rng.uniform
    duration = secs * (0.59 if death else 0.78 if repeat else 1)
    m = n(duration)
    y = np.zeros(m)
    offset = {
        "blade_spin": [0, 0.016, 0.105, 0.17],
        "chest_open": [0, 0.12, 0.34],
        "boss_telegraph_clockwork_judge": [0, 0.13, 0.31, 0.52],
        "boss_telegraph_twin_wardens": [0, 0.04, 0.32],
        "boss_death": [0, 0.29, 0.72, 1.26],
        "boss_phase": [0, 0.22, 0.46],
        "skill_lunge_cleave": [0, 0.01, 0.14, 0.15],
        "boss_telegraph_siege_engine": [0, 0.09, 0.38],
        "boss_telegraph_hive_lens": [0, 0.03, 0.35],
        "boss_telegraph_tidecaller": [0, 0.035, 0.28],
        "combo_unlock": [0, 0.12, 0.36],
        "final_altar": [0, 0.72, 1.12],
        "player_death": [0, 0.08, 0.18],
        "portal_open": [0, 0.055, 0.54],
        "deep_portal_open": [0, 0.14, 0.77],
        "altar_open": [0, 0.02, 0.4],
        "arrival_altar": [0, 0.03, 0.83],
        "dash_refund": [0, 0.03, 0.18],
        "shop_buy": [0, 0.09, 0.02],
        "shop_open": [0, 0.11, 0.21],
        "shrine_blood": [0, 0.04, 0.17],
        "gamble_win": [0, 0.03, 0.24],
        "ui_confirm": [0, 0.029],
        "ui_back": [0, 0.017],
        "boss_judge_echo": [0, 0.043, 0.01],
    }
    for j, key in enumerate(layers):
        if take > 1 and key in ("snap", "punch"):
            key += str(2 + take % 2)
        x, speed = piece(key)
        speed *= rand(0.92, 1.08) if take != 1 else rand(0.975, 1.025)
        if boss:
            speed *= 0.86
        if death:
            speed *= rand(1.04, 1.32)
        if k == "blade_slash_3":
            speed *= 0.83
        if k == "blade_slash_2":
            speed *= 1.14
        if k in ("bolt_fire", "bolt_hit", "wisp_hit", "seekers_hit", "shard_collect"):
            speed *= 1.36
        if key in (
            "vacuum",
            "wave",
            "portal",
            "beam",
            "rise",
            "tide",
            "air",
            "howl",
            "crystal",
            "chain",
            "draw",
            "whip",
            "swipe",
            "zip",
        ):
            # Preserve the apex of a whoosh even in a short action slot.
            pos = np.argmax(abs(x))
            if pos / speed > 0.38 * m:
                x = x[max(0, pos - int(0.32 * m * speed)) :]
        wait = (
            offset[k][j]
            if k in offset
            else j * min(0.011 if hit or player else 0.097, duration * 0.064)
        )
        at = n(wait * rand(0.83, 1.15))
        if speed > 1.08:
            x = filt(x, 19000 / speed, "low")
        z = np.interp(
            np.arange(min(m - at, int(len(x) / speed))) * speed, np.arange(len(x)), x
        )
        assert len(z) > 10, (k, key)
        a = min(
            len(z) // 6,
            50 if key not in ("wave", "vacuum", "air", "portal", "howl") else 440,
        )
        z[:a] *= np.linspace(0, 1, a)
        fade = max(
            4,
            int(
                len(z)
                * (0.47 if death or repeat or key in ("coil", "zap", "steam") else 0.28)
            ),
        )
        z[-fade:] *= np.linspace(1, 0, fade) ** 1.6
        # Match layers by both energy and transient strength.
        weight = [0, -3.3, -6.2, -7.2][j] + rand(-1.6, 1.6)
        if repeat and j == 0:
            weight -= 4
        if key in (
            "coil",
            "zap",
            "hiss",
            "glass",
            "ping",
            "sparkle",
            "shatter",
            "tick",
            "bell",
        ):
            weight -= 2.2
        y[at : at + len(z)] += z * gain(weight) / (peak(z) * 0.5 + rms(z) * 2.8)
    if k in ("arrival_altar", "final_altar"):
        apex = n(2.30 if k == "arrival_altar" else 2.23)
        intro, _ = piece("portal")
        y[:apex] += (
            np.interp(
                np.linspace(0, len(intro) - 1, apex), np.arange(len(intro)), intro
            )
            / peak(intro)
            * np.linspace(0.08, 0.72, apex)
        )
        y /= peak(y) * 3
        strike, _ = piece("gong" if k == "arrival_altar" else "thunder")
        q = int(np.argmax(abs(strike[: n(0.2)])))
        length = min(len(strike), m - apex + q)
        y[apex - q : apex - q + length] += (
            strike[:length] / peak(strike) * np.linspace(1, 0, length) ** 1.4
        )
    # Early reflections. Very short tails for contacts and rapid volleys.
    dry = y.copy()
    for delay, vol in (
        (0.013, 0.105),
        (0.026, -0.074),
        (0.047, 0.06),
        (0.081, 0.036),
        (0.127, 0.024),
    ):
        q = n(delay * rand(0.87, 1.17))
        if q < m:
            y[q:] += dry[:-q] * vol * (1.9 if boss else 0.6 if hit or death else 1)
    y = filt(y, 115 if death else 43 if boss else 62)
    if death or cat == "Enemies":
        y = filt(y, 5600 if death else 8000, "low")
    y[-min(m // 4, n(0.035)) :] *= np.linspace(1, 0, min(m // 4, n(0.035)))
    y = np.tanh(y / peak(y) * 1.46)
    target = (
        -19
        if death
        else -16
        if cat == "Enemies" or repeat
        else -12
        if player or hit or boss
        else -14
    )
    y *= min(gain(target - level(y)), gain(-1.6) / peak(y))
    if k in ("arrival_altar", "final_altar"):
        delta = apex - int(np.argmax(abs(y)))
        y = np.roll(y, delta)
        if delta > 0:
            y[:delta] = 0
        if delta < 0:
            y[delta:] = 0
        y[:500] *= np.linspace(0, 1, 500)
        y[-1200:] *= np.linspace(1, 0, 1200)
    return y


def config(k):
    txt = (repo / "data/audio/cues" / f"{k}.tres").read_text()
    d = dict(re.findall(r'^(\w+) = &?"?([^"\n]+)', txt, re.MULTILINE))
    return {
        "bus": d["bus"],
        "db": float(d["volume_db"]),
        "group": d.get("voice_group", k),
        "voices": int(d.get("max_voices", 3)),
        "gap": float(d.get("cooldown_s", 0.03)),
        "repeats": int(d.get("repeat_takes", 0)),
        "duck": d.get("duck") == "true",
    }


def parse():
    for line in (here / "recipes.txt").read_text(encoding="utf8").splitlines():
        if line.startswith("#"):
            cat = line[1:]
        else:
            k, use, layers = line.split("|")
            yield k, cat, use, layers.split()


tracks = json.loads((here / "tracks.json").read_text(encoding="utf8"))
sounds = json.loads((repo / "assets/audio/manifest.json").read_text())["sounds"]


def render():
    rendered = set()
    for k, cat, use, layers in parse():
        if cat == "Protected":
            continue
        conf = config(k)
        items = [s for s in sounds if s.get("cue_id", s["id"]) == k]
        for j, s in enumerate(items):
            loop = s["loop"]
            repeat = j >= len(items) - conf["repeats"]
            y = (
                sustain(k, layers)
                if loop
                else effect(k, cat, layers, s["seconds"], j + 1, repeat)
            )
            wav(out / "WAV" / s["kind"] / (s["id"] + ".wav"), y)
            rendered.add(s["id"])
    assert len(rendered) == 381
    for k in tracks["beds"]:
        wav(out / "WAV" / "ambience" / (k + ".wav"), ambience(k))
    for k in tracks["music"]:
        wav(out / "WAV" / "music" / (k + ".wav"), music(k))


def name(k):
    return k.replace("_", " ").title().replace("Ui ", "UI ").replace(" Hp ", " HP ")


def scenes(catalog):
    # Fixed local auditions, independent of the engine, with identical requested events on both sides.
    byid = {r["id"]: r for r in catalog}
    for mode, title in enumerate(
        ["Gatekeeper rush", "Held fire", "Arsenal circuit", "Reward room"]
    ):
        events = []

        def play(t, *keys, events=events):
            for key in keys:
                events.append((t, key))

        if mode < 2:
            for j in range(90):
                play(
                    0.1 + j * 0.104,
                    [
                        "enemy_death_charger",
                        "enemy_death_swarmer",
                        "enemy_death_warden",
                        "enemy_death_ice_crab",
                        "enemy_death_lens_drone",
                    ][j % 5],
                )
                if j % 2 == 0:
                    play(0.12 + j * 0.104, "enemy_fire")
                if j % 11 == 0:
                    play(0.19 + j * 0.104, "charge_windup")
            for t in (1.45, 5.75):
                play(t, "boss_telegraph", "boss_telegraph_gatekeeper")
                play(t + 0.96, "gate_slam")
                play(t + 0.76, "dash")
            if mode == 0:
                for t in (0.2, 1.66, 3.21, 4.7, 6.42, 8):
                    for j in range(3):
                        play(t + 0.29 * j, "blade_slash_" + str(j + 1))
                        play(
                            t + 0.29 * j + 0.11,
                            ["blade_hit", "armor_hit", "rock_hit"][j],
                        )
                play(4.29, "hit_taken")
            else:
                for j in range(80):
                    play(0.08 + j * 0.115, "bolt_fire")
                    play(0.157 + j * 0.115, "bolt_hit")
            play(9.56, "chest_open")
            play(10.47, "item_pickup")
        elif mode == 2:
            for j, (shot, hit) in enumerate(
                [
                    ("bolt_fire", "bolt_hit"),
                    ("scatter_fire", "armor_hit"),
                    ("blade_spin", "blade_hit"),
                    ("laser_fire", "laser_hit"),
                    ("lance_release", "lance_hit"),
                    ("bomb_throw", "bomb_blast"),
                    ("glaive_throw", "glaive_hit"),
                    ("wave_fire", "wave_hit"),
                    ("seekers_fire", "seekers_hit"),
                    ("void_hum", "void_hit"),
                    ("rune_eclipse", "rune_hit"),
                    ("wisp_cast", "wisp_hit"),
                ]
            ):
                play(0.12 + j * 1.17, shot)
                if shot == "wisp_cast":
                    play(0.12 + j * 1.17 + 0.18, "wisp_fire")
                play(0.12 + j * 1.17 + 0.39, hit)
        else:
            for t, k in enumerate(
                [
                    "dash",
                    "container_break",
                    "shard_collect",
                    "chest_open",
                    "item_pickup",
                    "shop_open",
                    "shop_buy",
                    "fountain_heal",
                    "portal_open",
                ]
            ):
                play(0.14 + t, k)
        length = n(14.4 if mode == 2 else 11.6)
        for side in ("a", "b"):
            proposal = side == "b"
            result = np.zeros((length, 2))
            active = {}
            recent = {}
            count = {}
            kills = 0
            next_death = 0
            duck = np.zeros(length)
            streams = []
            for t, k in sorted(events):
                r = byid[k]
                g = r["group"]
                death = r["cat"] == "Enemy deaths"
                alive = [v for v in active.get(g, []) if v > t]
                gap = t - recent.get(k, -2)
                if gap < r["gap"] or len(alive) >= (
                    1 if proposal and death else r["voices"]
                ):
                    continue
                if proposal and death and t < next_death:
                    continue
                if death:
                    kills += 1
                    next_death = t + 0.32
                recent[k] = t
                takes = r["takes"]
                split = len(takes) - r["repeats"]
                choose = takes[split:] if gap < 0.26 and r["repeats"] else takes[:split]
                count[k] = count.get(k, 0) + 1
                x = load(out / choose[(count[k] - 1) % len(choose)][side]["path"])
                i = n(t)
                x = x[: length - i]
                active[g] = alive + [t + len(x) / R]
                if r["duck"]:
                    duck[i : i + len(x)] = 1
                v = r["db"]
                if len(takes) > 1 and k != "hit_taken" and r["bus"] == "sfx":
                    v += np.interp(
                        gap, [0.055, 0.32], [-6 if k == "bolt_fire" else -3, 2.5]
                    )
                if proposal:
                    if death:
                        v -= 7
                    elif r["cat"] == "Enemies":
                        v -= 5
                    elif r["cat"] == "Impacts":
                        v += min(6, max(0, -v - 7))
                    elif k == "boss_telegraph":
                        v -= 4
                pan = math.sin(t * 7) * (
                    0.48 if death or r["cat"] == "Enemies" else 0.08
                )
                streams.append((i, x * gain(v), pan, r))
            envelope = sig.lfilter([1 / 2100], [1, -1 + 1 / 2100], duck)
            for i, x, pan, r in streams:
                if r["bus"] == "sfx":
                    dip = -9
                    if proposal:
                        dip = {
                            "Impacts": -3,
                            "Player attacks": -2,
                            "Interactions": -2,
                            "Bosses": 0,
                        }.get(r["cat"], -10)
                    x = x * gain(dip * envelope[i : i + len(x)])
                result[i : i + len(x)] += x[:, None] * np.sqrt([1 - pan, 1 + pan])
            if mode < 2:
                score = load(out / byid["music_iron"]["takes"][0][side]["path"])[
                    :length
                ]
                result += score * gain(-10 - 3.6 * envelope[:, None])
            result *= min(0.84 / peak(result), gain(-22) / rms(result))
            result[-n(0.5) :] *= np.linspace(1, 0, n(0.5))[:, None]
            path = Path("Scenes") / (str(mode) + side + ".wav")
            wav(out / path, result)
            if side == "a":
                row = {
                    "id": "scene_" + str(mode),
                    "name": title,
                    "cat": "Mix tests",
                    "takes": [{}],
                    "use": [
                        "Blade combo, three surfaces, boss warning and a chest under swarm pressure.",
                        "Eighty bolt requests and two boss warnings under the same swarm pressure.",
                        "Bolt, scatter, blade, laser, lance, bomb, glaive, wave, seekers, void, rune and wisps with impacts.",
                        "Dash through props, collect a shard, open a chest, shop, heal and leave.",
                    ][mode],
                    "layers": [],
                    "loop": False,
                    "db": 0,
                    "repeats": 0,
                    "refs": [],
                }
                catalog.append(row)
            row["takes"][0][side] = stats(path)
            row[side + "kills"] = kills


def stats(path):
    x = load(out / path)
    m = np.abs(x)
    if x.ndim == 2:
        m = m.max(1)
    w = len(m) // 250
    peaks = m[: w * 250].reshape(250, w).max(axis=1)
    return {
        "path": path.as_posix(),
        "secs": round(len(x) / R, 3),
        "level": round(float(level(x)), 2),
        "peak": round(float(db(peak(x))), 2),
        "wave": np.rint(peaks / max(peaks) * 100).astype(int).tolist(),
    }


def catalog():
    from shutil import copyfile

    rows = []
    files = list((repo / "src/presentation/audio").glob("*.gd")) + [
        repo / "src/presentation/world_view/altar_stage.gd"
    ]
    lines = [
        (p.name, i, l.strip())
        for p in sorted(files)
        for i, l in enumerate(p.read_text(encoding="utf8").splitlines(), 1)
    ]

    def add(k, cat, use, layers):
        music = cat == "Music"
        locked = cat == "Protected"
        if music:
            items = [
                {
                    "id": k,
                    "kind": "music",
                    "path": f"assets/audio/music/{k}.ogg",
                    "loop": True,
                }
            ]
            cfg = {"db": -4 if k == "menu" else -7, "bus": "music", "repeats": 0}
        else:
            cfg = config(k)
            items = [s for s in sounds if s.get("cue_id", s["id"]) == k]
        takes = []
        for s in items:
            p = Path(s["path"])
            a = Path("Original") / s["kind"] / p.name
            (out / a).parent.mkdir(exist_ok=True, parents=True)
            copyfile(repo / p, out / a)
            if not music:
                assert hashlib.sha256((out / a).read_bytes()).hexdigest() == s["sha256"]
            pair = {"a": stats(a)}
            if not locked:
                b = Path("WAV") / s["kind"] / (p.stem + ".wav")
                pair["b"] = stats(b)
            takes.append(pair)
        ref = []
        shared = []
        for f, i, l in lines:
            if ('"' + k + '"') not in l or music and f != "music_director.gd":
                continue
            if f == "altar_stage.gd" and "MODEL_ID" in l:
                continue
            ref.append(f"{f} · {i}   {l}")
            pattern = re.match(r'(?:WorldReader.KIND_(\w+)|&"(\w+)"):', l)
            if pattern and f not in ("sfx_mixer.gd", "music_director.gd") and not music:
                shared.append(name(pattern[1] or pattern[2]))
        if cat == "Enemy deaths":
            use = "Defeat of " + ", ".join(shared)
        elif shared:
            use += " · " + ", ".join(dict.fromkeys(shared))
        if cat == "Ambience":
            ref = ["audio_director.gd · biome ambience"]
        rows.append(
            dict(
                id="music_" + k if music else k,
                name=name(k),
                cat=cat,
                use=use,
                layers=layers,
                loop=items[0]["loop"],
                takes=takes,
                refs=ref,
                **cfg,
            )
        )

    for row in parse():
        add(*row)
    for k, t in tracks["beds"].items():
        add(k, "Ambience", name(k) + " environment loop", [t])
    for k, (u, title) in tracks["music"].items():
        add(k, "Music", u, [title])
    assert len(rows) == len({r["id"] for r in rows}) == 217
    scenes(rows)
    (out / "catalog.js").write_text(
        "const library=" + json.dumps(rows, ensure_ascii=False, separators=(",", ":")),
        encoding="utf8",
    )
    for f in ["index.html", "studio.css", "studio.js"]:
        if (here / f).exists():
            copyfile(here / f, out / f)


def encode(p):
    d = out / "MP3" / p.relative_to(out / "WAV").with_suffix(".mp3")
    d.parent.mkdir(exist_ok=True, parents=True)
    subprocess.run(
        [
            exe,
            "-loglevel",
            "error",
            "-n",
            "-i",
            str(p),
            "-c:a",
            "libmp3lame",
            "-q:a",
            "2",
            str(d),
        ],
        check=True,
    )
    decoded = subprocess.check_output(
        [
            exe,
            "-loglevel",
            "error",
            "-i",
            str(d),
            "-ac",
            "1",
            "-ar",
            "44100",
            "-f",
            "s16le",
            "-",
        ]
    )
    with wave.open(str(p), "rb") as f:
        assert abs(len(decoded) // 2 - f.getnframes()) < 1200


def check():
    files = list((out / "WAV").rglob("*.wav"))
    assert len(files) == 399
    seen = set()
    for path in files:
        h = hashlib.sha256(path.read_bytes()).digest()
        x = load(path)
        assert h not in seen and 0.001 < rms(x) and peak(x) < 0.90, path
        seen.add(h)
        if path.stem in ("arrival_altar", "final_altar"):
            expected = 2.3 if path.stem == "arrival_altar" else 2.23
            assert abs(np.argmax(abs(x)) / R - expected) < 0.002
        assert path.stem not in ("boss_door_opening", "boss_door_impact")


if __name__ == "__main__":
    if out.exists() and any(out.iterdir()):
        raise FileExistsError("Choose an empty output folder")
    render()
    check()
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(encode, (out / "WAV").rglob("*.wav")))
    catalog()
