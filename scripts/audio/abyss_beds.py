"""Short circular Heart beds. All pitches and noise are periodic before resampling."""
import numpy as np


RATE = 44100
TAU = np.pi * 2


def mist(r, n, low, high):
    bins = np.fft.rfftfreq(n, 1. / RATE)
    shape = np.exp(-(bins / high)**2) * (1. - np.exp(-(bins / low)**2))
    x = np.fft.irfft(shape * np.exp(1j * r.uniform(0., TAU, len(bins))), n=n)
    return x / max(1e-8, max(abs(x.min()), x.max()))


def pulse(r):
    # A two-part low valve, deliberately lower than the hero's low-health pulse.
    n = 2 * RATE
    t = np.arange(n) / RATE
    x = np.zeros(n)
    skin = mist(r, n, 77, 318)
    for start, weight, pitch in [(.012, 1., 62.), (.236, .64, 81.), (1.012, .95, 62.), (1.236, .59, 81.)]:
        age = np.maximum(0., t - start)
        phi = TAU * (pitch * age + 1.8 * (1. - np.exp(-29 * age)))
        e = np.minimum(age*135, 1.) * np.exp(-13*age)
        x += weight * e * (.7*np.sin(phi) + .38*np.sin(2.017*phi) + .62*skin)
    return x * np.minimum(1., (2.-t)*7.)


def pull(r):
    n = 3 * RATE
    t = np.arange(n) * TAU / n
    slow = .5 + .5*np.cos(2*t)
    shadow = np.sin(165*t + .84*np.sin(t)) + .61*np.sin(329*t + 1.5*np.sin(t))
    return (.23*shadow + mist(r, n, 120, 470) + .36*mist(r, n, 730, 2280)*slow) * (.59+.41*slow)


def focusing(r):
    n = 2 * RATE
    t = np.arange(n) * TAU / n
    phase = 147*t + .42*np.sin(7*t)
    y = np.sin(phase) + .65*np.sin(2*phase+t) + .41*np.sin(3*phase-t)
    y += .22*np.sin(phase*6 + 2.3*np.sin(13*t))
    return (y*.55 + mist(r, n, 190, 781)) * (.81 + .19*np.sin(9*t))


def ray(r):
    n = 2 * RATE
    t = np.arange(n) * TAU / n
    shear = np.sin(219*t + .71*np.sin(14*t)) + .53*np.sin(438*t + 2.7*np.sin(26*t))
    jet = mist(r, n, 196, 987) + .61*mist(r, n, 1220, 4130)
    return (shear*.29 + jet) * (.89+.11*np.sin(31*t)) + .12*np.sin(110*t)


LOOPS = [
    ("abyss_heart", pulse), ("abyss_pull", pull), ("abyss_focus", focusing),
    ("abyss_stream", ray),
]
