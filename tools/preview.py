"""Draw models from four angles, with a pirate beside them for scale, into art/previews.

    python tools/preview.py            all models
    python tools/preview.py sloop      only some

Build the models first with: python art/build.py
"""
import pathlib
import sys

import godot

MODELS = godot.GAME / "assets" / "models"
PREVIEWS = godot.ROOT / "art" / "previews"


def main():
    names = sys.argv[1:] or sorted(path.stem for path in MODELS.glob("*.glb"))
    PREVIEWS.mkdir(parents=True, exist_ok=True)
    for name in names:
        if not (MODELS / f"{name}.glb").exists():
            sys.exit(f"There is no model called {name}. Run: python art/build.py")
        (PREVIEWS / f"{name}.png").unlink(missing_ok=True)
    script = pathlib.Path(__file__).resolve().with_suffix(".gd")
    # Placed off-screen so it does not get in the way of whoever is using the PC.
    code, output = godot.run("--position", "-4000,-4000", "--resolution", "1280x960", "--script", script,
                             user_args=[MODELS.as_posix(), PREVIEWS.as_posix(), *names], timeout=120)
    missing = [name for name in names if not (PREVIEWS / f"{name}.png").exists()]
    if code != 0 or missing or "ERROR" in output:
        print(output)
        sys.exit(f"Previews failed: {missing}")
    for name in names:
        path = PREVIEWS / f"{name}.png"
        print(f"{path.relative_to(godot.ROOT).as_posix()}: {path.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
