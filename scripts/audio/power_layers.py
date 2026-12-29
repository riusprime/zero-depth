"""Layered physical cues for long-run powers, forged attacks and the final two exits.

One mono playback per accent, with all responses and reflections baked in.
Sources use the same staged and CC0 foley set as the main sound bank.
"""

DURATIONS = {
    "bell_wave": 0.91,
    "crossfire_recoil": 0.205,
    "needle_return": 0.415,
    "verdict_link": 0.27,
    "pressure_jet": 0.64,
    "scarab_roll": 0.52,
    "scarab_crash": 0.31,
    "fault_break": 0.63,
    "time_mark": 0.212,
    "time_strike": 0.336,
    "hospital_block": 0.396,
    "draw_cut": 0.45,
    "fleet_launch": 0.295,
    "fleet_impact": 0.32,
    "charm_bank": 0.52,
    "charm_tumble": 0.33,
    "charm_strike": 0.171,
    "ascension_open": 2.09,
    "loop_device_open": 1.71,
    "forge_strike": 1.02,
    "forge_rail": 0.492,
    "forge_moon": 0.426,
    "forge_horizon": 0.437,
    "forge_earth": 0.561,
    "forge_mill": 0.388,
    "forge_stroke": 0.45,
    "forge_tide": 0.658,
    "forge_seal": 0.409,
    "forge_roost": 0.263,
    "forge_choir": 0.607,
}
CUES = list(DURATIONS)
MULTI = set(CUES) - {"scarab_roll",
                     "charm_bank",
                     "ascension_open",
                     "loop_device_open",
                     "forge_strike"}

FLINT = ("field_pebble1", "field_pebble2", "field_pebble3")
PUNCH = ("field_thud2", "punchmedium1", "field_thud1")
RING = ("metalmedium1", "metallight1", "metalmedium0")
CUT = ("knifeSlice", "sword-unsheathe2", "stage_blade")
FIRE = ("field_report1", "field_report2", "field_report3")
GLOW = ("stage_chime", "stage_string", "glasslight0")
CLICK = ("stage_click", "stage_clock", "stage_latch")
SPALL = ["field_pebble1", "field_pebble3", "gravel", "mining1"]
PIPS = ["woodlight0", "stage_clicks", "beads", "woodlight1"]


