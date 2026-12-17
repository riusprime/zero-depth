"""Print each attack's release and contact into single voices, offline."""
import numpy as np

RATE = 44100


# Lengths in seconds. A quick volley needs air between strokes, a heavy
# release gets a longer tail. All of these have three distinct takes.
DURATIONS = {
    "bolt_fire": .194, "bolt_hit": .142, "laser_fire": .79, "laser_hit": .25,
    "void_hum": .915, "void_hit": .276, "lance_release": .67, "lance_hit": .26,
    "rune_burst": .79, "rune_hit": .272, "glaive_throw": .49, "glaive_hit": .148,
    "seekers_fire": .213, "seekers_hit": .13, "wave_fire": .687, "wave_hit": .245,
    "wisp_cast": .145, "wisp_fire": .175, "wisp_hit": .103, "blade_wave": .315, "blade_hit": .157,
}


def weight(m, gain, hz, length, at=0, bite=1.):
    """Short, damped membrane with a harder initial stroke and a rough edge.
    The upper modes carry the impact on speakers that lose the fundamental.
    """
    t = np.arange(round(length * RATE)) / RATE
    f = hz * (1., .94, 1.064)[m.take]
    phase = 2*np.pi*f*(t + .009*bite*(1-np.exp(-t/.008)))
    body = np.sin(phase) + .43*np.sin(1.59*phase + .3) + .27*np.sin(2.42*phase)
    body *= 1 + .19*m.r.normal(size=len(t))
    pulse = np.tanh(body * 1.7) * np.exp(-4.3*t/length)
    m.put(pulse, gain, at, .0014, .014)


def sparks(m, gain, count, span, start=0):
    """Irregular electrical breaks, clustered at the leading edge."""
    for k in range(count):
        u = (k + m.r.rand()) / count
        at = start + span * u**1.8
        m.air(gain * (1 - .7*u), at, m.r.uniform(.018, .046),
              m.r.uniform(600, 2400), 9100, .0003)


def ring(m, gain, hz, length, at, rise=.002):
    """Struck glass or metal. Closely spaced modes beat against each other."""
    t = np.arange(round(length * RATE)) / RATE
    x = np.zeros_like(t)
    for partial, amp in [(1, .6), (1.021, .44), (2.68, .25), (4.11, .13), (5.46, .06)]:
        freq = hz * partial * (1., .9, 1.073)[m.take]
        x += amp*np.sin(2*np.pi*t*freq + m.r.uniform(-1, 1))*np.exp(-t*(2.9+partial)/length)
    m.put(x, gain, at, rise, .024)


def gravity(m, contact=False):
    """One continuous pitch arc. The bright leading buzz closes down to a
    rounded bass vowel, with a shorter version for the pull on a target."""
    seconds = .269 if contact else .887
    t = np.arange(round(seconds * RATE)) / RATE
    # Keep the harmonics phase locked as the pitch settles. Vary the length
    # of the bright opening a little without detuning the bass between casts.
    u = t * (1., .94, 1.06)[m.take]
    if contact:
        hz = 61 + 56*np.exp(-25*u)
        env = np.exp(-11*u)
        phase = 2*np.pi*np.cumsum(hz)/RATE
        body = np.sin(phase) + .41*np.sin(2*phase) + .15*np.sin(3*phase)
        m.put(body*env, 1., 0, .009, .083)
        return

    glide = .5 + .5*np.tanh((u-.256)/.068)
    hz = 58 + (26 + 2.8*np.sin(12*u))*(1-glide)
    phase = 2*np.pi*np.cumsum(hz)/RATE
    # Add two cycles across the opening (about 8 Hz higher) while
    # bringing the bass back into phase with the original tail.
    lift = np.cumsum(1-glide)
    phase += 4*np.pi*lift/lift[-1]
    # A narrow group of upper harmonics imitates the voiced 'z'. Spread
    # their phases to avoid a hard click once per cycle.
    buzz = np.zeros_like(t)
    for k in range(10, 49):
        focus = np.exp(-.5*((k - (30 - 16*glide))/5.6)**2)
        buzz += .065*focus*np.sin(k*phase + k*k*.36)
    body = np.sin(phase) + .41*np.sin(2*phase) + .21*np.sin(3*phase) + .085*np.sin(4*phase)
    opening = (.47 + .42*np.sin(np.pi*np.minimum(1, u/.5))) * (1-glide)
    swell = .22 + .85*glide
    tail = np.exp(-4.6*np.maximum(0, u-.355))
    m.rush(.062, 0, .345, 3700, 1350, .36)
    m.rush(.13, .084, .47, 730, 127, .41)
    m.put((opening*buzz + swell*body)*tail, 1., 0, .014, .28)


