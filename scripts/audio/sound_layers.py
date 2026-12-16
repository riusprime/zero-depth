"""Original procedural sound layers for Zero Depth. Offline only, NumPy only.

Branch by action and material. Use independent seeded streams so editing the
grains of a particular strike leaves every other cue byte-for-byte unchanged.
"""
import numpy as np

RATE = 44100
TAU = np.pi * 2

# Each burst has its own pitch contour, weight, duration and articulation.
# The cuts on rapid fire leave room for the next volley and its impacts.
CAST = {
    # seconds, opening Hz, ending Hz, body Hz, number of attacks
    "bolt_fire": (.142, 845, 213, 135, 1),
    "seekers_fire": (.129, 430, 1190, 170, 3),
    "wisp_fire": (.114, 1320, 785, 255, 2),
    "scatter_fire": (.19, 490, 112, 90, 5),
    "skill_scatter_blast": (.38, 730, 80, 68, 6),
    "enemy_fire": (.175, 340, 127, 165, 1),
    "wave_fire": (.39, 130, 490, 92, 3),
    "void_hum": (.32, 294, 69, 83, 2),
    "lance_release": (.414, 1910, 140, 72, 1),
    "bomb_throw": (.252, 280, 475, 125, 1),
    "glaive_throw": (.29, 620, 340, 183, 3),
    "arc_bolt": (.26, 1320, 178, 102, 4),
    "sniper_shot": (.424, 1650, 143, 78, 1),
    "rune_burst": (.48, 488, 117, 84, 3),
}
# Death voicing: fundamental, resonator family, length. Similar silhouettes
# share materials but have distinct pitch gestures and resonances.
VOICES = {
    "charger": (129, "hide", .36), "warden": (79, "stone", .52),
    "needle": (430, "metal", .29), "swarmer": (315, "shell", .16),
    "hatchling": (278, "hide", .21), "splitling": (386, "shell", .18),
    "splitter": (157, "shell", .41), "shield_bearer": (91, "metal", .48),
    "mine_layer": (211, "metal", .32), "mender": (367, "glass", .47),
    "sniper": (220, "glass", .36), "bomb_drone": (112, "motor", .4),
    "lens_drone": (415, "motor", .35), "arc_caster": (264, "glass", .47),
    "rock_lurker": (101, "stone", .42), "stone_thrower": (69, "stone", .5),
    "wire_weaver": (340, "motor", .32), "scrap_hound": (199, "hide", .37),
    "star_warper": (392, "glass", .53), "gravity_node": (98, "motor", .55),
    "kiln_beetle": (146, "shell", .295), "cinder_priest": (174, "hide", .45),
    "frost_spitter": (520, "glass", .34), "glacier_turtle": (118, "glass", .55),
    "dust_mite": (409, "shell", .125), "cave_bat": (680, "hide", .165),
    "ember_flea": (333, "shell", .148), "ice_crab": (534, "glass", .189),
    "star_mote": (784, "glass", .217), "rubble_warden": (86, "stone", .56),
    "breaker": (77, "metal", .58), "rift_hunter": (247, "hide", .51),
    "conduit": (330, "motor", .57),
}
IMPACT = {
    "hit_taken": (.33, 75, "hide"), "enemy_hit": (.15, 151, "hide"),
    "bolt_hit": (.12, 210, "shell"), "guard_block": (.39, 179, "metal"),
    "shield_bash": (.43, 101, "metal"), "stress_break": (.295, 211, "metal"),
    "armor_hit": (.127, 175, "metal"), "ice_hit": (.144, 280, "glass"),
    "rock_hit": (.152, 109, "stone"), "rock_land": (.56, 89, "stone"),
    "rock_rumble": (.63, 66, "stone"), "wall_break": (.63, 92, "stone"),
    "container_break": (.38, 176, "wood"), "pillar_turn": (.44, 105, "stone"),
    "boss_slam": (.91, 62, "stone"), "elite_slam": (.62, 71, "metal"),
    "boss_floor_burst": (.87, 68, "stone"), "boss_door_seal": (.81, 69, "metal"),
    "barrel_blast": (.81, 64, "blast"), "bomb_blast": (.75, 58, "blast"),
    "mine_blast": (.55, 74, "blast"), "frost_nova": (.69, 180, "glass"),
}
NOTES = {"colossus": 73.42, "prism": 329.63, "nemesis": 110.0}
EXTRA = ["scatter_fire", "armor_hit", "ice_hit", "rock_hit", "rock_land", "rock_rumble",
         "hound_call", "stone_grind", "shell_rattle", "drone_lock", "ice_charge"]
EXTRA += ["boss_telegraph_" + name for name in NOTES]


def peak(x):
    return x / max(np.max(np.abs(x)), 1e-8)


