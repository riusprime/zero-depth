"""Compile the stages captured by the macOS Metal driver into a private directory."""

import os
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess
import sys


def compile_stage(source):
    # The driver names stages by source digest and compile options. Metal's
    # position invariance flag is per stage, not per material.
    digest, major, minor, invariant, logging = source.stem.split(".")
    if (len(digest) != 64 or not major.isdigit() or not minor.isdigit()
            or invariant not in ("i", "n") or logging not in ("log", "std")):
        raise ValueError(f"Unexpected Metal stage name {source.name}")
    output = source.with_suffix(".metallib")
    args = ["xcrun", "--sdk", "macosx", "metal", f"-std=metal{major}.{minor}",
            "-O3", "-fmetal-math-mode=fast", "-Wno-unused-variable",
            "-Wno-uninitialized", "-Wno-unused-function"]
    if invariant == "i":
        args.append("-fpreserve-invariance")
    if logging == "log":
        args.append("-fmetal-enable-logging")
    subprocess.run([*args, source, "-o", output], check=True, timeout=120)
    if output.stat().st_size == 0:
        raise ValueError(f"Empty Metal library {output}")


def main():
    stages = sorted(
        p for p in Path(sys.argv[1]).glob("*.metal")
        if not p.with_suffix(".metallib").exists()
    )
    if not stages:
        sys.exit("No new Metal stages captured. Check the Mac editor patch and recording log.")
    print(f"Compiling {len(stages)} Metal libraries", flush=True)
    with ThreadPoolExecutor(max_workers=min(12, os.cpu_count() or 1)) as workers:
        for i, _ in enumerate(workers.map(compile_stage, stages), start=1):
            if i % 100 == 0 or i == len(stages):
                print(f"Compiled {i}/{len(stages)}", flush=True)


if __name__ == "__main__":
    main()
