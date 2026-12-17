#!/usr/bin/env python3
"""Render Zero Depth sound effects and ambience offline with NumPy.

Run python scripts/audio/generate_sfx.py to write the game files, or pass
--check to reproduce the bank in memory. See foley/README.md for sources.
"""

import argparse
import hashlib
import json
import os
import struct
import sys
import wave
import zlib

import numpy as np

import sound_layers
from form_sounds import ORB_REPEATS

GENERATOR_VERSION = 6
RATE = 44100
SFX_PEAK = 10 ** (-1.0 / 20.0)
AMB_PEAK = 10 ** (-6.0 / 20.0)
AMB_SECONDS = 10.0
LICENCE = (
    "Effects mixed by scripts/audio/generate_sfx.py with CC0 sources by Kenney, artisticdude, TinyWorlds, spookymodem and Assetsmith "
    "(scripts/audio/foley/README.md). Boss door opening and impact supplied by Rius. "
    "Music recorded with CC0 samples from Versilian Studios Chamber Orchestra 2 Community Edition."
)

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_SFX = os.path.join(ROOT, "assets", "audio", "sfx")
OUT_TAKES = os.path.join(ROOT, "assets", "audio", "takes")
OUT_AMB = os.path.join(ROOT, "assets", "audio", "ambience")
MANIFEST = os.path.join(ROOT, "assets", "audio", "manifest.json")

# --- building blocks ---------------------------------------------------------------------------------------------


def rng_for(sound_id):
    return np.random.RandomState(zlib.crc32(sound_id.encode("utf-8")) & 0x7FFFFFFF)


def n_of(seconds):
    return int(round(seconds * RATE))


def s_laser_loop(r):
    """Quiet, phase-matched beam residue while held through the cooldown."""
    n = n_of(2.)
    t = 2*np.pi*np.arange(n)/n
    phase = 326*t + .42*np.sin(14*t)
    core = np.sin(phase + .32*np.sin(phase*3)) + .61*np.sin(phase*2 + 5*t)
    fringe = np.sin(phase*4 + .44*np.sin(76*t)) + .6*np.sin(phase*4 - 9*t)
    return (.21*core + .086*fringe + .44*loop_noise(r, n, 207, 960, .58)) * (
        .86 + .1*np.sin(49*t) + .04*np.sin(7*t)
    )


def s_lance_draw(r):
    """Circular, turbulent rotating field. Pitch and level follow the live charge."""
    n = n_of(2.)
    phase = 2*np.pi*np.arange(n)/n
    roll = .64 + .23*np.sin(phase*14 + .72*np.sin(phase*3)) + .11*np.sin(phase*31)
    throat = loop_noise(r, n, 88, 380, .65)
    halo = loop_noise(r, n, 530, 1620, .45)
    core = sum(np.sin(phase*f + .65*np.sin(phase*7)) for f in (193, 205, 313))
    return roll*(throat + .18*core) + .28*halo*(1-roll)


# --- ambience (seamless loops) -----------------------------------------------------------------------------------


def loop_noise(r, n, lo, hi, tilt=0.0):
    """Noise band-limited to [lo, hi] Hz in the frequency domain: circular, so it loops without a seam."""
    spec = np.fft.rfft(r.normal(0.0, 1.0, n))
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    shape = ((f >= lo) & (f <= hi)).astype(float)
    edge = np.exp(-(((f - lo) / (lo * 0.5 + 1)) ** 2)) * (f < lo) + np.exp(-(((f - hi) / (hi * 0.3 + 1)) ** 2)) * (f > hi)
    shape = np.maximum(shape, edge)
    if tilt:
        shape *= np.where(f > 1, (np.maximum(f, 1.0) / max(lo, 1.0)) ** (-tilt), 0.0)
    y = np.fft.irfft(spec * shape, n)
    return y / (np.max(np.abs(y)) + 1e-9)


