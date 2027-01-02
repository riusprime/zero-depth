"""Open a reproducible Forgotten Self encounter using the Godot 4.8 editor.

The private scene uses in-memory saves and a staged approach. Each result
comes from the production seed stream. Run from a native-enabled checkout.
"""

import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
# Hero, run seed, Void destination and optional fixture upgrades.
CASES = {
    "fallen": ("gun", 26, 4, "--gun_laser", "--strong"),
    "collector": ("blade", 10, 3),
    "forsaken": ("summoner", 1, 3),
    "devourer": ("gun", 2, 3, "--split"),
    "cartographer": ("engineer", 208, 3),
    "no-secret": ("gun", 15, 2),
}


def editor():
    for key in ("GODOT", "GODOT_CONSOLE"):
        if os.environ.get(key):
            return os.environ[key]
    if sys.platform == "darwin":
        for base in (ROOT / "build/macos", Path("/Applications")):
            mac = base / "Godot.app/Contents/MacOS/Godot"
            if mac.is_file():
                return str(mac)
    return shutil.which("godot") or shutil.which("godot4")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("case", choices=CASES)
    parser.add_argument("--godot", default=editor(), help="path to the editor executable")
    parser.add_argument("--es", action="store_true", help="Spanish interface")
    parser.add_argument("--small", action="store_true", help="1280 by 720 window")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--calm", action="store_true", help="reduced motion")
    mode.add_argument("--low", action="store_true", help="low effects density")
    run = parser.add_mutually_exclusive_group()
    run.add_argument("--from-start", action="store_true", help="play from the first floor")
    run.add_argument("--capture", action="store_true", help="script the duel and save PNGs")
    run.add_argument("--journey", action="store_true", help="also check pillars, portals and restart")
    args = parser.parse_args()
    if not args.godot:
        parser.error("Set GODOT to the 4.8 stable console editor or pass --godot.")
    if not (ROOT / "native/zd_native.gdextension").exists():
        parser.error("Build the native libraries first. See native/README.md.")
    if not (ROOT / ".godot/global_script_class_cache.cfg").exists():
        parser.error("Import the project in Godot 4.8 before starting the review.")
    review = ROOT / "build" / "forgotten"
    output = review / "local" / args.case
    output.mkdir(parents=True, exist_ok=True)
    # A fresh checkout has no build tree. Never import captures or QA profiles.
    ignore = review / ".gdignore"
    if not ignore.exists():
        ignore.touch()
    env = os.environ.copy()
    # Never point the practice session at a personal campaign.
    home = output / "profile"
    home.mkdir(exist_ok=True)
    for key in ("HOME", "CFFIXED_USER_HOME", "XDG_DATA_HOME", "APPDATA", "LOCALAPPDATA"):
        env[key] = str(home)
    hero, seed, floor, *options = CASES[args.case]
    variant = "calm" if args.calm else "low" if args.low else "normal"
    script = "forgotten_journey" if args.journey else "forgotten_self"
    command = [args.godot, "--path", str(ROOT), "--log-file", str(output / "review.log")]
    if args.capture or args.journey:
        command += ["--fixed-fps", "60"]
        options.append("--extras")
        print("Saving captures in", output, flush=True)
    elif args.from_start:
        options = ["--from-start"]
    else:
        options.append("--play")
    if args.es:
        options.append("--es")
    if args.small:
        options.append("--small")
    command += ["-s", f"scripts/shots/{script}.gd", "--", "void", str(output),
                variant, hero, str(seed), str(floor), *options]
    try:
        return subprocess.run(command, cwd=ROOT, env=env, check=False).returncode
    except OSError as error:
        parser.error(str(error))


if __name__ == "__main__":
    sys.exit(main())
