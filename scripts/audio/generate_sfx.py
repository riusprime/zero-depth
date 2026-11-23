#!/usr/bin/env python3
"""Renders the game's synthesised sound effects and biome ambience (PLAN v0.3.0 L27, workstream AU).

Every sound is original: built here from oscillators, FM, filtered noise, pitch sweeps, bitcrush and short echo
tails, in the style the owner asked for (robotic, synthy, slightly echoey). Nothing is sampled or downloaded.

    python3 scripts/audio/generate_sfx.py            # writes assets/audio/{sfx,ambience}/*.wav + manifest.json
    python3 scripts/audio/generate_sfx.py --check    # renders in memory, exits 1 if a file differs from disk

Output: mono, 44.1 kHz, 16-bit PCM WAV. SFX peak at -1 dBFS, ambience at -6 dBFS. Ambience files are seamless
loops: every partial and LFO completes whole cycles over the loop, noise is shaped in the frequency domain (circular)
and echoes wrap around, so the last sample runs into the first. The render is deterministic: each sound's noise
comes from a seed derived from its id (crc32), so the same version of this script always writes the same bytes.

Needs numpy (pip install numpy). Bump GENERATOR_VERSION whenever a recipe changes the output.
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

GENERATOR_VERSION = 2
RATE = 44100
SFX_PEAK = 10 ** (-1.0 / 20.0)
AMB_PEAK = 10 ** (-6.0 / 20.0)
AMB_SECONDS = 10.0
LICENCE = (
    "Original work generated for this project by scripts/audio/generate_sfx.py (no third-party audio); the boss"
    " door's opening and impact supplied by the owner (Rius; prepared by scripts/audio/bd_audio_prep.py)"
)

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_SFX = os.path.join(ROOT, "assets", "audio", "sfx")
OUT_AMB = os.path.join(ROOT, "assets", "audio", "ambience")
MANIFEST = os.path.join(ROOT, "assets", "audio", "manifest.json")

# --- building blocks ---------------------------------------------------------------------------------------------


def rng_for(sound_id):
    return np.random.RandomState(zlib.crc32(sound_id.encode("utf-8")) & 0x7FFFFFFF)


def n_of(seconds):
    return int(round(seconds * RATE))


def times(seconds):
    return np.arange(n_of(seconds)) / RATE


def curve(a, b, n, shape="exp"):
    """A sweep from a to b over n samples: exponential (pitch) or linear."""
    x = np.linspace(0.0, 1.0, n, endpoint=False)
    if shape == "exp" and a > 0 and b > 0:
        return a * (b / a) ** x
    return a + (b - a) * x


def phase(freq):
    """Accumulated phase (radians) for a per-sample frequency array."""
    return 2.0 * np.pi * np.cumsum(freq) / RATE


def osc(freq, wave_kind="sine", n=None):
    if np.isscalar(freq):
        freq = np.full(n, float(freq))
    ph = phase(freq)
    if wave_kind == "sine":
        return np.sin(ph)
    frac = (ph / (2.0 * np.pi)) % 1.0
    if wave_kind == "saw":
        return 2.0 * frac - 1.0
    if wave_kind == "square":
        return np.where(frac < 0.5, 1.0, -1.0)
    if wave_kind == "tri":
        return 4.0 * np.abs(frac - 0.5) - 1.0
    raise ValueError(wave_kind)


def fm(carrier, ratio, index, n):
    """Two-operator FM: a sine carrier whose phase a sine modulator (carrier x ratio) pushes by index (array ok)."""
    if np.isscalar(carrier):
        carrier = np.full(n, float(carrier))
    mod = np.sin(phase(carrier * ratio))
    return np.sin(phase(carrier) + index * mod)


def env(n, attack=0.005, decay=0.2, curve_pow=1.0):
    """Linear attack, exponential-ish decay to silence by the end."""
    a = max(1, n_of(attack))
    e = np.ones(n)
    e[:a] = np.linspace(0.0, 1.0, a, endpoint=False)
    rest = n - a
    if rest > 0:
        k = np.arange(rest) / RATE
        tail = np.exp(-k / max(decay, 1e-4))
        fade = np.linspace(1.0, 0.0, rest) ** curve_pow  # reaches exactly 0 at the end
        e[a:] = tail * fade
    return e


def one_pole_lp(x, cutoff):
    """One-pole low-pass; cutoff may be an array (a filter sweep)."""
    cut = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1.0 - np.exp(-2.0 * np.pi * cut / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def one_pole_hp(x, cutoff):
    return x - one_pole_lp(x, cutoff)


def bandpass(x, centre, q=4.0):
    """State-variable band-pass; centre may sweep (array)."""
    c = np.broadcast_to(np.asarray(centre, dtype=float), x.shape)
    f = 2.0 * np.sin(np.pi * np.minimum(c, RATE / 6.0) / RATE)
    damp = 1.0 / q
    low = band = 0.0
    y = np.empty_like(x)
    for i in range(len(x)):
        high = x[i] - low - damp * band
        band += f[i] * high
        low += f[i] * band
        y[i] = band
    return y


def bitcrush(x, bits=8, hold=1):
    """Fewer amplitude steps and a sample-and-hold (lower effective rate): the robotic grit."""
    steps = 2 ** (bits - 1)
    y = np.round(x * steps) / steps
    if hold > 1:
        idx = (np.arange(len(y)) // hold) * hold
        y = y[idx]
    return y


def echo(x, delay_ms=110.0, feedback=0.35, mix=0.35, damp=3500.0, tail=0.4):
    """A short feedback delay with a darkening repeat, the 'slightly echoey' tail. Adds `tail` seconds."""
    d = max(1, n_of(delay_ms / 1000.0))
    out = np.concatenate([x, np.zeros(n_of(tail))])
    wet = np.zeros_like(out)
    buf = out.copy()
    gain = 1.0
    for k in range(1, 12):
        gain *= feedback
        if gain < 0.01 or d * k >= len(out):
            break
        shifted = np.zeros_like(out)
        shifted[d * k :] = buf[: len(out) - d * k]
        wet += gain * shifted
    wet = one_pole_lp(wet, damp)
    y = out + mix * wet / max(feedback, 1e-3)
    return fade_tail(y, 0.03)


def fade_tail(x, seconds):
    n = min(len(x), n_of(seconds))
    if n > 0:
        x = x.copy()
        x[-n:] *= np.linspace(1.0, 0.0, n)
    return x


def noise(r, n):
    return r.uniform(-1.0, 1.0, n)


def pad_to(x, n):
    return np.concatenate([x, np.zeros(max(0, n - len(x)))])[: max(n, len(x))]


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def at(x, seconds, total=None):
    """x delayed by `seconds` (silence before)."""
    y = np.concatenate([np.zeros(n_of(seconds)), x])
    return pad_to(y, total) if total else y


def soft_clip(x, drive=1.0):
    return np.tanh(x * drive) / np.tanh(drive)


# --- the sounds --------------------------------------------------------------------------------------------------


def whoosh(r, seconds, f0, f1, q=3.0, decay=0.12):
    n = n_of(seconds)
    return bandpass(noise(r, n), curve(f0, f1, n), q) * env(n, 0.012, decay)


def metal_ping(seconds, freq, ratio=1.41, index=2.5, decay=0.08):
    n = n_of(seconds)
    idx = index * env(n, 0.001, decay * 0.6)
    return fm(freq, ratio, idx, n) * env(n, 0.001, decay)


# v0.3.5 F17 (owner: "sounds from sword are too overwhelming"): every blade swing is one layer (the whoosh; the
# metal ping and the spin's chord and thud are gone), shorter (the whoosh and its echo tail roughly halved), with a
# single quiet repeat. The -8 dB is in the cues (data/audio/cues/blade_*.tres, enemy_hit.tres), because every file
# here is peak-normalised.
def blade_slash(r, f0, f1):
    w = whoosh(r, 0.15, f0, f1, 2.5, 0.045)
    return echo(w, 55, 0.2, 0.15, 3500, 0.06)


def s_blade_slash_1(r):
    return blade_slash(r, 5200, 1400)


def s_blade_slash_2(r):
    return blade_slash(r, 1500, 5600)


def s_blade_slash_3(r):
    w = whoosh(r, 0.18, 4200, 900, 2.0, 0.055)
    return echo(w, 60, 0.2, 0.15, 3200, 0.07)


def s_blade_thrust(r):
    n = n_of(0.12)
    burst = one_pole_hp(noise(r, n), curve(800, 6000, n)) * env(n, 0.003, 0.035)
    return echo(burst, 50, 0.2, 0.15, 4000, 0.06)


def s_blade_spin(r):
    n = n_of(0.32)
    t = np.arange(n) / RATE
    centre = 1800 + 1300 * np.sin(2 * np.pi * 9.0 * t)
    w = bandpass(noise(r, n), centre, 3.0) * env(n, 0.02, 0.12) * (0.7 + 0.3 * np.sin(2 * np.pi * 14.0 * t))
    return echo(w, 70, 0.2, 0.15, 3000, 0.08)


def s_bolt_fire(r):
    n = n_of(0.16)
    zap = osc(curve(1500, 260, n), "square", n) * env(n, 0.002, 0.05)
    zap = bitcrush(one_pole_lp(zap, 5000), 6, 3)
    click = noise(r, n_of(0.01)) * 0.5
    return echo(mix(zap * 0.7, click), 90, 0.32, 0.3, 3000, 0.22)


def s_enemy_fire(r):
    n = n_of(0.2)
    zap = osc(curve(700, 140, n), "saw", n) * env(n, 0.002, 0.07)
    zap = bitcrush(one_pole_lp(zap, 3000), 5, 4)
    return echo(zap * 0.8, 100, 0.3, 0.3, 2500, 0.22)


def s_bolt_hit(r):
    n = n_of(0.12)
    thump = osc(curve(900, 180, n), "sine") * env(n, 0.001, 0.035)
    crack = one_pole_hp(noise(r, n_of(0.03)), 2500) * env(n_of(0.03), 0.001, 0.01)
    return echo(bitcrush(mix(thump, crack * 0.6), 7, 2), 55, 0.25, 0.2, 4000, 0.1)


def s_hit_taken(r):
    n = n_of(0.3)
    body = osc(curve(190, 55, n), "saw", n) * env(n, 0.002, 0.1)
    crunch = bandpass(noise(r, n), curve(2500, 600, n), 1.5) * env(n, 0.001, 0.06)
    x = soft_clip(mix(body * 0.8, crunch * 0.9), 2.5)
    return echo(bitcrush(x, 5, 3), 85, 0.3, 0.3, 2500, 0.25)


def s_enemy_hit(r):
    tick = metal_ping(0.1, 620, 2.71, 3.0, 0.025)
    n = n_of(0.04)
    grit = one_pole_hp(noise(r, n), 1500) * env(n, 0.001, 0.012)
    return echo(mix(tick * 0.8, grit * 0.5), 50, 0.25, 0.18, 4000, 0.1)


def s_guard_block(r):
    bell = metal_ping(0.35, 1180, 3.5, 5.0, 0.12)
    n = n_of(0.05)
    clank = bandpass(noise(r, n), 3000, 2.0) * env(n, 0.001, 0.015)
    return echo(mix(bell * 0.7, clank), 75, 0.35, 0.3, 4500, 0.3)


def death(r, f0, f1, seconds, crush, ring=0.0, chirp=False):
    n = n_of(seconds)
    body = osc(curve(f0, f1, n), "saw", n) * env(n, 0.003, seconds * 0.3)
    burst = bandpass(noise(r, n), curve(3000, 400, n), 1.2) * env(n, 0.001, seconds * 0.15)
    parts = [body * 0.6, burst * 0.7]
    if ring:
        parts.append(metal_ping(seconds, ring, 1.73, 4.0, seconds * 0.25) * 0.35)
    if chirp:
        for k in range(4):
            c = osc(curve(3200 - 500 * k, 1200 - 200 * k, n_of(0.05)), "square") * env(n_of(0.05), 0.001, 0.02)
            parts.append(at(c * 0.25, 0.04 + 0.06 * k))
    x = bitcrush(soft_clip(mix(*parts), 1.8), crush, 3)
    return echo(x, 110, 0.35, 0.3, 2500, 0.35)


def s_enemy_death_charger(r):
    return death(r, 420, 60, 0.45, 5)


def s_enemy_death_warden(r):
    return death(r, 260, 40, 0.6, 6, ring=330)


def s_enemy_death_needle(r):
    return death(r, 900, 200, 0.35, 5, chirp=True)


def s_enemy_death_hatchling(r):
    n = n_of(0.18)
    squelch = bandpass(noise(r, n), curve(1800, 500, n), 6.0) * env(n, 0.002, 0.05)
    pip = osc(curve(1400, 500, n), "tri") * env(n, 0.001, 0.04) * 0.5
    return echo(bitcrush(mix(squelch, pip), 6, 2), 70, 0.25, 0.22, 3000, 0.15)


def s_enemy_windup(r):
    n = n_of(0.3)
    t = np.arange(n) / RATE
    tone = osc(curve(300, 720, n), "square", n) * (0.6 + 0.4 * np.sin(2 * np.pi * 24 * t))
    tone = one_pole_lp(tone, 2200) * env(n, 0.04, 0.2)
    return echo(bitcrush(tone, 6, 2) * 0.7, 95, 0.3, 0.3, 2500, 0.2)


# v0.3.5 AI: the Arc Caster and the Bomb Drone.
def s_enemy_death_arc_caster(r):
    return death(r, 1200, 140, 0.45, 5, ring=880, chirp=True)


def s_enemy_death_bomb_drone(r):
    n = n_of(0.5)
    whine = osc(curve(1600, 180, n), "saw", n) * env(n, 0.002, 0.3) * 0.4
    pop = bandpass(noise(r, n), curve(2400, 300, n), 1.0) * env(n, 0.001, 0.12)
    x = bitcrush(soft_clip(mix(whine, pop), 1.6), 5, 3)
    return echo(x, 100, 0.3, 0.28, 2400, 0.3)


def s_enemy_death_lens_drone(r):
    """v0.4.0 BO: a Lens Drone popping: a falling glassy chirp and a crackle."""
    n = n_of(0.45)
    chirp = osc(curve(2200, 260, n), "sine") * env(n, 0.002, 0.25) * 0.5
    crackle = bandpass(noise(r, n), 3200, 3.0) * env(n, 0.001, 0.08)
    x = bitcrush(mix(chirp, crackle), 6, 2)
    return echo(x, 90, 0.3, 0.28, 3000, 0.3)


def s_arc_bolt(r):
    n = n_of(0.22)
    zap = osc(curve(2600, 500, n), "square", n) * env(n, 0.001, 0.08)
    crackle = bandpass(noise(r, n), 3800, 2.0) * env(n, 0.001, 0.06)
    x = bitcrush(mix(zap * 0.5, crackle * 0.6), 6, 2)
    return echo(x, 80, 0.25, 0.25, 4000, 0.15)


def s_rune_erupt(r):
    n = n_of(0.45)
    thump = osc(curve(160, 45, n), "sine", n) * env(n, 0.002, 0.2)
    shimmer = fm(curve(900, 1400, n), 2.01, 3.0, n) * env(n, 0.005, 0.25) * 0.35
    burst = bandpass(noise(r, n), curve(2500, 600, n), 1.5) * env(n, 0.001, 0.1) * 0.5
    return echo(soft_clip(mix(thump, shimmer, burst), 1.5), 120, 0.3, 0.3, 2500, 0.3)


def s_bomb_lob(r):
    n = n_of(0.3)
    whistle = osc(curve(700, 1500, n), "tri", n) * env(n, 0.02, 0.22) * 0.5
    thunk = osc(curve(220, 90, n_of(0.06)), "square") * env(n_of(0.06), 0.001, 0.03)
    return echo(bitcrush(mix(whistle, thunk), 7, 2), 90, 0.25, 0.22, 3000, 0.15)


def s_bomb_blast(r):
    n = n_of(0.7)
    boom = osc(curve(120, 30, n), "sine", n) * env(n, 0.002, 0.35)
    debris = one_pole_lp(noise(r, n), 1800) * env(n, 0.001, 0.25)
    x = bitcrush(soft_clip(mix(boom, debris * 0.8), 2.2), 6, 3)
    return echo(x, 140, 0.35, 0.3, 1800, 0.4)


# v0.4.0 EN: the horde kinds.
def s_enemy_death_swarmer(r):
    n = n_of(0.14)
    crunch = bandpass(noise(r, n), curve(4200, 1200, n), 5.0) * env(n, 0.001, 0.03)
    pip = osc(curve(2200, 900, n), "square", n) * env(n, 0.001, 0.03) * 0.3
    return echo(bitcrush(mix(crunch, pip), 6, 2), 60, 0.2, 0.18, 3500, 0.1)


def s_enemy_death_splitter(r):
    n = n_of(0.4)
    tear = bandpass(noise(r, n), curve(600, 2400, n), 3.0) * env(n, 0.004, 0.14)
    halves = mix(osc(curve(300, 120, n), "saw", n), osc(curve(360, 150, n), "saw", n)) * env(n, 0.002, 0.12) * 0.35
    return echo(bitcrush(soft_clip(mix(tear, halves), 1.4), 6, 2), 90, 0.3, 0.25, 2800, 0.25)


def s_enemy_death_shield_bearer(r):
    return death(r, 220, 35, 0.6, 6, ring=410)


def s_enemy_death_mender(r):
    n = n_of(0.5)
    fall = fm(curve(1400, 350, n), 1.5, 2.0, n) * env(n, 0.003, 0.2) * 0.6
    sparkle = bandpass(noise(r, n), 5200, 3.0) * env(n, 0.002, 0.12) * 0.4
    return echo(mix(fall, sparkle), 110, 0.35, 0.3, 4000, 0.3)


def s_enemy_death_mine_layer(r):
    return death(r, 520, 70, 0.5, 5, ring=600)


def s_enemy_death_sniper(r):
    return death(r, 1500, 220, 0.4, 5, chirp=True)


def s_sniper_shot(r):
    n = n_of(0.5)
    crack = one_pole_hp(noise(r, n), 1500) * env(n, 0.0005, 0.03)
    boom = osc(curve(240, 60, n), "sine", n) * env(n, 0.001, 0.12) * 0.8
    whine = osc(curve(3800, 1800, n), "tri", n) * env(n, 0.001, 0.08) * 0.25
    return echo(soft_clip(mix(crack, boom, whine), 1.8), 150, 0.35, 0.3, 3000, 0.35)


def s_mine_arm(r):
    x = mix(*[at(osc(1760.0, "square", n_of(0.05)) * env(n_of(0.05), 0.001, 0.02), k * 0.09) for k in range(3)])
    return echo(bitcrush(x * 0.6, 7, 2), 70, 0.25, 0.2, 4000, 0.1)


def s_mine_blast(r):
    n = n_of(0.6)
    boom = osc(curve(150, 35, n), "sine", n) * env(n, 0.002, 0.25)
    grit = one_pole_lp(noise(r, n), 2600) * env(n, 0.001, 0.16)
    x = bitcrush(soft_clip(mix(boom, grit * 0.7), 2.0), 6, 3)
    return echo(x, 120, 0.3, 0.28, 2000, 0.35)


def s_shield_bash(r):
    n = n_of(0.35)
    clang = metal_ping(0.35, 240.0, 1.37, 3.0, 0.1) * 0.6
    thud = osc(curve(130, 55, n), "sine", n) * env(n, 0.002, 0.07)
    scrape = bandpass(noise(r, n), 1600, 2.0) * env(n, 0.002, 0.05) * 0.4
    return echo(mix(clang, thud, scrape), 80, 0.25, 0.22, 3000, 0.2)


def s_mender_heal(r):
    x = notes((659.25, 987.77), 0.06, 0.12, "tri", 0.03, 6000) * 0.4
    n = len(x)
    shimmer = fm(np.full(n, 1318.5), 2.0, 1.2, n) * env(n, 0.02, 0.1) * 0.25
    return echo(mix(x, shimmer), 100, 0.3, 0.3, 5000, 0.2)


def s_player_death(r):
    n = n_of(1.1)
    fall = osc(curve(520, 40, n), "saw", n)
    crushed = np.concatenate(
        [bitcrush(seg, b, h) for seg, b, h in zip(np.array_split(fall, 5), (8, 7, 6, 5, 4), (1, 2, 3, 5, 8))]
    )
    body = one_pole_lp(crushed, curve(6000, 600, n)) * env(n, 0.005, 0.5)
    hit = s_hit_taken(r)[: n_of(0.25)]
    return echo(mix(hit, body * 0.7), 160, 0.45, 0.4, 2000, 0.8)


def s_dash(r):
    w = whoosh(r, 0.2, 600, 3200, 1.8, 0.06)
    n = n_of(0.12)
    thump = osc(curve(140, 60, n), "sine") * env(n, 0.002, 0.04) * 0.5
    return echo(mix(w, thump), 70, 0.25, 0.22, 3500, 0.15)


def s_blink_out(r):
    n = n_of(0.24)
    idx = curve(1.0, 6.0, n, "lin")
    sweep = fm(curve(400, 2400, n), 1.5, idx, n) * env(n, 0.01, 0.12)
    shimmer = one_pole_hp(noise(r, n), 5000) * env(n, 0.02, 0.06) * 0.25
    return echo(mix(sweep * 0.6, shimmer), 90, 0.4, 0.35, 5000, 0.3)


def s_blink_in(r):
    n = n_of(0.22)
    sweep = fm(curve(2400, 500, n), 1.5, curve(6.0, 1.0, n, "lin"), n) * env(n, 0.002, 0.08)
    click = noise(r, n_of(0.008)) * 0.6
    return echo(mix(click, sweep * 0.6), 90, 0.4, 0.35, 5000, 0.3)


def notes(freqs, step, length, wave_kind="square", decay=0.05, lp=4000):
    parts = []
    for k, f in enumerate(freqs):
        n = n_of(length)
        tone = one_pole_lp(osc(f, wave_kind, n), lp) * env(n, 0.002, decay)
        parts.append(at(tone, k * step))
    return mix(*parts)


def s_item_pickup(r):
    arp = notes((523.25, 659.25, 783.99, 1046.5), 0.055, 0.12, "square", 0.04)
    return echo(bitcrush(arp, 7, 1) * 0.6, 110, 0.4, 0.35, 4000, 0.35)


def s_altar_open(r):
    n = n_of(0.8)
    pad = sum(osc(f, "sine", n) * (0.5 if f < 600 else 0.3) for f in (293.66, 440.0, 587.33, 880.0))
    pad = pad * env(n, 0.25, 0.35)
    shimmer = bandpass(noise(r, n), curve(3000, 7000, n), 8.0) * env(n, 0.2, 0.3) * 0.4
    return echo(mix(pad * 0.4, shimmer), 140, 0.45, 0.4, 4000, 0.5)


def s_chest_open(r):
    clicks = mix(*[at(bandpass(noise(r, n_of(0.02)), 2500, 3.0) * env(n_of(0.02), 0.001, 0.006), k * 0.07) for k in range(3)])
    n = n_of(0.45)
    chime = fm(curve(500, 1500, n), 2.0, curve(3.0, 0.5, n, "lin"), n) * env(n, 0.03, 0.18) * 0.5
    return echo(mix(clicks, at(chime, 0.2)), 120, 0.4, 0.35, 4000, 0.4)


def s_chest_refuse(r):
    buzz = notes((220.0, 164.81), 0.11, 0.1, "square", 0.08, 1200)
    return echo(bitcrush(buzz, 5, 4) * 0.7, 80, 0.25, 0.2, 2000, 0.15)


def s_shop_open(r):
    # v0.5.0 SH: the terminal wakes: a rising two-note chirp over a soft relay click.
    click = bandpass(noise(r, n_of(0.025)), 1800, 3.0) * env(n_of(0.025), 0.001, 0.008)
    chirp = notes((392.0, 587.33), 0.07, 0.16, "tri", 0.06, 5000) * 0.5
    return echo(mix(click * 0.6, at(chirp, 0.03)), 90, 0.3, 0.3, 5000, 0.25)


def s_shop_buy(r):
    # v0.5.0 SH: a register: a short coin rattle, then a bright two-tone ka-ching.
    rattle = mix(*[at(bandpass(noise(r, n_of(0.018)), 5200, 5.0) * env(n_of(0.018), 0.001, 0.006), k * 0.035) for k in range(3)])
    ding = mix(metal_ping(0.4, 1318.5, 1.5, 1.8, 0.12) * 0.45, at(metal_ping(0.35, 1975.5, 1.5, 1.4, 0.1) * 0.35, 0.07))
    return echo(mix(rattle * 0.5, at(ding, 0.09)), 100, 0.35, 0.3, 6000, 0.3)


def s_shop_sell(r):
    # v0.5.0 SH: salvage: a falling clink and a low thunk as the part drops into the hopper.
    clink = mix(metal_ping(0.25, 1567.98, 1.41, 1.6, 0.07) * 0.35, at(metal_ping(0.25, 1174.66, 1.41, 1.6, 0.07) * 0.35, 0.06))
    n = n_of(0.18)
    thunk = one_pole_lp(osc(curve(160, 70, n), "sine", n), 900) * env(n, 0.002, 0.07) * 0.7
    return echo(mix(clink, at(thunk, 0.12)), 90, 0.3, 0.25, 4000, 0.25)


def s_shard_collect(r):
    n = n_of(0.06)
    blip = osc(curve(1800, 2600, n), "sine") * env(n, 0.001, 0.02)
    return echo(blip * 0.6, 45, 0.3, 0.25, 6000, 0.08)


def s_combo_unlock(r):
    arp = notes((392.0, 523.25, 659.25, 783.99, 1046.5), 0.07, 0.16, "square", 0.05, 5000) * 0.5
    n = n_of(0.7)
    bell = sum(metal_ping(0.7, f, 3.5, 2.0, 0.25) for f in (1046.5, 1318.5, 1568.0)) * 0.2
    return echo(mix(bitcrush(arp, 7, 1), at(bell, 0.35)), 130, 0.45, 0.4, 4500, 0.6)


def s_heat_threshold(r):
    tones = notes((660.0, 990.0), 0.08, 0.12, "square", 0.05, 3000)
    return echo(bitcrush(tones, 6, 2) * 0.6, 90, 0.3, 0.3, 3000, 0.2)


def s_heat_overheat(r):
    n = n_of(0.7)
    t = np.arange(n) / RATE
    warble = osc(700 + 250 * np.sign(np.sin(2 * np.pi * 7.5 * t)), "square", n) * env(n, 0.005, 0.35)
    sizzle = one_pole_hp(noise(r, n), 4000) * env(n, 0.02, 0.25) * 0.4
    return echo(bitcrush(mix(one_pole_lp(warble, 2500) * 0.5, sizzle), 5, 3), 120, 0.35, 0.3, 2500, 0.3)


def s_heat_vent(r):
    n = n_of(0.5)
    hiss = one_pole_hp(noise(r, n), curve(6000, 1500, n)) * env(n, 0.005, 0.18)
    whomp = osc(curve(120, 45, n_of(0.3)), "sine") * env(n_of(0.3), 0.003, 0.09)
    return echo(mix(hiss * 0.7, whomp * 0.8), 110, 0.35, 0.3, 3000, 0.3)


def s_boss_telegraph(r):
    """The generic warning: a two-tone alarm every boss windup plays, so an off-screen attack is heard."""
    parts = []
    for k, f in enumerate((880.0, 660.0, 880.0)):
        n = n_of(0.13)
        parts.append(at(one_pole_lp(osc(f, "square", n), 3500) * env(n, 0.004, 0.08), k * 0.15))
    x = bitcrush(mix(*parts), 6, 2) * 0.6
    return echo(x, 150, 0.4, 0.35, 3000, 0.45)


def s_boss_telegraph_gatekeeper(r):
    n = n_of(0.8)
    rumble = one_pole_lp(noise(r, n), 220) * 4.0
    grind = osc(55.0 + 6.0 * np.sin(2 * np.pi * 3.0 * np.arange(n) / RATE), "saw", n)
    x = soft_clip(mix(rumble, one_pole_lp(grind, 600) * 0.6), 1.5) * env(n, 0.25, 0.3)
    return echo(x, 140, 0.35, 0.3, 1500, 0.35)


def s_boss_telegraph_brood_mother(r):
    n = n_of(0.75)
    t = np.arange(n) / RATE
    chitter = bandpass(noise(r, n), 2400, 5.0) * (np.sin(2 * np.pi * 38 * t) > 0.2)
    ring = osc(curve(300, 520, n), "sine") * osc(97.0, "square", n)
    x = mix(chitter * 0.8, ring * 0.3) * env(n, 0.08, 0.35)
    return echo(bitcrush(x, 6, 2), 120, 0.35, 0.3, 3000, 0.35)


def s_boss_telegraph_siege_engine(r):
    n = n_of(0.8)
    whine = fm(curve(220, 1100, n), 0.5, 1.5, n) * env(n, 0.3, 0.35)
    hum = osc(110.0, "saw", n) * env(n, 0.3, 0.35) * 0.4
    x = one_pole_lp(mix(whine * 0.6, hum), 3500)
    return echo(bitcrush(x, 7, 2), 130, 0.35, 0.3, 3000, 0.35)


def s_boss_telegraph_warlord(r):
    """v0.4.0 BO: the Warlord's warning: armour plates clanking twice, then a low horn."""
    clank1 = metal_ping(0.35, 520, 1.62, 3.0, 0.07)
    clank2 = metal_ping(0.35, 470, 1.62, 3.0, 0.07)
    n = n_of(0.8)
    horn = one_pole_lp(osc(curve(98, 110, n), "saw", n), 900) * env(n, 0.2, 0.35) * 0.6
    x = mix(clank1 * 0.6, at(clank2 * 0.6, 0.14), at(horn, 0.18))
    return echo(bitcrush(x, 7, 2), 140, 0.35, 0.3, 2200, 0.35)


