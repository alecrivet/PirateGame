"""Run the game's automated tests.

    python tools/test.py                 every test file
    python tools/test.py deck boarding   only files whose name contains one of these words
    python tools/test.py deck --only=still   only matching tests inside those files
"""
import argparse
import concurrent.futures
import re
import sys
import time

import godot

WORKERS = 8
TIME_LIMIT = 60
# Tests that provoke an error on purpose print this first, so the output is not counted as a failure.
EXPECTED_ERRORS = "EXPECTING ERRORS"


def shards(path):
    """Files with "const SHARDS := N" are split across N processes to finish sooner."""
    found = re.search(r"const SHARDS := (\d+)", path.read_text(encoding="utf-8"))
    count = int(found[1]) if found else 1
    return [(path, index, count) for index in range(count)]


def run_file(job, only):
    path, shard, count = job
    real_time = "const REAL_TIME" in path.read_text(encoding="utf-8")
    speed = [] if real_time else ["--fixed-fps", "60"]
    options = [f"--file=res://tests/{path.name}"] + ([f"--only={only}"] if only else [])
    options += [f"--shard={shard}", f"--shards={count}"]
    started = time.time()
    code, output = godot.run("--headless", *speed, "res://tests/run.tscn",
                             user_args=options, timeout=TIME_LIMIT)
    result = re.search(r"RESULT ran=(\d+) failed=(\d+)", output)
    ran, failed = (int(result[1]), int(result[2])) if result else (0, 1)
    broken = "SCRIPT ERROR" in output and EXPECTED_ERRORS not in output
    ok = code == 0 and (ran > 0 or count > 1) and failed == 0 and not broken
    if code is None:
        output += f"\nTimed out after {TIME_LIMIT} s"
    name = path.stem + (f" [{shard + 1}/{count}]" if count > 1 else "")
    return name, ok, ran, failed, output, time.time() - started


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    parser.add_argument("filters", nargs="*")
    parser.add_argument("--only", default="")
    args = parser.parse_args()
    files = sorted((godot.GAME / "tests").glob("test_*.gd"))
    files = [f for f in files if f.name != "test_case.gd"
             and (not args.filters or any(word in f.stem for word in args.filters))]
    if not files:
        sys.exit("No test files match.")
    godot.import_project()
    passed = failed = 0
    with concurrent.futures.ThreadPoolExecutor(WORKERS) as pool:
        for name, ok, ran, bad, output, seconds in pool.map(lambda job: run_file(job, args.only), [j for f in files for j in shards(f)]):
            passed += max(0, ran - bad)
            failed += bad if bad else (0 if ok else 1)
            print(f"{'PASS' if ok else 'FAIL'}  {name}  ({ran} tests, {seconds:.1f} s)")
            if not ok:
                print(output)
    print(f"{passed} passed, {failed} failed")
    if passed == 0:
        failed = failed or 1
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
