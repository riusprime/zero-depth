"""One printed voice per environmental or hostile action.

A short brass call carries threat, followed by a moving material signature.
Keep physical releases on the game clock. Never bake an attack into a warning.
See foley/encounter_sources.json for source edits.
"""
import numpy as np

# Tracks contain (seconds, layers). Layers are Mix.play arguments:
# source, gain, speed, offset in the mix, high/low cut, source offset and length.
# Three source names select a different performance for each alternate.
THUD = ("field_thud1", "field_thud2", "stage_crunch")
FALL = ("field_fall1", "field_fall2", "field_fall3")
CHIP = ("field_pebble1", "field_pebble2", "field_pebble3")
PUNCH = ("punchheavy0", "punchmedium0", "punchheavy1")
GEAR = ("stage_mechanism", "metalLatch", "stage_latch")
FABRIC = ("cloth-heavy", "dropLeather", "cloth1")
EDGE = ("stage_cut", "swish_3", "stage_lash")
RUSH = ("swish_2", "swish_3", "stage_lash")
CANNON = ("field_blast1", "field_blast2", "field_blast3")
CRACK = ("stage_splinters", "plankmedium1", "woodmedium1")

# The middle register is left open under the high call. Each boss has a
# physical pickup, a changing texture, then a short unoccupied interval.
WARNINGS = {
    "gatekeeper": (.72, [
        ("stage_latch", .57, .81, .033), ("field_slide", .82, .76, .081, 61, 1300),
        ("stage_winch", .47, .81, .154, 90, 2450, .08, .27), ("stage_drag", .47, .63, .22),
    ]),
    "brood_mother": (.69, [
        ("stage_clicks", .68, 1.14, .025), ("stage_wings", .53, .88, .065),
        ("stage_insect", .59, .87, .125, 152, 4100, .2), ("stage_growl", .51, 1.08, .25),
    ]),
    "siege_engine": (.84, [
        ("stage_mechanism", .73, .67, .012), ("stage_ratchet", .59, 1.36, .12, 210, 5100, .35),
        ("~stage_cloth", .43, .83, .067), ("stage_winch", .39, 1.09, .18, 60, 1100, .9, .6),
    ]),
    "warlord": (.67, [
        ("armor-light", .55, .81, .015), ("stage_plate", .82, .68, .132, 64, 4700),
        ("stage_breath", .53, .85, .173), ("chainmail2", .46, .72, .29),
    ]),
    "hive_lens": (.66, [
        ("stage_wings", .78, .58, .021, 350, 3700), ("~stage_string", .42, 1.23),
        ("stage_flutter", .53, 1.41, .127), ("~stage_ice", .31, 1.35, .154, 430, 5600, .42, .69),
    ]),
    "foundry": (.77, [
        ("stage_iron", .62, .83, .016), ("stage_steam", .54, .69, .14, 270, 4100),
        ("stage_flame", .85, .92, .071, 43, 3200), ("stage_dry", .37, .88, .28),
    ]),
    "tidecaller": (.78, [
        ("stage_splash", .52, 1.37, .015), ("stage_belfry", .65, 1.04, .125, 97, 3400),
        ("~stage_surge", .52, 1.24, .12, 120, 4200, 1.045, .73),
    ]),
    "twin_wardens": (.57, [
        ("stage_hook", .52, 1.23), ("stage_winch", .64, .83, .038, 90, 3700, .146, .34),
        ("stage_blade", .45, .68, .205, 244, 5140), ("stage_links", .35, 1.31, .29),
    ]),
    "clockwork_judge": (.72, [
        ("stage_clock", .74, .82, .018), ("stage_wind_key", .6, 1.35, .081, 132, 3920),
        ("stage_clock", .68, 1.09, .241), ("stage_clock", .63, 1.23, .42),
        ("stage_mechanism", .53, .65, .34, 96, 3300),
    ]),
    "lantern_shade": (.78, [
        ("stage_breath", .51, .76, .013), ("stage_flame", .59, 1.62, .091),
        ("~shade3", .48, .73, .14, 130, 3040, 0, .39), ("stage_dry", .41, 1.35, .28),
    ]),
    "graftheart": (.86, [
        ("stage_pulse", .73, .78), ("stage_splinters", .66, .72, .118),
        ("leaves01", .51, .84, .194, 240, 4600, .15), ("stage_pulse", .57, .93, .38),
    ]),
    "tollmaster": (.82, [
        ("stage_winch", .62, .65, .011, 100, 2600, .15, .235),
        ("stage_belfry", .93, .675, .149, 56, 4100), ("metal-ringing", .27, .47, .35),
    ]),
    "silk_leviathan": (.85, [
        ("stage_cloth", .67, 1.24), ("cloth-heavy", .62, .74, .105),
        ("stage_string", .48, .52, .26), ("stage_air", .67, 1.44, .101),
    ]),
    "colossus": (.68, [
        ("stage_drum", .56, .91, .017), ("stage_growl", .84, .67, .058, 48, 560, .23),
        ("field_rubble", .63, .68, .131, 56, 1930, 2.26), ("stage_drag", .48, .82, .247),
    ]),
    "prism": (.69, [
        ("stage_chime", .46, .63, .117), ("stage_chime", .43, .947, .263),
        ("stage_chime", .31, 1.255, .399), ("~stage_fragments", .48, 1.61, .014, 470, 7190, .024, .97),
    ]),
    "crown": (1.021, [
        ("stage_growl", .47, .69, .031, 68, 1090),
        ("~stage_breath", .53, .88, .055, 97, 2270, 0, .701),
        ("field_pebble3", .55, .81, .279, 108, 2300),
        ("field_pebble2", .52, .94, .442, 122, 2450),
        ("field_pebble1", .49, 1.16, .559, 143, 2570),
        ("stage_wings", .38, 1.77, .614, 84, 1930, .031, .559),
    ]),
    "nemesis": (.7, [
        ("stage_breath", .63, .67, .012), ("drawKnife3", .52, .65, .074),
        ("stage_vortex", .64, 1.28, .091, 72, 1740, .235, .741),
        ("stage_cut", .41, .61, .318, 380, 4200),
    ]),
}

