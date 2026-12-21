"""Draw the game's own islands from above, to judge a change to them on many worlds. Opens no window.

    python tools/world_map.py                       seed 1, into out/
    python tools/world_map.py --seeds 1-6 --pixel 16

For each seed: world-SEED.png is the whole world, and islands-SEED.png has the largest island of each kind
with its outline as seen from the sea.
"""
import argparse
import pathlib
import sys

import godot


def seeds(text):
    first, _, last = text.partition("-")
    return range(int(first), int(last or first) + 1)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    parser.add_argument("--seeds", type=seeds, default=seeds("1"), help="one seed or a range, such as 1-6")
    parser.add_argument("--pixel", type=float, default=8.0, help="meters for each pixel of the whole world")
    parser.add_argument("--out", type=pathlib.Path, default=godot.ROOT / "out")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    godot.import_project()
    script = pathlib.Path(__file__).resolve().with_suffix(".gd")
    code, output = godot.run("--headless", "--script", script, timeout=60 * len(args.seeds) + 60,
                             user_args=[args.out.resolve().as_posix(), args.pixel, *args.seeds])
    print(output.strip())
    if code != 0 or "ERROR" in output:
        sys.exit("The maps were not drawn.")


if __name__ == "__main__":
    main()