def s_boss_telegraph_hive_lens(r):
    """v0.4.0 BO: the Hive Lens focusing: a rising glassy hum with a beating partial."""
    n = n_of(0.8)
    t = np.arange(n) / RATE
    hum = osc(curve(330, 990, n), "sine") * (0.6 + 0.4 * np.sin(2 * np.pi * 14 * t))
    glass = fm(curve(1320, 1980, n), 2.01, 1.2, n) * 0.25
    x = mix(hum * 0.7, glass) * env(n, 0.3, 0.3)
    return echo(bitcrush(x, 7, 2), 120, 0.4, 0.35, 4000, 0.4)


def s_boss_telegraph_foundry(r):
    """v0.4.0 BO: the Foundry stoking up: a roaring furnace swell over a slow bellows pump."""
    n = n_of(0.85)
    t = np.arange(n) / RATE
    roar = one_pole_lp(noise(r, n), curve(300, 1800, n)) * (0.6 + 0.4 * np.sin(2 * np.pi * 4 * t))
    pump = osc(curve(60, 75, n), "square", n) * 0.25
    x = soft_clip(mix(roar * 1.2, one_pole_lp(pump, 500)), 1.6) * env(n, 0.3, 0.3)
    return echo(x, 150, 0.35, 0.3, 1800, 0.35)


