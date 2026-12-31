"""Record measurements in the offline tracker. No game or benchmark is started.

python3 docs/optimization/measure.py template S02 metal --reference mac-cold
python3 docs/optimization/measure.py template S02 metal --after control-id
python3 docs/optimization/measure.py add /path/to/filled.json
python3 docs/optimization/measure.py check

Use one observation per trial in each metric array, in matched trial order.
Leave an unavailable metric null and explain gaps in the notes. Each control
is immutable. To change the protocol, capture a new baseline. A measurement
never certifies a plan. The reviewer owns acceptance and the evidence slots.
"""
import argparse
import json
import math
import os
from pathlib import Path
import re
import tempfile

TRACKER = Path(__file__).with_name("index.html")
CONDITIONS = ("machine", "player", "workload", "display", "profile", "caches",
              "audio", "instrumentation", "timing_window")
FIELDS = {"id", "plan", "target", "reference", "after", "build", "evidence",
          "conditions", "trials", "metrics", "quality", "notes"}
IDENTIFIER = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,95}")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def unique(pairs):
    data = {}
    for key, value in pairs:
        require(key not in data, f"Repeated field {key}")
        data[key] = value
    return data


def section(html, key):
    tag = f'<script type="application/json" id="{key}">'
    require(html.count(tag) == 1, f"Expected one {key} section")
    start = html.index(tag) + len(tag)
    end = html.index("</script>", start)
    return json.loads(html[start:end], object_pairs_hook=unique), start, end


def text(s):
    return isinstance(s, str) and bool(s.strip())


def template(book, slots, saved, plan, target, reference=None, after=None):
    require(plan in slots and target in book["targets"] and
            book["targets"][target] in slots[plan]["targets"], "Wrong plan or platform")
    if after is not None:
        require(after in saved, "Missing control ID")
        parent = saved[after]
        require(parent["target"] == target, "Different target from control")
        require(reference in (None, parent["reference"]), "Different reference")
        reference = parent["reference"]
    ref = book["references"].get(reference)
    require(reference is None or ref and ref["target"] == target,
            "Reference unavailable on this target")
    keys = dict.fromkeys(book["focus"][plan] + book["common"] +
                         (list(ref["values"]) if ref else []))
    row = dict(id="", plan=plan, target=target, reference=reference, after=after,
               build="", evidence="", conditions=dict.fromkeys(CONDITIONS, ""),
               trials=0, metrics=keys, quality="", notes="")
    if after is not None:
        require(keys.keys() <= parent["metrics"].keys(),
                "The control lacks required fields. Start a new series with the additional keys.")
        row.update(conditions=parent["conditions"], trials=parent["trials"],
                   metrics=dict.fromkeys(parent["metrics"]))
    return row