def loop_sine(n, cycles, phase0=0.0):
    """A sine with a whole number of cycles over the loop (frequency = cycles / loop length)."""
    return np.sin(2.0 * np.pi * cycles * np.arange(n) / n + phase0)


def cyc(freq):
    """The whole-cycle count nearest to freq Hz over the loop."""
    return max(1, int(round(freq * AMB_SECONDS)))


def loop_echo(x, delay_s, feedback, taps=5):
    """Wrap-around echo: rolls the loop on itself, so the tail of the end lands at the start."""
    y = x.copy()
    g = 1.0
    for k in range(1, taps + 1):
        g *= feedback
        y += g * np.roll(x, n_of(delay_s) * k)
    return y


def drone(n, base, partials, wobble_cycles, wobble_depth):
    out = np.zeros(n)
    for mult, level in partials:
        c = cyc(base * mult)
        lfo = 1.0 + wobble_depth * loop_sine(n, wobble_cycles + int(mult), mult)
        out += level * loop_sine(n, c, mult * 0.7) * lfo
    return out


def a_ruins(r):
    n = n_of(AMB_SECONDS)
    low = drone(n, 55.0, [(1, 1.0), (1.5, 0.5), (2, 0.35), (3, 0.15)], 1, 0.25)
    wind = loop_noise(r, n, 120, 900, 0.5) * (0.55 + 0.45 * loop_sine(n, 2))
    air = loop_noise(r, n, 2500, 6000) * 0.08 * (0.5 + 0.5 * loop_sine(n, 3, 1.0))
    bell = loop_sine(n, cyc(440.0)) * np.maximum(0.0, loop_sine(n, 1, -1.2)) ** 6 * 0.15
    return loop_echo(low * 0.5 + wind * 0.45 + air + bell, 0.37, 0.4)


def a_night_rocks(r):
    n = n_of(AMB_SECONDS)
    cold = drone(n, 73.4, [(1, 0.8), (2, 0.5), (3, 0.3), (4.5, 0.15)], 2, 0.3)
    breath = loop_noise(r, n, 400, 2500, 0.3) * (0.5 + 0.5 * loop_sine(n, 1, 0.5)) * 0.4
    glints = sum(
        loop_sine(n, cyc(f)) * np.maximum(0.0, loop_sine(n, k + 1, k * 1.7)) ** 10 * 0.08
        for k, f in enumerate((1174.7, 1568.0, 1760.0))
    )
    return loop_echo(cold * 0.45 + breath + glints, 0.45, 0.45)


def a_red_canyon(r):
    n = n_of(AMB_SECONDS)
    warm = drone(n, 49.0, [(1, 1.0), (1.01, 0.6), (2, 0.4), (2.5, 0.2), (4, 0.1)], 1, 0.2)
    dust = loop_noise(r, n, 80, 600, 0.8) * (0.6 + 0.4 * loop_sine(n, 1, 2.0)) * 0.55
    hum = loop_sine(n, cyc(196.0)) * (0.5 + 0.5 * loop_sine(n, 3)) * 0.08
    return loop_echo(warm * 0.5 + dust + hum, 0.52, 0.35)


def a_frozen_shore(r):
    """v0.7.5 NB1: a cold shore at night: slow waves washing in under a thin, high wind, a pale drone, and ice
    ticking and creaking now and then."""
    n = n_of(AMB_SECONDS)
    pale = drone(n, 82.4, [(1, 0.7), (2, 0.45), (3, 0.2), (5, 0.08)], 1, 0.25)
    surf = loop_noise(r, n, 150, 1400, 0.6)
    swell = np.maximum(0.0, loop_sine(n, 2, 0.3)) ** 2 * 0.8 + np.maximum(0.0, loop_sine(n, 3, 2.1)) ** 3 * 0.4
    waves = surf * (0.12 + swell) * 0.5
    wind = loop_noise(r, n, 2200, 7000, 0.2) * (0.5 + 0.5 * loop_sine(n, 1, 1.3)) * 0.12
    ticks = sum(
        loop_sine(n, cyc(f)) * np.maximum(0.0, loop_sine(n, k + 2, k * 2.3)) ** 24 * 0.07
        for k, f in enumerate((2093.0, 2637.0, 3136.0))
    )
    creak = loop_noise(r, n, 60, 220, 0.0) * np.maximum(0.0, loop_sine(n, 1, 4.0)) ** 16 * 0.35
    return loop_echo(pale * 0.35 + waves + wind + ticks + creak, 0.61, 0.38)