# A bass bed is made from the actual decaying hit, reinforced one octave
# higher to survive smaller speakers. Each timed print still uses one player.
# Tuple = level, playback speed, aftershock contribution.
WEIGHT = {
    "fallen_scatter": (.74, .94, .36), "fallen_recall": (.62, .81, .33),
    "gate_slam": (.81, .99, .61), "boss_slam": (.86, 1.07, .72),
    "boss_floor_burst": (.81, .94, .46), "boss_mortar": (.59, 1.41, .15),
    "colossus_fist": (.59, 1.51, 0.), "colossus_slam": (.98, .93, .89),
    "stone_spikes": (.31, 2.03, 0.), "siege_cannon": (.62, 1.21, .24),
    "siege_explosion": (.94, 1.03, .69), "shade_reap": (.55, 1.32, .21),
    "fallen_return": (.74, .96, .54), "boss_phase": (.64, 1.13, .39),
    "boss_stagger": (.47, 1.24, .27), "boss_death": (.91, .85, .91),
    "brood_impact": (.69, 1.12, .39), "brood_egg": (.36, 1.62, 0.),
    "judge_gavel": (.77, 1.03, .63), "tide_break": (.74, 1.02, .38),
    "warlord_bash": (.69, 1.12, .53), "prism_break": (.63, 1.36, .24),
    "mine_blast": (.67, 1.31, .29), "drone_blast": (.79, 1.11, .59),
    "rune_erupt": (.51, 1.25, .28), "rock_land": (.46, 1.41, .11),
    "elite_arrive": (.54, 1.24, .32), "elite_slam": (.88, 1.06, .66),
    "enemy_crush": (.34, 1.85, 0.), "ice_crush": (.41, 1.49, .15),
}

