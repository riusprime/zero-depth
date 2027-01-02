"""Heart of the Abyss. Sub-bass, bowed stone and a brighter three-note gold motif.

Uses the same stage and field recordings and rate as sound_layers. All reflections
are printed into the mono source. Sustained beds are periodic at sample precision.
"""

import numpy as np


RATE = 44100
TAU = np.pi * 2
CHIPS = ("field_pebble2", "stage_fragments", "stage_ice")
ROCK = ("field_thud2", "stage_crunch", "field_blast2")
CUES = {
    "abyss_rise": 2.34, "abyss_pulse_draw": .97, "abyss_pulse": 1.14,
    "abyss_well_crack": 1.29, "abyss_well": .87,
    "abyss_ray_draw": .62, "abyss_ray_lock": .49, "abyss_ray": .65,
    "abyss_columns": 1.13, "abyss_barrage": .93, "abyss_spiral_draw": 1.1,
    "abyss_spiral": 1.38, "abyss_absorb": .315, "abyss_consume": 1.55,
    "abyss_anchor": .74, "abyss_core": .91, "abyss_countdown": .34,
    "abyss_timeout": 1.16, "abyss_rupture": 1.91, "abyss_collapse": 1.46,
    "abyss_fold": .48, "abyss_burst": 1.82, "abyss_gift": 1.95,
    "void_ray_skim": .64, "void_bloom_chord": .78, "void_weaver_volley": .42,
}
MULTI = {"abyss_well", "abyss_absorb", "abyss_anchor", "abyss_core",
         "void_ray_skim", "void_bloom_chord", "void_weaver_volley"}


def bend(m, start, duration, first, last, gain, decay=3.0, attack=.005):
    t = np.arange(round(duration * RATE)) / RATE
    pitch = first * (last / first) ** (t / duration)
    phi = np.cumsum(pitch) * (TAU / RATE)
    tone = np.sin(phi) + .28 * np.sin(phi * 2.002) + .12 * np.sin(phi * 3.01)
    m.put(tone * np.exp(-decay * t / duration), gain, start, attack, duration * .18)


def glass(m, start, duration, hz, gain, tilt=1.):
    # A bronze primary note followed by a crystalline shimmer.
    t = np.arange(round(duration * RATE)) / RATE
    y = np.zeros_like(t)
    for partial, level in [(1., 1.), (1.003, .26), (2.01, .46), (2.733, .11), (4.091, .12)]:
        env = np.exp(-(2.5 + tilt * partial) * t / duration)
        y += level * env * np.sin(TAU * t * partial * hz)
    m.put(y, gain, start, .0028, duration * .1)