def a_starfall(r):
    """v0.7.5 NB2: the starry void: a wide, slow-breathing chord of pure partials (a fifth and an octave over a
    low root), a soft airy shimmer, and small high star chimes twinkling in and out, all in a long echo."""
    n = n_of(AMB_SECONDS)
    chord = drone(n, 65.4, [(1, 0.7), (1.5, 0.45), (2, 0.4), (3, 0.18), (4, 0.1)], 1, 0.35)
    breath = 0.55 + 0.45 * loop_sine(n, 1, 0.9)
    shimmer = loop_noise(r, n, 3000, 9000, 0.1) * (0.4 + 0.6 * np.maximum(0.0, loop_sine(n, 2, 0.4))) * 0.06
    void = loop_noise(r, n, 40, 160, 0.0) * 0.18
    chimes = sum(
        loop_sine(n, cyc(f)) * np.maximum(0.0, loop_sine(n, k + 2, k * 1.9)) ** 30 * 0.09
        for k, f in enumerate((1318.5, 1567.98, 1975.53, 2349.32))
    )
    return loop_echo(chord * breath * 0.4 + shimmer + void + chimes, 0.73, 0.5)


PROX_SECONDS = 2.0


def prox_cycles(freq):
    """The whole-cycle count nearest to freq Hz over a PROX_SECONDS loop."""
    return max(1, int(round(freq * PROX_SECONDS)))


def s_prox_item(r):
    """Proximity placeholder (docs/audio/PROXIMITY_SOUNDS.md): a ground item's soft glimmer, 2 s loop. Four high
    pure partials, each fading in and out on its own whole-cycle swell, so small chimes seem to twinkle."""
    n = n_of(PROX_SECONDS)
    out = np.zeros(n)
    for k, f in enumerate((1318.5, 1760.0, 2093.0, 2637.0)):
        swell = np.maximum(0.0, loop_sine(n, k + 1, k * 1.7)) ** 3
        out += loop_sine(n, prox_cycles(f), k * 0.9) * swell * (0.5 - 0.08 * k)
    return out + loop_noise(r, n, 4000, 9000, 0.0) * 0.015


def s_prox_chest(r):
    """Proximity placeholder: a chest or altar's low hum, 2 s loop: a 98 Hz root with a fifth and an octave and a
    slow breathing swell."""
    n = n_of(PROX_SECONDS)
    breath = 0.75 + 0.25 * loop_sine(n, 1)
    hum = sum(a * loop_sine(n, prox_cycles(f), i) for i, (f, a) in enumerate(((98.0, 0.6), (147.0, 0.3), (196.0, 0.25), (392.0, 0.06))))
    return hum * breath


def s_prox_crack(r):
    """Proximity placeholder: a cracked wall's stone rumble, 2 s loop: low band-limited noise with a slow grind and a
    sub tone."""
    n = n_of(PROX_SECONDS)
    grind = 0.7 + 0.3 * loop_sine(n, 3, 0.4)
    rumble = loop_noise(r, n, 30, 200, 0.3) * grind
    return rumble * 0.8 + loop_sine(n, prox_cycles(48.0)) * 0.3