def s_boss_telegraph_tidecaller(r):
    """v0.9.0 NB1: the Tidecaller's bell tolling under water: a struck bronze bell with a wobbling, muffled tail."""
    n = n_of(1.0)
    t = np.arange(n) / RATE
    bell = metal_ping(1.0, 196, 2.76, 2.2, 0.45) * 0.8
    wobble = 0.7 + 0.3 * np.sin(2 * np.pi * 5.5 * t)
    hum = osc(98.0, "sine", n) * env(n, 0.01, 0.6) * 0.35
    x = one_pole_lp(mix(pad_to(bell, n), hum) * wobble, curve(4000, 900, n))
    return echo(x, 170, 0.45, 0.35, 1600, 0.45)


def s_boss_tide_pull(r):
    """v0.9.0 NB1: the Pull: a deep water surge rising in, bubbles fizzing through it."""
    n = n_of(1.2)
    t = np.arange(n) / RATE
    surge = one_pole_lp(noise(r, n), curve(180, 900, n)) * (0.6 + 0.4 * np.sin(2 * np.pi * 1.6 * t))
    fizz = bandpass(noise(r, n), 2600, 6.0) * (np.sin(2 * np.pi * 23 * t) > 0.6) * 0.3
    low = osc(curve(55, 70, n), "sine") * 0.4
    x = soft_clip(mix(surge * 1.3, fizz, low), 1.4) * env(n, 0.35, 0.5)
    return echo(x, 160, 0.4, 0.3, 1400, 0.4)


def s_boss_telegraph_twin_wardens(r):
    """v0.9.0 NB2: the Twin Wardens: a heavy chain rattling taut over a low stone grind, two clanks a beat apart."""
    n = n_of(1.0)
    links = np.zeros(n)
    for k, tk in enumerate([0.05, 0.13, 0.2, 0.26, 0.31, 0.35, 0.39]):
        ping = metal_ping(0.18, 820 + 60 * k, 2.3, 1.8, 0.04) * (0.5 + 0.06 * k)
        links = mix(links, at(ping, tk, n))
    grind = one_pole_lp(noise(r, n), curve(500, 220, n)) * env(n, 0.05, 0.7) * 0.5
    clank_a = at(metal_ping(0.5, 180, 1.9, 3.0, 0.12), 0.45, n)
    clank_b = at(metal_ping(0.5, 150, 1.9, 3.0, 0.12), 0.68, n)
    x = soft_clip(mix(links * 0.7, grind, clank_a * 0.8, clank_b * 0.8), 1.3)
    return echo(x, 140, 0.35, 0.3, 2000, 0.35)


def s_boss_twin_chain(r):
    """v0.9.0 NB2: the burning chain: a whip crack of links, then a hot hiss and sizzle."""
    n = n_of(0.8)
    crack = bandpass(noise(r, n), curve(4000, 900, n), 1.4) * env(n, 0.001, 0.05)
    rattle = np.zeros(n)
    for k, tk in enumerate([0.02, 0.05, 0.08, 0.11, 0.14]):
        rattle = mix(rattle, at(metal_ping(0.12, 1100 - 90 * k, 2.1, 1.5, 0.03) * 0.5, tk, n))
    hiss = one_pole_hp(noise(r, n), 2500) * env(n, 0.04, 0.45) * 0.35
    x = soft_clip(mix(crack * 1.4, rattle, hiss), 1.3)
    return echo(x, 110, 0.3, 0.25, 2500, 0.3)


