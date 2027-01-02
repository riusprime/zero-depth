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

import abyss_beds
import abyss_layers
import encounter_layers
import forgotten_layers
import power_layers
import sound_layers
from form_sounds import ORB_REPEATS

GENERATOR_VERSION = 19
RATE = 44100
SFX_PEAK = 10 ** (-1.0 / 20.0)
AMB_PEAK = 10 ** (-6.0 / 20.0)
AMB_SECONDS = 10.0
LICENCE = (
    "Effects mixed by scripts/audio/generate_sfx.py with CC0 sources by Kenney, artisticdude, TinyWorlds, spookymodem, Assetsmith and the field recordists "
    "(scripts/audio/foley/README.md). New encounter layers from Zero Depth's original Sound "
    "Room recordings and CC0 field recordings (scripts/audio/foley/encounter_sources.json). "
    "Boss door opening and impact supplied by Rius. "
    "Original score recorded with CC0 samples from Versilian Studios Chamber Orchestra 2 Community "
    "Edition. The Heart arrangements use original synthesis and local stage recordings."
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


def s_platform_land(r):
    """Brief stone-and-air attack with a small resonant tail."""
    t = np.arange(n_of(.32)) / RATE
    fall = 88 * t + 2.25 * (1 - np.exp(-72 * t))
    thud = np.exp(-25 * t) * (np.sin(2*np.pi*fall) + .28*np.sin(4*np.pi*fall))
    air = loop_noise(r, len(t), 440, 3400, .45) * .68 * np.exp(-57*t)
    ring = .24 * np.exp(-14*t) * (np.sin(2*np.pi*570*t) + .36*np.sin(2*np.pi*920*t))
    edge = np.sin(np.pi / 2 * np.minimum(1, t / .006)) ** 2
    edge *= np.clip((t[-1] - t) / .028, 0, 1)
    return (thud + air + ring) * edge


def s_sentry_fire(r):
    """A light descending laser chirp without a low impact or a long tail."""
    t = np.arange(n_of(.096)) / RATE
    phase = 2*np.pi*(510*t + 28*(1 - np.exp(-43*t)))
    whistle = np.sin(phase) + .17*np.sin(2*phase) * np.exp(-43*t)
    air = .14 * loop_noise(r, len(t), 940, 4200, .25) * np.exp(-68*t)
    edge = np.sin(np.pi / 2 * np.minimum(1, t / .006)) ** 2
    edge *= np.clip((t[-1] - t) / .013, 0, 1)
    return (whistle * np.exp(-44*t) + air) * edge


SYNTH_ONESHOTS = {"platform_land": s_platform_land, "sentry_fire": s_sentry_fire}


def s_prism_ray(r):
    """Two seconds, integral cycles throughout. The split harmonics turn against each other."""
    n = n_of(2.)
    t = 2*np.pi*np.arange(n)/n
    phase = 382*t + 1.7*np.sin(6*t) + .36*np.sin(67*t)
    glass = .23*np.sin(phase*4 + 8*t) + .17*np.sin(phase*5 - 8*t)
    pulse = .48*np.sin(phase + .63*np.sin(phase*2)) + .29*np.sin(phase/2)
    # Let the beam breathe. The cross's bright attack comes from prism_lance.
    air = loop_noise(r, n, 330, 1890, .62)
    bed = loop_noise(r, n, 106, 384, .38)
    return (.82 + .18*np.cos(6*t)) * (.56*glass + .68*pulse + .53*air) + .47*bed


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


def fold_field(r, seconds, near=False):
    """The same low pull and distant open vowel live inside the gate and under the bridges.
    Whole cycles keep the moving partials continuous. Reflections cross the loop boundary.
    """
    n = n_of(seconds)
    t = 2*np.pi*np.arange(n)/n
    ebb = .59 + .26*np.sin(t+.62) + .13*np.sin(3*t-.8)
    tide = .55+.38*np.sin(t*(2 if near else 3)+3.6)
    base = round(49*seconds)*t + 1.42*np.sin(2*t) - .24*np.sin(5*t)
    pull = (.24*np.sin(base)+.11*np.sin(base*2+t)+.064*np.sin(base*3-t)) * tide
    stone = loop_noise(r, n, 68, 251, .63) * (.31+.25*ebb)
    air = loop_noise(r, n, 495, 1650, .62)*(.05+.055*tide)
    # Detune each layered voice independently. The third, fourth and sixth
    # harmonics carry the vowel more clearly on smaller speakers.
    choir = np.zeros(n)
    for k, f in enumerate((146.83, 195.99, 220., 293.66)):
        wave = round(f*seconds)*t + .35*np.sin((5+k)*t + k)
        env = .63 + .37*np.sin(t*(k % 3 + 1) + 1.6*k)
        vowel = (.76*np.sin(wave)+.36*np.sin(2*wave)+.57*np.sin(3*wave)
                 + .26*np.sin(4*wave)+.15*np.sin(6*wave))
        choir += env * (.073-.009*k) * (vowel+.32*np.sin(wave+2*t))
    ticks = np.zeros(n)
    for j in range(3 if near else 11):
        length = .137
        u = np.arange(n_of(length))/RATE
        grain = r.randn(len(u))
        f = r.uniform(430, 880)
        strike = np.sin(2*np.pi*f*u) + .56*np.sin(2*np.pi*f*2.83*u) + .27*grain
        strike *= (1-np.exp(-1500*u))*np.exp(-61*u)*r.uniform(.055,.122)
        ix = (r.randint(0,n) + np.arange(len(u))) % n
        ticks[ix] += strike
    voices = loop_echo(choir*(.47+.53*ebb), .377, .47)
    return pull + stone + air + voices + loop_echo(ticks, .184, .37)


def a_void(r):
    return fold_field(r, AMB_SECONDS)


def s_prox_abyss(r):
    return fold_field(r, 2.77, near=True)


def s_prox_timed_door(r):
    """A bright pair of pulses over a quiet, continuous guide tone."""
    n = n_of(1.0)
    guide = .095 * loop_sine(n, 918) * (1 + .26*loop_sine(n, 4))
    guide += .06 * loop_noise(r, n, 850, 1720, .6)
    for at, f, level_db in ((.035, 1130, -1.0), (.265, 1520, -3.0)):
        t = np.arange(n_of(.26)) / RATE
        env = np.sin(np.pi/2*np.minimum(1, t/.029))**2 * np.exp(-17*t)
        env *= np.clip((t[-1]-t)/.035, 0, 1)
        p = 2*np.pi*f*t
        note = np.sin(p + .29*np.exp(-10*t)*np.sin(.74*p)) + .16*np.sin(2*p)
        start = n_of(at)
        guide[start:start+len(t)] += 10**(level_db/20) * env * note
    return guide


def s_prox_crossing(r):
    """A gentle rising pair of bell tones, submerged in a spinning current."""
    seconds = 2.84
    n = n_of(seconds)
    t = 2*np.pi*np.arange(n)/n
    spray = loop_noise(r, n, 530, 1720, .56)*(.044+.019*np.sin(2*t))
    flow = loop_noise(r, n, 155, 470, .57)*(.118+.045*np.sin(t))
    current = np.sin(round(165*seconds)*t+.28*np.sin(t))
    current += .55*np.sin(round(246.94*seconds)*t+.39*np.sin(3*t))
    flow += current * (.071 + .016*np.cos(2*t))
    for j in range(13):
        u = np.arange(n_of(.18))/RATE
        f = r.uniform(480., 1020.)
        bubbles = np.sin(2*np.pi*f*(u+.48*u*u)) * np.sin(np.pi*u/.18)**2
        flow[(r.randint(0,n)+np.arange(len(u)))%n] += .008*bubbles
    bells = np.zeros(n)
    for at,f in ((.05, 493.88), (.155, 659.25)):
        u = np.arange(n_of(1.3))/RATE
        tone = np.sin(2*np.pi*f*u) + .29*np.sin(2*np.pi*2.011*f*u) + .09*np.sin(2*np.pi*3*f*u)
        bells[n_of(at):n_of(at)+len(u)] += tone * (1.-np.exp(-51*u)) * np.exp(-4.3*u) * .13
    return spray + flow + loop_echo(bells, .136, .4)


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
    ("prism_ray", s_prism_ray),
    ("laser_loop", s_laser_loop),
    ("lance_draw", s_lance_draw),
    ("prox_item", s_prox_item),
    ("prox_chest", s_prox_chest),
    ("prox_crack", s_prox_crack),
    ("prox_enemy", s_prox_enemy),
    ("heat_hiss", s_heat_hiss),
    ("prox_crossing", s_prox_crossing),
    ("prox_abyss", s_prox_abyss),
    ("prox_timed_door", s_prox_timed_door),
    *abyss_beds.LOOPS,
]