BOSSES = {
    "boss_telegraph": (.553, [
        ("stage_brass", .82, .93, .0, 305, 4720),
        ("stage_trumpet", .63, .86, .006, 210, 4710, 0, .149),
        ("stage_brass", .65, 1.037, .157, 275, 4030),
        ("stage_trumpet", .57, .965, .164, 225, 4260, 0, .213),
        ("stage_drum", .3, 1.29, .029, 64, 480),
    ]),
    "gate_slam": (1.01, [
        (THUD, .81, .82), ("field_crack", .86, .89, .004),
        ("stage_iron", .67, .67, .005), (FALL, .62, .83, .037),
        ("stage_links", .3, .61, .117, 230, 4300), ("field_rubble", .5, .82, .145, 90, 3600, .59),
    ]),
    "stone_spikes": (.324, [
        ("field_crack", .86, 1.16), (FALL, .64, 1.23, .006, 150, 6270),
        (CHIP, .51, 1.01, .032), (CRACK, .49, 1.26, .019),
    ]),
    "colossus_fist": (.43, [
        ("stage_strike", .8, .91), (THUD, .72, .87, .003), (CHIP, .91, .84, .008),
        (FALL, .67, .89, .027), ("stage_cloth", .44, 1.27, .014, 107, 2340, .16),
    ]),
    "colossus_slam": (1.43, [
        ("stage_strike", .72, .69), (THUD, .88, .72), ("stage_drum", .72, .85, .009),
        ("field_blast3", .48, .93, .01, 46, 810), ("stage_plate", .81, .61, .006, 226, 4910),
        ("stage_blade", .79, .41, .062, 273, 4200), ("stage_iron", .59, .49, .041, 153, 1910),
        (CHIP, .47, .77, .312),
    ]),
    "siege_cannon": (.64, [
        (CANNON, 1, .95, 0, 41, 7900), ("field_rifle", .48, .87, .001),
        (GEAR, .56, .77, .086), ("stage_iron", .36, 1.05, .131, 90, 2400),
    ]),
    "siege_explosion": (1.18, [
        (CANNON, .96, .84, 0, 45, 5700), ("field_blast3", .78, .75, .035, 45, 580),
        ("field_rifle", .42, .82, .014, 61, 2800), ("stage_plate", .59, .81, .029),
        ("field_rubble", .43, 1, .136, 121, 4900, 1.82), (FALL, .35, .69, .287),
    ]),
    "boss_slam": (1.12, [
        ("stage_crack", .73, .92), (PUNCH, .54, .64, .005),
        ("field_crack", .76, .85, .007), ("stage_iron", .43, .79, .013),
        (FALL, .63, .79, .04), ("field_rubble", .41, 1, .097, 91, 5150, 1.83),
    ]),
    "boss_floor_burst": (1.08, [
        ("stage_flame", .84, .92, 0, 47, 4230), ("field_blast2", .68, .84),
        ("stage_floor", .52, .87, .007, 47, 1200),
        ("stage_steam", .42, .58, .034, 430, 4500), ("stage_dry", .44, .77, .079),
        ("field_rubble", .39, .95, .144, 117, 4500, 2.07),
    ]),
    "boss_mortar": (.518, [
        ("field_blast1", .69, 1.13, 0, 81, 3600), ("stage_lash", .82, .67, .005),
        ("stage_latch", .41, 1.13, .056), ("stage_air", .43, 1.77, .037, 290, 3850, .374),
    ]),
    "boss_laser": (.786, [
        ("stage_arc", .53, .72, 0, 360, 5300), ("stage_lash", .57, .73),
        ("stage_vortex", .71, 1.33, .039, 113, 2500, .723),
        ("stage_string", .48, .74, .008), ("metal-ringing", .41, .51, .07),
    ]),
    "boss_tide_pull": (1.193, [
        ("stage_surge", .89, 1.26, 0, 80, 6000), ("stage_splash", .64, .84, .16),
        ("stage_cloth", .57, .68, 0, 70, 1450), ("stage_wind", .41, .76, .042),
    ]),
    "boss_twin_chain": (.739, [
        ("stage_hook", .68, 1.21, 0, 194, 6640, .209),
        ("stage_winch", .77, 1.17, .013, 94, 3360, .117, .521), ("stage_cut", .52, .81, .031),
        ("stage_links", .47, 1.02, .126), ("metalheavy1", .68, .72, .15),
    ]),
    "boss_judge_echo": (.494, [
        ("stage_clock", .82, .88), ("stage_belfry", .49, 1.27, .021, 141, 3800),
        ("stage_crunch", .64, .84, .009), ("stage_clock", .31, .76, .148),
    ]),
    "boss_phase": (1.51, [
        ("stage_drum", .79, .81), ("stage_horn", .66, .86, .081, 90, 3740),
        ("stage_bellow", .51, .77, .186), ("stage_blade", .28, .61, .229, 290, 4600),
    ]),
    "boss_stagger": (.816, [
        ("stage_latch", .83, .72), ("stage_fragments", .52, .71, .015, 290, 6500),
        ("stage_plate", .42, .65, .063), ("stage_breath", .78, .74, .131),
    ]),
    "boss_death": (2.66, [
        ("stage_iron", .68, .53), ("stage_bellow", .81, .79, .038, 63, 3680),
        ("stage_crack", .76, .73, .173), ("stage_drum", .7, .61, .304),
        ("field_rubble", .55, .74, .339, 121, 4660, .513),
        ("stage_belfry", .34, .57, .521), ("stage_wind", .32, .71, .731),
    ]),
    "brood_impact": (.804, [
        ("stage_strike", .74, .84), ("mud02", .82, .79, .005),
        ("stage_growl", .59, 1.18, .026, 87, 1900, .34),
        ("stage_dry", .61, .85, .038), ("stage_splash", .52, .94, .097, 234, 4640, .315),
    ]),
    "brood_egg": (.38, [
        ("stage_click", .61, .64), ("slime3", .83, 1.33), ("stage_crunch", .66, 1.04),
        ("stage_splash", .51, 1.51, .021, 170, 4930, .295),
    ]),
    "brood_spit": (.396, [
        ("slime2", .79, 1.23), ("stage_lash", .74, 1.36), ("stage_insect", .43, .83, .02),
        ("stage_dry", .26, 1.57, .102),
    ]),
    "warlord_lance": (.419, [
        ("stage_cut", .74, .82), ("stage_lash", .81, .78), ("stage_click", .5, .61, .01),
        ("stage_blade", .46, .71, .044, 235, 5670),
    ]),
    "warlord_bash": (.807, [
        ("stage_plate", .85, .76), ("stage_strike", .71, .82),
        ("stage_hook", .59, .93, .013, 190, 4500, .198), ("stage_snarl", .43, .63, .064),
    ]),
    "hive_volley": (.358, [
        ("stage_wings", .42, 1.17), ("stage_arc", .53, 1.45, .009, 410, 5500),
        ("stage_flutter", .72, 1.58), ("magicMissiles", .75, .86, .005, 110, 4750, .057),
    ]),
    "tide_break": (.91, [
        ("field_blast3", .48, .79, .0, 51, 600), ("stage_splash", .84, .83, 0, 83, 4470, .327),
        ("stage_surge", .73, 1.54, .046), ("stage_drum", .36, 1.18, .004),
    ]),
    "judge_gavel": (1.01, [
        ("stage_clock", .86, .65), ("stage_iron", .85, .83),
        ("woodheavy0", .68, .64, .011), ("stage_belfry", .5, .86, .055),
        ("stage_wind_key", .42, 1.16, .209, 146, 3630, .17),
    ]),
    "shade_wisps": (.552, [
        ("~stage_wind", .56, .9, .004, 171, 2800, .342, .429),
        ("stage_flutter", .53, 1.4, .041), ("shade5", .42, 1.17),
        ("magicMissiles", .62, 1.24, .013),
    ]),
    "shade_reap": (.964, [
        ("~stage_breath", .53, .9), ("stage_lash", .84, .61),
        ("stage_wind", .51, .72, .024), ("shade2", .53, .61, .055),
        ("stage_steam", .31, .75, .036, 240, 3040),
    ]),
    "boss_shade_snuff": (.831, [
        ("stage_vortex", .76, 1.51, 0, 84, 2080, .136), ("~stage_breath", .37, .82, .123),
        ("stage_dry", .49, 1.18, .125), ("stage_click", .35, .59, .49),
    ]),
    "boss_shade_relight": (.798, [
        ("stage_click", .46, .91), ("stage_flame", .72, 1.47),
        ("stage_dry", .43, .82, .047), ("stage_chime", .34, 1.31, .117),
    ]),
    "prism_lance": (.437, [
        ("stage_fragments", .47, 1.22, 0, 515, 6810),
        ("stage_chime", .46, 1.57), ("magicMissiles", .79, 1.53, .008),
        ("stage_lash", .54, 1.93, .014), ("glasslight0", .38, 1.86, .025),
    ]),
    "prism_break": (.936, [
        ("stage_fragments", .87, .87), ("glassheavy0", .66, .64),
        ("stage_ice", .69, 1.29, .026, 430, 6080, .69), ("stage_chime", .41, .68, .174),
    ]),
    "twin_cut": (.318, [
        (EDGE, .79, 1.14), ("stage_blade", .51, .84, .009, 260, 4830),
        ("stage_strike", .58, 1.16), (FABRIC, .41, .84, .022),
    ]),
    # A low crack fans out in three fragments. The air draws back through
    # the ring during its 48-tick pause, then the fragments converge.
    "fallen_scatter": (.862, [
        ("stage_crunch", .93, .73, 0, 72, 2540), ("stage_drum", .50, .79),
        ("stage_wings", .78, 1.26, .012, 80, 2980), ("field_pebble1", .38, 1.12, .029, 196, 3560),
        ("field_pebble2", .35, .97, .076, 176, 2870), ("field_pebble3", .26, .84, .131, 135, 2500),
        ("stage_vortex", .47, 1.28, .056, 69, 1730, .089, .823),
    ]),
    "fallen_turn": (.781, [
        ("field_crack", .38, .69, 0, 139, 2210), ("~stage_wings", .44, .98, .024, 82, 1660, 0, .597),
        ("~stage_breath", .73, .93, .047, 110, 2280, 0, .612),
        ("~stage_vortex", .66, 1.08, .088, 58, 1140, 0, .667),
    ]),
    "fallen_recall": (1.217, [
        ("field_thud2", .77, .85, 0, 60, 1760), ("swish_3", .81, .78, 0, 85, 2660),
        ("stage_lash", .43, .73, .026, 101, 2740), ("stage_bellow", .39, .87, .081, 61, 1190),
        ("~field_fall1", .43, .98, .359, 80, 2000, 0, .497),
        ("~stage_wings", .48, 1.09, .509, 102, 2330, 0, .479),
        ("stage_crunch", .70, .83, .963, 84, 2360), ("stage_pressure", .57, 1.42, .968, 40, 208),
    ]),
    "fallen_cut": (.372, [
        (EDGE, .88, .86), ("stage_cloth", .49, 1.3, .003, 110, 1890, .104),
        ("stage_breath", .47, 1.18, .018), ("~stage_blade", .45, .73, .035, 180, 3410, 0, .172),
    ]),
    "fallen_sever": (.709, [
        ("stage_cut", .85, .74), ("stage_blade", .69, .59, .034, 290, 6700),
        ("stage_lash", .74, .77, .061), ("stage_vortex", .45, 1.37, .026, 81, 1700, .501),
    ]),
    "fallen_return": (1.042, [
        ("stage_air", .56, 1.78, 0, 120, 4200, .54), ("stage_drum", .54, .97),
        ("stage_bellow", .58, .98, .012), ("stage_belfry", .41, .78, .081),
        ("stage_cut", .43, .72, .151),
    ]),
    "thorns": (.452, [
        ("stage_splinters", .81, 1.27), ("stage_lash", .64, 1.17),
        ("leaves01", .59, .87, .04, 380, 5100, .144), ("stage_clicks", .44, .73, .028),
    ]),
    "silk_sweep": (.674, [
        ("stage_cloth", .92, 1.35, 0, 74, 3490, .109),
        ("stage_cut", .48, .68, .005), ("cloth-heavy", .66, .91, .062),
        ("stage_string", .43, .61, .087),
    ]),
}