def s_prox_enemy(r):
    """A low breath under close enemies. Wrap both exhalations across the loop."""
    n = n_of(PROX_SECONDS)
    out = loop_noise(r, n, 98, 420, .68) * (.23 + .11 * loop_sine(n, 2))
    for voice, pitch, at in [("mnstr7", .57, .19), ("wolfman", .45, 1.23)]:
        m = sound_layers.Mix(r, 1.09, 0)
        m.bloom(voice, .43, pitch, .014, 1.05)
        m.rush(.57, .02, .89, 460, 147, .29)
        out += np.roll(np.pad(m.x, (0, n - len(m.x))), n_of(at))
    return out


def s_heat_hiss(r):
    """Placeholder (docs/audio/PROXIMITY_SOUNDS.md): the soft steam hiss of a hero running too hot, 2 s loop: airy noise
    between 2.5 and 8 kHz breathing slowly, with a faint low body under it. The game raises its volume and pitch with
    the heat."""
    n = n_of(PROX_SECONDS)
    air = loop_noise(r, n, 2500, 8000, 0.0) * (0.7 + 0.3 * loop_sine(n, 3, 0.3))
    body = loop_noise(r, n, 400, 1400, 0.5) * 0.25
    return (air + body) * (0.8 + 0.2 * loop_sine(n, 1, 0.6))


# v0.9.0 LZ: seamless SFX loops (held sounds): normalised like the ambience (no fades, no filters: a loop has no
# start or end to click), at the SFX peak, with the loop chunk.
SFX_LOOPS = [
    ("laser_loop", s_laser_loop),
    ("lance_draw", s_lance_draw),
    ("prox_item", s_prox_item),
    ("prox_chest", s_prox_chest),
    ("prox_crack", s_prox_crack),
    ("prox_enemy", s_prox_enemy),
    ("heat_hiss", s_heat_hiss),
]

AMBIENCE = [
    ("ruins", a_ruins),
    ("night_rocks", a_night_rocks),
    ("red_canyon", a_red_canyon),
    ("frozen_shore", a_frozen_shore),
    ("starfall", a_starfall),
]

# --- output ------------------------------------------------------------------------------------------------------


def normalise(x, peak):
    x = np.asarray(x, dtype=float)
    x = x - np.mean(x)
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 0 else x


def to_pcm16(x):
    return np.clip(np.round(x * 32767.0), -32768, 32767).astype("<i2")


def wav_bytes(pcm, loop=False):
    """A RIFF/WAVE file; loops carry a 'smpl' chunk with a forward loop over the whole file."""
    import io

    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())
    data = bytearray(buf.getvalue())
    if loop:
        frames = len(pcm)
        smpl = struct.pack(
            "<9I", 0, 0, int(1e9 / RATE), 60, 0, 0, 0, 1, 0
        ) + struct.pack("<6I", 0, 0, 0, frames - 1, 0, 0)
        data += b"smpl" + struct.pack("<I", len(smpl)) + smpl
        struct.pack_into("<I", data, 4, len(data) - 8)
    return bytes(data)


def render_all():
    out = []
    for sid in sound_layers.CUES:
        count = 3 if sid in sound_layers.MULTI else 1
        for i in range(count + ORB_REPEATS.get(sid, 0)):
            key = sid if i == 0 else f"{sid}_{i+1}"
            x = sound_layers.render(sid, rng_for("foley_" + key), i)
            # Match the loudest 40 ms of rapid repeats without amplifying
            # individual transients past the peak ceiling.
            x = sound_layers.level(x) * SFX_PEAK
            if sid in sound_layers.MULTI:
                power = np.cumsum(np.r_[0., x * x])
                width = n_of(.04)
                hot = np.sqrt(np.max(power[width:] - power[:-width]) / width)
                # Sustained magic overlaps more densely than the attack.
                ceiling = -11.5 if i < count else (-17.5 if sid == "bolt_fire" else -18.5)
                x *= min(1., 10 ** (ceiling / 20) / hot)
            pcm = to_pcm16(x)
            if pcm[0] or pcm[-1] or not np.any(pcm):
                raise ValueError(f"{key} must start and end at zero and contain sound")
            path = os.path.join(OUT_TAKES if i else OUT_SFX, key + ".wav")
            out.append(("take" if i else "sfx", key, path, pcm, wav_bytes(pcm)))
    for sid, fn in SFX_LOOPS:
        pcm = to_pcm16(normalise(fn(rng_for(sid)), SFX_PEAK))
        out.append(("sfx", sid, os.path.join(OUT_SFX, sid + ".wav"), pcm, wav_bytes(pcm, loop=True)))
    for bid, fn in AMBIENCE:
        x = normalise(fn(rng_for("ambience_" + bid)), AMB_PEAK)
        pcm = to_pcm16(x)
        out.append(("ambience", bid, os.path.join(OUT_AMB, bid + ".wav"), pcm, wav_bytes(pcm, loop=True)))
    return out