def a_wispwood(r):
    """Air through leaves, soft creek and a distant paired bird call."""
    n = n_of(AMB_SECONDS)
    wind = loop_noise(r, n, 98, 620, .52) * (.66 + .21*loop_sine(n, 2) + .1*loop_sine(n, 5))
    leaves = loop_noise(r, n, 930, 3900, .35) * (.17 + .09*loop_sine(n, 3, 1.8))
    creek = loop_noise(r, n, 2500, 6200, .4) * .052
    bird = np.zeros(n)
    for at, f, shift, length in [(1.37, 1680, 410, .21), (1.66, 1910, -350, .32),
                                  (7.2, 1300, 370, .26), (7.53, 1740, -215, .26)]:
        t = np.arange(n_of(length)) / RATE
        phase = 2*np.pi*(f*t + .5*shift*t*t/length) + .56*np.sin(87*t)
        bird[n_of(at):n_of(at)+len(t)] += .041*np.sin(phase)*np.sin(np.pi*t/length)**2
    return wind + leaves + creek + loop_echo(bird, .175, .38)


def a_belfry(r):
    """Air vibrating in the tower and an inharmonic bell tail across the seam."""
    n = n_of(AMB_SECONDS)
    air = loop_noise(r, n, 65, 430, .52) * (.68 + .19*loop_sine(n, 2))
    high = loop_noise(r, n, 630, 1370, .7) * (.08 + .055*loop_sine(n, 3))
    metal = np.zeros(n)
    for k, (f, amp, decay) in enumerate([(82.4, .11, 3.2), (165.3, .082, 2.4),
                                          (197.5, .04, 1.7), (331, .03, 1.2), (439.5, .018, 1.1)]):
        t = np.arange(n) / RATE
        env = (1-np.exp(-7*t))*np.exp(-t/decay)*np.minimum(1, (AMB_SECONDS-t)*2)
        metal += np.roll(env*loop_sine(n, cyc(f), k*.3)*amp, n_of(6.6))
    return air + high + loop_echo(metal, .285, .57)