def s_boss_telegraph_clockwork_judge(r):
    """v0.9.0 NB3: the Clockwork Judge: a clock's ticks speeding up over a gear ratchet, then a low brass chime."""
    n = n_of(1.1)
    ticks = np.zeros(n)
    for k, tk in enumerate([0.02, 0.15, 0.26, 0.35, 0.42, 0.48, 0.53]):
        ping = metal_ping(0.06, 2400 + 80 * k, 2.7, 1.2, 0.01) * (0.45 + 0.05 * k)
        ticks = mix(ticks, at(ping, tk, n))
    ratchet = bandpass(noise(r, n), curve(1800, 900, n), 2.0) * env(n, 0.02, 0.5) * 0.25
    chime = at(metal_ping(0.55, 330, 2.0, 2.6, 0.08), 0.6, n)
    x = soft_clip(mix(ticks, ratchet, chime * 0.9), 1.25)
    return echo(x, 150, 0.35, 0.3, 2200, 0.35)


def s_boss_judge_echo(r):
    """v0.9.0 NB3: an echo's ghost strike: a soft glassy chime over a breathy whoosh that swells, then a thump."""
    n = n_of(0.7)
    swell = bandpass(noise(r, n), curve(600, 2600, n), 1.6) * env(n, 0.18, 0.2) * 0.45
    chime = metal_ping(0.4, 990, 2.4, 2.0, 0.05) * 0.5
    thump = at(metal_ping(0.25, 120, 1.6, 4.0, 0.08), 0.18, n)
    x = soft_clip(mix(swell, chime, thump * 0.8), 1.2)
    return echo(x, 90, 0.4, 0.3, 3000, 0.4)


def s_boss_telegraph_lantern_shade(r):
    """v0.9.0 NB4: the Lantern Shade: a lantern's chain creaking, a breathy inhale as the flame flares, a low hum."""
    n = n_of(1.3)
    creak = bandpass(noise(r, n), curve(500, 900, n), 4.0) * env(n, 0.05, 0.35) * 0.3
    inhale = bandpass(noise(r, n), curve(400, 1800, n), 1.4) * env(n, 0.5, 0.25) * 0.5
    hum = osc(curve(110, 92, n), "sine") * env(n, 0.3, 0.6) * 0.35
    chime = at(metal_ping(0.5, 660, 2.2, 2.4, 0.06) * 0.45, 0.62, n)
    x = soft_clip(mix(creak, inhale, hum, chime), 1.2)
    return echo(x, 170, 0.4, 0.3, 2000, 0.4)


def s_boss_shade_snuff(r):
    """v0.9.0 NB4: a light going out: a soft pinched puff, the flame's hiss dying, a hollow low thump."""
    n = n_of(0.9)
    puff = bandpass(noise(r, n), curve(2400, 300, n), 1.2) * env(n, 0.005, 0.18) * 0.7
    hiss = one_pole_hp(noise(r, n), 3000) * env(n, 0.01, 0.35) * 0.18
    m = n_of(0.8)
    thump = at(osc(curve(90, 45, m), "sine") * env(m, 0.004, 0.25) * 0.6, 0.03, n)
    x = soft_clip(mix(puff, hiss, thump), 1.2)
    return echo(x, 130, 0.35, 0.3, 1800, 0.35)


def s_boss_shade_relight(r):
    """v0.9.0 NB4: a lantern relit: a match-strike scratch, the flame catching with a warm whoomph, a glass ting."""
    n = n_of(0.8)
    scratch = bandpass(noise(r, n), 3500, 2.0) * env(n, 0.002, 0.06) * 0.5
    m = n_of(0.7)
    whoomph = at(bandpass(noise(r, m), curve(300, 1200, m), 1.0) * env(m, 0.06, 0.3) * 0.6, 0.05, n)
    ting = at(metal_ping(0.35, 1760, 2.6, 1.8, 0.03) * 0.35, 0.1, n)
    x = soft_clip(mix(scratch, whoomph, ting), 1.2)
    return echo(x, 90, 0.3, 0.25, 3000, 0.3)


def s_gamble_fail(r):
    """v0.9.5 SS: the Fortune shrine failing: a short low thud, a falling FM sweep (420 to 110 Hz) and a crackle."""
    n = n_of(0.55)
    sweep = fm(curve(420, 110, n), 1.5, curve(3.0, 0.8, n, "lin"), n) * env(n, 0.004, 0.3) * 0.8
    m = n_of(0.12)
    thud = one_pole_lp(osc(curve(95, 45, m), "sine", m), 400) * env(m, 0.002, 0.05) * 0.9
    crack = bandpass(noise(r, n), curve(3200, 500, n), 1.2) * env(n, 0.002, 0.2)
    gate = (noise(r, n) > -0.2).astype(float)  # crackle: the noise chops in and out
    crackle = crack * one_pole_lp(gate, 1500) * 0.55
    x = bitcrush(soft_clip(mix(sweep, thud, crackle), 1.3), 7, 2)
    return echo(x, 70, 0.3, 0.2, 2500, 0.15)


def s_gamble_win(r):
    """v0.9.5 SS: the Fortune shrine paying out: a bright rising two-note chime a fifth apart, with a shimmer tail."""
    m = n_of(0.33)
    first = metal_ping(0.33, 1046.5, 2.0, 1.4, 0.16) * 0.55
    second = at(metal_ping(0.33, 1568.0, 2.0, 1.4, 0.2) * 0.55, 0.12)
    shimmer = at(bandpass(noise(r, m), curve(5200, 8000, m), 6.0) * env(m, 0.1, 0.2) * 0.25, 0.12)
    return echo(mix(first, second, shimmer), 60, 0.4, 0.3, 6000, 0.15)


def s_boss_floor_burst(r):
    """v0.4.0 BO: a flood's lanes bursting up (spears through the floor, molten metal): a crack and a hiss."""
    n = n_of(0.7)
    crack = bandpass(noise(r, n), curve(3000, 600, n), 1.5) * env(n, 0.001, 0.06)
    thud = osc(curve(140, 50, n), "sine") * env(n, 0.002, 0.12)
    hiss = one_pole_hp(noise(r, n), 3500) * env(n, 0.04, 0.35) * 0.35
    x = soft_clip(mix(crack, thud, hiss), 1.5)
    return echo(bitcrush(x, 7, 2), 120, 0.35, 0.3, 2500, 0.4)


def s_boss_slam(r):
    n = n_of(0.7)
    boom = osc(curve(120, 32, n), "sine") * env(n, 0.002, 0.2)
    crunch = one_pole_lp(noise(r, n), curve(4000, 300, n)) * env(n, 0.001, 0.09)
    x = soft_clip(mix(boom * 1.2, crunch * 0.8), 2.0)
    return echo(bitcrush(x, 7, 2), 180, 0.4, 0.35, 1500, 0.6)


def s_boss_laser(r):
    n = n_of(0.9)
    t = np.arange(n) / RATE
    buzz = fm(220.0, 1.01, 3.0 + 2.0 * np.sin(2 * np.pi * 11 * t), n)
    sizzle = one_pole_hp(noise(r, n), 5000) * 0.25
    x = mix(buzz * 0.6, sizzle) * env(n, 0.02, 0.6)
    return echo(bitcrush(x, 6, 2), 100, 0.35, 0.3, 3500, 0.35)


def s_boss_mortar(r):
    n = n_of(0.18)
    thoomp = osc(curve(200, 60, n), "sine") * env(n, 0.002, 0.05)
    m = n_of(0.45)
    whistle = osc(curve(2400, 700, m), "sine") * env(m, 0.05, 0.3) * 0.3
    return echo(mix(thoomp, at(whistle, 0.1)), 140, 0.35, 0.3, 3000, 0.35)


def s_boss_stagger(r):
    n = n_of(0.6)
    t = np.arange(n) / RATE
    down = osc(curve(900, 90, n) * (1 + 0.06 * np.sin(2 * np.pi * 9 * t)), "saw", n) * env(n, 0.005, 0.3)
    clank = metal_ping(0.4, 420, 1.73, 4.0, 0.12) * 0.5
    x = mix(one_pole_lp(down, 2500) * 0.6, clank)
    return echo(bitcrush(x, 6, 3), 130, 0.4, 0.35, 2500, 0.4)


def s_boss_phase(r):
    n = n_of(0.9)
    swell = one_pole_lp(noise(r, n), curve(200, 5000, n)) * np.linspace(0, 1, n) ** 2
    roar = osc(curve(70, 110, n), "saw", n) * np.linspace(0, 1, n) ** 1.5
    x = soft_clip(mix(swell * 0.8, roar * 0.6), 2.5)
    x = fade_tail(x, 0.05)
    return echo(bitcrush(x, 6, 2), 170, 0.4, 0.35, 2000, 0.5)


def s_boss_death(r):
    n = n_of(1.6)
    boom = osc(curve(140, 25, n), "sine") * env(n, 0.003, 0.5)
    rubble = one_pole_lp(noise(r, n), curve(5000, 200, n)) * env(n, 0.002, 0.4)
    fall = osc(curve(700, 50, n), "saw", n) * env(n, 0.05, 0.6) * 0.3
    pops = mix(*[at(s_bolt_hit(r) * 0.4, 0.15 + 0.17 * k) for k in range(5)])
    x = soft_clip(mix(boom * 1.2, rubble * 0.8, fall, pops), 2.0)
    return echo(bitcrush(x, 7, 2), 220, 0.45, 0.4, 1500, 1.0)


def s_boss_door_seal(r):
    n = n_of(0.35)
    clunk = osc(curve(110, 50, n), "square", n) * env(n, 0.002, 0.07)
    clunk = one_pole_lp(clunk, 900)
    m = n_of(0.45)
    hiss = one_pole_hp(noise(r, m), 3000) * env(m, 0.02, 0.15) * 0.4
    return echo(mix(clunk * 0.9, at(hiss, 0.12)), 160, 0.4, 0.35, 2000, 0.45)


def s_portal_open(r):
    n = n_of(1.2)
    chord = sum(fm(f * curve(0.5, 1.0, n), 2.0, 1.2, n) for f in (220.0, 330.0, 440.0, 660.0)) * 0.2
    chord *= np.linspace(0, 1, n) ** 1.2
    chord = fade_tail(chord, 0.15)
    shimmer = bandpass(noise(r, n), curve(2000, 8000, n), 10.0) * np.linspace(0, 1, n) * 0.5
    return echo(mix(chord, shimmer), 180, 0.45, 0.4, 4000, 0.8)


def s_deep_portal_open(r):
    """v0.5.0 RT: the Deep gate opening: a low detuned drone that swells, a falling growl and a dark rumble."""
    n = n_of(1.6)
    drone = sum(fm(f * curve(0.7, 1.0, n), 1.5, 2.2, n) for f in (55.0, 82.4, 110.0, 116.5)) * 0.22
    drone *= np.linspace(0, 1, n) ** 0.8
    drone = fade_tail(one_pole_lp(drone, 1600), 0.25)
    growl = bitcrush(osc(curve(140, 60, n), "saw", n) * env(n, 0.3, 0.6), 6, 3) * 0.25
    rumble = one_pole_lp(noise(r, n), 220) * np.linspace(0, 1, n) * 0.9
    return echo(mix(drone, one_pole_lp(growl, 900), rumble), 240, 0.5, 0.4, 1800, 0.9)


