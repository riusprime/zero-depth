"""Render layered fantasy effects offline from the CC0 sources in foley/."""

from functools import lru_cache
from pathlib import Path
import wave

import numpy as np

RATE = 44100
SOURCES = Path(__file__).with_name("foley")
# Alternate prints share a cooldown, pitch range and voice limit at runtime.
MULTI = set("""bolt_fire seekers_fire wisp_fire scatter_fire enemy_fire enemy_hit
bolt_hit hit_taken rock_hit armor_hit ice_hit glaive_throw dash wave_fire void_hum lance_release bomb_throw
blade_slash_1 blade_slash_2 blade_slash_3 blade_thrust blade_spin
shard_collect container_break bomb_blast rune_erupt rock_land arc_bolt bomb_lob
enemy_windup charge_windup needle_windup guard_windup spell_windup""".split())


def frames(seconds):
    return int(round(seconds * RATE))


def level(x):
    return x / max(1e-8, np.max(np.abs(x)))


@lru_cache(maxsize=None)
def sample(name):
    with wave.open(str(SOURCES / (name + ".wav")), "rb") as wav:
        assert (wav.getframerate(), wav.getnchannels(), wav.getsampwidth()) == (RATE, 1, 2)
        return np.frombuffer(wav.readframes(wav.getnframes()), "<i2") / 31000.


def band(x, lo=40, hi=12500):
    """Gentle low- and high-cut with zero padding to keep tails out of the attack."""
    n = 1 << (len(x) + 4095).bit_length()
    f = np.fft.rfftfreq(n, 1 / RATE)
    curve = (1 - np.exp(-(f / lo) ** 2)) / np.sqrt(1 + (f / hi) ** 6)
    return np.fft.irfft(np.fft.rfft(x, n) * curve, n)[:len(x)]


def convolve(x, impulse):
    n = 1 << (len(x) + len(impulse) - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(impulse, n), n)[:len(x)]