# Small starts use distinct transients. Avoid concealing a second defender's
# warning in the tail. Regular enemies share short warning and strike budgets.
ENEMIES = {
    "enemy_windup": (.258, [
        (FABRIC, .73, 1.26), ("stage_breath", .64, 1.57, .005, 93, 3300, .06),
        (PUNCH, .41, 1.18, .016), ("stage_click", .37, .81, .087),
    ]),
    "charge_windup": (.334, [
        (THUD, .63, 1.27, 0, 58, 2610), ("gravel", .75, 1.22, .009, 220, 5200, .145),
        (("stage_snarl", "stage_growl", "stage_hound"), .75, .91, .018, 90, 2800),
        ("~stage_cloth", .47, 1.38, .021, 90, 2800, .167, .378),
    ]),
    "guard_windup": (.321, [
        (FABRIC, .72, .87), ("stage_cloth", .71, .91, .04, 100, 3080),
        ("woodheavy0", .48, .85, .119, 90, 1960), ("~stage_air", .48, 1.21, .033, 120, 2360),
    ]),
    "needle_windup": (.289, [
        (("stage_click", "woodlight1", "stage_clicks"), .61, 1.16),
        ("~stage_cloth", .67, 1.46, .034, 170, 2930, .0, .291),
        ("stage_dry", .37, 1.59, .079), ("stage_click", .46, 1.05, .06),
    ]),
    "spell_windup": (.387, [
        ("~stage_air", .63, 1.64, .026, 103, 3470, .36, .542),
        ("stage_wings", .43, .89, .044, 420, 3700), ("~spellMist", .66, 1.34, .037, 132, 4010, .0, .39),
        ("stage_breath", .52, 1.36, .181, 120, 2470),
    ]),
    "insect_windup": (.291, [
        ("stage_clicks", .71, 1.26), ("stage_wings", .59, .81, .035),
        ("bite-small2", .61, .82, .069),
    ]),
    "sniper_lock": (.709, [
        ("woodmedium1", .73, .91), ("~stage_air", .62, .94, .048, 190, 3250, 0, .488),
        ("stage_click", .49, .85, .179), ("bookClose", .53, 1.53, .436, 133, 3250),
    ]),
    "fire_windup": (.344, [
        ("stage_dry", .56, 1.21), ("stage_flame", .8, 1.52, .024),
        ("stage_breath", .64, 1.24, .015), ("stage_steam", .27, 1.63, .063, 390, 4060),
    ]),
    "growth_windup": (.543, [
        ("stage_splinters", .67, .72), ("leaves01", .57, 1.13, .018, 230, 5830, .078),
        ("~stage_air", .53, 1.21, .051, 120, 2680, .36, .511), ("stage_clicks", .53, .84, .123),
    ]),
    "wire_windup": (.517, [
        ("stage_wings", .52, 1.65), ("~stage_air", .74, 1.15, .043, 97, 3070, 0, .468),
        ("stage_clicks", .41, 1.18, .115), ("~stage_cloth", .5, 1.18, .021, 150, 2440),
    ]),
    "wraith_windup": (.564, [
        ("field_slide", .5, 1.08), ("~stage_breath", .66, 1.19, .035, 142, 2350, .046),
        ("~shade2", .53, .71, .062, 180, 1930, 0, .311),
    ]),
    "warp_windup": (.669, [
        ("stage_vortex", .79, 1.65, 0, 97, 3140, .141, 1.061),
        ("~stage_wings", .43, 1.18, .021), ("stage_ice", .35, 1.9, .007),
    ]),
    "bomb_lob": (.491, [
        (PUNCH, .69, .93), ("stage_cloth", .67, 1.37, .109, 97, 2640),
        ("stage_dry", .49, .97, .114), ("stage_lash", .57, .91, .153),
    ]),
    "enemy_fire": (.171, [
        (("field_report1", "field_report2", "field_report3"), .78, 1.29, 0, 146, 4800),
        ("stage_click", .31, 1.29), (RUSH, .47, 1.86), ("Bow", .3, 1.34, .009, 390, 4900),
    ]),
    "sniper_shot": (.571, [
        ("field_rifle", 1, .99), ("stage_lash", .48, 1.29),
        ("swish_2", .37, 1.3, .022, 371, 3770), ("woodlight0", .39, 1.13, .135),
    ]),
    "enemy_rush": (.256, [
        (("swish_2", "swish_3", "stage_air"), .81, 1.06, 0, 114, 3060),
        (FABRIC, .56, 1.53), ("stage_cloth", .63, 1.6, .001, 87, 2300, .184),
    ]),
    "enemy_bite": (.153, [
        (("bite-small", "bite-small2", "stage_clicks"), .73, 1.12),
        ("stage_crunch", .46, 1.27), ("stage_dry", .38, 1.83, .018),
    ]),
    "enemy_crush": (.38, [
        (THUD, .71, .94), (CHIP, .64, .96, .007), (FALL, .47, 1.31, .035),
        ("woodheavy0", .64, .93, .004, 71, 1990),
    ]),
    "shield_bash": (.39, [
        (PUNCH, .91, .74, 0, 40, 2110), ("woodheavy0", .86, .86, .008, 64, 2300),
        ("stage_crunch", .53, .78, .015, 174, 3150), ("cloth-heavy", .56, .93, .052),
    ]),
    "arc_bolt": (.284, [
        ("stage_arc", .72, 1.3, 0, 360, 6400), (RUSH, .67, 1.43),
        ("stage_arc", .43, .87, .032, 130, 6300), ("magicMissiles", .51, 1.58, .009, 133, 5060, .059),
    ]),
    "stone_grind": (.368, [
        ("field_slide", .82, 1.09, 0, 78, 2980), ("stage_drag", .58, .82, .031),
        ("field_rubble", .51, .91, .061, 112, 3740, 1.99),
    ]),
    "rock_land": (.609, [
        (FALL, .91, .85), (THUD, .71, .96, .008),
        (CHIP, .57, .84, .047), ("stage_drag", .38, 1.32, .116),
    ]),
    "rock_rumble": (.673, [
        ("stage_drag", .79, .66, 0, 48, 701), ("field_slide", .57, .77, .077),
        ("stage_growl", .32, .66, .113, 71, 560),
    ]),
    "rune_erupt": (.619, [
        (CRACK, .77, .84), (FALL, .58, .87, .013), ("stage_flame", .63, 1.63, .022),
        (CHIP, .34, .69, .057, 245, 3570), ("field_crack", .37, .67, .097),
    ]),
    "mine_arm": (.288, [
        ("woodlight1", .68, 1.72), ("stage_clicks", .57, 1.5, .029),
        ("stage_click", .72, .91, .119), ("woodlight0", .59, 1.63, .142, 330, 3500),
    ]),
    "mine_blast": (.694, [
        ("field_blast2", .89, 1.14, 0, 54, 4370), ("bookClose", .59, .87),
        ("stage_crack", .61, 1.29, .017), ("stage_splinters", .37, 1.35, .105),
    ]),
    "drone_blast": (1.097, [
        ("field_blast3", .96, .87), ("stage_crack", .84, 1.03, .006),
        ("field_thud2", .47, .77, .045), ("field_rubble", .38, .93, .154, 83, 3440, .512),
        ("stage_dry", .38, .67, .184),
    ]),
    "hound_call": (.355, [
        ("stage_snarl", .84, .87), ("dropLeather", .46, 1.27, .036),
        ("stage_hound", .54, .96, .112, 130, 2700),
    ]),
    "shell_rattle": (.38, [
        ("stage_clicks", .78, 1.18), ("stage_dry", .44, 1.14, .037),
        ("stage_insect", .45, 1.46, .022, 120, 3120, .324),
    ]),
    "drone_lock": (.362, [
        ("stage_wings", .63, 1.59), ("~stage_air", .56, 1.37, .054, 110, 2110),
        ("stage_arc", .26, 1.61, .083, 397, 2640), ("stage_click", .68, 1.04, .173),
    ]),
    "ice_charge": (.391, [
        ("~stage_ice", .64, 1.45, 0, 410, 7210, .661, .51),
        ("field_pebble2", .38, .76, .041), ("~stage_cloth", .48, 1.51, .027, 107, 3040, .07, .47),
    ]),
    "ice_crush": (.486, [
        ("stage_ice", .76, 1.37, 0, 185, 7150, .739), ("stage_crunch", .74, .78),
        ("field_crack", .66, .96, .012), ("stage_dry", .38, 1.62, .067),
    ]),
    "mender_heal": (.508, [
        ("stage_chime", .49, .78), ("stage_chime", .4, 1.17, .124),
        ("spellMist", .56, 1.29, .014), ("stage_wind", .48, 1.69, .026),
    ]),
    "elite_arrive": (1.024, [
        ("stage_crack", .61, .8, 0, 72, 1310), ("stage_drum", .61, .93),
        ("field_slide", .44, .76, .091), ("stage_breath", .47, .72, .179),
    ]),
    "elite_raise": (.886, [
        ("woodheavy0", .67, .68, 0, 60, 2110), ("field_slide", .48, .64, .091, 82, 2050, .153, .335),
        ("stage_growl", .64, .83, .102, 69, 878), ("stage_air", .72, 1.13, .062),
    ]),
    # A planted foot and a breath drawn in while the shoulder lowers.
    "elite_shoulder": (.899, [
        ("field_thud2", .83, .67, 0, 66, 1870), ("woodheavy1", .69, .79, .017),
        ("field_fall1", .37, .88, .041, 118, 2410), ("stage_breath", .53, .78, .074, 86, 2200),
        ("~stage_growl", .57, .81, .131, 79, 1140, 0, .51),
        ("~stage_cloth", .77, 1.12, .264, 87, 2340, .106, .53),
    ]),
    "elite_slam": (.944, [
        ("punchheavy0", .99, .66, 0, 48, 2130), ("field_thud1", .79, .73),
        ("field_crack", .66, .78, .013), ("stage_crack", .54, 1.21, .033),
        ("field_fall1", .6, .88, .052), ("gravel", .32, .85, .158),
    ]),
    "elite_rift": (.863, [
        ("~stage_wings", .5, 1.13), ("stage_vortex", .74, 1.53, .021, 116, 2670, .035, .981),
        ("~swish_3", .73, 1.17, .378), ("stage_breath", .31, 1, .435),
    ]),
    "elite_slash": (.437, [
        ("dropLeather", .88, 1.23), ("stage_lash", .65, .71, .012),
        ("swish_2", .56, .86, .072, 220, 3610), ("stage_cloth", .54, 1.26, .017, 87, 1980, .161),
    ]),
    "elite_charge": (1.309, [
        ("stage_string", .48, .61), ("~stage_air", .37, 1.23, .153),
        ("stage_vortex", .71, 1.14, .213, 78, 1910),
        ("~stage_arc", .52, .9, .327, 320, 4580), ("stage_click", .47, .73, .854),
    ]),
    # The Duelist steps at 15-tick intervals, then raises its shield.
    "elite_brace": (1.195, [
        ("field_thud1", .64, 1.12, .08, 60, 2210), ("dropLeather", .52, .94, .102),
        ("field_thud2", .75, .96, .33, 60, 2210), ("cloth-heavy", .61, 1.12, .349),
        ("~stage_cloth", .67, .86, .49, 80, 3100, .10, .45),
        ("woodheavy1", .5, .76, .631, 70, 1760), ("stage_breath", .49, .85, .688),
    ]),
    # Short enough for both the first charge and the bank.
    "elite_stamp": (.704, [
        ("field_slide", .71, 1.37, 0, 118, 3150), ("stage_snarl", .54, .74, .033, 96, 1880),
        ("field_thud2", .88, .81, .173, 66, 2330), ("gravel", .72, 1.15, .188, 143, 3260, .105),
        ("stage_hound", .89, .78, .199, 98, 1670),
    ]),
    "elite_banner": (.844, [
        ("dropLeather", .69, .93), ("~cloth-heavy", .61, .91, .073, 108, 2140, 0, .37),
        ("woodmedium0", .51, .92, .158, 85, 2300), ("stage_cloth", .77, 1.44, .232, 98, 3150),
        ("stage_flutter", .53, .82, .33, 186, 2580), ("cloth1", .69, .89, .396),
    ]),
    "elite_sweep": (.421, [
        ("stage_cloth", .85, 1.71, 0, 100, 2930, .109),
        ("stage_lash", .6, .84, .017, 125, 2320), ("dropLeather", .65, .97, .045),
        ("swish_3", .44, 1.12, .056, 120, 3100),
    ]),
    "elite_draw": (.913, [
        ("woodmedium1", .66, .88), ("~stage_dry", .55, 1.39, .048, 135, 2030, .007, .66),
        ("~stage_lash", .68, .93, .171, 141, 2380, .014, .47),
        ("dropLeather", .54, .74, .258), ("stage_click", .63, .85, .51),
    ]),
    "elite_hook": (.498, [
        ("woodheavy0", .88, 1.08, 0, 82, 2280), ("Bow", .74, .79, .012, 137, 3440),
        ("stage_lash", .83, 1.32, .025, 146, 3400), ("swish_2", .6, 1.56, .038),
        ("stage_clicks", .44, .75, .072, 102, 2420), ("stage_flutter", .49, 1.87, .084),
        ("stage_dry", .38, 1.62, .096, 170, 2610), ("stage_wings", .42, 1.26, .12, 170, 2050),
        ("swish_3", .44, 1.48, .132, 145, 2580), ("dropLeather", .32, 1.64, .236, 130, 1860),
    ]),
    "elite_beam": (.718, [
        ("stage_arc", .64, .78, 0, 320, 5500), ("stage_lash", .77, .83),
        ("stage_string", .51, .8, .01), ("stage_vortex", .52, 1.38, .009, 94, 2520, .576),
    ]),
}