def s_floor_enter(r):
    w = whoosh(r, 0.6, 5000, 400, 1.5, 0.25)
    n = n_of(0.8)
    drone = osc(55.0, "saw", n) * env(n, 0.05, 0.35)
    hit = osc(curve(90, 40, n_of(0.4)), "sine") * env(n_of(0.4), 0.003, 0.12)
    return echo(mix(w * 0.6, at(one_pole_lp(drone, 700) * 0.5, 0.35), at(hit, 0.35)), 200, 0.45, 0.4, 2500, 0.7)


def s_ui_move(r):
    n = n_of(0.035)
    tick = osc(1500.0, "square", n) * env(n, 0.001, 0.008)
    return echo(one_pole_lp(tick, 5000) * 0.4, 40, 0.25, 0.2, 5000, 0.05)


def s_ui_confirm(r):
    x = notes((880.0, 1318.5), 0.05, 0.08, "square", 0.03, 5000) * 0.5
    return echo(x, 70, 0.3, 0.25, 5000, 0.12)


def s_ui_back(r):
    x = notes((1046.5, 698.46), 0.05, 0.07, "square", 0.03, 4000) * 0.5
    return echo(x, 70, 0.3, 0.25, 4000, 0.1)


def s_low_hp_heartbeat(r):
    def beat(f, level):
        n = n_of(0.16)
        return osc(curve(f, f * 0.6, n), "sine") * env(n, 0.003, 0.05) * level

    x = mix(beat(70, 1.0), at(beat(60, 0.7), 0.17))
    return echo(one_pole_lp(x, 400), 120, 0.2, 0.15, 800, 0.1)



# --- v0.3.5 K: the build skills and the cold Vent click ---------------------------------------------------------
def s_skill_lunge_cleave(r):
    """The Lunge Cleave: a rising rush over the 0.2 s lunge, then one heavy, wide slash with a low ring."""
    rush = whoosh(r, 0.24, 300, 2400, 2.2, 0.1)
    n = n_of(0.3)
    slash = bandpass(noise(r, n), curve(5200, 900, n), 2.5) * env(n, 0.003, 0.09)
    ring = metal_ping(0.45, 330.0, 1.41, 2.0, 0.14) * 0.35
    thump = osc(curve(110, 50, n_of(0.18)), "sine") * env(n_of(0.18), 0.002, 0.05) * 0.6
    return echo(mix(rush * 0.7, at(mix(slash, ring, thump), 0.2)), 90, 0.25, 0.2, 3000, 0.2)


def s_skill_scatter_blast(r):
    """The Scatter Blast: a short, dry, crunchy boom with a spray of pellet ticks."""
    n = n_of(0.32)
    boom = one_pole_lp(noise(r, n), curve(6000, 500, n)) * env(n, 0.001, 0.07)
    body = osc(curve(160, 55, n), "sine") * env(n, 0.002, 0.08) * 0.8
    ticks = mix(*[at(one_pole_hp(noise(r, n_of(0.01)), 3000) * env(n_of(0.01), 0.0005, 0.003), 0.02 + k * 0.011) for k in range(7)])
    return echo(mix(bitcrush(boom, 7, 2), body, ticks * 0.4), 60, 0.2, 0.15, 2500, 0.12)


def s_vent_cold(r):
    """Vent pressed under Hot: a small, dull, cold click (nothing vented)."""
    n = n_of(0.07)
    click = bandpass(noise(r, n), 1800, 6.0) * env(n, 0.0005, 0.012)
    tone = osc(420.0, "sine", n) * env(n, 0.001, 0.02) * 0.4
    return mix(click, tone)


# --- v0.5.0 EV: event rooms and curses ---------------------------------------------------------------------------
def s_event_open(r):
    """An event pedestal wakes: a soft glassy chord rising out of a hum, with a shimmer on top."""
    n = n_of(0.75)
    hum = osc(curve(110, 165, n), "sine") * np.linspace(0, 1, n) ** 0.5 * env(n, 0.05, 0.5) * 0.4
    chord = sum(fm(f, 3.0, 0.8, n) for f in (440.0, 554.37, 659.25)) * env(n, 0.08, 0.45) * 0.25
    shimmer = bandpass(noise(r, n), curve(3000, 7000, n), 12.0) * env(n, 0.15, 0.3) * 0.3
    return echo(mix(hum, chord, shimmer), 150, 0.4, 0.35, 4000, 0.5)


def s_curse_gain(r):
    """A curse taken: a detuned falling drone with a low crushed growl, ominous but short."""
    n = n_of(0.9)
    a = osc(curve(330, 92, n), "saw", n)
    b = osc(curve(347, 97, n), "saw", n)
    drone = one_pole_lp(mix(a, b) * 0.5, curve(3000, 400, n)) * env(n, 0.01, 0.55)
    growl = bitcrush(osc(curve(70, 45, n), "square", n) * env(n, 0.02, 0.4), 5, 4) * 0.35
    return echo(soft_clip(mix(drone, growl), 1.6), 190, 0.45, 0.35, 1800, 0.6)


def s_ambush_start(r):
    """The Ambush Cache's seal breaks: a hard alarm stab, two klaxon blips and a metal clank."""
    n = n_of(0.16)
    blip = one_pole_lp(osc(880.0, "square", n), 3500) * env(n, 0.002, 0.08)
    clank = metal_ping(0.5, 210, 1.41, 3.5, 0.15) * 0.6
    stab = one_pole_lp(noise(r, n_of(0.12)), 2500) * env(n_of(0.12), 0.001, 0.04)
    return echo(mix(stab, clank, at(blip, 0.08), at(blip * 0.8, 0.26)), 120, 0.35, 0.3, 3000, 0.35)


def s_event_done(r):
    """An event paid out (the ambush cleared, the drone rebooted): a bright rising arpeggio and a chime."""
    x = notes((523.25, 659.25, 783.99, 1046.5), 0.07, 0.16, "square", 0.05, 4500) * 0.45
    chime = metal_ping(0.6, 1568.0, 2.0, 1.5, 0.2) * 0.25
    return echo(mix(x, at(chime, 0.21)), 110, 0.35, 0.3, 5000, 0.4)


# --- v0.4.0 AB: the three element abilities and the Overrun room -------------------------------------------------


def s_arc_field(r):
    """Arc Field: a dry electric crack with a buzzing FM tail."""
    n = n_of(0.22)
    crack = one_pole_hp(noise(r, n), 2500) * env(n, 0.0005, 0.03)
    buzz = fm(curve(900, 300, n), 3.01, 4.0, n) * env(n, 0.002, 0.08) * 0.5
    return echo(bitcrush(mix(crack, buzz), 7, 2), 60, 0.25, 0.2, 5000, 0.12)


def s_frost_nova(r):
    """Frost Nova: a glassy chime over a falling, cold whoosh."""
    w = whoosh(r, 0.45, 6000, 1500, 3.0, 0.15) * 0.6
    chime = metal_ping(0.6, 1568.0, 2.76, 1.6, 0.18) * 0.45
    n = n_of(0.45)
    sparkle = bandpass(noise(r, n), 7000, 8.0) * env(n, 0.005, 0.12) * 0.4
    return echo(mix(w, chime, sparkle), 110, 0.35, 0.3, 6000, 0.3)


def s_flame_trail(r):
    """Flame Trail: a short soft crackle of fire."""
    n = n_of(0.18)
    roar = one_pole_lp(noise(r, n), 900) * env(n, 0.01, 0.08) * 0.6
    pops = mix(*[at(one_pole_hp(noise(r, n_of(0.008)), 2000) * env(n_of(0.008), 0.0005, 0.003), 0.02 + 0.037 * k) for k in range(4)])
    return mix(roar, pops * 0.5)


def s_overrun_enter(r):
    """Walking into the Overrun room: a low alarm, two falling square stabs over a rumble."""
    stabs = notes((220.0, 164.81), 0.16, 0.14, "square", 0.08, 1800) * 0.5
    n = n_of(0.6)
    rumble = one_pole_lp(noise(r, n), 300) * env(n, 0.02, 0.3) * 0.7
    return echo(mix(stabs, rumble), 150, 0.4, 0.35, 2000, 0.4)


def s_overrun_clear(r):
    """The Overrun room cleared: a rising, bright four-note arpeggio with a shimmer."""
    x = notes((523.25, 659.25, 783.99, 1046.5), 0.07, 0.12, "square", 0.05, 6000) * 0.5
    n = n_of(0.5)
    shimmer = bandpass(noise(r, n), curve(3000, 9000, n), 10.0) * np.linspace(1, 0, n) * 0.3
    return echo(mix(x, at(shimmer, 0.15)), 120, 0.4, 0.3, 5000, 0.4)


def s_arrival_altar(r):
    """v0.9.0 SA (owner Q16: "Your model, my sound": the lead's placeholder until the owner sends one): floor 1's altar.
    A hum that climbs in pitch and swells for 2.3 s (a detuned FM drone, a rising shimmer, a pulse that speeds up), then
    the pop at 2.3 s (AltarStage.Look.cue_peak_s, the file's peak): a bright thump, a burst of noise and a glassy chime
    that ring out."""
    rise = 2.3
    n = n_of(rise)
    swell = np.linspace(0.0, 1.0, n) ** 2.2
    hum = sum(fm(f * curve(1.0, 2.0, n), 2.0, 0.6 + 1.4 * swell, n) for f in (110.0, 110.8, 165.0)) * 0.12
    pulse = 0.75 + 0.25 * np.sin(phase(curve(3.0, 14.0, n)))
    shimmer = bandpass(noise(r, n), curve(1500, 6500, n), 9.0) * 0.4
    build = one_pole_lp(hum * pulse, 2400) * swell + shimmer * swell
    m = n_of(0.5)
    thump = osc(curve(180, 45, m), "sine") * env(m, 0.002, 0.12)
    burst = one_pole_lp(noise(r, m), 5000) * env(m, 0.001, 0.05)
    chime = sum(osc(f, "sine", m) for f in (880.0, 1318.5, 1760.0)) * env(m, 0.002, 0.16) * 0.22
    return mix(build, at(mix(thump, burst * 0.6, chime), rise))


def s_pylon_lock(r):
    """v0.9.0 FA (owner Q18: "it locks in with a sound"; the lead's placeholder): a rune pylon switching on. A heavy
    stone clunk, then a violet glassy chord that rises and rings out."""
    m = n_of(0.25)
    clunk = osc(curve(120, 50, m), "sine") * env(m, 0.002, 0.06) + one_pole_lp(noise(r, m), 900) * env(m, 0.001, 0.03)
    n = n_of(0.9)
    chord = sum(fm(f * curve(0.97, 1.0, n), 2.0, 0.8, n) for f in (311.1, 392.0, 466.2, 622.3)) * 0.12
    chord *= env(n, 0.06, 0.35)
    shimmer = bandpass(noise(r, n), curve(2500, 6000, n), 9.0) * env(n, 0.08, 0.3) * 0.25
    return echo(mix(clunk, at(mix(chord, shimmer), 0.06)), 150, 0.4, 0.35, 3500, 0.3)


def s_final_altar(r):
    """v0.9.0 FA (the lead's placeholder): the purple altar's buildup before the Colossus rises, darker than the
    arrival's. A low detuned drone and a rising choir-like FM swell for 2.2 s, a pulse speeding up, then at 2.2 s
    (AltarStage.final().cue_peak_s, the file's peak) a deep boom with a falling growl and a dark rumble."""
    rise = 2.2
    n = n_of(rise)
    swell = np.linspace(0.0, 1.0, n) ** 2.0
    drone = sum(fm(f * curve(1.0, 1.5, n), 1.5, 0.8 + 1.6 * swell, n) for f in (55.0, 55.6, 82.4, 110.0)) * 0.12
    pulse = 0.7 + 0.3 * np.sin(phase(curve(2.0, 12.0, n)))
    hiss = bandpass(noise(r, n), curve(800, 4000, n), 6.0) * 0.3
    build = one_pole_lp(drone * pulse, 1400) * swell + hiss * swell
    m = n_of(0.7)
    boom = osc(curve(110, 30, m), "sine") * env(m, 0.002, 0.2)
    growl = one_pole_lp(bitcrush(osc(curve(90, 40, m), "saw", m), 6, 3), 700) * env(m, 0.005, 0.25) * 0.4
    rumble = one_pole_lp(noise(r, m), 300) * env(m, 0.001, 0.3) * 0.6
    return mix(build, at(mix(boom, growl, rumble), rise))


