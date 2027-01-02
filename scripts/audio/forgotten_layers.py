"""One-shot effects for the Forgotten room and its two consumable blessings.

Uses the project's original stage air, cloth, breath, and fragment recordings.
The binding sound is a single damped resonance. No sustained follower loop.
"""

import numpy as np


RATE = 44100
CUES = {
    "forgotten_seal": .59, "forgotten_breath": 1.02, "forgotten_rise": 1.31,
    "forgotten_tell": .61, "forgotten_strike": .52, "forgotten_fall": .84,
    "forgotten_awake": .82, "forgotten_bind": 1.13,
    "soul_devour": .61, "soul_fallen": .94,
}


def pulse(m, gain, start, duration, high, low, attack=.006):
    t = np.arange(round(duration * RATE)) / RATE
    pitch = low + (high - low) * np.exp(-6 * t / duration)
    phase = np.cumsum(pitch) * (np.pi * 2 / RATE)
    thump = np.sin(phase) + .21 * np.sin(phase * 2.003)
    m.put(thump * np.exp(-4.2 * t / duration), gain, start, attack, duration * .23)


def render(mix, cue, rng, take):
    m = mix(rng, CUES[cue], take)
    if cue == "forgotten_seal":
        m.play("stage_cloth", .43, .64, .006, 145, 2100)
        m.rush(.57, 0, .18, 970, 95, .63)
        pulse(m, .94, .08, .5, 126, 48)
    elif cue == "forgotten_breath":
        for rate, start in ((.53, 0), (.76, .12)):
            m.play("~stage_breath", .53, rate, start, 190, 3250)
        m.rush(.29, 0, .93, 220, 925, .74)
    elif cue == "forgotten_rise":
        m.play("~stage_fragments", .29, .72, .12, 135, 2500)
        m.play("~stage_cloth", .39, .87, .21, 100, 1770)
        m.rush(.55, 0, 1.04, 124, 649, .86)
        pulse(m, .74, .82, .42, 133, 63)
    elif cue == "forgotten_tell":
        # Stops just ahead of the 650 ms wind-up. The direction is supplied in game.
        m.play("~stage_air", .47, 1.88, 0, 167, 2240)
        m.rush(.67, .047, .55, 360, 1320, .76)
        pulse(m, .64, .025, .49, 176, 274, .034)
    elif cue == "forgotten_strike":
        m.play("stage_cloth", .64, 1.5, .012, 190, 2760)
        m.rush(.74, 0, .34, 1280, 135, .12)
        pulse(m, .83, .016, .32, 206, 75)
    elif cue == "forgotten_fall":
        m.play("stage_cloth", .67, .82, 0, 92, 2500)
        m.play("stage_breath", .54, .69, .08, 180, 2300)
        m.rush(.53, 0, .72, 550, 93)
        pulse(m, .65, .12, .53, 112, 52)
    elif cue == "forgotten_awake":
        m.play("~stage_air", .39, 1.24, 0, 155, 2040)
        m.rush(.36, 0, .76, 195, 735, .59)
    elif cue == "forgotten_bind":
        pulse(m, .61, .012, 1.09, 344, 338, .04)
        m.bloom("stage_air", .14, .72, .05, .77)
    elif cue == "soul_devour":
        m.play("~stage_cloth", .5, 1.82, 0, 140, 2120)
        m.rush(.62, .05, .4, 1150, 146, .66)
        pulse(m, .9, .267, .33, 134, 69)
    elif cue == "soul_fallen":
        m.play("stage_fragments", .47, 1.13, .047, 140, 2830)
        m.rush(.63, .18, .7, 147, 1610, .23)
        for start in (.012, .237):
            pulse(m, .81, start, .46, 151, 59)
    return m.finish(.26)
