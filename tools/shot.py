"""Take a screenshot of the game.

    python tools/shot.py out/beach.png --at 10,5,10 --look 0,0,0 --hour 18
    python tools/shot.py out/menu.png --menu main

Write negative positions with an equals sign: --at=-10,5,10
"""
import argparse
import pathlib
import sys

import godot


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    parser.add_argument("out")
    parser.add_argument("--at", help="camera position X,Y,Z")
    parser.add_argument("--look", help="point the camera looks at X,Y,Z")
    parser.add_argument("--hour", type=float, help="time of day, 0-24")
    parser.add_argument("--menu", help="menu to show")
    parser.add_argument("--size", default="1280x720")
    parser.add_argument("--with", dest="extra", action="append", default=[],
                        help="extra game option, such as --with=spawn=sloop")
    args = parser.parse_args()
    out = pathlib.Path(args.out).resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    out.unlink(missing_ok=True)
    options = [f"--shot={out.as_posix()}"]
    for name in ("at", "look", "hour", "menu"):
        value = getattr(args, name)
        if value is not None:
            options.append(f"--{name}={value}")
    options += [f"--{extra}" for extra in args.extra]
    godot.import_project()
    # Placed off-screen so it does not get in the way of whoever is using the PC.
    code, output = godot.run("--resolution", args.size, "--position", "-4000,-4000",
                             user_args=options, timeout=60)
    if code != 0 or not out.exists() or "SCRIPT ERROR" in output:
        print(output)
        sys.exit("No screenshot was taken.")
    print(out)


if __name__ == "__main__":
    main()