def render(mix, cue, rng, take):
    d = CUES[cue]
    m = mix(rng, d, take)
    wet = .25
    if cue == "abyss_rise":
        m.play("stage_horn", .66, .52, .035)
        m.rush(.57, 0, 1.1, 135, 1230, .63)
        m.bloom("stage_brass", .76, .49, .14, 2.14)
        bend(m, 0, 1.6, 43, 74, .36, 1., .36)
        bend(m, .62, 1.25, 150, 54, .69)
        m.play("field_rubble", .6, .76, .63)
        m.debris(CHIPS, .32, 12, 1.13, .47)
        wet = .49
    elif cue == "abyss_pulse_draw":
        m.play("~stage_pulse", .54, .73)
        m.rush(.55, 0, .96, 286, 2850, .82)
        bend(m, 0, .94, 103, 221, .33, .05, .28)
        glass(m, .53, .42, 440., .19)
    elif cue == "abyss_pulse":
        m.play("stage_drum", .71, .86)
        m.play("stage_fragments", .47, .77, .026)
        m.rush(.68, .01, 1., 2560, 148, .11)
        bend(m, 0, .57, 138, 47, .58)
        glass(m, .02, .87, 293.66, .27)
    elif cue == "abyss_well_crack":
        m.play("field_crack", .86, .73)
        m.play("stage_drag", .52, .73, .073)
        m.rush(.46, .06, 1.16, 1790, 211, .71)
        bend(m, .17, .91, 157, 71, .19, .45, .26)
    elif cue == "abyss_well":
        m.play(CHIPS, .33, .54)
        m.play(ROCK, .72, .68, .053)
        m.rush(.61, 0, .86, 1320, 197, .32)
        bend(m, .02, .63, 117, 41, .5)
    elif cue == "abyss_ray_draw":
        # The continuously pitched bed below takes over this opening bellow.
        m.play("stage_bellow", .72, .55)
        m.play("stage_winch", .36, .51)
        bend(m, 0, .6, 166, 55, .4)
        wet = .43
    elif cue == "abyss_ray_lock":
        m.play("stage_latch", .43, .52)
        m.play("stage_blade", .33, .71)
        for t in (0, .106):
            glass(m, t, .36, 587.33, .34)
            bend(m, t, .17, 211, 166, .3)
    elif cue == "abyss_ray":
        m.play("stage_pressure", .86, .75)
        m.play("field_blast1", .98, .67)
        m.rush(.73, 0, .51, 4700, 621, .13)
        bend(m, 0, .54, 247, 58, .63)
    elif cue == "abyss_columns":
        m.play("stage_floor", .68, .57)
        m.play("~field_fall2", .34, .71, .09)
        bend(m, 0, .66, 112., 55., .42)
        m.play("stage_iron", .4, .45, .29)
        m.debris(("stage_iron", "field_rubble", "field_pebble2"), .78, 16, .95)
        m.rush(.64, .08, .97, 159, 941, .82)
    elif cue == "abyss_barrage":
        for k, obj in enumerate(ROCK):
            t = k * .083
            m.play(obj, .97 - .18*k, .9 - k*.1, t)
            m.rush(.38, t, .48, 1770, 161, .21)
            bend(m, t, .31, 220., 67., .41)
        m.debris(CHIPS, .64, 12, .66, .12)
    elif cue in ("abyss_spiral_draw", "abyss_spiral"):
        draw = cue.endswith("_draw")
        m.play("~stage_wind_key" if draw else "stage_arc", .63, .78)
        m.rush(.52, 0, d, 260 if draw else 2810, 2510 if draw else 183, .8 if draw else .22)
        for k, hz in enumerate((220., 329.63, 440.)):
            if draw:
                bend(m, .19 * k, .69, hz * .67, hz, .21, .3, .11)
            else:
                glass(m, .113 * k, .99, hz * .89, .22)
                m.play("stage_string", .52, .79 + k*.15, .12*k)
    elif cue == "abyss_absorb":
        m.rush(.59, 0, .29, 1580, 142, .25)
        bend(m, .01, .28, 334, 57, .41)
        m.play(("~stage_air", "~stage_arc", "~stage_flutter"), .31, 1.12)
        wet = .066
    elif cue == "abyss_consume":
        bend(m, 0, 1.04, 330, 49, .51, .79, .04)
        m.play("stage_vortex", .59, .46)
        m.play("stage_breath", .53, .58, .11)
        m.rush(.63, .27, 1.24, 1840, 125, .44)
        m.bloom("stage_horn", .52, .47, 0, 1.3)
        glass(m, .46, .96, 587.33, .22)
    elif cue == "abyss_anchor":
        m.play(("field_crack", "stage_crack", "stage_ice"), .74, 1.12)
        m.play("stage_chime", .31, 1.25, .014)
        glass(m, 0, .71, 587.33, .34)
        glass(m, .079, .54, 880., .19)
        m.rush(.27, 0, .62, 520, 2622, .4)
        m.debris(CHIPS, .43, 6, .45)
    elif cue == "abyss_core":
        m.play(ROCK, .97, .87)
        m.play("field_blast3", .53, .78, .006, 40, 440)
        m.play(("stage_crack", "stage_ice", "field_crack"), .56, .92)
        bend(m, 0, .62, 130, 53, .71)
        glass(m, .062, .83, 293.66, .36)
        glass(m, .083, .77, 440., .22)
        m.debris(CHIPS, .39, 9, .7, .04)
        wet = .4
    elif cue == "abyss_countdown":
        m.play("stage_click", .51, .81)
        glass(m, 0, .315, 880., .3)
        bend(m, .009, .187, 176, 112, .25)
    elif cue == "abyss_timeout":
        m.play("stage_crunch", .91, .61)
        m.play("stage_aftershock", .65, .71, .018)
        m.rush(.71, 0, 1.03, 910, 73, .19)
        for pitch in (153., 163.):
            bend(m, 0, .83, pitch, 52., .33, 1.91)
    elif cue == "abyss_rupture":
        # Leave space for the last crystal; split the masonry one tenth later.
        m.play("field_rubble", .49, .68, .061)
        m.play("field_blast2", .87, .78, .115)
        m.play("stage_splinters", .66, .9, .166)
        bend(m, .117, 1.08, 157, 46, .76)
        m.debris(CHIPS, .59, 17, 1.33, .168)
        m.bloom("stage_belfry", .38, .56, .17, 1.64)
        glass(m, .16, 1.52, 440., .21)
        wet = .48
    elif cue in ("abyss_collapse", "abyss_fold"):
        m.play("~stage_vortex", .47, .69 if d > 1 else 1.56)
        m.rush(.89, 0, d, 181, 1936, .78)
        bend(m, 0, d, 177., 49., .38, .2, d*.21)
        for k in range(7):
            m.play(CHIPS[k % 3], .07 + k*.053, .56+k*.158, d*(.04+k*.128))
        wet = .14
    elif cue == "abyss_burst":
        m.play("field_blast3", .72, .56)
        m.play("stage_aftershock", .63, .51, .033)
        m.rush(.71, 0, 1.55, 3183, 140, .14)
        bend(m, 0, 1.33, 126, 48, .67)
        for k, pitch in enumerate((146.83, 220., 329.63)):
            glass(m, .08+.071*k, 1.55, pitch, .21)
        wet = .55
    elif cue == "abyss_gift":
        m.play("stage_chime", .31, .75)
        for k, pitch in enumerate((293.66, 440., 587.33, 880.)):
            glass(m, k*.126, 1.52, pitch, .34 - k*.054)
        m.bloom("stage_chime", .26, .8, .14, 1.7)
        wet = .46
    elif cue == "void_ray_skim":
        m.play(("stage_wings", "swish_3", "stage_cloth"), .74, .84)
        m.rush(.62, 0, .57, 2830, 247, .18)
        bend(m, 0, .46, 256, 83, .23)
    elif cue == "void_bloom_chord":
        # Keep the chord, let its petals open without a glass tail.
        m.play(("stage_cloth", "leaves01", "stage_wings"), .52, .78, hi=2210)
        m.rush(.54, 0, .69, 1507, 180, .21)
        for k, pitch in enumerate((329.63, 415.30, 493.88)):
            bend(m, k*.022, .55, pitch * .47, pitch * .5, .25, attack=.018)
    elif cue == "void_weaver_volley":
        m.play(("stage_wings", "stage_clicks", "cloth1"), .51, .98)
        for t in (0., .023):
            m.play("stage_cloth", .85, 1.39, t, 122, 2710)
            bend(m, t, .15, 553, 181, .2)
            m.rush(.42, t, .26, 2120, 621, .13)
    else:
        raise KeyError(cue)
    return m.finish(wet, saturate=False)