# Separate the final breath or crumbling shell from the body's contact.
# Four or more materials can fall on one beat, so these voices are dry,
# shorter and lower in pitch than the associated warning. Every enemy gets
# its own three takes, including variants that share an animation rig.
# Body, last gesture, answering material, speed.
DEFEATS = {
    "charger": (PUNCH, "stage_breath", "stage_snarl", .86),
    "warden": (THUD, "woodheavy0", "stage_drag", .82),
    "needle": (CRACK, "stage_clicks", "Bow", 1.24),
    "swarmer": (PUNCH, "bite-small", "stage_wings", 1.58),
    "hatchling": (PUNCH, "stage_insect", "stage_click", 1.41),
    "splitling": (PUNCH, "slime3", "stage_wings", 1.43),
    "splitter": (THUD, "slime2", "stage_splash", .91),
    "shield_bearer": (PUNCH, "bookClose", "stage_breath", .83),
    "mine_layer": (CRACK, "woodlight1", "stage_dry", 1.18),
    "mender": (FABRIC, "spellMist", "~stage_breath", .88),
    "sniper": (CRACK, "cloth-heavy", "stage_breath", .97),
    "bomb_drone": (PUNCH, "stage_wings", "stage_crunch", 1.18),
    "lens_drone": (CHIP, "stage_pulse", "stage_wings", 1.25),
    "arc_caster": (FABRIC, "shade5", "stage_vortex", .97),
    "rock_lurker": (THUD, "stage_growl", "field_fall3", .68),
    "stone_thrower": (CHIP, "field_thud2", "stage_drag", .76),
    "wire_weaver": (FABRIC, "Bow", "stage_wings", 1.34),
    "wire_post": (CRACK, "plankmedium1", "stage_dry", 1.41),
    "scrap_hound": (PUNCH, "stage_hound", "gravel", 1.13),
    "star_warper": (FABRIC, "stage_vortex", "~stage_lash", .73),
    "gravity_node": (THUD, "~stage_pressure", "spellMist", .88),
    "kiln_beetle": (CRACK, "stage_insect", "stage_steam", .96),
    "cinder_priest": (PUNCH, "stage_flame", "stage_breath", .79),
    "frost_spitter": (CHIP, "stage_splash", "stage_ice", 1.24),
    "glacier_turtle": (THUD, "stage_ice", "giant3", .69),
    "dust_mite": (CRACK, "stage_dry", "stage_clicks", 1.77),
    "cave_bat": (FABRIC, "stage_flutter", "bite-small2", 1.71),
    "ember_flea": (FABRIC, "stage_dry", "stage_steam", 1.82),
    "ice_crab": (CRACK, "stage_clicks", "stage_ice", 1.55),
    "star_mote": (FABRIC, "~stage_flutter", "spellMist", 1.68),
    "rubble_warden": (THUD, "stage_drag", "field_fall1", .79),
    "breaker": (THUD, "stage_crack", "stage_growl", .67),
    "rift_hunter": (FABRIC, "stage_lash", "stage_wind", .86),
    "conduit": (PUNCH, "stage_vortex", "~stage_wings", .78),
    "rootbinder": (CRACK, "leaves01", "stage_breath", .87),
    "thornback": (CRACK, "stage_splinters", "stage_clicks", 1.05),
    "briar_charger": (PUNCH, "stage_snarl", "stage_splinters", .81),
    "acorn_beetle": (CRACK, "woodlight0", "stage_wings", 1.57),
    "bell_keeper": (THUD, "stage_drum", "stage_breath", .82),
    "chain_wraith": (FABRIC, "shade2", "stage_cloth", .88),
    "echo_warden": (PUNCH, "woodheavy1", "stage_pulse", .77),
    "brass_tick": (CRACK, "stage_clicks", "dropLeather", 1.69),
    "carpet_rider": (FABRIC, "stage_cloth", "stage_breath", .97),
    "glassblower": (CHIP, "stage_crunch", "stage_ice", 1.06),
    "sling_needle": (FABRIC, "stage_string", "stage_click", 1.31),
    "clay_scarab": (CHIP, "stage_splinters", "stage_clicks", 1.66),
    "dim_needle": (CRACK, "stage_string", "stage_wind", 1.1),
    "ember_charger": (PUNCH, "stage_snarl", "stage_flame", .92),
    "frost_charger": (THUD, "stage_hound", "stage_ice", .89),
    "split_sniper": (CRACK, "stage_click", "Bow", .92),
    "void_stalker": (CHIP, "stage_snarl", "~stage_wind", .94),
    "void_sentry": (CHIP, "stage_lash", "~stage_vortex", 1.18),
    "void_knight": (THUD, "stage_drag", "~stage_breath", .71),
    "void_ray": (THUD, "stage_wings", "swish_3", .88),
    "void_bloom": (PUNCH, "stage_wings", "~stage_hound", 1.09),
    "void_weaver": (FABRIC, "stage_lash", "stage_insect", 1.31),
    "void_mote": (FABRIC, "~stage_air", "stage_clicks", 1.76),
    "fault_regent": (THUD, "field_rubble", "~stage_vortex", .62),
    "iron_duelist": (PUNCH, "woodheavy0", "dropLeather", .76),
    "rampart": (THUD, "stage_growl", "field_slide", .68),
    "standard_bearer": (CRACK, "stage_cloth", "field_thud2", .84),
    "harpooner": (FABRIC, "Bow", "woodmedium0", .86),
}

