"""Render layered fantasy effects offline from the documented recordings in foley/."""

from functools import lru_cache
from pathlib import Path
import wave

import numpy as np

import abyss_layers
import encounter_layers
import form_sounds
import forgotten_layers
import power_layers

RATE = form_sounds.RATE
SOURCES = Path(__file__).with_name("foley")
# Alternate prints share a cooldown, pitch range and voice limit at runtime.
MULTI = set("""scatter_fire enemy_hit hit_taken rock_hit armor_hit ice_hit dash bomb_throw
blade_slash_1 blade_slash_2 blade_slash_3 blade_thrust blade_spin
shard_collect container_break bomb_blast skill_scatter_blast""".split())
MULTI.update(encounter_layers.MULTI)
MULTI.update(power_layers.MULTI)
MULTI.update(abyss_layers.MULTI)
MULTI.add("hospital_block")
SOFT = {"guard_block": .22, "hospital_block": .32, "rune_letter": .19}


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

    def finish(self, wet, *, saturate=True):
        # Diffuse stone-room reflections. The entire result costs one runtime voice.
        dry = band(self.x, 44, 11800)
        if wet:
            n = frames(min(.68, len(dry) / RATE * .83))
            t = np.arange(n) / RATE
            ir = band(self.r.normal(size=n), 176, 3400) * np.exp(-5.3 * t / t[-1])
            ir[:frames(.013)] = 0
            ir /= max(1e-8, np.linalg.norm(ir))
            dry = dry + wet * convolve(dry, ir)
        mix = level(dry)
        # Soft shoulder for short transients. Fade all cut tails at the file edge.
        if saturate:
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
    elif material == "shell":
        # A stopped, heavy knock. Reserve the hollow two taps for a block.
        p(HIT, .79, .84, hi=1500)
        p(("plankmedium1", "woodmedium1", "woodheavy0"), .63, 1.07, .002, 154, 3160)
        form_sounds.weight(m, .94, 103, .144, .003)
    elif material == "frost":
        p("stage_crunch", .73, 1.34, hi=3940)
        p("stage_ice", .38, 1.37, .007, 240, 3810, .739)
        m.debris(["gravel", "leaves01", "field_pebble1"], .35, 6, .124)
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


# Duration, contact, weight, individual detail.
IMPACTS = {
    "hit_taken": (.365, "hide", 1.28, "cloth-heavy"),
    "enemy_hit": (.164, "hide", .88, "cloth1"),
    "armor_hit": (.157, "shell", .95, "dropLeather"),
    "ice_hit": (.164, "frost", .91, "stone01"),
    "container_break": (.414, "wood", .96, "woodmedium1"),
    "stress_break": (.396, "wood", .77, "field_crack"),
    "boss_door_seal": (.89, "iron", 1.9, "world_door"),
    "barrel_blast": (.83, "blast", .95, "plankmedium1"),
    "bomb_blast": (.97, "blast", 1.27, "woodheavy0"),
    "frost_nova": (.81, "ice", 1.72, "glassheavy0"),
    "lockdown_close": (.94, "iron", 1.51, "doorOpen_1"),
}

# Footwork and a close Doppler pass followed by a trailing edge.
MOVEMENT = {
    "blade_slash_1": (.27, "swish_2", "sword-unsheathe", .99),
    "blade_slash_2": (.29, "swish_3", "sword-unsheathe2", 1.16),
    "blade_slash_3": (.34, "swish_2", "sword-unsheathe3", .72),
    "blade_thrust": (.24, "swing", "drawKnife3", 1.13),
    "blade_spin": (.41, "swish_3", "knifeSlice", 1.14),
    "skill_lunge_cleave": (.72, "swish_2", "sword-unsheathe2", .58),
    "dash": (.29, SWISH, "dropLeather", 1.18),
}

# Short tactile sounds, including the movement of the interface.
DETAIL = {
    "ui_move": (.089, "woodlight0", "cloth1", 1.32),
    "ui_confirm": (.24, "metalLatch", "bookClose", .84),
    "ui_back": (.21, "woodmedium1", "cloth-heavy", .91),
    "timer_beep": (.15, "metalmedium0", "woodlight1", 1.17),
    "item_pickup": (.42, "beads", "cloth1", 1.16),
    "shop_buy": (.55, "handleCoins", "dropLeather", 1.1),
    "shop_sell": (.56, "coin2", "woodmedium0", .94),
    "shop_open": (.6, "clothBelt", "woodmedium0", 1.14),
    "chest_open": (.91, "metalLatch", "doorOpen_1", .96),
    "chest_refuse": (.28, "chainmail2", "woodmedium0", 1.2),
    "gamble_fail": (.55, "woodheavy1", "bookClose", .78),
    "vent_cold": (.12, "metalheavy1", "softmedium0", 1.34),
    "pylon_lock": (.721, "chainmail1", "mining2", .79),
    "pillar_turn": (.63, "gravel", "mining0", .71),
    "low_hp_heartbeat": (.47, "punchheavy0", "punchheavy1", .85),
}

