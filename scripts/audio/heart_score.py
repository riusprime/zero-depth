"""Orbital Lament. Three aligned stereo arrangements of the Heart's theme.

Run with Python, NumPy and an ffmpeg build with libvorbis. Synthesized strings,
stopped pipes, metal and choir are played with the project's own stage drum,
chain and bowed attacks. Every event wraps, including both tails of the hall.
"""

import argparse
from functools import lru_cache
from pathlib import Path
import subprocess

import numpy as np

from sound_layers import RATE, band, level, sample


TAU = np.pi * 2
BEAT = 60. / 80.
OUT = Path(__file__).resolve().parents[2] / "assets/audio/music"
TITLES = ["heart", "heart_orbit", "heart_unbound"]
# Bass / three upper voices. D minor, an approaching flat second and a
# suspended dominant. Keep the pedal in the first two phrases.
BARS = [
    (38, 45, 53, 64), (38, 46, 53, 62), (38, 43, 51, 58), (38, 45, 52, 61),
    (34, 41, 50, 57), (36, 43, 51, 58), (38, 45, 53, 62), (33, 40, 50, 55),
    (38, 45, 53, 60), (41, 48, 57, 64), (39, 46, 55, 62), (38, 45, 53, 60),
    (31, 43, 50, 58), (34, 41, 53, 62), (33, 40, 50, 57), (33, 43, 49, 58),
    (38, 45, 53, 62), (38, 46, 51, 58), (36, 43, 51, 60), (34, 41, 50, 57),
    (31, 43, 50, 58), (39, 46, 55, 62), (33, 40, 50, 57), (33, 43, 49, 58),
]
# Exposed motif, played once close to the glass and then answered an octave
# below. Notes avoid the upper register used by locked aim and the gold cores.
CANTUS = [
    (0, 62, 1.45), (1.5, 65, .42), (2., 64, 1.73), (4.25, 62, 2.95),
    (8., 58, 1.84), (10., 63, 1.2), (11.5, 62, .5), (12., 61, 2.25),
    (16., 62, 2.37), (18.5, 65, 1.22), (20., 63, .85), (21., 60, 2.75),
    (24., 57, 2.67), (27., 53, .9), (28., 52, 2.34), (31., 57, .92),
    (32., 62, 1.5), (33.5, 69, 1.44), (35., 67, .8), (36., 65, 2.87),
    (39.5, 67, .46), (40., 70, 1.85), (42., 67, .87), (43., 63, .91),
    (44., 62, 2.7), (47., 60, .85), (48., 58, 1.5), (49.5, 62, 2.),
    (52., 65, 1.), (53., 62, 1.5), (55., 58, .92), (56., 57, 2.43),
    (59., 62, .92), (60., 61, 1.5), (61.5, 55, 1.33),
    (64., 50, 3.73), (68., 51, 2.76), (71., 53, .9), (72., 55, 2.37),
    (75., 58, .91), (76., 57, 2.88), (80., 55, 1.45), (81.5, 62, .5),
    (82., 60, .82), (83., 58, .91), (84., 63, 1.45), (85.5, 62, 2.05),
    (88., 57, 1.87), (90., 64, 1.35), (91.5, 62, .45), (92., 61, 2.38),
]
N = round(len(BARS)*BEAT*4*RATE)


def hz(note):
    return 440. * 2**((note - 69) / 12.)


def seconds(duration):
    return np.arange(round(duration * RATE)) / RATE


def curve(t, attack, release):
    return np.minimum(t/attack, 1.) * np.minimum((t[-1]-t)/release, 1.)


