"""Compare the Keeper combat sounds against an earlier asset bank.

Use --baseline path/to/previous/assets/audio --out path/to/private/review.
This reads WAVs and cue gains without opening a game or modifying the bank.
"""

import argparse
import csv
import json
from pathlib import Path
import re
import wave

import numpy as np

import encounter_layers


ROOT = Path(__file__).resolve().parents[2]
BANK = ROOT / "assets/audio"
RATE = 44100
CROWN = {"boss_telegraph_crown", "fallen_turn", "fallen_scatter", "fallen_recall"}
NEW = CROWN | set("""
elite_shoulder elite_brace elite_stamp elite_banner elite_sweep elite_draw elite_hook
enemy_death_iron_duelist enemy_death_rampart enemy_death_standard_bearer enemy_death_harpooner
""".split())
# Contact and release families, including shared cues audited before separating
# boss and altar playback. Exclude the biome's ambience bed.
CUES = set("""
armor_hit ice_hit rock_hit charge_windup spell_windup needle_windup hound_call
stone_grind warp_windup insect_windup drone_lock growth_windup guard_windup
wraith_windup ice_charge fire_windup sniper_lock bomb_lob shell_rattle wire_windup
void_ray_skim void_bloom_chord void_weaver_volley enemy_rush enemy_crush arc_bolt
ice_crush enemy_bite rune_erupt thorns boss_judge_echo boss_twin_chain shield_bash
silk_sweep enemy_fire blade_hit laser_hit void_hit lance_hit rune_hit glaive_hit
seekers_hit wave_hit wisp_hit bolt_hit enemy_hit hit_taken guard_block hospital_block
stress_break void_hum enemy_windup sniper_shot drone_blast pylon_lock rock_land
rock_rumble mine_arm mine_blast
""".split())


def load(bank, key):
    # Also accept a flat directory of the original selected takes.
    path = bank / (key + ".wav")
    if not path.exists():
        path = bank / ("takes" if re.search(r"_\d+$", key) else "sfx") / path.name
    with wave.open(str(path), "rb") as source:
        assert source.getparams()[:3] == (1, 2, RATE), path
        return np.frombuffer(source.readframes(source.getnframes()), dtype="<i2") / 32768.


def bands(x):
    """Band RMS in dBFS. Include silence, use the whole take, no peak normalization."""
    power = 2 * abs(np.fft.rfft(x) / len(x)) ** 2
    hz = np.fft.rfftfreq(len(x), 1 / RATE)
    return [round(10 * np.log10(max(1.e-14, power[(hz >= a) & (hz < b)].sum())), 2)
            for a, b in ((45, 350), (1800, 6000))]


def volume(bank, cue):
    path = bank.parent.parent / "data/audio/cues" / (cue + ".tres")
    if not path.exists():
        # A flat reference contains no cue data. Only the guard level changed.
        if cue == "guard_block":
            return -13.
        path = ROOT / "data/audio/cues" / (cue + ".tres")
    match = re.search(r"^volume_db = ([-.0-9]+)", path.read_text(), re.M)
    return float(match[1]) if match else 0.


def mix(bank, sequence):
    audio = np.zeros(5 * RATE)
    for at, key, speed, *gain in sequence:
        cue = re.sub(r"_\d+$", "", key)
        x = load(bank, key)
        x = np.interp(np.arange(0., len(x), speed), np.arange(len(x)), x)
        start = round(at * RATE)
        db = volume(bank, cue) + (gain[0] if gain else 0.)
        audio[start:start + len(x)] += x * 10 ** (db / 20)
    return audio


def check_sources():
    # Attack and death on the same tick can expose a ring in either print.
    ringing = set("""
        stage_belfry stage_blade stage_chime stage_clock stage_cut stage_hook
        stage_iron stage_latch stage_links stage_mechanism stage_plate stage_strike
        stage_winch stage_wind_key metal-ringing metalLatch clothBelt
    """.split())

    def check(cue, layer):
        for name in layer if isinstance(layer, tuple) else (layer,):
            assert name.lstrip("~") not in ringing, (cue, name)

    for name, (_, layers) in encounter_layers.ENEMIES.items():
        if name != "mender_heal":
            for layer in layers:
                check(name, layer[0])
    for name, recipe in encounter_layers.DEFEATS.items():
        for layer in recipe[:3]:
            check(name, layer)