def s_timer_beep(r):
    """v0.9.0 TD (owner W §2: "Slow beeps at first. Increasing frequency as time passes"; the lead's placeholder for
    docs/art/requests/v0.9.0_ART_LIST.md §6 `timer_beep`): one short clean beep, 0.09 s; the game repeats it faster
    and faster (TimedDoorView.beep_ticks). A sine at 1.9 kHz with a soft octave, a fast attack and a short ring."""
    m = n_of(0.09)
    tone = osc(1900.0, "sine", m) + osc(3800.0, "sine", m) * 0.15
    return tone * env(m, 0.002, 0.07) * 0.8


def s_laser_loop(r):
    """v0.9.0 LZ (the lead's placeholder for docs/art/requests/v0.9.0_ART_LIST.md §6 `laser_loop`: "the beam's
    sustained hum (loopable)"): 0.5 s that loops seamlessly while the beam is held (AudioDirector.hold). Every partial,
    the FM buzz and the 8 Hz wobble complete whole cycles over the loop, so the last sample runs into the first: a low
    hum on 110 Hz with its harmonics, a thin FM buzz on top."""
    t = np.arange(n_of(0.5)) / RATE
    partials = ((110, 0.5), (220, 0.35), (330, 0.18), (880, 0.12), (1760, 0.05))
    hum = sum(a * np.sin(2.0 * np.pi * f * t) for f, a in partials)
    buzz = np.sin(2.0 * np.pi * 440.0 * t + 1.5 * np.sin(2.0 * np.pi * 660.0 * t)) * 0.12
    return (hum + buzz) * (0.8 + 0.2 * np.sin(2.0 * np.pi * 8.0 * t))


def s_bomb_throw(r):
    """v0.9.0 BM (the lead's placeholder for docs/art/requests/v0.9.0_ART_LIST.md §6 `bomb_throw`: "a bomb toss"; the
    blast reuses `bomb_blast`): 0.26 s, a short airy whoosh rising 500 to 1800 Hz and the soft thump of the toss."""
    n = n_of(0.26)
    wh = bandpass(noise(r, n), curve(500.0, 1800.0, n), 2.5) * env(n, 0.02, 0.1) * 0.9
    m = n_of(0.07)
    thump = osc(curve(180.0, 70.0, m), "sine", m) * env(m, 0.001, 0.03) * 0.8
    return mix(wh, thump)


def s_pillar_turn(r):
    """v0.9.0 RA (owner Q22; the lead's placeholder for docs/art/requests/v0.9.0_ART_LIST.md `pillar_turn`): a stone
    drum grinding a quarter round, 0.45 s: band-passed grit wobbling round 260 Hz over a low saw rumble, ending on a
    soft clunk as it locks. (This machine had no numpy: the committed file was rendered by a pure-Python copy of this
    recipe whose noise differs, so a numpy run re-renders it slightly differently.)"""
    n = n_of(0.45)
    t = np.arange(n) / RATE
    grit = bandpass(noise(r, n), 260.0 + 120.0 * np.sin(2 * np.pi * 7.0 * t), 2.0)
    rumble = one_pole_lp(osc(curve(70.0, 55.0, n), "saw", n) * 0.35, 400.0)
    body = (grit + rumble) * env(n, 0.03, 0.25) * (0.75 + 0.25 * np.sin(2 * np.pi * 11.0 * t))
    m = n_of(0.12)
    clunk = at(osc(curve(140.0, 60.0, m), "sine", m) * env(m, 0.002, 0.04), 0.33)
    return mix(body, clunk * 0.9)


def s_wall_break(r):
    """v0.9.0 DX (the lead's placeholder for the art list's `wall_break`; rendered like `pillar_turn`, without numpy):
    a cracked wall giving way, 0.9 s: a sharp crack, a deep falling boom and a crumble of stone darkening as it
    settles."""
    n = n_of(0.9)
    c = n_of(0.05)
    crack = one_pole_hp(noise(r, c), 1500.0) * env(c, 0.001, 0.015)
    b = n_of(0.5)
    boom = osc(curve(90.0, 38.0, b), "sine", b) * env(b, 0.003, 0.18)
    crumble = one_pole_lp(noise(r, n), curve(2400.0, 300.0, n)) * env(n, 0.02, 0.35) * 0.7
    return mix(crack * 0.8, boom, crumble)


def s_container_break(r):
    """v0.9.0 DX (`container_break`; the same render): a crate or an urn smashing, 0.3 s: a band-passed snap sweeping
    down with a short hollow knock."""
    n = n_of(0.3)
    snap = bandpass(noise(r, n), curve(2600.0, 900.0, n), 3.0) * env(n, 0.001, 0.07)
    m = n_of(0.1)
    knock = osc(curve(220.0, 120.0, m), "sine", m) * env(m, 0.001, 0.03)
    return mix(snap, knock * 0.6)


def s_barrel_fuse(r):
    """v0.9.0 DX (`barrel_fuse`; the same render): an explosive barrel's lit fuse, 1.0 s (the fuse's length): a
    fluttering high hiss over a thin rising whine."""
    n = n_of(1.0)
    t = np.arange(n) / RATE
    hiss = one_pole_hp(noise(r, n), 3000.0) * (0.6 + 0.4 * np.sin(2 * np.pi * 23.0 * t))
    rise = osc(curve(600.0, 1400.0, n), "sine", n) * 0.12
    return (hiss + rise) * env(n, 0.02, 2.0)


def s_barrel_blast(r):
    """v0.9.0 DX (`barrel_blast`; the same render): the barrel's blast, 1.0 s: a noise burst closing from bright to
    dark over a deep falling boom."""
    n = n_of(1.0)
    burst = one_pole_lp(noise(r, n), curve(5000.0, 200.0, n)) * env(n, 0.002, 0.25)
    boom = osc(curve(110.0, 30.0, n), "sine", n) * env(n, 0.003, 0.3)
    return mix(burst, boom * 1.2)


def s_void_hum(r):
    """v0.9.0 VP (the lead's placeholder for docs/art/requests/v0.9.0_ART_LIST.md §6 `void_hum`: "a low warping hum for
    the void shot"): 0.42 s, a low sine falling 92 to 58 Hz whose pitch warps with a slow 7 Hz bend, a soft FM growl
    under it and a dark airy swirl of noise sinking 420 to 160 Hz, swelling in and fading out."""
    m = n_of(0.42)
    bend = curve(92.0, 58.0, m) * (1.0 + 0.06 * np.sin(2.0 * np.pi * 7.0 * np.arange(m) / RATE))
    hum = osc(bend, "sine") * env(m, 0.04, 0.22) * 0.9
    growl = one_pole_lp(fm(bend * 2.0, 0.5, 1.6, m), 600) * env(m, 0.06, 0.18) * 0.35
    swirl = bandpass(noise(r, m), curve(420.0, 160.0, m), 3.0) * env(m, 0.08, 0.16) * 0.5
    return mix(hum, growl, swirl)


def s_lance_charge(r):
    """v0.9.0 AF1b (owner: "a circle … that circles like a charging energy … like a lowkey haduoken"; the agent's
    placeholder): 1.25 s, the Lance's charge-up: a hum rising 110 to 330 Hz with an FM shimmer an octave up, a
    tremolo speeding up from 6 to 22 Hz as it fills, and a swirl of noise rising 400 to 2600 Hz, swelling in over the
    1.2 s charge and held briefly at the top."""
    m = n_of(1.25)
    t = np.arange(m) / RATE
    rise = curve(110.0, 330.0, m)
    swell = np.minimum(1.0, np.linspace(0.15, 1.25, m)) * env(m, 0.01, 2.0)
    trem_hz = curve(6.0, 22.0, m)
    trem = 0.7 + 0.3 * np.sin(phase(trem_hz))
    hum = osc(rise, "sine") * 0.8 + osc(rise * 2.0, "tri") * 0.2
    shimmer = fm(rise * 2.0, 1.5, 1.2 + 1.5 * t / t[-1], m) * 0.3
    swirl = bandpass(noise(r, m), curve(400.0, 2600.0, m), 4.0) * 0.4
    return echo(mix(hum, shimmer, swirl) * trem * swell, 80, 0.25, 0.2, 3500, 0.12)


def s_lance_release(r):
    """v0.9.0 AF1b (the agent's placeholder for the Lance's release): 0.5 s, a whoosh of noise sweeping 3200 down to
    500 Hz under a bright FM zap falling 880 to 140 Hz and a soft low thump (the push back), with a short echo."""
    w = whoosh(r, 0.42, 3200, 500, 2.2, 0.16)
    m = n_of(0.3)
    zap = fm(curve(880.0, 140.0, m), 2.0, 2.5 * env(m, 0.001, 0.08), m) * env(m, 0.002, 0.1) * 0.6
    k = n_of(0.2)
    thump = osc(curve(120.0, 45.0, k), "sine", k) * env(k, 0.003, 0.07) * 0.8
    return echo(mix(w, zap, thump), 75, 0.25, 0.22, 3000, 0.1)


def s_wave_fire(r):
    """v0.9.0 AF3 (owner Q7, ATTACK_FORMS F9; the agent's placeholder for the Gun's Wave): 0.55 s (0.75 s with its
    echo), a wide rolling whoosh: noise swept up 300 to 1400 Hz as it swells and washes out, over a soft low swell
    rising 70 to 110 Hz and a short glassy shimmer on top, so the slow band reads as a wave leaving."""
    n = n_of(0.55)
    wash = bandpass(noise(r, n), curve(300.0, 1400.0, n, "lin"), 2.0) * env(n, 0.09, 0.35) * 0.8
    swell = osc(curve(70.0, 110.0, n), "sine", n) * env(n, 0.06, 0.3) * 0.6
    shimmer = bandpass(noise(r, n), 3800.0, 6.0) * env(n, 0.02, 0.12) * 0.25
    return echo(mix(wash, swell, shimmer), delay_ms=90.0, feedback=0.25, mix=0.25, tail=0.2)


def s_wisp_fire(r):
    """v0.9.0 AF3 (owner Q7, ATTACK_FORMS F10; the agent's placeholder for a wisp's shot): 0.14 s, a small airy chirp:
    a soft FM blip falling 1500 to 900 Hz with a breath of high noise, lighter than the Gun's own shot."""
    n = n_of(0.14)
    blip = fm(curve(1500.0, 900.0, n), 2.0, 0.8, n) * env(n, 0.002, 0.07) * 0.7
    air = bandpass(noise(r, n), 5000.0, 4.0) * env(n, 0.002, 0.04) * 0.2
    return mix(blip, air)