class Mix:
    def __init__(self, rng, seconds, take):
        self.x = np.zeros(frames(seconds))
        self.r = rng
        self.take = take

    def put(self, data, gain, start, attack=.0005, release=.025):
        i = frames(start)
        x = data[:len(self.x) - i]
        if i >= len(self.x) or len(x) < 3:
            return
        t = np.arange(len(x)) / RATE
        fade = np.minimum(1, t / attack) * np.minimum(1, (t[-1] - t) / release)
        self.x[i:i + len(x)] += gain * x * fade

    def play(self, name, gain=1, rate=1, start=0, lo=52, hi=10500, offset=0, length=3):
        # A tuple selects genuinely different source performances for repeats.
        if isinstance(name, tuple):
            name = name[self.take % len(name)]
        rev = name.startswith("~")
        source = sample(name.lstrip("~"))
        source = source[frames(offset):frames(offset + length)]
        if rev:
            source = source[::-1]
        if len(source) < 3:
            raise ValueError(name)
        rate *= self.r.uniform(.958, 1.042)
        if rate > 1:
            source = band(source, 30, 16500 / rate)
        read = np.arange(0, len(source) - 1, rate)
        data = np.interp(read, np.arange(len(source)), source)
        data = band(data, lo, hi)
        # Match the leading transient, with a ceiling on boost for quiet details.
        data /= max(.24, np.max(np.abs(data)))
        self.put(data, gain, start, .001, min(.029, len(data) / RATE * .16))

    def air(self, gain, start, duration, low, high, attack=.008):
        x = band(self.r.normal(size=frames(duration)), low, high)
        t = np.arange(len(x)) / RATE
        self.put(level(x) * np.exp(-3.2 * t / duration), gain, start, attack)

    def rush(self, gain, start, duration, first, last, crest=.35):
        """Moving broadband resonance. Rise into a warning or fall away from a release."""
        # Vary the timing and contour with the weight of the take.
        first *= (1., .78, 1.18)[self.take]
        last *= (1., 1.13, .85)[self.take]
        gain *= (1., .68, .87)[self.take]
        crest *= (1., 1.23, .79)[self.take]
        n = frames(duration)
        window = 1024
        hop = window // 4
        pad = np.zeros(n + 2 * window)
        bins = np.fft.rfftfreq(window, 1 / RATE)
        grain = np.hanning(window)
        for i in range(0, n + window, hop):
            frac = np.clip((i - window / 2) / n, 0, 1)
            center = first * (last / first) ** frac
            tint = np.exp(-.5 * ((bins - center) / (.47 * center)) ** 2)
            noise = np.fft.rfft(self.r.normal(size=window))
            pad[i:i+window] += grain * np.fft.irfft(noise * tint) / np.sqrt(center)
        env = np.interp(np.arange(n) / n, [0, crest, 1], [0, 1, 0]) ** 1.5
        self.put(level(pad[window:window+n] * env), gain, start)

    def bloom(self, name, gain, pitch, start, duration):
        # Freeze the spectrum of an actual vibrating object. A fresh phase for
        # each overlapping grain gives a sustained diffuse resonance.
        src = sample(name)
        grain = min(len(src), frames(.12))
        n = round(grain / pitch)
        out = np.zeros(frames(duration) + n)
        for i in range(0, len(out) - n, n // 4):
            k = self.r.randint(0, len(src) - grain + 1)
            mag = np.abs(np.fft.rfft(src[k:k + grain] * np.hanning(grain)))
            phase = np.exp(2j * np.pi * self.r.rand(len(mag)))
            out[i:i+n] += np.fft.irfft(mag * phase, n) * np.hanning(n)
        self.put(level(band(out[:frames(duration)], 100, 4400)), gain, start,
                 min(.071, duration * .23), duration * .62)

    def debris(self, material, gain, count, duration, start=.018):
        for j in range(count):
            at = self.r.uniform(.04, .94) ** 1.55
            name = self.r.choice(material)
            self.play(name, gain * (1 - at) ** 1.5, self.r.uniform(.49, 1.38),
                      start + duration * at, 210, 6800, length=self.r.uniform(.03, .112))

    def finish(self, wet):
        # Diffuse stone-room reflections. The entire result costs one runtime voice.
        dry = band(self.x, 44, 11800)
        n = frames(min(.68, len(dry) / RATE * .83))
        t = np.arange(n) / RATE
        ir = band(self.r.normal(size=n), 176, 3400) * np.exp(-5.3 * t / t[-1])
        ir[:frames(.013)] = 0
        ir /= max(1e-8, np.linalg.norm(ir))
        room = convolve(dry, ir)
        mix = level(dry + wet * room)
        # Soft shoulder for short transients. Fade all cut tails at the file edge.
        mix = np.tanh(mix * 1.42)
        # Zero-phase filtering can smear a transient back to the first sample.
        # Taper after all filtering so a new voice always starts from silence.
        attack = frames(.00085)
        mix[:attack] *= .5 - .5 * np.cos(np.linspace(0, np.pi, attack))
        k = min(frames(.045), len(mix) // 5)
        mix[-k:] *= np.linspace(1., 0., k) ** 2
        return mix


SWISH = ("swish_2", "swish_3", "swing3")
HIT = ("punchheavy0", "punchheavy1", "punchmedium0")
STONE = ("mining0", "mining1", "mining2")
SNAP = ("chop", "bookClose", "woodmedium1")
RING = ("metalmedium0", "metalheavy1", "metalmedium1")
GRIT = ["stone01", "plankmedium1", "woodlight1", "gravel"]
CHIPS = ["glasslight0", "beads", "metallight1", "glassheavy0"]


def strike(m, material, size=1):
    p = m.play
    if material == "hide":
        p(HIT, .96, 1.15 / size, hi=2350)
        p(("chop", "mud02", "slime3"), .48, .82 / size, .003)
        p("cloth-heavy", .36, 1.15 / size, .007)
    elif material == "stone":
        p(STONE, .88, 1.09 / size)
        p(("stone01", "woodmedium0", "plankmedium1"), .54, .69 / size, .002)
        p("gravel", .42, 1.38 / size, .005, 410, 6500, .147)
        m.debris(GRIT, .34, round(4 * size), .175 * size)
    elif material == "iron":
        p(RING, .64, .77 / size)
        p("metalheavy0", .9, .8 / size, .003)
        p(("chainmail2", "armor-light", "chainmail1"), .51, .84 / size, .008)
        p("metal-ringing", .19, .39 / size, .012)
    elif material == "ice":
        p(("glassheavy0", "stone01", "metalmedium0"), .7, .84 / size)
        p("glasslight0", .38, 1.14 / size, .007)
        p("leaves01", .45, .69 / size, .004, 430, 7700, .17)
        m.debris(CHIPS, .32, round(7 * size), .23 * size)
    elif material == "wood":
        p(SNAP, .78, .68 / size)
        p("woodheavy0", .88, 1 / size)
        p(("woodlight1", "plankmedium1", "woodmedium0"), .47, 1.22 / size, .019, 240, 5100)
        m.debris(["woodlight0", "woodmedium0", "woodlight1"], .54, 6, .24 * size)
    elif material == "blast":
        p(STONE, 1, .84 / size)
        p("chop", .62, .49, .006)
        m.air(1.38, .004, .54 * size, 56, 346)
        m.air(.88, .011, .36 * size, 360, 2400)
        p(("gravel", "stone01", "leaves01"), .54, .55 / size, .041)
        m.debris(GRIT, .49, 9, .46 * size)
    else:
        raise KeyError(material)


# Each release has its own motion and surface. Leave short gaps in the volleys.
SHOTS = {
    "bolt_fire": .208, "seekers_fire": .173, "wisp_fire": .189, "scatter_fire": .211,
    "wave_fire": .42, "void_hum": .378, "lance_release": .54, "glaive_throw": .372,
    "bomb_throw": .332, "enemy_fire": .201, "arc_bolt": .33, "sniper_shot": .56,
    "skill_scatter_blast": .53, "rune_burst": .58,
}


def cast(m, cue):
    p = m.play
    if cue == "bolt_fire":
        p(SNAP, .7, 1.05, length=.061)
        p(("dropLeather", "punchmedium1", "bookClose"), .9, .92, .002, hi=1300)
        m.rush(.77, 0, .182, 3450, 375, .07)
        m.air(.74, 0, .091, 1250, 7800, .001)
        m.bloom("glassheavy0", .22, .76, .009, .15)
    elif cue == "seekers_fire":
        p(("chainmail2", "Bow", "leaves01"), .59, 1.54, length=.093)
        p(("woodlight1", "bookClose", "woodmedium1"), .57, 1.27)
        m.rush(.74, 0, .115, 1450, 460, .08)
        m.rush(.76, (.029, .043, .021)[m.take], .125, 790, 4420, .22)
    elif cue == "wisp_fire":
        p(("leaves01", "cloth1", "beads"), .29, 1.22, hi=7100)
        m.rush(.76, 0, .138, 3200, 1460, .19)
        m.bloom("glasslight0", .48, 1.27, .003, .18)
    elif cue in ("scatter_fire", "skill_scatter_blast"):
        p(STONE, .81, 1.47)
        p("bookClose", .79, .84)
        p("gravel", .47, 1.51, .005, 440, 7200, .142)
        m.air(1.32, 0, .18, 230, 2150, .002)
        m.debris(["chop", "woodlight1", "stone01"], .49, 7, .074)
        if cue.startswith("skill"):
            m.air(1.08, .045, .41, 54, 258)
            p("chainmail2", .52, .69, .08)
    elif cue == "wave_fire":
        p(SWISH, .59, .75)
        m.rush(1.07, .003, .395, 160, 1900, .37)
        p("cloth1", .65, .71, .036)
        m.air(.92, .012, .35, 92, 580, .044)
        m.air(.66, .05, .29, 810, 3600, .05)
    elif cue == "void_hum":
        p(("~swish_3", "~cloth-heavy", "~cloth1"), .48, 1.14)
        m.rush(.91, 0, .366, 890, 109, .55)
        p("mining2", .82, .79, .035)
        m.bloom("shade2", .49, .46, 0, .34)
    elif cue == "glaive_throw":
        p(SWISH, .83, .91)
        p(("drawKnife3", "sword-unsheathe3", "chainmail2"), .39, .77)
        for k in range(3):
            p("swing2", .75 - k * .16, 1.05 - k * .11, .069 * k + .018)
        p("metal-ringing", .22, .45, .039)
    elif cue == "bomb_throw":
        p(("dropLeather", "clothBelt", "woodheavy0"), .78, 1.16)
        p("swish_3", .78, .86)
        p("metalLatch", .29, .59)
    elif cue == "enemy_fire":
        p(("Bow", "clothBelt", "woodlight1"), .53, 1.16, hi=6900, length=.09)
        p(("leaves01", "chainmail1", "cloth1"), .32, 1.15, .012)
        m.rush(.58, .002, .162, 3260, 1210, .13)
        m.air(.52, 0, .088, 300, 1270, .002)
    elif cue in ("arc_bolt", "rune_burst"):
        p(("glassheavy0", "chainmail2", "stone01"), .57, .81)
        m.rush(.97, .004, .22, 3850, 237, .12)
        p("swish_2", .83, .81)
        m.debris(["leaves01", "chainmail2", "stone01"], .41, 8, .14)
        m.bloom("metal-ringing", .19, .42, .01, .29)
        if cue == "rune_burst":
            strike(m, "blast", .92)
    else:  # Lance and sniper releases
        p(("Bow", "chainmail2", "chop"), .68, .72)
        p("metalLatch", .31, .75)
        p("swish_2", .93, .69)
        m.air(1.07, .002, .22, 370, 4200, .002)
        m.air(.89, .012, .39, 60, 251)
        m.bloom("chainmail2", .23, .6 if cue == "sniper_shot" else 1.3, .04, .41)

# Duration, contact, weight, individual detail.
IMPACTS = {
    "hit_taken": (.365, "hide", 1.28, "dropLeather"),
    "enemy_hit": (.164, "hide", .88, "cloth1"),
    "bolt_hit": (.14, "hide", .69, "woodlight1"),
    "armor_hit": (.157, "iron", .95, "armor-light"),
    "ice_hit": (.164, "ice", .91, "stone01"),
    "rock_hit": (.174, "stone", .93, "chop"),
    "rock_land": (.687, "stone", 1.45, "mining2"),
    "wall_break": (.876, "stone", 1.65, "gravel"),
    "container_break": (.414, "wood", .96, "woodmedium1"),
    "guard_block": (.48, "iron", 1.06, "sword-unsheathe2"),
    "shield_bash": (.437, "iron", 1.26, "armor-light"),
    "stress_break": (.396, "iron", .77, "metalLatch"),
    "boss_slam": (1.01, "stone", 1.87, "mining0"),
    "boss_floor_burst": (1.12, "blast", 1.39, "stone01"),
    "boss_door_seal": (.89, "iron", 1.9, "world_door"),
    "elite_slam": (.82, "iron", 1.44, "mining1"),
    "elite_rift": (.64, "ice", 1.68, "swish_3"),
    "barrel_blast": (.83, "blast", .95, "plankmedium1"),
    "bomb_blast": (.97, "blast", 1.27, "woodheavy0"),
    "mine_blast": (.68, "blast", .81, "metalLatch"),
    "frost_nova": (.81, "ice", 1.72, "glassheavy0"),
    "rune_erupt": (.78, "blast", .87, "bellheavy1"),
    "boss_mortar": (.97, "blast", 1.21, "chainmail2"),
    "lockdown_close": (.94, "iron", 1.51, "doorOpen_1"),
}

# A short vocal or mechanism sits behind a physical contact, never a pitched beep.
DEATHS = {
    "charger": ("hide", "mnstr3", .77), "warden": ("stone", "giant1", .78),
    "needle": ("wood", "bite-small2", 1.23), "hatchling": ("hide", "bite-small", 1.23),
    "arc_caster": ("ice", "shade5", .86), "bomb_drone": ("blast", "chainmail2", 1.4),
    "lens_drone": ("iron", "glassheavy0", 1.23), "swarmer": ("hide", "bite-small", 1.5),
    "splitter": ("hide", "slime2", .74), "splitling": ("hide", "slime3", 1.36),
    "shield_bearer": ("iron", "ogre1", .87), "mender": ("ice", "shade3", .81),
    "mine_layer": ("iron", "chainmail2", 1.16), "sniper": ("wood", "shade2", .87),
    "rock_lurker": ("stone", "mnstr7", .63), "stone_thrower": ("stone", "ogre2", .71),
    "wire_weaver": ("iron", "chainmail1", 1.39), "scrap_hound": ("iron", "wolfman", .96),
    "star_warper": ("ice", "shade2", .56), "gravity_node": ("stone", "~swish_3", .7),
    "kiln_beetle": ("wood", "bite-small2", .68), "cinder_priest": ("hide", "mnstr1", .69),
    "frost_spitter": ("ice", "bite-small", .91), "glacier_turtle": ("ice", "giant3", .59),
    "dust_mite": ("wood", "leaves01", 1.71), "cave_bat": ("hide", "shade3", 1.61),
    "ember_flea": ("hide", "leaves01", 1.8), "ice_crab": ("ice", "beads", 1.63),
    "star_mote": ("ice", "glasslight0", 1.67), "rubble_warden": ("stone", "giant3", .79),
    "breaker": ("iron", "giant1", .61), "rift_hunter": ("hide", "mnstr7", .84),
    "conduit": ("iron", "shade5", .63),
}

# Footwork and a close Doppler pass followed by a trailing edge.
MOVEMENT = {
    "blade_slash_1": (.27, "swish_2", "sword-unsheathe", .99),
    "blade_slash_2": (.29, "swish_3", "sword-unsheathe2", 1.16),
    "blade_slash_3": (.34, "swish_2", "sword-unsheathe3", .72),
    "blade_thrust": (.24, "swing", "drawKnife3", 1.13),
    "blade_spin": (.41, "swish_3", "knifeSlice", 1.14),
    "skill_lunge_cleave": (.72, "swish_2", "sword-unsheathe2", .58),
    "elite_slash": (.43, "swish_3", "metal-ringing", .79),
    "dash": (.29, SWISH, "dropLeather", 1.18),
    "blink_in": (.43, "~swish_2", "glassheavy0", 1.06),
    "blink_out": (.48, "swish_3", "~chainmail1", .86),
    "bomb_lob": (.42, "swish_2", "armor-light", .84),
    "boss_tide_pull": (1.33, "~swish_3", "cloth1", .43),
}

# The alarm's rhythm is shared. Each boss then introduces its own acoustic signature.
WARNINGS = {
    "gatekeeper": ("mining2", "gravel", .67),
    "brood_mother": ("bite-small2", "mnstr7", .65),
    "siege_engine": ("metalheavy1", "chainmail1", .72),
    "warlord": ("chainmail2", "ogre2", .74),
    "hive_lens": ("glassheavy0", "chainmail1", 1.12),
    "foundry": ("metalheavy0", "bellheavy1", .59),
    "tidecaller": ("swish_3", "bellheavy1", 1.24),
    "twin_wardens": ("chainmail2", "chainmail1", .62),
    "clockwork_judge": ("metalLatch", "bellheavy1", .91),
    "lantern_shade": ("leaves01", "shade3", .61),
    "colossus": ("mining0", "giant1", .53),
    "prism": ("glasslight0", "metal-ringing", .38),
    "nemesis": ("drawKnife3", "chainmail1", .72),
}

# Short tactile sounds, including the movement of the interface.
DETAIL = {
    "ui_move": (.089, "woodlight0", "cloth1", 1.32),
    "ui_confirm": (.24, "metalLatch", "bookClose", .84),
    "ui_back": (.21, "woodmedium1", "cloth-heavy", .91),
    "timer_beep": (.15, "metalmedium0", "woodlight1", 1.17),
    "item_pickup": (.42, "beads", "cloth1", 1.16),
    "shard_collect": (.208, ("glasslight0", "beads", "handleCoins"), "beads", 1.16),
    "shop_buy": (.55, "handleCoins", "dropLeather", 1.1),
    "shop_sell": (.56, "coin2", "woodmedium0", .94),
    "shop_open": (.6, "clothBelt", "woodmedium0", 1.14),
    "chest_open": (.91, "metalLatch", "doorOpen_1", .96),
    "chest_refuse": (.28, "chainmail2", "woodmedium0", 1.2),
    "gamble_fail": (.55, "woodheavy1", "bookClose", .78),
    "mine_arm": (.32, "metalLatch", "metalmedium1", 1.2),
    "vent_cold": (.12, "metalheavy1", "softmedium0", 1.34),
    "pylon_lock": (.721, "chainmail1", "mining2", .79),
    "pillar_turn": (.63, "gravel", "mining0", .71),
    "boss_twin_chain": (1.12, "chainmail1", "chainmail2", .47),
    "boss_judge_echo": (.92, "metalLatch", "bellheavy1", .94),
    "boss_stagger": (.91, "mining1", "ogre1", .68),
    "low_hp_heartbeat": (.47, "punchheavy0", "punchheavy1", .85),
    "rock_rumble": (.77, "mining1", "gravel", .69),
    "hound_call": (.52, "wolfman", "armor-light", .81),
    "stone_grind": (.56, "gravel", "mining1", .86),
    "shell_rattle": (.53, "bite-small2", "woodlight1", .79),
    "drone_lock": (.42, "chainmail1", "metalLatch", .8),
    "ice_charge": (.52, "~beads", "glassheavy0", .88),
}

# Long-form magic uses bowed and struck resonances excited by real objects.
# The gesture (first source) and the frozen tail are independent.
AURAS = {
    "player_death": (1.96, "dropLeather", "bellheavy1", .46),
    "boss_telegraph": (.82, "metalheavy1", "bellheavy1", .88),
    "boss_phase": (1.58, "giant1", "ogre1", .59),
    "boss_death": (2.66, "giant3", "mining2", .57),
    "boss_laser": (1.1, "sword-unsheathe2", "metalmedium0", .52),
    "boss_shade_snuff": (1.13, "~swish_3", "shade2", .62),
    "boss_shade_relight": (1.14, "swish_3", "glasslight0", .84),
    "portal_open": (1.84, "~swish_3", "bottle", 1.09),
    "deep_portal_open": (2.36, "~swish_2", "shade5", .54),
    "floor_enter": (1.65, "dropLeather", "bellheavy1", .82),
    "arrival_altar": (2.64, "swish_3", "bottle", .98),
    "altar_open": (1.26, "gravel", "bellheavy1", 1.19),
    "final_altar": (2.84, "mining0", "bellheavy1", .62),
    "purple_runes": (1.81, "beads", "glassheavy0", .69),
    "shrine_blood": (1.1, "slime3", "ogre2", .57),
    "shrine_chaos": (1.34, "chainmail2", "shade2", .68),
    "fountain_heal": (.99, "bubble2", "glasslight0", .91),
    "mender_heal": (.52, "cloth1", "bottle", 1.41),
    "combo_unlock": (1.45, "chainmail1", "bellheavy1", 1.48),
    "gamble_win": (.73, "handleCoins", "glasslight0", 1.29),
    "heat_threshold": (.46, "metalLatch", "armor-light", .69),
    "heat_overheat": (.98, "metalheavy1", "metal-ringing", .32),
    "heat_vent": (.83, "metalLatch", "cloth1", .98),
    "event_open": (1.07, "swish_2", "bottle", 1.32),
    "event_done": (1.21, "beads", "bellheavy1", 1.28),
    "curse_gain": (1.51, "~armor-light", "shade3", .56),
    "ambush_start": (1.08, "mnstr7", "bellheavy1", .56),
    "arc_field": (.43, "glassheavy0", "chainmail1", .84),
    "flame_trail": (.22, "leaves01", "cloth1", .93),
    "overrun_enter": (1.22, "giant3", "bellheavy1", .78),
    "overrun_clear": (1.3, "swish_3", "bellheavy1", 1.31),
    "barrel_fuse": (1.03, "chop", "leaves01", 1.2),
    "lockdown_open": (1.27, "world_door", "chainmail2", .79),
    "lance_charge": (1.36, "~drawKnife3", "metal-ringing", .42),
    "elite_arrive": (1.12, "mining0", "chainmail1", .69),
    "elite_charge": (1.39, "giant1", "armor-light", .9),
    "elite_beam": (.74, "chainmail2", "glasslight0", .64),
}

# Give the warning a recognisable attack well before the enemy releases.
TELLS = {"charge_windup": .41, "guard_windup": .39, "needle_windup": .27,
         "spell_windup": .43, "enemy_windup": .295}


def windup(m, cue):
    p = m.play
    if cue == "charge_windup":
        # A braced foot and grit under a short, rough intake of breath.
        p(("stone01", "dropLeather", "woodheavy0"), .63, .82, hi=3900)
        p("gravel", .75, .91, .017, 290, 5500, .146, .26)
        m.rush(.9, 0, .39, 170, 770, .46)
        m.bloom(("mnstr7", "wolfman", "ogre2")[m.take], .61, .67, .01, .34)
    elif cue == "needle_windup":
        # Two tight clicks followed by a short pull of air.
        p(("woodlight1", "woodmedium0", "plankmedium1"), .79, 1.33, length=.061)
        p(("leaves01", "beads", "clothBelt"), .47, 1.26, .055, 820, 7300, length=.125)
        m.rush(.71, .011, .241, 770, 3500, .57)
    elif cue == "guard_windup":
        p(("armor-light", "chainmail2", "chainmail1"), .83, .77, hi=5800)
        p(("metalmedium0", "metalheavy1", "mining1"), .65, .56, .059, hi=3400)
        m.rush(.64, 0, .32, 580, 188, .21)
    elif cue == "spell_windup":
        p(("~cloth-heavy", "~leaves01", "~chainmail2"), .44, 1.22)
        m.rush(.78, 0, .4, 225, 1750, .63)
        m.bloom("glassheavy0", .48, .64, .02, .38)
    else:
        p(("cloth-heavy", "dropLeather", "cloth1"), .78, 1.13)
        m.rush(.84, .008, .26, 390, 1420, .33)
        p(("mud02", "leaves01", "softmedium0"), .49, .85, .039, hi=5200)


MULTI.update("enemy_death_" + kind for kind in DEATHS)

CUES = [*TELLS, *SHOTS, *IMPACTS, *MOVEMENT, *DETAIL, *AURAS,
        *("enemy_death_" + k for k in DEATHS),
        *("boss_telegraph_" + k for k in WARNINGS)]


def render(cue, rng, take=0):
    if cue in TELLS:
        m = Mix(rng, TELLS[cue], take)
        windup(m, cue)
        return m.finish(.18)
    if cue in SHOTS:
        m = Mix(rng, SHOTS[cue], take)
        cast(m, cue)
        return m.finish(.14)
    if cue in IMPACTS:
        seconds, material, size, detail = IMPACTS[cue]
        m = Mix(rng, seconds, take)
        strike(m, material, size)
        m.play(detail, .49, .85 / size, .017)
        if cue == "enemy_hit":
            m.play(("woodheavy0", "plankmedium1", "stone01"), .59, .87, .001, 310, 5800)
            m.air(.52, 0, .058, 1620, 7100, .001)
        if cue == "armor_hit":
            m.play(("stone01", "metalmedium0", "mining1"), .57, 1.27, .001, 420, 8100)
        if cue == "bolt_hit":
            m.play(("stone01", "chainmail2", "metalLatch"), .4, 1.08, .002)
            m.air(.67, .001, .071, 920, 4760, .002)
        if material == "stone":
            m.play("stone01", .45, 1.06, .016)
            m.play("gravel", .48, 1.07, .034, 650, 6720, .145)
        if cue == "hit_taken":
            m.play("bookClose", .75, .68, .002)
            m.air(.73, .013, .22, 130, 570)
            m.play("clothBelt", .42, .69, .012, 240, 6500, .45)
            m.play("armor-light", .28, .68, .018)
        elif seconds > .5:
            m.air(.76, .012, seconds * .71, 48, 204)
            if material == "stone":
                m.play("gravel", .55, .76, .081, 420, 5600, .125)
                m.debris(GRIT, .43, 9, seconds * .81, .063)
        return m.finish(.27 if seconds > .35 else .13)
    if cue.startswith("enemy_death_"):
        material, voice, rate = DEATHS[cue[12:]]
        seconds = np.clip(.403 / rate, .204, .71)
        m = Mix(rng, seconds, take)
        strike(m, material, np.clip(.84 / rate, .58, 1.47))
        # Keep each creature's timbre but vary the articulation of its last breath.
        m.play(voice, (.67, .39, .56)[take], rate * (1., .84, 1.09)[take],
               (.008, .041, .018)[take], 103, 4610)
        if take == 1:
            m.rush(.76, .007, seconds * .91, 1310, 192, .26)
        elif take == 2:
            m.debris(CHIPS if material in ("iron", "ice") else GRIT,
                     .34, 5, seconds * .62)
        if material == "hide":
            m.play("cloth-heavy", .52, .94, .037)
        return m.finish(.18)
    if cue in MOVEMENT:
        seconds, pass_by, edge, speed = MOVEMENT[cue]
        m = Mix(rng, seconds, take)
        if cue in MULTI:
            speed *= (1., .9, 1.09)[take]
            m.play(pass_by, .44, speed)
            m.play(edge, .33, speed * .78, .023, 280, 8400)
            m.play(("cloth-heavy", "cloth1", "clothBelt"), .58, speed * 1.26)
            # Weight on the leading edge and a later, brighter tip.
            if cue == "blade_thrust":
                m.rush(.71, 0, .185, 2250, 370, .13)
                m.play("knifeSlice", .64, 1.03, .025)
            elif cue == "blade_spin":
                m.rush(.68, 0, .31, 1700, 310, .37)
                m.play("chainmail2", .52, .87, .1)
            else:
                m.rush(.79, 0, seconds * .9, 245 * speed, 1560 * speed, .31)
            m.rush(.54, seconds * .08, seconds * .67, 5200, 770, .36)
            m.air(.65, .006, seconds * .68, 87, 510, .011)
        else:
            m.play(pass_by, 1, speed)
            m.play(edge, .39, speed * .74, .022, 156, 7470)
            m.play("cloth-heavy", .62, speed * 1.34)
            m.air(.79, .005, seconds * .72, 218, 1800, .019)
        if cue == "blade_spin":
            m.play("swing3", .83, .91, .126)
            m.play("swing2", .72, .87, .236)
        if cue == "skill_lunge_cleave":
            m.play("punchheavy0", .85, .72, .138)
            m.play("armor-light", .38, .77, .14)
        return m.finish(.21)
    if cue.startswith("boss_telegraph_"):
        first, second, pitch = WARNINGS[cue[15:]]
        m = Mix(rng, 1.09, take)
        m.play(first, .85, pitch, .002)
        m.play(second, .78, pitch, .117, 68, 5690)
        m.bloom(second, .35, pitch * .86, .062, .94)
        m.air(.48, .001, .61, 110, 510, .071)
        return m.finish(.32)
    if cue in DETAIL:
        seconds, first, second, rate = DETAIL[cue]
        m = Mix(rng, seconds, take)
        gap = .015 if seconds < .44 else .064
        if cue == "low_hp_heartbeat":
            m.play(first, .95, rate, hi=148)
            m.play(second, .71, rate * 1.2, .176, hi=159)
            return m.finish(.07)
        m.play(first, .77, rate, hi=7200)
        m.play(second, .81, rate * .87, gap, hi=5900)
        if cue in ("stone_grind", "rock_rumble", "pillar_turn"):
            m.air(.91, .019, seconds * .82, 50, 220, .064)
        if cue == "boss_twin_chain":
            m.play("chainmail2", .68, .84, .32)
        if cue == "shard_collect":
            m.bloom("glasslight0", .48, (1.0, 1.25, 1.5)[take], .01, .187)
        if cue == "chest_open":
            m.play("woodheavy1", .58, .77, .47)
        return m.finish(.1 if cue.startswith("ui_") else .19)

    seconds, gesture, resonator, pitch = AURAS[cue]
    m = Mix(rng, seconds, take)
    m.play(gesture, .84, np.clip(pitch, .61, 1.17), hi=7400)
    m.bloom(resonator, .57, pitch, .007, seconds * .93)
    m.bloom(resonator, .29, pitch * 1.503, seconds * .11, seconds * .73)
    if cue in ("barrel_fuse", "flame_trail", "heat_vent", "heat_overheat", "arc_field"):
        m.air(.84, 0, seconds, 1100, 6200, .008)
        m.debris(["leaves01", "chainmail2", "mud02"], .24, 13, seconds * .8)
    elif cue in ("player_death", "boss_death", "boss_phase", "ambush_start", "overrun_enter"):
        m.play("punchheavy1", .86, .66, .035)
        m.air(.89, .027, seconds * .82, 48, 242, .028)
        if cue == "boss_death":
            m.play("mining1", .88, .53, .36)
            m.debris(GRIT, .43, 26, 1.85, .32)
    elif cue == "boss_telegraph":
        m.play("bellheavy1", .68, .86, .016)
        m.play("metalheavy1", .54, .74, .14)
    else:
        m.air(.51, .011, seconds * .82, 120, 970, .045)
        m.play("~swish_2", .41, .68, seconds * .18)
        if seconds > 1:
            m.play("swish_3", .37, .6, seconds * .49)
    return m.finish(.36)