class Layers:
    def __init__(self, rng, seconds):
        self.r = rng
        self.x = np.zeros(round(RATE * seconds))
        self.t = np.arange(len(self.x)) / RATE

    def add(self, data, gain, start, attack, decay):
        k = round(start * RATE)
        if k >= len(self.x):
            return
        t = self.t[k:] - k / RATE
        self.x[k:] += data[:len(t)] * gain * (-np.expm1(-t / attack)) * np.exp(-t / decay)

    def tone(self, gain, hz, end, decay, start=0, slide=.03, attack=.001, grit=0):
        t = self.t
        phase = TAU * (end * t + (hz - end) * slide * (-np.expm1(-t / slide)))
        if grit:
            phase += grit * np.sin(phase * 1.417) * np.exp(-t / (decay * .63))
        self.add(np.sin(phase), gain, start, attack, decay)

    def air(self, gain, freq, width, decay, start=0, attack=.001):
        # Shape independent noise in octave bands. No sample library at runtime.
        f = np.fft.rfftfreq(len(self.t), 1 / RATE)
        band = np.exp(-.5 * (np.log2(np.maximum(1, f) / freq) / width) ** 2)
        spec = np.exp(1j * self.r.uniform(-np.pi, np.pi, len(f)))
        self.add(peak(np.fft.irfft(spec * band, n=len(self.t))), gain, start, attack, decay)

    def strike(self, base, surface, length):
        # A low compression impulse, the contact itself and inharmonic modes.
        long = min(length * .23, .083)
        self.tone(.88, base * 2.45, base * .84, long, slide=.011, grit=.22)
        self.air(.93, base * 1.31, .75, long, attack=.003)
        self.air(.69, 1980, 1.18, .012)
        modes = {
            "metal": (947, 1563, 2440, 3770),
            "glass": (1080, 1621, 2871, 4305),
            "stone": (174, 320, 568, 1237),
            "hide": (110, 211, 331, 635),
            "shell": (322, 641, 1738, 2017),
            "wood": (169, 341, 562, 1061),
            "blast": (90, 115, 214, 307),
            "motor": (416, 630, 832, 1100),
        }
        bright = surface in ("glass", "metal")
        for i, freq in enumerate(modes[surface]):
            hz = freq * self.r.uniform(.92, 1.08)
            self.tone(.29 / (1 + i * .42), hz * 1.019, hz, long * (1.5 if bright else .62),
                      start=self.r.uniform(0, .005), grit=.23)
        if surface == "blast":
            self.air(2.1, 168, 1.05, .159, attack=.007)
            self.air(1.13, 930, 1.1, .078, start=.016)
        if length > .18 and surface in ("stone", "wood", "glass", "blast", "metal"):
            # A small secondary shower, skewed toward the initial contact.
            for j in range(int(length * 23)):
                t = length * self.r.uniform(.11, .89) ** 1.6
                hz = self.r.uniform(380, 1430) * (2 if bright else 1)
                gain = .25 * np.exp(-3.3 * t / length)
                self.tone(gain, hz, hz * .87, .022, t, grit=.8)
                self.air(gain * 2, hz * 1.5, .82, .012, t)

    def finish(self):
        # Short asymmetric early reflections in mono with a damped top end.
        src = peak(self.x)
        dull = np.convolve(src, np.hanning(15) / 7, "same")
        for offset, level in [(.013, .122), (.029, -.082), (.047, .067), (.079, .041)]:
            k = round(offset * RATE)
            src[k:] += level * dull[:-k]
        return np.tanh(src * 1.38)


def cast(sid, rng):
    seconds, high, low, weight, count = CAST[sid]
    layer = Layers(rng, seconds)
    length = seconds * .22
    layer.tone(.67, weight * 2.71, weight * .78, length, slide=.009)
    layer.air(.92, 690, .95, length * .62)
    layer.air(.52, 3820, .6, .009)
    for k in range(count):
        delta = k * seconds * (.09 if count > 3 else .18)
        ratio = (1, 1.5, 2)[k % 3] if sid in ("seekers_fire", "wisp_fire", "rune_burst") else rng.uniform(.87, 1.07)
        if "scatter" in sid or sid == "bomb_throw":
            layer.air(1.7, high * ratio * 2, 1.1, .023, delta)
            layer.tone(.31, weight * ratio * 6, low, .038, delta, .01, grit=1.72)
        elif sid == "glaive_throw":
            layer.air(1.38, 2100 - k * 330, .72, .033, delta, .01)
            layer.tone(.24, 1760, 1490, .047, delta)
        elif sid == "wave_fire":
            layer.air(1.53, high * (2 + 2 * k), .78, .074, delta, .02)
            layer.tone(.42, low, high, .065, delta, .055, .006, .65)
        else:
            layer.tone(.46, high * ratio, low * ratio, length, delta, length * .75,
                       .001, 1.47 if sid in ("arc_bolt", "enemy_fire") else .33)
            layer.tone(.12, high * ratio * 1.51, low * ratio * 1.5, length, delta)
    if sid in ("lance_release", "sniper_shot"):
        layer.air(1.41, 2110, 1.2, .024)
        layer.tone(.35, 1820, 550, .089, .033, .089, grit=.37)
    if sid == "void_hum":
        layer.tone(.49, 73, 220, .16, attack=.054, grit=1.6)
    return layer.finish()