def ray(m, gain, length, pitch=1., at=0):
    """A phase-continuous, falling beam with an octave below the bright edge.
    The fast initial glide and slower, beating tail share a pitch contour."""
    t = np.arange(round(length * RATE)) / RATE
    tau = 2*np.pi
    speed = (1., .94, 1.07)[m.take]
    u = t * speed
    hz = (2120*np.exp(-25*u) + 660*np.exp(-7*u) + 189) * pitch
    phase = tau*np.cumsum(hz)/RATE
    index = .16 + .87*np.exp(-15*u)
    core = np.sin(phase + index*np.sin(2.04*phase))
    edge = np.sin(phase*1.024 + .51*np.sin(phase*1.53))
    body = np.sin(phase*.5 + .35*np.sin(phase))
    tail = np.sin(phase*2.02 + .53*np.sin(tau*36*t)) * np.exp(-5*u)
    beam = np.tanh(.94*core + .45*edge + .64*body + .32*tail)
    m.put(beam*np.exp(-6.1*u), gain, at, .0011, .08)


# The first three takes are the opening cast. Later takes are selected
# only for close repeats. All layers are printed into the same voice.
ORB_REPEATS = {"bolt_fire": 5, "bolt_hit": 3}


def orb_repeat(m, impact):
    """Softer overlaps: passing air under a diffuse, gently moving chord."""
    i = m.take - 3
    t = np.arange(len(m.x)) / RATE
    if impact:
        # Keep contact separate from the rising voice of the cast.
        m.bloom("spellMist", .19, (.78, .92, .85)[i], 0, .139)
        m.air(.26, 0, .137, 760, 1620, .036)
        m.x *= np.exp(-11*t) * (1-np.exp(-(t/.026)**2))
        return

    # Change the point of departure and the balance of air and glass,
    # leaving a little room between bright accents during a volley.
    start, rate, air, root, bend, rise = (
        (.312, .91, .52, 610, 201, .032),
        (.562, .81, .39, 723,  65, .052),
        (1.14, 1.06, .51, 568, 232, .026),
        (.325, .76, .27, 682, 131, .045),
        (1.17, .95, .41, 576, 167, .037),
    )[i]
    m.play("magicMissiles", air, rate, 0, 405, 1850, start, .217)
    m.bloom("spellMist", .26, rate, 0, .19)
    m.bloom("glasslight0", .04, .44*rate, 0, .19)
    m.air(.24, .008, .173, 820, 1800, .048)
    rise += .013
    m.x *= (1-np.exp(-(t/rise)**2))*np.exp(-9*np.maximum(t-.048, 0))

    # Related overtones drift against one another and decay at different
    # rates. Smooth the leading edge so stacked casts have no hard click.
    phase = 2*np.pi*(root*t + bend*(t - .062*(1-np.exp(-t/.062))))
    shimmer = np.zeros_like(t)
    for partial, level in [(1, .72), (1.034, .48), (1.49, .16), (2.01, .06)]:
        offset = m.r.uniform(0, 2*np.pi)
        shimmer += level*np.sin(partial*phase + offset)*np.exp(-4.3*partial*t)
    env = np.sin(np.pi*t/(2*t[-1]))**.7
    m.put(shimmer*env, .135, 0, rise, .097)