def s_rune_burst(r):
    """v0.9.5 FC0 (owner: Rune Explosion, a violet shield bursting from the hero; the agent's placeholder): 0.5 s, a
    soft low whoomp (a sine falling 120 to 55 Hz), a rising airy shimmer (noise swept 900 to 4200 Hz as the ring grows)
    and a short glassy tail (two FM chimes) as it fades."""
    n = n_of(0.5)
    whoomp = osc(curve(120.0, 55.0, n), "sine", n) * env(n, 0.006, 0.22) * 0.9
    shimmer = bandpass(noise(r, n), curve(900.0, 4200.0, n, "lin"), 3.0) * env(n, 0.12, 0.3) * 0.5
    m = n_of(0.3)
    chime = fm(1175.0, 2.0, 1.2 * np.exp(-np.arange(m) / RATE / 0.1), m) * env(m, 0.002, 0.14) * 0.22
    chime2 = fm(1568.0, 2.0, 1.0 * np.exp(-np.arange(m) / RATE / 0.1), m) * env(m, 0.002, 0.12) * 0.15
    tail = mix(at(chime, 0.2, n), at(chime2, 0.23, n))
    return mix(whoomp, shimmer, tail)


def s_purple_runes(r):
    """v0.9.0 DP (owner Q26b; the lead's placeholder for the purple runes awakening): 1.7 s: six glassy FM chimes
    rising one every 0.15 s (as the ring of runes lights, PurpleRuneView.STEP_S) over a swelling violet drone, then a
    deep resonant thump with a short echo as the last rune lands (the camera's thud)."""
    n = n_of(1.3)
    t = np.arange(n) / RATE
    swell = np.minimum(1.0, t / 0.9) ** 1.5
    drone = one_pole_lp(osc(curve(55.0, 62.0, n), "saw", n), 500.0) * 0.35
    air = bandpass(noise(r, n), curve(400.0, 1600.0, n), 3.0) * 0.25
    body = (drone + air) * swell * env(n, 0.02, 0.6)
    chimes = []
    for k, f in enumerate([330.0, 392.0, 440.0, 523.0, 587.0, 698.0]):
        m = n_of(0.5)
        ping = fm(f, 2.0, 1.4 * np.exp(-np.arange(m) / RATE / 0.12), m) * env(m, 0.002, 0.16)
        chimes.append(at(ping * 0.45, 0.15 * k))
    b = n_of(0.8)
    thump = osc(curve(80.0, 34.0, b), "sine", b) * env(b, 0.003, 0.28)
    ring = fm(curve(196.0, 180.0, b), 1.5, 0.8, b) * env(b, 0.004, 0.25) * 0.25
    land = echo(mix(thump, ring), delay_ms=120.0, feedback=0.3, mix=0.3, tail=0.3)
    return mix(body, *chimes, at(land, 0.9))


def s_lockdown_close(r):
    """v0.9.0 LK (owner Q21: "a visible seal with a sound"; the lead's placeholder for `lockdown_close`): 0.9 s: the
    iron bars drop (a short falling scrape, 0.25 s) and slam home: a heavy low clank with a metallic ring and a short
    echo, so the room reads as locked."""
    d = n_of(0.25)
    scrape = bandpass(noise(r, d), curve(2400.0, 900.0, d), 6.0) * env(d, 0.01, 0.2) * 0.35
    n = n_of(0.55)
    clank = one_pole_lp(osc(curve(120.0, 45.0, n), "square", n), 1100.0) * env(n, 0.002, 0.12)
    ring = sum(fm(f, 1.41, 2.2, n) for f in (310.0, 467.0, 701.0)) * env(n, 0.002, 0.22) * 0.18
    body = echo(mix(clank, ring), delay_ms=140.0, feedback=0.35, mix=0.3, damp=2500.0, tail=0.3)
    return mix(scrape, at(body, 0.22))


def s_lockdown_open(r):
    """v0.9.0 LK (the lead's placeholder for `lockdown_open`): 1.4 s: the bars grind up: a rising chain-and-gear
    rattle (filtered noise ticking at 18 Hz) over a low motor groan, ending in a light clack as they lock up."""
    n = n_of(1.2)
    t = np.arange(n) / RATE
    ticks = (np.sin(2.0 * np.pi * 18.0 * t) > 0.6).astype(float)
    rattle = bandpass(noise(r, n), curve(700.0, 1600.0, n), 5.0) * (0.3 + 0.7 * ticks) * 0.35
    groan = one_pole_lp(osc(curve(55.0, 80.0, n), "saw", n), 400.0) * 0.4
    body = (rattle + groan) * env(n, 0.05, 1.0)
    c = n_of(0.2)
    clack = one_pole_lp(osc(curve(240.0, 120.0, c), "square", c), 1500.0) * env(c, 0.001, 0.05) * 0.7
    return mix(body, at(clack, 1.15))