def render(sid, rng, original):
    if sid in CAST:
        return cast(sid, rng)
    if sid.startswith("enemy_death_"):
        freq, surface, length = VOICES[sid[12:]]
        layer = Layers(rng, length)
        layer.strike(min(179, freq), surface, length)
        # Descending formant, stuttering servo or a brittle pair of chimes.
        if surface == "hide":
            layer.air(1.1, freq * 3, .46, length * .26, .018)
            layer.tone(.54, freq * 2.4, freq * .69, length * .32, .009, length * .16, .008, 2)
        elif surface == "motor":
            for k, ratio in enumerate((3, 1.9, 1.22)):
                layer.tone(.42, freq * ratio, freq * ratio * .54, .046, k * .056, .04, grit=1.21)
        elif surface in ("glass", "shell"):
            layer.tone(.46, freq * 2, freq, .037, .008, grit=.4)
            layer.tone(.31, freq * 1.51, freq * 1.48, length * .21, length * .19)
        else:
            layer.air(1.05, freq * 2.3, .81, .087, .035)
            layer.tone(.58, freq * 1.64, freq * .57, length * .23, .017, grit=.66)
        return layer.finish()
    if sid in IMPACT:
        length, freq, surface = IMPACT[sid]
        layer = Layers(rng, length)
        layer.strike(freq, surface, length)
        if sid == "hit_taken":
            layer.tone(.76, 158, 69, .064, .023, .019, .008, .93)
            layer.air(1.42, 302, .91, .058, .012)
            layer.air(.43, 3380, .57, .025, .02)
        elif sid == "rock_rumble":
            layer.air(2.4, 102, .83, .21, attack=.046)
        elif sid in ("wall_break", "rock_land", "boss_slam"):
            layer.air(1.38, 223, 1.15, .108, .018)
            layer.tone(.47, freq * 1.53, freq * .67, .117, .067)
        elif sid == "frost_nova":
            for k in range(5):
                layer.tone(.17, 987 * 1.1892 ** k, 978 * 1.1892 ** k, .13, k * .026)
        return layer.finish()
    if sid in EXTRA and not sid.startswith("boss_telegraph_"):
        layer = Layers(rng, .48)
        base = {"hound_call": 262, "stone_grind": 95, "shell_rattle": 336,
                "drone_lock": 523, "ice_charge": 880}[sid]
        for k in range(3 if sid in ("drone_lock", "shell_rattle") else 1):
            layer.tone(.43, base * .72, base * 1.41, .113, k * .068, .069, .017, 1.32)
        layer.air(1.11, base * 2.1, .85, .123, attack=.025)
        return layer.finish()
    if sid.removeprefix("boss_telegraph_") in NOTES:
        base = NOTES[sid.removeprefix("boss_telegraph_")]
        layer = Layers(rng, 1.12)
        for k, ratio in enumerate((1, 1.5, 2.01, 3.04)):
            layer.tone(.51, base * ratio * .79, base * ratio, .229, k * .074, .1, .024, .67)
        layer.air(.8, base * 4.1, .83, .27, attack=.02)
        return layer.finish()

    # Keep familiar musical motifs, weapon rhythms and accessibility cues.
    length = len(original) / RATE
    layer = Layers(rng, length)
    layer.x += peak(original) * .61
    if sid.startswith("blade_") or sid in ("elite_slash", "skill_lunge_cleave"):
        for t in ([.0, .112, .21] if sid == "blade_spin" else [.0]):
            layer.air(1.26, rng.uniform(1350, 2450), .76, .039, t, .018)
            layer.air(1.41, 387, .81, .041, t, .012)
            layer.tone(.15, 2670, 1510, .039, t + .029, .042)
    elif sid in ("dash", "blink_in", "blink_out", "heat_vent", "flame_trail", "lance_charge"):
        layer.air(1.1, 480, .97, length * .21, attack=.011)
        layer.air(.38, 2400, .68, length * .22, length * .07, .017)
    elif sid.startswith(("boss_", "elite_")) or sid in ("player_death", "ambush_start"):
        layer.air(.36, 246, 1.07, length * .21, attack=.014)
        layer.tone(.21, 148, 73, length * .27, .019, .132, .01, .4)
    elif sid.startswith(("ui_", "shop_", "chest_")) or sid in ("shard_collect", "item_pickup"):
        layer.air(.32, 2170, .68, .009)
        layer.tone(.19, 643, 317, .018, slide=.009)
    elif length > .6:
        layer.air(.24, 780, .97, length * .22, attack=.074)
        layer.air(.21, 264, .77, length * .27, attack=.041)
    return layer.finish()
