"""Fill a game with robot players on a slow connection and judge how smooth it is.

    python tools/robots.py                       10 players, 60 s, 100 ms delay each way, 2% loss
    python tools/robots.py --window              the host draws at 2560x1440, to check frame rate
    python tools/robots.py --players 4 --seconds 20
"""
import argparse
import json
import subprocess
import sys
import time

import godot

ROLES = ["steer", "still", "walk", "walk", "still", "walk", "walk", "island_a", "island_b", "walk"]
WARM_UP = 14  # starting everyone, then getting under way
WALK_SPEED = 4.0
MAX_DRIFT = 0.02
# Full sail in the thickest water a biome has. Any slower and the crew isn't really sailing.
SLOWEST_SAILING = 5.0


def judge(reports, players, window):
    problems = []
    for name, report in reports.items():
        if report is None:
            problems.append(f"{name}: no report; it crashed or hung")
            continue
        if report["left"]:
            problems.append(f"{name}: disconnected: {report['left']}")
        if report["players"] != players:
            problems.append(f"{name}: sees {report['players']} players, expected {players}")
        expected = {n for n in reports if n != name and not n.startswith("island")}
        missing = expected - set(report["on_deck"])
        if missing:
            problems.append(f"{name}: never saw {', '.join(sorted(missing))} on deck")
        for other, seen in report["on_deck"].items():
            if other.startswith("still") and seen["drift"] > MAX_DRIFT:
                problems.append(f"{name}: saw {other} drift {seen['drift'] * 100:.1f} cm")
            if seen["fastest"] > WALK_SPEED * 2:
                problems.append(f"{name}: saw {other} jump at {seen['fastest']:.1f} m/s")
    host = reports.get("steer0")
    if host:
        if host["ship_speed"] < SLOWEST_SAILING:
            problems.append(f"the ship only averaged {host['ship_speed']:.1f} m/s")
        if window and host["fps"] < 60:
            problems.append(f"host averaged {host['fps']:.0f} fps")
        if window and host["frame_ms_99"] > 25:
            problems.append(f"host's slowest 1% of frames took over {host['frame_ms_99']:.0f} ms")
    return problems


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    parser.add_argument("--players", type=int, default=10)
    parser.add_argument("--seconds", type=float, default=60)
    parser.add_argument("--delay-ms", type=float, default=100)
    parser.add_argument("--loss", type=float, default=0.02)
    parser.add_argument("--window", action="store_true")
    args = parser.parse_args()
    godot.import_project()
    out = godot.ROOT / "out" / "robots"
    out.mkdir(parents=True, exist_ok=True)
    names = [f"{role}{i}" for i, role in enumerate(ROLES[:args.players])]
    for name in names:
        (out / f"{name}.json").unlink(missing_ok=True)

    started = []
    proxy = subprocess.Popen([sys.executable, str(godot.ROOT / "tools" / "lag_proxy.py"), "--listen", "27988",
                              "--to", "127.0.0.1:27987", "--delay-ms", str(args.delay_ms), "--loss", str(args.loss)],
                             stdout=subprocess.DEVNULL)
    begin = time.time()
    try:
        for i, name in enumerate(names):
            # Everyone reports at about the same moment, then waits so that nobody seems to have left early.
            left = args.seconds + WARM_UP - (time.time() - begin)
            options = [f"--name={name}", f"--robot={ROLES[i]}", "--spawn=sloop", f"--quit-after={left:.2f}",
                       f"--report={(out / name).as_posix()}.json"]
            options += ["--host", "--port=27987", "--linger=9"] if i == 0 else ["--join=127.0.0.1:27988", "--linger=5"]
            engine = ["--resolution", "2560x1440", "--position", "-4000,-4000", "--disable-vsync"] \
                if i == 0 and args.window else ["--headless", "--max-fps", "60"]
            log = open(out / f"{name}.log", "wb")
            started.append(subprocess.Popen(godot.command(*engine, user_args=options), stdout=log, stderr=log))
            time.sleep(0.4 if i else 1.5)
        for process in started:
            process.wait(timeout=args.seconds + WARM_UP + 30)
    finally:
        for process in started:
            if process.poll() is None:
                process.kill()
        proxy.kill()

    reports = {}
    problems = []
    for name in names:
        path = out / f"{name}.json"
        reports[name] = json.loads(path.read_text(encoding="utf-8")) if path.exists() else None
        if "SCRIPT ERROR" in (out / f"{name}.log").read_text(encoding="utf-8", errors="replace"):
            problems.append(f"{name}: script error, see {out / name}.log")
    problems += judge(reports, len(names), args.window)
    done = [r for r in reports.values() if r]
    still = [s["drift"] for r in done for n, s in r["on_deck"].items() if n.startswith("still")]
    fastest = [s["fastest"] for r in done for s in r["on_deck"].values()]
    host = reports.get("steer0") or {}
    print(f"Players: {len(done)}  round trip: {max((r['round_trip_ms'] for r in done), default=0):.0f} ms  "
          f"ship speed: {host.get('ship_speed', 0):.1f} m/s")
    print(f"Worst drift standing still: {max(still, default=0) * 100:.2f} cm (limit {MAX_DRIFT * 100:.0f})")
    print(f"Fastest movement on deck: {max(fastest, default=0):.1f} m/s (limit {WALK_SPEED * 2:.0f})")
    print(f"Host: {host.get('fps', 0):.0f} fps, 99% of frames within {host.get('frame_ms_99', 0):.1f} ms"
          + ("" if args.window else " (no window)"))
    for problem in problems:
        print("PROBLEM ", problem)
    print("FAILED" if problems else "PASSED")
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