def powers(m, cue):
    if cue == "bell_wave":
        m.play(PUNCH, .69, .66, hi=1250)
        m.play("bellheavy1", .84, .88, .012, hi=5500)
        m.play("stage_belfry", .61, 1.18, .026, hi=4520)
        m.bloom("metal-ringing", .26, .71, .016, .82)
        m.rush(.39, .012, .49, 670, 68, .19)
    elif cue == "crossfire_recoil":
        m.play(CLICK, .39, 1.22, hi=5350)
        m.play(FIRE, .69, 1.49, .006, hi=7600, length=.19)
        m.play("stage_plate", .32, 1.56, .046, hi=3100)
        m.play(RING, .12, 1.95, .103, lo=800, length=.11)
    elif cue == "needle_return":
        m.play(CUT, .5, 1.64, hi=8500)
        m.play("stage_hook", .52, 1.8, .024)
        for j in range(3):
            m.rush(.46 - .08 * j, .012 + .05 * j, .16 + .017 * j,
                   470 + 130 * j, 4520 - 513 * j, .53)
        m.debris(["glasslight0", "beads"], .21, 4, .21)
    elif cue == "verdict_link":
        m.play("stage_links", .44, 1.65, hi=5800)
        m.play(GLOW, .41, 1.15, .043, hi=5600)
        m.rush(.37, .001, .218, 2280, 330, .4)
        m.play("stage_pulse", .56, .88, .085, hi=1100)
    elif cue == "pressure_jet":
        m.play("stage_latch", .43, .82)
        m.play(PUNCH, .69, .8, .011, hi=840)
        m.play("stage_steam", .71, 1.19, .013, hi=6200)
        m.rush(.52, .009, .45, 237, 3590, .23)
        m.air(.34, .027, .6, 780, 7000)
        m.play("stage_pressure", .38, .66, .05)
    elif cue == "scarab_roll":
        m.play("stage_iron", .4, .85, hi=2800)
        for j in range(7):
            m.play(FLINT[j % 3], .57 - .045 * j, .65 + .13 * j, .089 * j - .004 * j * j,
                   hi=4200, length=.066)
        m.play("stage_insect", .27, .61, .054)
        m.rush(.41, .029, .481, 80, 445, .49)
    elif cue == "scarab_crash":
        m.play(FLINT, .51, .87, hi=6250)
        m.play("stage_crack", .61, 1.35, .005, hi=4100)
        m.play(PUNCH, .84, .82, .001, hi=1780)
        m.play(RING, .43, 1.21, .018)
        m.debris(SPALL, .25, 4, .19)
    elif cue == "fault_break":
        m.play("stage_crack", .61, .92)
        m.play(PUNCH, .74, .53, .014, hi=2400)
        m.rush(.57, .007, .42, 293, 56, .21)
        m.play("field_rubble", .51, 1.22, .074)
        m.debris(SPALL, .49, 7, .52)
    elif cue == "time_mark":
        m.play(CLICK, .62, 1.37, hi=4850, length=.092)
        m.play("stage_wind_key", .37, 1.42, .037, hi=5120)
        m.play("~stage_chime", .27, 1.33, .004, hi=3750, length=.22)
    elif cue == "time_strike":
        m.play("~stage_clock", .5, 1.75, hi=3700, length=.095)
        m.play(PUNCH, .83, .91, .044, hi=2600)
        m.play("stage_clock", .4, .97, .056)
        m.play(GLOW, .3, .64, .064, hi=4800)
        m.rush(.38, 0, .258, 1150, 97, .17)
    elif cue == "hospital_block":
        m.play("bubble2", .57, .84, hi=4500)
        m.play(GLOW, .67, 1.33, .011, hi=6450)
        m.play("stage_pulse", .59, 1.09, .01, hi=1280)
        m.bloom("stage_string", .21, 1.32, .012, .36)
        m.rush(.34, .009, .222, 460, 1620)
    elif cue == "draw_cut":
        m.play(CUT, .69, .92)
        m.rush(.58, 0, .223, 2250, 148, .31)
        m.play("stage_cut", .65, .76, .073)
        m.play("metal-ringing", .27, 1.65, .091, hi=5900)
        m.play("stage_air", .3, .67, .094)
    elif cue == "fleet_launch":
        m.play(CLICK, .78, 1.56)
        m.play("stage_flame", .82, 1.21, .012, hi=5100)
        m.air(.54, .031, .25, 490, 7800)
        m.rush(.43, .003, .226, 355, 3920, .32)
        m.play("stage_flutter", .19, 1.9, .041)
    elif cue == "fleet_impact":
        m.play(FIRE, .44, .68, hi=3700)
        m.play(PUNCH, .83, .61, .001, hi=1200)
        m.rush(.68, .009, .273, 490, 73, .21)
        m.debris(["stage_brass", "field_pebble2", "metalLatch"], .24, 4, .21)
    elif cue == "charm_bank":
        m.play("stage_latch", .66, .93, .092)
        m.play("woodlight1", .63, 1.32, .143)
        m.play("stage_string", .56, .82, .173)
        m.play("~stage_chime", .62, 1.08, .021, length=.122)
        m.bloom("bellheavy1", .38, 1.23, .146, .364)
    elif cue == "charm_tumble":
        for j in range(4):
            m.play(PIPS[(j + m.take) % len(PIPS)], .67 - .06 * j, 1.37 - .14 * j,
                   (.0, .073, .127, .162)[j], hi=6060, length=.074)
        m.play("stage_dry", .38, .76, .061)
        m.play("stage_plate", .45, 1.34, .204, hi=3410)
    elif cue == "charm_strike":
        m.play(CUT, .52, 1.71, hi=7100, length=.146)
        m.play("woodheavy1", .62, 1.5, .012)
        m.play(PUNCH, .8, 1.08, .01, hi=1220)
    else:
        raise ValueError(cue)


def exits(m, cue):
    if cue == "ascension_open":
        # The crown unfurls from stone, then resolves into two high partials.
        m.play("stage_plate", .53, .59, hi=2050)
        m.rush(.41, .016, .8, 92, 1520, .38)
        m.play("stage_surge", .52, .66, .024, hi=4300)
        m.bloom("stage_brass", .29, .72, .07, 1.65)
        for t, rate, strength in ((.09, .83, .57), (.258, 1.245, .37), (.43, 1.66, .27)):
            m.play("stage_chime", strength, rate, t, hi=6610)
            m.bloom("stage_string", strength * .44, rate, t, 1.47)
    else:
        # The apparatus turns through a complete cycle, returning to its first note.
        m.play("stage_mechanism", .54, .71, hi=4250)
        m.play("stage_winch", .36, 1.22, .029, hi=3120)
        m.rush(.42, .015, .62, 189, 1910, .55)
        m.rush(.34, .41, .76, 1580, 149, .33)
        for i, pitch in enumerate((.9, 1.35, 1.8, 1.35, .9)):
            m.play("stage_latch", .42 - .044 * i, 1.02, .113 * i, hi=4480)
            m.play("stage_belfry", .51 - .042 * i, pitch, .113 * i + .03, hi=5180)
        m.bloom("metal-ringing", .27, .73, .184, 1.47)