def s_glaive_throw(r):
    """v0.9.0 AF2 (the agent's placeholder for the Glaive form's throw, owner Q7 F7 "a spinning disc that flies out and
    returns"): 0.38 s, an airy whir whose band rises 700 to 2400 Hz and falls back, chopped at a 22 Hz spin (the disc's
    blades), over a thin metallic ring and the soft flick of the release."""
    n = n_of(0.38)
    t = np.arange(n) / RATE
    band = np.concatenate([curve(700.0, 2400.0, n // 2), curve(2400.0, 900.0, n - n // 2)])
    chop = 0.55 + 0.45 * np.sin(2.0 * np.pi * 22.0 * t) ** 2
    whir = bandpass(noise(r, n), band, 3.0) * chop * env(n, 0.03, 0.16) * 0.9
    ring = metal_ping(0.3, 1320.0, ratio=1.5, index=1.8, decay=0.09) * 0.25
    m = n_of(0.05)
    flick = one_pole_hp(noise(r, m), 2500.0) * env(m, 0.001, 0.015) * 0.6
    return mix(whir, ring, flick)


def s_seekers_fire(r):
    """v0.9.0 AF2 (the agent's placeholder for the Seekers form's volley, owner Q7 F8 "three small darts that curve to
    the nearest enemies"): 0.2 s, three quick glassy chirps 35 ms apart, each an FM ping sweeping up (1500 to 2600 Hz,
    a little higher each), with a breath of high air under them."""
    chirps = []
    for k in range(3):
        m = n_of(0.09)
        f = curve(1500.0 + 150.0 * k, 2600.0 + 200.0 * k, m)
        ping = fm(f, 2.0, 1.2 * np.exp(-np.arange(m) / RATE / 0.03), m) * env(m, 0.001, 0.035)
        chirps.append(at(ping * 0.5, 0.035 * k))
    n = n_of(0.2)
    air = one_pole_hp(noise(r, n), 4000.0) * env(n, 0.005, 0.06) * 0.2
    return mix(air, *chirps)


def s_shrine_blood(r):
    """v0.9.0 SH (owner Q29b, W36; the lead's placeholder for `shrine_blood`): 1.0 s: the Blood Shrine takes its
    price: two low heartbeat thumps, then a dark wet drain (low-passed noise sweeping down) under a minor-second
    shimmer, so paying HP reads as a cost."""
    beats = []
    for k, t0 in enumerate((0.0, 0.28)):
        n = n_of(0.18)
        thump = one_pole_lp(osc(curve(90.0 - 15.0 * k, 40.0, n), "sine", n), 400.0) * env(n, 0.004, 0.14)
        beats.append(at(thump * (0.9 - 0.2 * k), t0))
    d = n_of(0.6)
    drain = one_pole_lp(noise(r, d), 900.0) * env(d, 0.08, 0.5) * 0.35
    drain = bandpass(drain, curve(800.0, 220.0, d), 3.0)
    shimmer = (fm(311.0, 1.06, 1.5, d) + fm(330.0, 1.06, 1.5, d)) * env(d, 0.1, 0.45) * 0.08
    return mix(*beats, at(mix(drain, shimmer), 0.4))


def s_shrine_chaos(r):
    """v0.9.0 SH (the lead's placeholder for `shrine_chaos`): 1.2 s: the Chaos Shrine wakes its challenge: a
    distorted rising roar (a saw sweep through a resonant band, with a noise rush) cut by a gong-like FM strike, so the room
    knows a fight is coming."""
    n = n_of(0.9)
    roar = bandpass(osc(curve(70.0, 160.0, n), "saw", n), curve(400.0, 1400.0, n), 4.0) * env(n, 0.05, 0.6)
    roar = roar + bandpass(noise(r, n), curve(500.0, 2000.0, n), 3.0) * env(n, 0.1, 0.6) * 0.3
    g = n_of(1.0)
    gong = sum(fm(f, 1.4, 3.0, g) for f in (98.0, 147.0, 233.0)) * env(g, 0.002, 0.8) * 0.25
    return mix(roar * 0.6, at(gong, 0.2))


def s_fountain_heal(r):
    """v0.9.0 HF (owner Q29b: "Healing fountains (rare, one use)"; the lead's placeholder for `fountain_heal`): 0.9 s:
    a splash of filtered noise, then three rising bell chimes (a major triad) with a short echo: water that heals."""
    s = n_of(0.35)
    splash = bandpass(noise(r, s), curve(2500.0, 900.0, s), 2.0) * env(s, 0.005, 0.3) * 0.4
    chimes = []
    for k, f in enumerate((660.0, 831.0, 988.0)):
        c = n_of(0.5)
        chimes.append(at(fm(f, 2.0, 1.2, c) * env(c, 0.003, 0.4) * 0.22, 0.12 + 0.11 * k))
    body = echo(mix(splash, *chimes), delay_ms=110.0, feedback=0.3, mix=0.25, damp=3000.0, tail=0.25)
    return body


def s_elite_arrive(r):
    """v0.9.0 EL (ELITES.md E0, art list `elite_arrive`; the agent's placeholder): 0.8 s, a short heavy burst for an
    elite rising: a low sub thump with a rising noise swell under it, then a bright metallic gold ring with a short
    echo, so it reads as a miniboss without a fanfare."""
    n = n_of(0.35)
    thump = one_pole_lp(osc(curve(110.0, 38.0, n), "sine", n), 300.0) * env(n, 0.003, 0.3)
    s = n_of(0.3)
    swell = bandpass(noise(r, s), curve(300.0, 1800.0, s), 3.0) * env(s, 0.25, 0.05) * 0.4
    m = n_of(0.6)
    ring = sum(fm(f, 1.5, 1.6, m) for f in (523.0, 784.0, 1046.0)) * env(m, 0.002, 0.45) * 0.14
    body = echo(mix(thump, at(ring, 0.12)), delay_ms=120.0, feedback=0.3, mix=0.25, damp=2600.0, tail=0.2)
    return mix(swell, at(body, 0.2))


def s_elite_slam(r):
    """v0.9.0 EL (E1, the Breaker's Ground Slam; the agent's placeholder): 0.9 s, the stone fist hitting the ground: a
    deep falling boom, a crack of rubble noise and a long low rumble of dust settling."""
    n = n_of(0.6)
    boom = one_pole_lp(osc(curve(80.0, 30.0, n), "sine", n), 220.0) * env(n, 0.002, 0.5)
    c = n_of(0.15)
    crack = one_pole_hp(noise(r, c), 900.0) * env(c, 0.001, 0.08) * 0.7
    d = n_of(0.8)
    rumble = one_pole_lp(noise(r, d), 260.0) * env(d, 0.05, 0.7) * 0.5
    return mix(boom, crack, at(rumble, 0.05))


def s_elite_rift(r):
    """v0.9.0 EL (E2, the Rift Hunter's mark; the agent's placeholder): 0.9 s, a rift tearing open on the floor: a
    thin rising violet whine (an FM tone sweeping up) over a breathy noise tear, cut short as it locks."""
    n = n_of(0.85)
    whine = fm(curve(380.0, 1150.0, n), 1.97, 1.4, n) * env(n, 0.08, 0.15) * 0.3
    tear = bandpass(noise(r, n), curve(1200.0, 3400.0, n), 4.0) * env(n, 0.2, 0.2) * 0.35
    return mix(whine, tear)


def s_elite_slash(r):
    """v0.9.0 EL (E2, the Rift Hunter reappearing and slashing; the agent's placeholder): 0.4 s, a pop of air as it
    reappears, then two quick blade swishes and a short metallic scrape."""
    p = n_of(0.08)
    pop = one_pole_lp(osc(curve(220.0, 90.0, p), "sine", p), 600.0) * env(p, 0.001, 0.06) * 0.7
    swishes = []
    for k in range(2):
        s = n_of(0.16)
        swishes.append(at(bandpass(noise(r, s), curve(900.0, 4200.0, s), 2.5) * env(s, 0.01, 0.1) * 0.6, 0.05 + 0.09 * k))
    scrape = metal_ping(0.25, 1750.0, ratio=1.41, index=2.0, decay=0.08) * 0.2
    return mix(pop, *swishes, at(scrape, 0.12))


def s_elite_charge(r):
    """v0.9.0 EL (E3, the Conduit charging its beam; the agent's placeholder): 1.4 s, a crystal hum rising in pitch and
    brightness (an FM drone sweeping up, its index growing) with a soft electric crackle, so the charge's length is
    heard."""
    n = n_of(1.4)
    t = np.arange(n) / RATE
    idx = np.linspace(0.5, 3.5, n)
    hum = fm(curve(160.0, 640.0, n), 2.0, idx, n) * env(n, 0.15, 0.08) * 0.35
    crackle = one_pole_hp(noise(r, n), 3000.0) * (np.sin(2.0 * np.pi * 23.0 * t) > 0.7) * np.linspace(0.05, 0.3, n)
    return mix(hum, crackle)


def s_elite_beam(r):
    """v0.9.0 EL (E3, the Conduit's beam firing; the agent's placeholder): 0.6 s, a bright zap: a fast downward FM
    sweep with a white-noise burst, then a short humming tail."""
    n = n_of(0.5)
    zap = fm(curve(2400.0, 300.0, n), 1.5, 3.0, n) * env(n, 0.002, 0.35) * 0.45
    b = n_of(0.12)
    burst = one_pole_hp(noise(r, b), 1500.0) * env(b, 0.001, 0.08) * 0.5
    tail = fm(220.0, 2.0, 1.0, n_of(0.6)) * env(n_of(0.6), 0.02, 0.5) * 0.15
    return mix(zap, burst, at(tail, 0.05))


def s_stress_break(r):
    """v0.9.5 SM (the Stress Mark's weak side broken): 0.3 s, a sharp metallic ting (two inharmonic FM partials that
    ring and fade) on a short noise crack."""
    n = n_of(0.3)
    ting = metal_ping(0.3, 2350.0, 1.47, 3.0, 0.12) * 0.55
    ting2 = metal_ping(0.3, 3620.0, 1.62, 2.0, 0.07) * 0.3
    c = n_of(0.03)
    crack = one_pole_hp(noise(r, c), 2000.0) * env(c, 0.0005, 0.012) * 0.6
    return mix(pad_to(ting, n), pad_to(ting2, n), crack)


SFX = [
    ("blade_slash_1", s_blade_slash_1),
    ("blade_slash_2", s_blade_slash_2),
    ("blade_slash_3", s_blade_slash_3),
    ("blade_thrust", s_blade_thrust),
    ("blade_spin", s_blade_spin),
    ("bolt_fire", s_bolt_fire),
    ("bolt_hit", s_bolt_hit),
    ("enemy_fire", s_enemy_fire),
    ("hit_taken", s_hit_taken),
    ("enemy_hit", s_enemy_hit),
    ("guard_block", s_guard_block),
    ("enemy_death_charger", s_enemy_death_charger),
    ("enemy_death_warden", s_enemy_death_warden),
    ("enemy_death_needle", s_enemy_death_needle),
    ("enemy_death_hatchling", s_enemy_death_hatchling),
    ("enemy_windup", s_enemy_windup),
    ("enemy_death_arc_caster", s_enemy_death_arc_caster),
    ("enemy_death_bomb_drone", s_enemy_death_bomb_drone),
    ("enemy_death_lens_drone", s_enemy_death_lens_drone),
    ("arc_bolt", s_arc_bolt),
    ("rune_erupt", s_rune_erupt),
    ("bomb_lob", s_bomb_lob),
    ("bomb_blast", s_bomb_blast),
    ("enemy_death_swarmer", s_enemy_death_swarmer),
    ("enemy_death_splitter", s_enemy_death_splitter),
    ("enemy_death_shield_bearer", s_enemy_death_shield_bearer),
    ("enemy_death_mender", s_enemy_death_mender),
    ("enemy_death_mine_layer", s_enemy_death_mine_layer),
    ("enemy_death_sniper", s_enemy_death_sniper),
    ("sniper_shot", s_sniper_shot),
    ("mine_arm", s_mine_arm),
    ("mine_blast", s_mine_blast),
    ("shield_bash", s_shield_bash),
    ("mender_heal", s_mender_heal),
    ("player_death", s_player_death),
    ("dash", s_dash),
    ("blink_out", s_blink_out),
    ("blink_in", s_blink_in),
    ("item_pickup", s_item_pickup),
    ("altar_open", s_altar_open),
    ("chest_open", s_chest_open),
    ("chest_refuse", s_chest_refuse),
    ("shard_collect", s_shard_collect),
    ("shop_open", s_shop_open),
    ("shop_buy", s_shop_buy),
    ("shop_sell", s_shop_sell),
    ("combo_unlock", s_combo_unlock),
    ("heat_threshold", s_heat_threshold),
    ("heat_overheat", s_heat_overheat),
    ("heat_vent", s_heat_vent),
    ("boss_telegraph", s_boss_telegraph),
    ("boss_telegraph_gatekeeper", s_boss_telegraph_gatekeeper),
    ("boss_telegraph_brood_mother", s_boss_telegraph_brood_mother),
    ("boss_telegraph_siege_engine", s_boss_telegraph_siege_engine),
    ("boss_telegraph_warlord", s_boss_telegraph_warlord),
    ("boss_telegraph_hive_lens", s_boss_telegraph_hive_lens),
    ("boss_telegraph_foundry", s_boss_telegraph_foundry),
    ("boss_telegraph_tidecaller", s_boss_telegraph_tidecaller),  # v0.9.0 NB1
    ("boss_tide_pull", s_boss_tide_pull),
    ("boss_telegraph_twin_wardens", s_boss_telegraph_twin_wardens),  # v0.9.0 NB2
    ("boss_twin_chain", s_boss_twin_chain),
    ("boss_telegraph_clockwork_judge", s_boss_telegraph_clockwork_judge),  # v0.9.0 NB3
    ("boss_judge_echo", s_boss_judge_echo),
    ("boss_telegraph_lantern_shade", s_boss_telegraph_lantern_shade),  # v0.9.0 NB4
    ("boss_shade_snuff", s_boss_shade_snuff),
    ("boss_shade_relight", s_boss_shade_relight),
    ("gamble_fail", s_gamble_fail),  # v0.9.5 SS
    ("gamble_win", s_gamble_win),
    ("boss_floor_burst", s_boss_floor_burst),
    ("boss_slam", s_boss_slam),
    ("boss_laser", s_boss_laser),
    ("boss_mortar", s_boss_mortar),
    ("boss_stagger", s_boss_stagger),
    ("boss_phase", s_boss_phase),
    ("boss_death", s_boss_death),
    ("boss_door_seal", s_boss_door_seal),
    ("portal_open", s_portal_open),
    ("deep_portal_open", s_deep_portal_open),
    ("floor_enter", s_floor_enter),
    ("ui_move", s_ui_move),
    ("ui_confirm", s_ui_confirm),
    ("ui_back", s_ui_back),
    ("low_hp_heartbeat", s_low_hp_heartbeat),
    ("skill_lunge_cleave", s_skill_lunge_cleave),
    ("skill_scatter_blast", s_skill_scatter_blast),
    ("vent_cold", s_vent_cold),
    ("event_open", s_event_open),
    ("curse_gain", s_curse_gain),
    ("ambush_start", s_ambush_start),
    ("event_done", s_event_done),
    ("arc_field", s_arc_field),
    ("frost_nova", s_frost_nova),
    ("flame_trail", s_flame_trail),
    ("overrun_enter", s_overrun_enter),
    ("overrun_clear", s_overrun_clear),
    ("arrival_altar", s_arrival_altar),
    ("pylon_lock", s_pylon_lock),
    ("final_altar", s_final_altar),
    ("timer_beep", s_timer_beep),
    ("bomb_throw", s_bomb_throw),
    ("void_hum", s_void_hum),
    ("wave_fire", s_wave_fire),  # v0.9.0 AF3
    ("wisp_fire", s_wisp_fire),
    ("rune_burst", s_rune_burst),  # v0.9.5 FC0
    ("pillar_turn", s_pillar_turn),
    ("wall_break", s_wall_break),
    ("container_break", s_container_break),
    ("barrel_fuse", s_barrel_fuse),
    ("barrel_blast", s_barrel_blast),
    ("purple_runes", s_purple_runes),
    ("lockdown_close", s_lockdown_close),
    ("lockdown_open", s_lockdown_open),
    ("lance_charge", s_lance_charge),
    ("lance_release", s_lance_release),
    ("glaive_throw", s_glaive_throw),
    ("seekers_fire", s_seekers_fire),
    ("shrine_blood", s_shrine_blood),
    ("shrine_chaos", s_shrine_chaos),
    ("fountain_heal", s_fountain_heal),
    ("elite_arrive", s_elite_arrive),  # v0.9.0 EL
    ("elite_slam", s_elite_slam),
    ("elite_rift", s_elite_rift),
    ("elite_slash", s_elite_slash),
    ("elite_charge", s_elite_charge),
    ("elite_beam", s_elite_beam),
    ("stress_break", s_stress_break),  # v0.9.5 SM
]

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
    """Proximity placeholder: an enemy's low growl, 2 s loop: a 70 Hz buzz with rough harmonics, its pitch rolling
    gently and a throat of band-limited noise."""
    n = n_of(PROX_SECONDS)
    t = np.arange(n) / n
    base = prox_cycles(70.0)
    roll = np.sin(2.0 * np.pi * t) * 0.04
    buzz = sum(a * np.sin(2.0 * np.pi * (base * h * t + roll * h)) for h, a in ((1, 0.6), (2, 0.4), (3, 0.3), (5, 0.15)))
    throat = loop_noise(r, n, 200, 900, 0.5) * (0.5 + 0.5 * loop_sine(n, 5)) * 0.35
    return (buzz + throat) * (0.7 + 0.3 * loop_sine(n, 2, 0.8))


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


def master_sfx(x):
    """The SFX master: DC blocked (25 Hz high-pass), the crush images tamed (9 kHz low-pass), peak-normalised,
    then a 1.5 ms fade-in and a 5 ms fade-out so no file starts or ends on a click."""
    x = one_pole_lp(one_pole_hp(np.asarray(x, dtype=float), 25.0), 9000.0)
    m = np.max(np.abs(x))
    x = x * (SFX_PEAK / m) if m > 0 else x
    a = n_of(0.0015)
    x[:a] *= np.linspace(0.0, 1.0, a)
    return fade_tail(x, 0.005)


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
    for sid, fn in SFX:
        x = master_sfx(fn(rng_for(sid)))
        pcm = to_pcm16(x)
        out.append(("sfx", sid, os.path.join(OUT_SFX, sid + ".wav"), pcm, wav_bytes(pcm)))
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