def manifest_for(rendered):
    sounds = []
    for kind, sid, path, pcm, data in rendered:
        x = pcm.astype(float) / 32767.0
        sounds.append(
            {
                "id": sid,
                "kind": kind,
                **({"cue_id": sid.rsplit("_", 1)[0]} if kind == "take" else {}),
                "path": os.path.relpath(path, ROOT).replace(os.sep, "/"),
                "sha256": hashlib.sha256(data).hexdigest(),
                "seconds": round(len(pcm) / RATE, 4),
                "peak_dbfs": round(20 * np.log10(np.max(np.abs(x)) + 1e-12), 2),
                "rms_dbfs": round(20 * np.log10(np.sqrt(np.mean(x * x)) + 1e-12), 2),
                "loop": kind == "ambience" or sid in dict(SFX_LOOPS),
            }
        )
    # v0.8.0 BD: the owner's sounds (rows marked "source": "owner", prepared by bd_audio_prep.py) are kept as listed.
    if os.path.exists(MANIFEST):
        for row in json.load(open(MANIFEST, encoding="utf-8")).get("sounds", []):
            if row.get("source") == "owner":
                sounds.append(row)
    return {
        "generator": "scripts/audio/generate_sfx.py",
        "generator_version": GENERATOR_VERSION,
        "format": "wav mono 44100 Hz 16-bit",
        "licence": LICENCE,
        "sounds": sounds,
    }


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true", help="render in memory and compare with the files on disk")
    args = ap.parse_args()
    rendered = render_all()
    manifest = json.dumps(manifest_for(rendered), indent=2) + "\n"
    if args.check:
        diffs = 0
        for _kind, sid, path, _pcm, data in rendered:
            same = os.path.exists(path) and open(path, "rb").read() == data
            diffs += 0 if same else 1
            print(("  same  " if same else "  DIFF  ") + os.path.relpath(path, ROOT))
        same = os.path.exists(MANIFEST) and open(MANIFEST, encoding="utf-8").read() == manifest
        diffs += 0 if same else 1
        print(("  same  " if same else "  DIFF  ") + "assets/audio/manifest.json")
        print("%d difference(s)" % diffs)
        return 1 if diffs else 0
    os.makedirs(OUT_SFX, exist_ok=True)
    os.makedirs(OUT_AMB, exist_ok=True)
    os.makedirs(OUT_TAKES, exist_ok=True)
    total = 0
    for kind, sid, path, pcm, data in rendered:
        with open(path, "wb") as f:
            f.write(data)
        total += len(data)
        print("%-9s %-28s %6.3f s  %7d bytes" % (kind, sid, len(pcm) / RATE, len(data)))
    with open(MANIFEST, "w", encoding="utf-8", newline="\n") as f:
        f.write(manifest)
    print("%d files, %d bytes, generator v%d" % (len(rendered), total, GENERATOR_VERSION))
    return 0


if __name__ == "__main__":
    sys.exit(main())