def a_hanging_market(r):
    """High wind beneath a slack awning with pottery clinking in the distance."""
    n = n_of(AMB_SECONDS)
    gust = .53 + .24*loop_sine(n, 2, .5) + .13*loop_sine(n, 3)
    air = loop_noise(r, n, 183, 1400, .5)*gust
    flap = loop_noise(r, n, 80, 310, .4) * (.45+.16*loop_sine(n, 37)+.15*loop_sine(n, 63))
    cloth = flap * np.maximum(.0, loop_sine(n, 3, .6))**5
    pots = np.zeros(n)
    for at, f in [(2.33, 583), (2.59, 722), (8.04, 479)]:
        t = np.arange(n_of(.65))/RATE
        env = (1-np.exp(-105*t))*np.exp(-13*t)
        pots[n_of(at):n_of(at)+len(t)] += .056*env*(np.sin(2*np.pi*f*t) + .35*np.sin(2*np.pi*2.7*f*t))
    return air + .54*cloth + loop_echo(pots, .125, .32) + .27*loop_noise(r, n, 66, 160)


AMBIENCE = [
    ("ruins", a_ruins),
    ("night_rocks", a_night_rocks),
    ("red_canyon", a_red_canyon),
    ("frozen_shore", a_frozen_shore),
    ("starfall", a_starfall),
    ("wispwood", a_wispwood),
    ("belfry", a_belfry),
    ("hanging_market", a_hanging_market),
    ("void", a_void),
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
    for sid in [*sound_layers.CUES, *SYNTH_ONESHOTS]:
        count = 3 if sid in sound_layers.MULTI else 1
        for i in range(count + ORB_REPEATS.get(sid, 0)):
            key = sid if i == 0 else f"{sid}_{i+1}"
            if sid in SYNTH_ONESHOTS:
                x = SYNTH_ONESHOTS[sid](rng_for(sid))
            else:
                x = sound_layers.render(sid, rng_for("foley_" + key), i)
            if sid == "arrival_altar":
                # The original foley peaks near 0.1 s and has nearly faded
                # by the altar's 2.3 s reveal. Keep it as a lead-in to the hit.
                landing = sound_layers.level(s_platform_land(rng_for("platform_land")))
                x = .29 * sound_layers.level(x)
                start = n_of(2.29)
                x[start:start+len(landing)] += landing
            # Match the loudest 40 ms of rapid repeats without amplifying
            # individual transients past the peak ceiling.
            if sid not in sound_layers.SOFT:
                x = sound_layers.level(x) * SFX_PEAK
            if sid not in sound_layers.SOFT and (sid in sound_layers.MULTI or sid in encounter_layers.TRACKS
                                                  or sid in power_layers.CUES or sid in abyss_layers.CUES
                                                  or sid in forgotten_layers.CUES):
                power = np.cumsum(np.r_[0., x * x])
                width = n_of(.04)
                hot = np.sqrt(np.max(power[width:] - power[:-width]) / width)
                # Sustained magic overlaps more densely than the attack.
                ceiling = -11.5 if i < count else (-17.5 if sid == "bolt_fire" else -18.5)
                if sid.startswith("enemy_death_"):
                    ceiling = -14.
                elif sid.startswith("boss_telegraph"):
                    ceiling = -12.5
                x *= min(1., 10 ** (ceiling / 20) / hot)
            pcm = to_pcm16(x)
            if pcm[0] or pcm[-1] or not np.any(pcm):
                raise ValueError(f"{key} must start and end at zero and contain sound")
            path = os.path.join(OUT_TAKES if i else OUT_SFX, key + ".wav")
            out.append(("take" if i else "sfx", key, path, pcm, wav_bytes(pcm)))
    # Keep the original synthesized perfect-Vent recording independent of the new combo foley.
    path = os.path.join(OUT_SFX, "dash_refund.wav")
    with open(path, "rb") as f:
        data = f.read()
    if hashlib.sha256(data).hexdigest() != "1af2ab8e17cc5194a7ce42bb82e06d0330d017aaceca1b239ec37d873491a066":
        raise ValueError("The original dash refund chime has changed")
    with wave.open(path, "rb") as f:
        pcm = np.frombuffer(f.readframes(f.getnframes()), dtype="<i2")
    out.append(("sfx", "dash_refund", path, pcm, data))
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