def orb(m, impact=False):
    """A passing missile trails a pitched, slowly dispersing resonance."""
    if m.take >= 3:
        return orb_repeat(m, impact)
    t = np.arange(len(m.x))/RATE
    if impact:
        m.bloom("spellMist", .34, 1.15, 0, .137)
        m.rush(.61, 0, .132, 1250, 2470, .28)
        m.air(.33, 0, .129, 800, 2840, .018)
        m.x *= (1-np.exp(-(t/.01)**2))*np.exp(-13*t)
        return
    # Take the moving air from three different projectile passes. A
    # rising glissando crosses the rush, then disperses above it.
    start = (.282, .516, 1.102)[m.take]
    m.play("magicMissiles", .74, 1.01, 0, 360, 5210, start, .202)
    m.bloom("spellMist", .29, 1.18, 0, .19)
    m.rush(.32, 0, .178, 990, 3940, .34)
    m.x *= (1-np.exp(-(t/.019)**2))*np.exp(-14*np.maximum(t-.068, 0))
    p = 2*np.pi*(1., 1.024, .97)[m.take]*(1220*t - 29*(1-np.exp(-23*t)))
    halo = np.sin(p) + .43*np.sin(1.055*p) + .34*np.sin(1.97*p)
    m.put(halo*np.exp(-10*t), .173, .003, .026, .089)


def release(m, cue):
    p = m.play
    if cue == "bolt_fire":
        orb(m)
    elif cue == "laser_fire":
        ray(m, 1.26, .62)
        ray(m, .42, .41, .96, .049)
        weight(m, .88, 98, .186, .004)
        m.rush(.7, 0, .28, 4770, 249, .055)
        sparks(m, .69, 13, .22)
        m.bloom("sword-unsheathe2", .23, .79, .062, .49)
    elif cue == "void_hum":
        gravity(m)
    elif cue == "lance_release":
        # A heavy recoil followed by the air tearing open.
        p(("punchheavy0", "punchheavy1", "woodheavy0"), .8, .66, hi=1800)
        p("chop", .76, .6, .003)
        weight(m, 1.35, 75, .36, .002, 1.6)
        m.air(1.04, .003, .215, 136, 1830, .003)
        m.rush(1.22, .026, .43, 3200, 215, .105)
        p("swish_2", .72, .62, .046)
        m.bloom("chainmail2", .43, .48, .036, .58)
        m.air(.82, .047, .55, 60, 312, .037)
    elif cue == "rune_burst":
        # A seal breaks, resonating like a struck stone bell.
        p(("mining1", "mining2", "mining0"), .95, .76)
        p("bellheavy1", .57, .44, .012, hi=2200)
        ring(m, .67, 236, .76, .006)
        weight(m, 1.16, 86, .367, .012)
        m.air(1.12, .023, .545, 64, 460, .012)
        m.debris(["stone01", "glassheavy0", "gravel"], .58, 14, .435, .036)
        m.bloom("bellheavy1", .41, .56, .055, .71)
    elif cue == "glaive_throw":
        # The edge ticks past in a widening spiral.
        p(("drawKnife3", "sword-unsheathe3", "knifeSlice"), .69, .86)
        weight(m, .61, 128, .163)
        ring(m, .4, 645, .36, .003)
        for k, at in enumerate([0, .069, .151, .248, .358]):
            m.rush(.94 - .125*k, at, .109, 3600, 510, .24)
            p("swing2", .57 - .08*k, 1.48 - .13*k, at, length=.127)
    elif cue == "seekers_fire":
        # One rack opens per volley. The short stagger lives in this sample.
        p(("Bow", "clothBelt", "woodlight1"), .53, 1.35, length=.08)
        weight(m, .73, 139, .104)
        for k, at in enumerate([0, .048, .084]):
            p("chainmail2", .54, 1.29 + .22*k, at, 670, 7200, length=.042)
            m.rush(.78, at, .061, 4220 - k*480, 1204, .11)
            m.air(1.05, at, .041, 1430, 7700, .00045)
        m.rush(.39, .094, .117, 1030, 3900, .34)
    elif cue == "wave_fire":
        # Two crests, a heavy front followed by a much wider wash.
        weight(m, .92, 83, .235)
        p(("swish_2", "swish_3", "swing3"), .63, .57)
        m.rush(.79, .001, .316, 123, 1080, .18)
        m.air(.82, 0, .47, 105, 640, .021)
        m.rush(.62, .117, .56, 1550, 237, .4)
        p("leaves01", .45, .55, .136, 810, 4100)
        m.air(.67, .092, .56, 740, 4100, .077)
        m.bloom("leaves01", .59, .48, .036, .58)
    elif cue == "wisp_cast":
        # A darker glass impulse at the hand under the orbiting satellites.
        weight(m, .73, 148, .131, bite=.45)
        m.rush(.57, 0, .13, 930, 360, .11)
        m.air(.62, .002, .124, 340, 1440, .004)
        m.bloom("shade5", .5, 1.15, .001, .139)
    elif cue == "wisp_fire":
        m.air(.47, 0, .153, 1110, 5220, .009)
        m.rush(.46, 0, .159, 1100, 2280, .35)
        ring(m, .27, 1050, .167, .007, .019)
        m.bloom("shade3", .62, 1.41, 0, .174)
    elif cue == "blade_wave":
        p("sword-unsheathe3", .64, .72)
        m.rush(.9, 0, .297, 2810, 188, .17)
        m.air(.78, 0, .24, 113, 710, .014)
        weight(m, .68, 96, .18, .016)
    else:
        contact(m, cue)