def forge(m, cue):
    if cue == "forge_strike":
        m.play("stage_iron", .85, .81, hi=4860)
        m.play("stage_strike", .59, .66, .002)
        m.play("bellheavy1", .54, 1.21, .044)
        m.rush(.34, .03, .47, 372, 4100)
        m.bloom("stage_chime", .34, 1.19, .053, .95)
        m.debris(["stage_brass", "glasslight0"], .22, 5, .352)
    elif cue == "forge_rail":
        m.play("stage_arc", .78, .92)
        m.play(RING, .54, .78, hi=5700)
        m.play("stage_pulse", .56, .64, .011)
        for j in range(3):
            m.rush(.41 - .07 * j, .042 * j, .15, 3640, 183 + j * 100, .2)
        m.bloom("stage_iron", .24, 1.34, .031, .44)
    elif cue == "forge_moon":
        m.play(RING, .6, 1.19, hi=5100)
        m.play(FIRE, .48, .63, .009, hi=2700)
        m.play("stage_drum", .76, .9, .017)
        m.debris(["stage_links", "field_pebble1", "stage_clicks"], .36, 6, .32)
        m.rush(.45, .012, .37, 1650, 70)
    elif cue == "forge_horizon":
        m.play("~stage_vortex", .76, .86, hi=3500, length=.274)
        m.play("~stage_cut", .52, 1.18, hi=4600, length=.13)
        m.rush(.65, 0, .245, 4560, 62, .62)
        m.play(PUNCH, .76, .61, .13, hi=680)
        m.bloom("glassheavy0", .37, .49, .083, .34)
    elif cue == "forge_earth":
        m.play(PUNCH, .8, .48, hi=2100)
        m.play("field_crack", .71, .66, .01, hi=5820)
        m.play("stage_aftershock", .57, .81, .067)
        m.rush(.52, 0, .48, 129, 68, .18)
        m.debris(SPALL, .45, 9, .449)
    elif cue == "forge_mill":
        m.play(CUT, .5, 1.08, hi=6650)
        for j in range(4):
            m.play("stage_ice", .69 - .091 * j, .79 + .19 * j, .043 * j, hi=6180, length=.13)
        m.rush(.52, .009, .295, 182, 3400)
        m.play("stage_iron", .32, 1.27, .16)
        m.play("glassheavy0", .51, 1.09, .012, hi=6240)
        m.debris(["glasslight0", "glassheavy0"], .27, 4, .27)
    elif cue == "forge_stroke":
        m.play("stage_lash", .64, 1.06, hi=6500)
        m.play(CUT, .46, .74, .034, hi=3720)
        m.rush(.72, 0, .246, 139, 2530, .62)
        m.play("stage_string", .52, .69, .067, hi=5300)
        m.play("metal-ringing", .54, 1.44, .092, hi=6500)
        m.rush(.48, .172, .244, 1940, 118)
    elif cue == "forge_tide":
        m.play("stage_splash", .76, .91, hi=5230)
        m.play("stage_ice", .62, .58, .039)
        m.play(PUNCH, .53, .57, .052, hi=970)
        m.rush(.46, .014, .478, 180, 1930, .33)
        m.debris(["glasslight0", "glassheavy0", "stage_ice"], .34, 6, .58)
    elif cue == "forge_seal":
        m.play("~stage_air", .47, 1.13, hi=5180, length=.16)
        m.rush(.55, 0, .173, 3030, 126, .46)
        m.play(PUNCH, .77, .57, .066, hi=2500)
        m.play("stage_splinters", .53, 1.15, .076, hi=5240)
        m.play("stage_chime", .45, .6, .081)
    elif cue == "forge_roost":
        m.play("stage_wings", .42, 1.58, hi=4610)
        m.play("stage_arc", .65, 1.53, .018)
        m.play(RING, .38, 1.54, .022, hi=5770)
        m.rush(.63, 0, .19, 2990, 174, .23)
        m.play("stage_pulse", .41, 1.27, .027)
    elif cue == "forge_choir":
        m.play(FIRE, .42, .7, hi=2400)
        m.play("stage_flame", .81, .71)
        m.rush(.45, .007, .401, 348, 71)
        m.play("stage_drum", .59, .86, .027)
        for j in range(3):
            m.bloom("stage_horn", .24, .65 * (1., 1.5, 2.)[j], j * .037, .511)
    else:
        raise ValueError(cue)


def render(mix, cue, rng, take):
    m = mix(rng, DURATIONS[cue], take)
    if cue.endswith("_open"):
        exits(m, cue)
        return m.finish(.35, saturate=False)
    if cue.startswith("forge_"):
        forge(m, cue)
    else:
        powers(m, cue)
    return m.finish(.22 if DURATIONS[cue] >= .42 else .13, saturate=False)
