"""Run many seeded simulations and judge the results.

    python tools/simulate.py voyage --runs 1000 --out out/before.json
    python tools/simulate.py voyage --set ship.max_speed=5 --compare out/before.json
    python tools/simulate.py voyage --runs 1 --first-seed 17      replay one seed

Exits 1 if a limit fails or anything goes wrong. A scenario is a file in game/sim/; see scenario.gd.
"""
import argparse
import concurrent.futures
import json
import os
import pathlib
import re
import sys

import godot

STATISTICS = ("mean", "median", "p5", "p95")
# How long a process may take, in real seconds. Generous, because it only has to catch endless loops.
START_TIME = 60
TIME_PER_RUN = 5
SEEDS_SHOWN = 20


def run_all(scenario, runs, first_seed, settings, processes):
    """Returns (every run in seed order, limits). Stops everything if any run went wrong."""
    def run_shard(shard):
        options = [f"--scenario={scenario}", f"--runs={runs}", f"--first-seed={first_seed}",
                   f"--set={','.join(settings)}", f"--shard={shard}", f"--shards={processes}"]
        time_limit = START_TIME + TIME_PER_RUN * (runs // processes + 1)
        code, output = godot.run("--headless", "res://sim/sim_main.tscn",
                                 user_args=options, timeout=time_limit)
        return code, output, time_limit

    with concurrent.futures.ThreadPoolExecutor(processes) as pool:
        finished = list(pool.map(run_shard, range(processes)))
    results, limits = [], {}
    for code, output, time_limit in finished:
        problem = problem_in(code, output, time_limit)
        if problem:
            sys.exit(problem)
        results += [json.loads(line) for line in re.findall(r"^RUN (.*)", output, re.MULTILINE)]
        limits = json.loads(re.search(r"^LIMITS (.*)", output, re.MULTILINE)[1])
    if len(results) != runs:
        sys.exit(f"Expected {runs} runs but got {len(results)}.")
    return sorted(results, key=lambda run: run["seed"]), limits


def problem_in(code, output, time_limit):
    """Returns what went wrong in one process, or None."""
    before_error, error, details = output.partition("SCRIPT ERROR")
    seeds = re.findall(r"^SEED (\S+)", before_error, re.MULTILINE)
    where = f" in seed {seeds[-1]}" if seeds else ""
    if error:
        lines = [line.rstrip() for line in details.splitlines() if line.strip()]
        # The indented lines after the message say where it happened.
        end = next((i for i, line in enumerate(lines) if i and not line.startswith(" ")), len(lines))
        return f"Script error{where}" + "\n".join(lines[:end])
    problem = re.search(r"^PROBLEM (.*)", output, re.MULTILINE)
    if problem:
        return problem[1].strip()
    if code is None:
        return f"Seed {seeds[-1] if seeds else '?'} was still running after {time_limit} s, so everything was stopped."
    if code != 0 or "\nLIMITS " not in output:
        return f"Godot stopped early{where} (exit code {code}):\n{output[-2000:]}"
    return None


def percentile(ordered, share):
    """The value that this share of a sorted list is below, between two entries if need be."""
    place = (len(ordered) - 1) * share
    low = int(place)
    high = min(low + 1, len(ordered) - 1)
    return ordered[low] + (ordered[high] - ordered[low]) * (place - low)


def summarize(results):
    numbers = {}
    for name in sorted({name for run in results for name in run if name != "seed"}):
        # True counts as 1, so the mean of "arrived" is the share that arrived.
        values = sorted(float(run[name]) for run in results if name in run and not isinstance(run[name], str))
        if values:
            numbers[name] = {"mean": sum(values) / len(values), "median": percentile(values, 0.5),
                             "p5": percentile(values, 0.05), "p95": percentile(values, 0.95)}
    return {"runs": len(results), "numbers": numbers,
            "failing_seeds": [run["seed"] for run in results if not run["arrived"]]}


def judge(numbers, limits):
    """Checks every limit against the summary."""
    judged = []
    for title, allowed in limits.items():
        name, _, statistic = title.rpartition(".")
        if statistic not in numbers.get(name, {}):
            known = ", ".join(f"{name}.{statistic}" for name in numbers for statistic in numbers[name])
            sys.exit(f'The scenario has a limit on "{title}", but the summary only has {known}')
        # Godot keeps limits with about 7 digits, so 0.99 arrives as 0.9900000095.
        low, high = (None if side is None else float(f"{side:.6g}") for side in allowed)
        value = numbers[name][statistic]
        judged.append({"name": title, "value": value, "low": low, "high": high,
                       "ok": (low is None or value >= low) and (high is None or value <= high)})
    return judged


def show(number):
    return f"{number:.4g}" if abs(number) < 1000 else f"{number:.0f}"


def describe(report):
    settings = ", ".join(report["set"])
    last = report["first_seed"] + report["summary"]["runs"] - 1
    return f"{report['scenario']}, seeds {report['first_seed']} to {last}" + (f", {settings}" if settings else "")


def print_table(rows):
    """Lines up columns: the first to the left, the rest to the right."""
    widths = [max(len(row[i]) for row in rows) for i in range(len(rows[0]))]
    for row in rows:
        print("  ".join([row[0].ljust(widths[0])] + [cell.rjust(width) for cell, width in zip(row[1:], widths[1:])]).rstrip())


def print_summary(report):
    summary = report["summary"]
    print(describe(report))
    print_table([["", *STATISTICS]] + [[name, *(show(values[s]) for s in STATISTICS)]
                                       for name, values in summary["numbers"].items()])
    for limit in summary["limits"]:
        low, high = limit["low"], limit["high"]
        if low is None or high is None:
            allowed = f"at most {show(high)}" if high is not None else f"at least {show(low)}" if low is not None else "anything"
        else:
            allowed = f"{show(low)} to {show(high)}"
        print(f"{'ok  ' if limit['ok'] else 'FAIL'}  {limit['name']} is {show(limit['value'])}, allowed {allowed}")
    seeds = summary["failing_seeds"]
    more = f" and {len(seeds) - SEEDS_SHOWN} more" if len(seeds) > SEEDS_SHOWN else ""
    print("Failing seeds: " + (", ".join(map(str, seeds[:SEEDS_SHOWN])) or "none") + more)


def print_comparison(before, now):
    print(f"\nBefore: {describe(before)}\nNow:    {describe(now)}")
    old, new = before["summary"], now["summary"]
    rows = [["", "before", "now", "change", ""]]
    for name in sorted({*old["numbers"], *new["numbers"]}):
        for statistic in STATISTICS:
            pair = [side["numbers"].get(name, {}).get(statistic) for side in (old, new)]
            rows.append(compare_row(f"{name}.{statistic}", *pair))
    rows.append(compare_row("failing seeds", len(old["failing_seeds"]), len(new["failing_seeds"])))
    print_table(rows)


def compare_row(title, old, new):
    if old is None or new is None:
        return [title, *("-" if side is None else show(side) for side in (old, new)), "", ""]
    change = new - old
    sign = "+" if change > 0 else ""
    share = f"({sign}{change / abs(old) * 100:.1f}%)" if old and change else ""
    return [title, show(old), show(new), sign + show(change) if change else "same", share]


def load_report(path, scenario):
    if not path.is_file():
        sys.exit(f"There is no report at {path}")
    try:
        report = json.loads(path.read_text(encoding="utf-8"))
        complete = {"first_seed", "set", "runs"} <= report.keys() \
            and {"runs", "numbers", "failing_seeds"} <= report["summary"].keys()
        other = report["scenario"]
    except (ValueError, KeyError, TypeError, AttributeError):
        complete = False
    if not complete:
        sys.exit(f"{path} is not a report made with --out")
    if other != scenario:
        sys.exit(f"{path} is about {other}, not {scenario}")
    return report


def at_least_one(text):
    number = int(text)
    if number < 1:
        raise argparse.ArgumentTypeError("must be 1 or more")
    return number


def main(arguments=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    parser.add_argument("scenario")
    parser.add_argument("--runs", type=at_least_one, default=1000)
    parser.add_argument("--first-seed", type=int, default=1)
    parser.add_argument("--set", action="append", default=[], metavar="DATA.KEY=VALUE",
                        help="change a number from game/data/ for this run; can be repeated")
    parser.add_argument("--compare", type=pathlib.Path, metavar="OTHER.json", help="show the difference from an earlier report")
    parser.add_argument("--out", type=pathlib.Path, metavar="PATH", help="write every run and the summary as JSON")
    parser.add_argument("--processes", type=at_least_one, default=max(1, (os.cpu_count() or 1) - 2),
                        help="how many to run at once; all but two CPU cores if not given")
    args = parser.parse_args(arguments)
    before = load_report(args.compare, args.scenario) if args.compare else None
    godot.import_project()
    results, limits = run_all(args.scenario, args.runs, args.first_seed, args.set, min(args.processes, args.runs))
    summary = summarize(results)
    summary["limits"] = judge(summary["numbers"], limits)
    report = {"scenario": args.scenario, "first_seed": args.first_seed, "set": args.set,
              "summary": summary, "runs": results}
    if args.out:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        args.out.write_text(json.dumps(report, indent=1) + "\n", encoding="utf-8")
    print_summary(report)
    if before:
        print_comparison(before, report)
    if not all(limit["ok"] for limit in summary["limits"]):
        sys.exit(1)


if __name__ == "__main__":
    main()