def contact(m, cue):
    """Ordinary targets only. Stone, armour and ice keep their material cues."""
    p = m.play
    if cue == "bolt_hit":
        orb(m, impact=True)
    elif cue == "laser_hit":
        # Hits land on the discharge tick. Leave the glide clear in the centre.
        m.air(.85, .004, .149, 1760, 7400, .001)
        sparks(m, 1., 16, .174)
        weight(m, .91, 118, .145, .007)
        m.rush(.71, .006, .205, 4110, 687, .145)
    elif cue == "void_hit":
        gravity(m, contact=True)
    elif cue == "lance_hit":
        p(("punchheavy1", "punchheavy0", "bookClose"), .76, .61)
        weight(m, 1., 89, .216)
        p("chop", .56, .87, .004)
        m.air(.94, .012, .226, 190, 2580, .005)
    elif cue == "rune_hit":
        p(("stone01", "mining1", "mining2"), .82, 1.1)
        m.debris(["gravel", "glassheavy0", "stone01"], .75, 8, .164)
        weight(m, .78, 118, .188)
        ring(m, .4, 473, .226, .015)
    elif cue == "glaive_hit":
        p(("knifeSlice", "drawKnife3", "sword-unsheathe2"), .56, 1.34)
        p("chop", .72, .87, .002)
        m.rush(.85, 0, .124, 3100, 172, .13)
        ring(m, .3, 780, .14, .005)
    elif cue == "seekers_hit":
        p(("chop", "woodmedium1", "woodlight1"), .62, 1.28)
        weight(m, .77, 185, .108)
        m.air(.88, 0, .056, 1860, 7700, .001)
        p("clothBelt", .41, 1.7, .009)
    elif cue == "wave_hit":
        p(("cloth-heavy", "dropLeather", "punchheavy0"), .51, .7, hi=1610)
        weight(m, .92, 95, .194, .005)
        m.air(.85, .006, .216, 92, 510, .011)
        m.air(.63, .007, .184, 590, 2770, .005)
    elif cue == "wisp_hit":
        p(("leaves01", "cloth1", "clothBelt"), .42, 1.23, hi=5210)
        m.air(.55, 0, .095, 830, 3600, .002)
        m.bloom("glassheavy0", .43, .83, 0, .099)
    elif cue == "blade_hit":
        p(("punchheavy0", "punchheavy1", "chop"), .73, .86, hi=2610)
        p("knifeSlice", .61, .94, .003)
        m.air(.57, 0, .087, 940, 4700, .002)
        weight(m, .75, 105, .144, .005)
    else:
        raise KeyError(cue)


def blade(m, cue):
    """The first cut, backswing, thrust, heavy slash and spinning finish."""
    if cue == "blade_thrust":
        m.play("knifeSlice", .67, 1.05, .004)
        m.rush(.98, 0, .145, 4190, 457, .076)
        weight(m, .66, 156, .141, .012)
    elif cue == "blade_spin":
        for k, at in enumerate([0, .116, .227]):
            m.rush(.92, at, .173, 2750, 220, .21)
            m.play(("swing3", "swing2", "swish_3"), .69, 1.21 - k*.19, at)
        weight(m, .88, 91, .21, .134)
    else:
        speed = {"blade_slash_1": 1., "blade_slash_2": 1.22, "blade_slash_3": .77}[cue]
        at = .032 if cue == "blade_slash_2" else .013
        m.rush(1.02, 0, .224/speed, 530*speed, 2540*speed, .265)
        m.rush(.75, at, .163/speed, 4340*speed, 275*speed, .29)
        weight(m, .68/speed, 125*speed, .17/speed, at)
        ring(m, .23, 638*speed, .167, at)