# Centre frequency moves up under a warning and down after release. These
# are accents under the recorded motion, gated to the same fixed window.
MOTION = {
    "boss_telegraph_crown": (.41, .059, .859, 152, 916, .64),
    "fallen_scatter": (.48, .001, .643, 2180, 214, .18),
    "fallen_turn": (.51, .039, .715, 127, 1230, .79),
    "fallen_recall": (.54, .004, .912, 1400, 114, .14),
    "boss_telegraph_hive_lens": (.35, .074, .516, 323, 1460, .74),
    "boss_telegraph_siege_engine": (.38, .041, .72, 179, 1200, .77),
    "boss_telegraph_prism": (.26, .04, .56, 371, 2800, .72),
    "boss_telegraph_nemesis": (.41, .049, .58, 212, 997, .67),
    "boss_laser": (.51, .01, .574, 3130, 166, .13),
    "prism_lance": (.36, .005, .291, 3720, 327, .14),
    "elite_charge": (.53, .028, 1.18, 123, 2410, .78),
    "elite_shoulder": (.41, .011, .797, 147, 750, .73),
    "elite_banner": (.32, .014, .716, 182, 1360, .65),
    "elite_draw": (.41, .042, .819, 133, 1860, .79),
    "elite_hook": (.54, .004, .429, 2060, 194, .28),
    "elite_beam": (.49, .006, .573, 2340, 191, .19),
    "elite_rift": (.39, .03, .57, 245, 1630, .77),
    "sniper_lock": (.4, .041, .56, 328, 2470, .76),
    "needle_windup": (.34, .019, .236, 716, 2340, .69),
    "spell_windup": (.33, .01, .34, 252, 1800, .73),
    "charge_windup": (.37, .007, .283, 191, 930, .6),
    "ice_charge": (.34, .009, .342, 221, 1750, .72),
    "drone_lock": (.27, .019, .282, 421, 1770, .6),
    "arc_bolt": (.33, .004, .226, 2900, 246, .12),
}