def check_enemy_takes(bank):
    for name in encounter_layers.DEFEATS:
        key = "enemy_death_" + name
        takes = [load(bank, key + suffix) for suffix in ("", "_2", "_3")]
        assert len({len(x) for x in takes}) == 1, name
        assert len({x.tobytes() for x in takes}) == 3, name
        for x in takes:
            # The 40 ms overlap ceiling is measured before the cue's playback gain.
            power = np.cumsum(np.r_[0., x * x])
            width = round(.04 * RATE)
            hot = 10 * np.log10((power[width:] - power[:-width]).max() / width)
            assert hot <= -13.99, (name, hot)


def compare(baseline, output):
    # A compact 128-take reference from the first review remains usable.
    # A checkout also covers every defeat and the elite windups and releases.
    manifest = baseline / "manifest.json"
    previous = None
    if manifest.is_file():
        previous = {row["id"] for row in json.loads(manifest.read_text(encoding="utf-8"))["sounds"]}
    check_sources()
    check_enemy_takes(BANK)
    output.mkdir(parents=True, exist_ok=True)
    sounds = json.loads((BANK / "manifest.json").read_text(encoding="utf-8"))["sounds"]
    with (output / "combat.csv").open("w", newline="", encoding="utf-8") as file:
        table = csv.writer(file)
        table.writerow(["cue", "take", "changed", "low_before", "high_before", "low_after", "high_after"])
        for row in sounds:
            key = row["id"]
            cue = row.get("cue_id", key)
            extended = previous is not None and (cue in CROWN or cue.startswith(("enemy_death_", "elite_")))
            if cue not in CUES and not extended:
                continue
            after = load(BANK, key)
            assert after[0] == after[-1] == 0 and 0 < np.max(abs(after)) < .945, key
            if previous is not None and key not in previous:
                assert cue in NEW, f"Unexpected missing baseline recording: {key}"
                table.writerow([cue, key, 1, "", "", *bands(after)])
                continue
            before = load(baseline, key)
            assert len(before) == len(after), key
            table.writerow([cue, key, int(not np.array_equal(before, after)), *bands(before), *bands(after)])

    # Fixed pitch changes exercise overlap without hiding transients under a limiter.
    guard = [(0., "guard_windup", 1.), (.34, "shield_bash", 1.), (.76, "guard_block", 1.),
             (1.13, "armor_hit", 1.), (1.44, "armor_hit_2", 1.13, 3.5), (1.78, "guard_block", .97),
             (2.12, "armor_hit_3", 1.), (2.35, "stress_break", 1.), (2.88, "guard_windup_2", .97),
             (3.17, "enemy_crush", 1.04), (3.23, "hit_taken", 1.), (3.86, "guard_block", 1.),
             (4.17, "enemy_hit", 1.)]
    void = []
    for i, suffix in enumerate(("", "_2", "_3", "", "_2")):
        at = .8 * i
        void.extend([(at, "void_hum" + suffix, (1., .965, 1.035)[i % 3]),
                     (at + .28, "void_hit" + suffix, 1.), (at + .42, "void_hit", 1.03)])
    comparisons = [("guard", guard), ("void", void)]
    if previous is not None:
        comparison = ("warden", "shield_bearer_2", "breaker_3", "conduit", "bell_keeper_2",
                      "echo_warden_3", "void_sentry", "void_bloom_2", "fault_regent_3")
        comparisons.append(("defeats", [(.54 * i, "enemy_death_" + name, 1.)
                                        for i, name in enumerate(comparison)]))
    for name, sequence in comparisons:
        pair = [mix(bank, sequence) for bank in (baseline, BANK)]
        scale = .85 / np.max(np.abs(pair))
        with wave.open(str(output / (name + "-comparison.wav")), "wb") as target:
            target.setparams((1, 2, RATE, 0, "NONE", ""))
            target.writeframes(np.rint(np.concatenate(pair) * scale * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    compare(args.baseline.resolve(), args.out.resolve())