# Long-form magic uses bowed and struck resonances excited by real objects.
# The gesture (first source) and the frozen tail are independent.
AURAS = {
    "player_death": (1.96, "dropLeather", "bellheavy1", .46),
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
}

MULTI.update(form_sounds.DURATIONS)
MULTI.add("rune_eclipse")

# Recordings with their own room tone and scattering tails. No oscillator,
# generated noise, debris loops or saturation on a physical impact.
PHYSICAL = {
    "rock_hit": .18, "wall_break": .96, "scatter_fire": .264, "skill_scatter_blast": .56,
}
STONES = ("field_pebble1", "field_pebble2", "field_pebble3")
BLASTS = ("field_blast1", "field_blast2", "field_blast3")
REPORTS = ("field_report1", "field_report2", "field_report3")
SCATTER = ("field_scatter1", "field_scatter2", "field_scatter3")


def physical(m, cue):
    p = m.play
    if cue == "rock_hit":
        p(STONES)
        p("field_crack", .29, .96, .011)
    elif cue == "wall_break":
        p("field_crack", .79)
        p("field_rubble", 1, .96, .017)
    elif cue == "scatter_fire":
        p(SCATTER, .74, .99, length=.102)
        p(REPORTS, .65, .92, .007)
        p("field_pistol", .55, .61, .004, hi=3700)
    elif cue == "skill_scatter_blast":
        p(SCATTER, .6, .95, length=.103)
        p(BLASTS, 1, .98, .005)
        p(SCATTER, .31, .94, .148, offset=.112, length=.32)
    else:
        raise KeyError(cue)
    return m.finish(0, saturate=False)


CLASSIC = ("shard_collect", "blink_in", "blink_out")


def classic(cue, take):
    with wave.open(str(Path(__file__).with_name("classic") / (cue + ".wav")), "rb") as wav:
        assert (wav.getframerate(), wav.getnchannels(), wav.getsampwidth()) == (RATE, 1, 2)
        x = np.frombuffer(wav.readframes(wav.getnframes()), "<i2") / 32768.
    # Preserve the tuning of the original chime. Two alternate decays, runtime plays the notes.
    if take:
        x *= np.exp(-np.linspace(0, (.58 if take == 1 else 1.16), len(x)))
    if cue == "shard_collect":
        # A thin, ringing partial after the original attack. Leave silence for the next note.
        x = np.pad(x, (0, frames(.065)))
        t = np.arange(len(x)) / RATE
        ring = np.sin(2*np.pi*2076*t) + .36*np.sin(2*np.pi*4184*t)
        env = (1 - np.exp(-620*t)) * np.exp(-(19 + 3*take)*t)
        x += .24*np.max(np.abs(x))*ring*env*np.clip((t[-1] - t)/.03, 0, 1)
    x[0] = x[-1] = 0
    return x


CUES = [*CLASSIC, *PHYSICAL, *form_sounds.DURATIONS, "rune_eclipse", "bomb_throw",
        *IMPACTS, *MOVEMENT, *DETAIL, *AURAS, *encounter_layers.CUES, *power_layers.CUES, *abyss_layers.CUES,
        *forgotten_layers.CUES, *SOFT]


def soft_cue(cue, take):
    """Leave headroom for repeated blocks and the rapid typing of the runic stone."""
    i = np.arange(frames(SOFT[cue]))
    t = i / RATE
    tau = 2 * np.pi
    if cue == "rune_letter":
        p = tau * 587.33 * t
        x = (.56 * np.sin(p) + .25 * np.sin(2*p) * np.exp(-26*t) + .10 * np.sin(3*p)) * np.exp(-23*t)
    else:
        ward = cue == "hospital_block"
        seed, noise = 539 + 67 * (take + 1), 0.
        air = np.empty_like(t)
        for k in range(len(t)):
            seed = (seed * 1664525 + 1013904223) & 0xFFFFFFFF
            noise += .18 * (seed / 2147483648 - 1 - noise)
            air[k] = noise
        f = (207 if ward else 121) + 6 * (take + 1)
        p = tau * (f * t + 1.8 * (1 - np.exp(-56*t)))
        body = np.sin(p) + .28 * np.sin(1.5*p)
        x = 1.2 * air * np.exp(-53*t) + .67 * body * np.exp(-(17 if ward else 26)*t)
        if not ward:
            # Distinct stop and rebound. No sustained pitched tail.
            u = np.maximum(0., t - .058)
            x += .39 * (np.sin(tau * 183 * u) + .48 * air) * (1 - np.exp(-920*u)) * np.exp(-61*u)
    fade = np.minimum(1., np.minimum(i / 96, (len(t) - 1 - i) / 800))
    return (30000. / 32767.) * fade * np.tanh(x)