TRACKS = {**BOSSES, **ENEMIES, **{"boss_telegraph_" + k: v for k, v in WARNINGS.items()}}
CUES = [*TRACKS, *("enemy_death_" + k for k in DEFEATS)]
MULTI = {cue for cue in CUES if cue.startswith("enemy_death_")}
MULTI.update("""
    gate_slam stone_spikes colossus_fist colossus_slam siege_cannon siege_explosion
    boss_slam twin_cut fallen_cut enemy_fire enemy_windup charge_windup guard_windup
    needle_windup spell_windup bomb_lob arc_bolt rune_erupt rock_land enemy_rush enemy_bite enemy_crush
""".split())


def release(samples, tail):
    # Give long source recordings a decay inside the voice's fixed budget.
    # Taper before room reflections so that the reverb follows the material.
    n = round(len(samples) * tail)
    samples[-n:] *= np.cos(np.linspace(0, np.pi / 2, n)) ** 2


def defeat(mix, rng, body, gesture, answer, speed, take):
    seconds = min(.55, max(.171, .331 / speed))
    m = mix(rng, seconds, take)
    speed *= (1., .91, 1.11)[take]
    m.play(body, .68, speed, 0, 103, 3980, length=.172)
    # Keep the answer low enough to leave the next warning clear.
    m.play(gesture, (.87, .62, .74)[take], speed, (.003, .026, .012)[take], 131, 4380)
    offset = .72 if answer == "stage_ice" else .195 if answer == "stage_splash" else 0
    m.play(answer, (.48, .71, .58)[take], .91 * speed, (.048, .004, .029)[take], 159, 4910, offset)
    if body in (THUD, CHIP):
        m.play(FALL, .32, speed * 1.27, .055, 181, 3470)
    elif body == PUNCH:
        m.play(FABRIC, .44, speed * 1.07, .023, 107, 3280)
    release(m.x, .55)
    return m.finish(.072, saturate=False)