@lru_cache(maxsize=180)
def instrument(part, note, length):
    """Single notes. Partial motion is slower in the hollow choir than the bow."""
    freq = hz(note)
    t = seconds(length*BEAT)
    phi = TAU*t*freq
    if part == "choir":
        x = np.zeros_like(phi)
        for offset, rate in [(-.004, 4.5), (.0025, 5.01), (.0, 4.17)]:
            p = phi*(1+offset) + .108*np.sin(t*TAU*rate + offset*750)
            for k in range(1, 13):
                amp = .6*np.exp(-((freq*k-494.)/183.)**2)
                amp += .36*np.exp(-((freq*k-978.)/227.)**2) + .84/k**1.45
                x += np.sin(p*k)*amp
        return level(x)*curve(t, .5, .82)*(.78+.18*np.sin(3*t))
    if part == "bow":
        x = np.zeros_like(phi)
        for offset, rate in [(-.0027, 4.7), (.0031, 5.23)]:
            p = phi*(1+offset)+.06*np.sin(t*TAU*rate)*np.minimum(4*t, 1.)
            resonance = .6+.4*np.sin(TAU*.51*t)
            for k in range(1, 11):
                x += np.sin(k*p)*(.85/k**1.28 + .11*resonance*np.exp(-((k*freq-646.)/195.)**2))
        return level(x)*curve(t, .076, .28)*(.86+.14*np.sin(t*3))
    if part == "reed":
        p = phi + .112*np.sin(TAU*4.86*t)*np.minimum(t, 1.)-.31*np.exp(-12*t)
        x = np.sin(p) + .32*np.sin(p*1.999) + .25*np.sin(p*3) + .09*np.sin(p*5)
        return level(x)*curve(t, .153, .19)
    if part == "bell":
        x = np.sin(phi)*np.exp(-2.2*t) + .61*np.sin(2.003*phi)*np.exp(-4.2*t)
        x += .23*np.sin(2.744*phi)*np.exp(-6.7*t) + .15*np.sin(4.01*phi)*np.exp(-7.3*t)
        return level(x)*curve(t, .005, .21)
    if part == "wire":
        # A low metallic string with a slow bow rasp and uneven attack.
        p = phi + .038*np.sin(29.*t+.3)
        x = np.zeros_like(t)
        for k in range(1, 13):
            weight = 1./k**1.05 + .114*np.exp(-((k*freq-1180.)/321.)**2)
            x += weight*np.sin(p*k*(1.+.000013*k**2))*np.exp(-(.75+.31*k)*t)
        return level(x)*curve(t, .027, .087)
    if part == "pluck":
        x = np.zeros_like(t)
        for k in range(1, 8):
            x += np.sin(phi*k*(1.+.000062*k*k))*np.exp((-5.7-1.11*k)*t)/k**.88
        return level(x)*curve(t, .009, .09)
    if part == "bass":
        x = np.sin(phi) + .35*np.sin(2.004*phi) + .22*np.sin(3.*phi)
        return level(x)*curve(t, .12, .48)*(.98-.08*np.cos(t*TAU/BEAT))
    if part == "low":
        p = phi + 8.6*(1.-np.exp(-28*t))
        x = np.sin(p)+.37*np.sin(1.48*p)+.19*np.sin(2.31*p)
        return level(x)*np.exp(-6*t)*curve(t, .009, .13)
    # A sampled drum or tick of metal, shifted independently of the pitched bed.
    raw = sample(part)
    speed = hz(note)/hz(60)
    x = np.interp(t*speed*RATE, np.arange(len(raw)), raw, right=0.)
    return level(band(x, 58, 4510))*curve(t, .002, .063)