def verify(row, book, slots, saved):
    require(isinstance(row, dict) and set(row) == FIELDS, "Use the complete JSON template")
    key = row["id"]
    require(text(key) and IDENTIFIER.fullmatch(key) and key not in saved, "Invalid or reused run ID")
    for field in ("build", "evidence", "quality", "notes"):
        require(text(row[field]), f"Provide {field} for {key}")
    setup = row["conditions"]
    require(isinstance(setup, dict) and set(setup) == set(CONDITIONS) and
            all(text(x) for x in setup.values()), f"Incomplete conditions for {key}")
    trial_count = row["trials"]
    require(type(trial_count) is int and trial_count > 0, "Enter the measured trial count")
    base = template(book, slots, saved, row["plan"], row["target"], row["reference"], row["after"])
    data = row["metrics"]
    require(isinstance(data, dict) and base["metrics"].keys() <= data.keys() <= book["metrics"].keys(),
            "Use the tracker metric keys, keeping unavailable fields null")
    observed = set()
    for name, readings in data.items():
        if readings is None:
            continue
        require(isinstance(readings, list) and len(readings) == trial_count and
                all(type(x) in (float, int) and math.isfinite(x) and x >= 0 for x in readings),
                f"{name} requires one finite nonnegative number per trial")
        observed.add(name)
    require(observed, "No observations")
    if row["after"] is not None:
        parent = saved[row["after"]]
        for field in ("reference", "conditions", "trials"):
            require(row[field] == parent[field], f"Different {field}. Record a separate control.")
        prior = {m for m, v in parent["metrics"].items() if v is not None}
        require(data.keys() == parent["metrics"].keys() and observed == prior,
                "Baseline and candidate must measure exactly the same fields")
    saved[key] = row


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="action", required=True)
    t = sub.add_parser("template")
    t.add_argument("plan")
    t.add_argument("target", choices=("metal", "boost", "safe"))
    t.add_argument("--also", nargs="+", default=[], help="Additional plans sharing this control")
    origin = t.add_mutually_exclusive_group()
    origin.add_argument("--reference", help="Historical scenario ID for context")
    origin.add_argument("--after", help="Matched control ID already in the tracker")
    sub.add_parser("check")
    sub.add_parser("add").add_argument("file", type=Path)
    args = parser.parse_args()
    html = TRACKER.read_text(encoding="utf-8")
    book = section(html, "benchmarks")[0]
    slots = section(html, "evidence")[0]
    runs, start, end = section(html, "measurements")
    require(set(slots) == set(book["focus"]), "Plan index differs from metric list")
    for keys in [book["common"], *book["focus"].values()]:
        require(keys and set(keys) <= book["metrics"].keys(), "Unknown metric in plan")
    for ref in book["references"].values():
        require(set(ref["keys"]) <= ref["values"].keys() <= book["metrics"].keys() and
                all(len(v) == len(ref["sources"]) > 0 for v in ref["values"].values()),
                "Check reference values and run labels")
    saved = {}
    for row in runs:
        verify(row, book, slots, saved)
    if args.action == "template":
        row = template(book, slots, saved, args.plan, args.target, args.reference, args.after)
        require(not (args.also and args.after), "Add extra metrics to the original control")
        for plan in args.also:
            extra = template(book, slots, saved, plan, args.target, args.reference)
            row["metrics"].update(extra["metrics"])
        print(json.dumps(row, indent=2))
    elif args.action == "add":
        new = json.loads(args.file.read_text(encoding="utf-8"), object_pairs_hook=unique)
        verify(new, book, slots, saved)
        runs.append(new)
        data = json.dumps(runs, indent=1, ensure_ascii=False, allow_nan=False).replace("<", "\\u003c")
        output = html[:start] + data + html[end:]
        require(section(output, "measurements")[0] == runs, "Could not read back the update")
        temp = None
        try:
            with tempfile.NamedTemporaryFile(mode="w", dir=TRACKER.parent, encoding="utf-8", delete=False) as f:
                temp = Path(f.name)
                f.write(output)
            temp.chmod(TRACKER.stat().st_mode & 0o777)
            require(TRACKER.read_text(encoding="utf-8") == html, "Tracker changed. Retry with latest file.")
            os.replace(temp, TRACKER)
        finally:
            if temp is not None and temp.exists():
                temp.unlink()
        print(f"Recorded {new['id']} for {new['plan']} on {new['target']}. Review status is unchanged.")
    else:
        for plan, slot in slots.items():
            for platform, evidence in slot["targets"].items():
                links = set()
                for field in ("performance", "quality"):
                    status = evidence[field] or ""
                    if not status.startswith("PASS "):
                        require(not slot["accepted"], f"Missing reviewed result for {plan} {platform}")
                        continue
                    words = status.split()
                    run = saved.get(words[1]) if len(words) >= 3 else None
                    require(run and run["plan"] == plan and book["targets"][run["target"]] == platform,
                            f"Expected PASS RUN_ID evidence for {plan} {platform} {field}")
                    links.add(run["id"])
                require(len(links) <= 1, f"Performance and quality point to different runs for {plan} {platform}")
        print(f"Checked {len(slots)} plans, {len(book['references'])} references, {len(saved)} recorded runs.")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, TypeError, OSError, OverflowError) as error:
        raise SystemExit(f"Cannot use these measurements. {error}")