def render(mix, cue, rng, take):
    if cue.startswith("enemy_death_"):
        return defeat(mix, rng, *DEFEATS[cue[12:]], take)
    duration, layers = TRACKS[cue]
    m = mix(rng, duration, take)
    for layer in layers:
        m.play(*layer)
    if cue in MOTION:
        m.rush(*MOTION[cue])
    if cue in WEIGHT:
        gain, speed, after = WEIGHT[cue]
        m.play("stage_pressure", gain, speed, .001, 27, 194)
        m.play("stage_pressure", .38 * gain, speed * 2.38, .003, 68, 294)
        if after:
            m.play("stage_aftershock", after, speed, .015, 32, 443)
    if cue == "boss_telegraph_hive_lens":
        m.bloom("stage_wings", .42, .48, .045, .54)
    elif cue in ("boss_laser", "elite_beam"):
        m.bloom("stage_string", .39, .78, .008, duration * .9)
    elif cue in ("tide_break", "boss_tide_pull", "brood_impact"):
        m.debris(["bubble2", "mud02", "slime2"], .17, 7, duration * .64)
    elif cue in ("boss_death", "colossus_slam", "gate_slam", "elite_slam"):
        m.debris(CHIP, .26, 8, duration * .74, .093)
    # Long field recordings already have natural reflections. Dry attacks
    # retain crest factor and leave space for other voices in a dense room.
    wet = .075 if cue in ENEMIES else .132
    if cue == "boss_telegraph" or cue in WEIGHT:
        wet = .044
    lifting = (
        cue.startswith("boss_telegraph") or cue.endswith("_windup")
        or cue in {"fallen_turn", "elite_brace", "elite_stamp", "elite_banner", "elite_draw", "elite_shoulder",
                   "elite_rift", "elite_raise", "elite_charge", "sniper_lock",
                   "boss_shade_snuff", "drone_lock", "ice_charge", "bomb_lob"}
    )
    # Leave room for the returning shards to meet near the end of the flight.
    tail = .29 if lifting or cue == "fallen_recall" else (.63 if duration > .62 else .5)
    release(m.x, tail)
    return m.finish(wet, saturate=False)