def paint():
    # Keep one written time line per section so the two music decks can
    # crossfade at any beat without moving the bar line.
    layers = np.zeros((3, N, 2), dtype=np.float32)
    rng = np.random.RandomState(854288)

    def put(layer, part, beat, note, length, gain, pan=0.):
        x = instrument(part, note, length)
        gain *= rng.uniform(.955, 1.045)
        start = round(beat*BEAT*RATE + rng.uniform(-.005, .005)*RATE) % N
        data = (x[:, None]*gain*np.sqrt([1.-pan, 1.+pan])).astype(np.float32)
        cut = min(N-start, len(x))
        layers[layer, start:start+cut] += data[:cut]
        if cut < len(data):
            layers[layer, :len(data)-cut] += data[cut:]

    for bar, chord in enumerate(BARS):
        t = 4*bar
        bass, fifth, third, color = chord
        open_space = bar in (3, 7, 15, 23)
        arc = (.87, .94, 1., 1.06, .82, 1.)[bar//4]
        put(0, "bass", t, bass, 4.43, .49*arc)
        put(0, "bow", t+.11, fifth, 4.1, .32*arc, -.28)
        put(0, "choir", t-.31, third, 4.98, .57*arc, .31)
        put(0, "choir", t+.16, color, 4.55, .28, -.41)
        if bar%2 == 0:
            put(0, "stage_drum", t, 52, 2.3, .64, .06)
            put(0, "low", t, bass-5, 1.24, .81)
        if not open_space:
            put(0, "bell", t+2.49, color, 2., .20, .43)
            put(0, "pluck", t+3.01, fifth+12, .84, .26, -.28)
        else:
            put(0, "stage_breath", t+2.97, 49, 1.1, .088, .51)
        # At the first break the ruins begin to orbit in a 3 + 3 + 2 figure.
        for j, k in enumerate([0, 1, 2, 1, 3, 2, 1, 2]):
            if open_space and j > 4:
                break
            accent = 1. if j in (0, 3, 6) else .56
            note = chord[k] + (12 if k < 2 else 0)
            put(1, "pluck", t+.5*j, note, .86, .45*accent, .4 if k%2 else -.38)
            if j in (0, 3, 6):
                put(1, "stage_string", t+.5*j, 48+k, .67, .19, -.19)
        for j in (0, 1.5, 3.):
            if open_space and j == 3.:
                continue
            put(1, "low", t+j, bass-1, .75, .48 if j else .78, -.09)
            put(1, "stage_drum", t+j, 57 if j else 51, .92, .63, -.14)
        # Exposed core. Tremolo, higher choral responses and an asymmetric
        # counterweight to the earlier figure. Pull back before the cadence.
        for j, k in enumerate([0, 1, 0, 2, 0, 1, 0, 1, 0, 2, 1, 0, 2, 1, 0, 1]):
            if open_space and j >= 10:
                break
            pan = .48 if j%2 else -.36
            note = chord[k] + (12 if k == 0 else 0)
            put(2, "wire", t+.25*j, note+12, .405, .51 if j%3 == 0 else .32, pan)
            if j%3 == 1:
                put(2, "stage_string", t+.25*j-.016, 62+j%4, .31, .213, -pan)
            if j in (2, 7, 10, 14):
                put(2, "stage_clock", t+.25*j, 58+j%4, .45, .196, -.53)
        put(2, "choir", t-.16, third+12, 4.36, .42, -.36)
        if bar%4 == 2:
            put(2, "stage_links", t+2.98, 57, 1.24, .25, .3)
        if bar%2 == 1:
            put(2, "low", t+2., bass+2, .92, .77, .12)
            put(2, "stage_drum", t+2., 56, .93, .69, .2)
            put(2, "bell", t+2.5, color+12, 1.78, .18, -.56)
    for i, (beat, pitch, length) in enumerate(CANTUS):
        put(0, "reed", beat, pitch, length+.1, .28 if length > .75 else .204, .036)
        if length > 1.4:
            put(0, "bell", beat+.015, pitch, 1.81, .212, -.21)
            put(1, "bow", beat+.07, pitch-12, length, .32, .41)
        if i%4 != 3:
            put(2, "reed", beat+.045, pitch+12, length+.03, .214, .3)
    return layers


def hall():
    # Circular convolution carries the previous bar across sample zero.
    rng = np.random.RandomState(4217)
    taps = []
    t = seconds(3.47)
    for _ in range(2):
        x = band(rng.normal(size=len(t)), 163, 3810)
        x *= np.exp(-2.11*t) * np.clip((t-.034)*15., 0., 1.)
        x *= .62 / np.sqrt(np.sum(x*x))
        for k, delay in enumerate((.043, .096, .163, .312, .483)):
            x[round((delay+rng.uniform(-.009, .009))*RATE)] += .181/(1+k*.36)
        taps.append(np.fft.rfft(x, n=N))
    return taps


def master(mix, taps):
    out = np.zeros_like(mix)
    mono = np.fft.rfft(mix.mean(axis=1))
    freq = np.fft.rfftfreq(N, 1./RATE)
    roll = (1.-np.exp(-(freq/32.)**4)) / np.sqrt(1.+(freq/10750.)**6)
    for k in range(2):
        out[:, k] = np.fft.irfft((np.fft.rfft(mix[:, k])+mono*taps[k])*roll, n=N)
    out *= .115/np.sqrt(np.mean(out*out))
    return (.84*np.tanh(out/.84)).astype("<f4")


def run(args, raw=None):
    return subprocess.run(args, input=raw, stdout=subprocess.PIPE, check=True).stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument("--ffmpeg", default="ffmpeg")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    layers = paint()
    taps = hall()
    cmd = [args.ffmpeg, "-nostdin", "-v", "error", "-fflags", "+bitexact"]
    mix = np.zeros_like(layers[0])
    for key, layer in zip(TITLES, layers):
        mix += layer
        result = master(mix, taps)
        data = run(cmd+["-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-",
                       "-map_metadata", "-1", "-c:a", "libvorbis", "-flags:a", "+bitexact",
                       "-q:a", "4", "-f", "ogg", "-"], result.tobytes())
        pcm = run(cmd+["-i", "-", "-f", "f32le", "-"], data)
        check = np.frombuffer(pcm, "<f4").reshape((-1, 2))
        seam = np.max(abs(check[0]-check[-1]))
        peak = np.max(abs(check))
        rms = np.sqrt(np.mean(check**2))
        assert abs(len(check)-N) <= 128 and seam < .09 and peak < 1 and .1 < rms < .122
        path = args.out / (key+".ogg")
        if args.check:
            existing = run(cmd+["-i", str(path), "-f", "f32le", "-"])
            as_pcm = np.frombuffer(existing, "<f4").reshape((-1, 2))
            assert np.allclose(check, as_pcm, atol=.00001), key
        else:
            path.write_bytes(data)
        print(f"{key} {len(check)} stereo frames, {len(data)} bytes, peak {peak:.4f}, "
              f"seam {seam:.6f}, RMS {rms:.4f}")


if __name__ == "__main__":
    main()
