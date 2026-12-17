"""Build a standalone HTML profile from a combat_trace.gd capture. Standard library only."""
import argparse
import csv
import json
from collections import defaultdict
from math import ceil
from pathlib import Path
from statistics import fmean


def summary(values):
    ordered = sorted(values)
    n = len(ordered)
    return [round(x / 1000, 3) for x in
            (fmean(ordered), ordered[ceil(.95*n)-1], ordered[ceil(.99*n)-1], ordered[-1])]


def cpu_parts(r):
    # These are elapsed intervals on the main thread. The engine can wait inside them.
    return {
        "Scene sync and frame listeners": r["frame_synced"],
        "Attack canvas including VFX": r["process.forms"],
        "Other node processing": r["span.nodes_process"] - r["frame_synced"] - r["process.forms"],
        "Draw and present": r["span.draw"],
        "Simulation": r["sim_step"],
        "Other physics and tick listeners": sum(r["span."+k] for k in
            ("physics_pre", "nodes_physics", "physics_post")) - r["sim_step"],
        "After process": r["span.after_process"],
        "Between frames": r["span.after_draw"],
        "Probe interval": r["span.probe_script"],
    }


def ranking(rows, keys, slow):
    def stats(key):
        vals = [r.get(key, 0) for r in rows]
        return [key, *summary(vals), round(fmean(vals[i] for i in slow) / 1000, 3) if slow else None]
    return sorted(map(stats, sorted(keys)), key=lambda a: -a[1])


def load_frames(folder):
    run = json.loads((folder / "run.json").read_text(encoding="utf-8"))
    with (folder / "frames.csv").open(newline="", encoding="utf-8") as file:
        rows = [defaultdict(float, {k:float(v) for k,v in row.items()}) for row in csv.DictReader(file)]
    if not rows or len(rows) != run["frames"]:
        raise ValueError(f"{folder} has an incomplete capture")
    for n,r in enumerate(rows, 1):
        spans = sum(v for k,v in r.items() if k.startswith("span."))
        if r["frame"] != n or abs(spans-r["wall_us"]) > 2:
            raise ValueError(f"Bad frame or interval sum in {folder} row {n}")
    return run, rows


def render(folder, rows, slow):
    # Discard late results from warm-up. Never count the unobserved tail as idle.
    index = {r["drawn"]:i for i,r in enumerate(rows)}
    samples = {}
    with (folder / "passes.csv").open(newline="", encoding="utf-8") as file:
        for record in csv.DictReader(file):
            i = index.get(int(record["renderer_frame"]))
            if i is None:
                continue
            times = samples.setdefault(i, defaultdict(int))
            for domain in ("gpu", "cpu"):
                times[domain+"."+record["pass"]] += int(record[domain+"_us"])
    out = {}
    if not samples:
        return out
    keys = {k for r in samples.values() for k in r}
    hit = [j for j,i in enumerate(samples) if i in slow]
    for domain in ("gpu", "cpu"):
        ranked = ranking(list(samples.values()), (k for k in keys if k.startswith(domain+".")), hit)
        for r in ranked:
            r[0] = r[0][4:]
        out[domain] = ranked
    out["frames"] = len(samples)
    out["slow"] = len(hit)
    return out


def pace(rows):
    us = [r["wall_us"] for r in rows]
    low = sorted(us, reverse=True)[:ceil(.01*len(us))]
    return dict(fps=round(1e6/fmean(us),1), low=round(1e6/fmean(low),1),
                misses=sum(t > 10000 for t in us), n=len(us), ms=summary(us),
                timeline=[round(t/1000,3) for t in us])


def comparable(run, other, *, realtime=False, half=False):
    if other["instrumented"]:
        return False
    same = ["build", "biome", "gpu", "engine", "cpu", "debug", "enemy_target", "seconds", "warm"]
    if realtime:
        if other["hash"]:
            return False
    else:
        if not run["hash"]:
            return False
        same.extend(("hash", "ticks_end", "frames"))
    if any(run[k] != other[k] for k in same):
        return False

    def settings(meta):
        pairs = dict(item.split("=", 1) for item in meta["settings"].split(";") if "=" in item)
        pairs.pop("gpu_passes", None)
        return pairs

    expected, actual = settings(run), settings(other)
    if half:
        if float(actual["scale3d"]) != .5 or actual["render3d"] == expected["render3d"]:
            return False
        for key in ("scale3d", "render3d"):
            del expected[key], actual[key]
    return expected == actual


def case(folder, control, realtime=None, half=None):
    run, rows = load_frames(folder)
    if not run["instrumented"]:
        raise ValueError("First input must be a full trace")
    slow = sorted(range(len(rows)), key=lambda i:-rows[i]["wall_us"])[:ceil(.05*len(rows))]
    parts = [cpu_parts(r) for r in rows]
    for r,p in zip(rows,parts):
        if abs(sum(p.values())-r["wall_us"]) > 2:
            raise ValueError("Overlapping frame intervals")
    keys = {k for r in rows for k in r if k.startswith(
        ("phase.", "view.", "vfx.", "actors.", "forms.", "process.", "hud.", "batch.", "shards.",
         "tick.", "frame.", "sync.")) and not k.startswith("frame.scene_process")}
    keys.update(("sim_step","ticked_all","frame_synced","sync_all","step_once","capture_us"))
    keys -= {"frame.draw_pre_to_post", "frame.rest_after_draw"}
    out = dict(meta=run, measured=pace(rows), parts=ranking(parts,parts[0],slow),
               detail=ranking(rows,keys,slow), passes=render(folder,rows,slow),
               slow=[{k:int(rows[i][k]) for k in ("frame","tick","wall_us","draw_calls","primitives",
                    "count.actors","count.projectiles","pack.total","status_views","damage_numbers",
                    "span.nodes_process","span.draw","span.probe_script","sim_step",
                    "calls.actors.spawn","actors.spawn")} for i in slow])
    for mode, source in (("control", control), ("live", realtime), ("half", half)):
        if not source:
            continue
        meta, clean = load_frames(source / folder.name)
        if not comparable(run, meta, realtime=mode == "live", half=mode == "half"):
            raise ValueError(f"Unmatched {mode} settings for {folder}")
        out[mode] = pace(clean)
        out[mode]["gpu"] = round(meta["gpu_ms"], 2)
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace", type=Path)
    parser.add_argument("--control", type=Path, help="Matching fixed-input control")
    parser.add_argument("--realtime", type=Path, help="Same scenarios without a fixed clock")
    parser.add_argument("--half", type=Path, help="Matched fixed control at half internal resolution")
    args = parser.parse_args()
    cases = [case(p.parent, args.control, args.realtime, args.half) for p in sorted(args.trace.glob("*/run.json"))]
    if not cases:
        parser.error("No trace cases found")
    for entry in cases:
        print(entry["meta"]["biome"], entry["measured"]["ms"], "GPU samples", entry["passes"].get("frames",0))
    template = Path(__file__).with_name("combat_trace.html").read_text(encoding="utf-8")
    data = json.dumps(cases, separators=(",", ":"), allow_nan=False).replace("<", r"\u003c")
    target = args.trace / "profile.html"
    target.write_text(template.replace("/*DATA*/", data), encoding="utf-8")
    print(target)


if __name__ == "__main__":
    main()