def render(cue, rng, take=0):
    if cue in SOFT:
        return soft_cue(cue, take)
    if cue in CLASSIC:
        return classic(cue, take)
    if cue in PHYSICAL:
        return physical(Mix(rng, PHYSICAL[cue], take), cue)
    if cue in forgotten_layers.CUES:
        return forgotten_layers.render(Mix, cue, rng, take)
    if cue in abyss_layers.CUES:
        return abyss_layers.render(Mix, cue, rng, take)
    if cue in power_layers.CUES:
        return power_layers.render(Mix, cue, rng, take)
    if cue in encounter_layers.CUES:
        return encounter_layers.render(Mix, cue, rng, take)
    if cue == "rune_eclipse":
        # Eclipse's mono master includes the inward sweep and delayed glass strike.
        # Keep the attack intact and vary the pitch and decay of the trailing chimes.
        x = sample(cue).copy()
        if take:
            t = np.linspace(0, 1, len(x))
            bend = .024 if take == 1 else -.019
            x = np.interp(t + bend * t * t, t, x, right=0.)
            x *= np.exp(-t * .28 * take) * np.clip((1 - t) / .04, 0, 1)
        x[0] = x[-1] = 0
        return x
    if cue in form_sounds.DURATIONS:
        m = Mix(rng, form_sounds.DURATIONS[cue], take)
        form_sounds.release(m, cue)
        if cue in ("bolt_fire", "bolt_hit"):
            if take >= 3:
                # Roll off the repeated hiss before printing the room tail.
                m.x = band(m.x, 145, 1500)
            if cue == "bolt_fire":
                # Give the Keeper a mechanical attack while retaining the Orb tail.
                m.x = level(m.x) * (.49 if take < 3 else .65)
                m.play("field_pistol", .75 if take < 3 else .43, .76, hi=4200, length=.12)
            return m.finish(.12 if cue == "bolt_fire" else .22, saturate=False)
        return m.finish(.27 if cue in ("laser_fire", "rune_burst", "lance_release") else .13)
    if cue == "bomb_throw":
        m = Mix(rng, .332, take)
        m.play(("dropLeather", "clothBelt", "woodheavy0"), .78, 1.16)
        m.play("swish_3", .78, .86)
        m.play("metalLatch", .29, .59)
        return m.finish(.14)
    if cue in IMPACTS:
        seconds, material, size, detail = IMPACTS[cue]
        m = Mix(rng, seconds, take)
        strike(m, material, size)
        m.play(detail, .49, .85 / size, .017)
        if cue == "enemy_hit":
            m.play(("woodheavy0", "plankmedium1", "stone01"), .59, .87, .001, 310, 5800)
            m.air(.52, 0, .058, 1620, 7100, .001)
        if cue == "hit_taken":
            m.play("field_thud2", .73, .81, .002, hi=1300)
            m.air(.73, .013, .22, 130, 570)
            m.play("stage_breath", .42, .82, .012, 180, 1930, .06)
            m.play("stage_cloth", .28, .83, .018, hi=2100)
        elif seconds > .5:
            m.air(.76, .012, seconds * .71, 48, 204)
        return m.finish(.27 if seconds > .35 else .13)
    if cue in MOVEMENT:
        seconds, pass_by, edge, speed = MOVEMENT[cue]
        m = Mix(rng, seconds, take)
        if cue in MULTI:
            speed *= (1., .9, 1.09)[take]
            m.play(pass_by, .44, speed)
            m.play(edge, .33, speed * .78, .023, 280, 8400)
            m.play(("cloth-heavy", "cloth1", "clothBelt"), .58, speed * 1.26)
            if cue.startswith("blade_"):
                form_sounds.blade(m, cue)
            else:
                m.rush(.79, 0, seconds * .9, 245 * speed, 1560 * speed, .31)
                m.rush(.54, seconds * .08, seconds * .67, 5200, 770, .36)
                m.air(.65, .006, seconds * .68, 87, 510, .011)
        else:
            m.play(pass_by, 1, speed)
            m.play(edge, .39, speed * .74, .022, 156, 7470)
            m.play("cloth-heavy", .62, speed * 1.34)
            m.air(.79, .005, seconds * .72, 218, 1800, .019)
        if cue == "skill_lunge_cleave":
            m.play("punchheavy0", .85, .72, .138)
            m.play("armor-light", .38, .77, .14)
        return m.finish(.21)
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
        if cue == "pillar_turn":
            m.air(.91, .019, seconds * .82, 50, 220, .064)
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
    elif cue in ("player_death", "ambush_start", "overrun_enter"):
        m.play("punchheavy1", .86, .66, .035)
        m.air(.89, .027, seconds * .82, 48, 242, .028)
    else:
        m.air(.51, .011, seconds * .82, 120, 970, .045)
        m.play("~swish_2", .41, .68, seconds * .18)
        if seconds > 1:
            m.play("swish_3", .37, .6, seconds * .49)
    return m.finish(.36)
