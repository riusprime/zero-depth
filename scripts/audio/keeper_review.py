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


ROOT = Path(__file__).resolve().parents[2]
BANK = ROOT / "assets/audio"
RATE = 44100
# Contact and release families, including shared cues audited before separating
# boss and altar playback. Exclude death sounds and the biome's ambience bed.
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


def compare(baseline, output):
    output.mkdir(parents=True, exist_ok=True)
    sounds = json.loads((BANK / "manifest.json").read_text(encoding="utf-8"))["sounds"]
    with (output / "combat.csv").open("w", newline="", encoding="utf-8") as file:
        table = csv.writer(file)
        table.writerow(["cue", "take", "changed", "low_before", "high_before", "low_after", "high_after"])
        for row in sounds:
            key = row["id"]
            cue = row.get("cue_id", key)
            if cue not in CUES:
                continue
            before, after = load(baseline, key), load(BANK, key)
            assert len(before) == len(after), key
            assert after[0] == after[-1] == 0 and 0 < np.max(abs(after)) < .945, key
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
    for name, sequence in (("guard", guard), ("void", void)):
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
