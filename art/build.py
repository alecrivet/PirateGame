"""Builds every model into game/assets/models, plus the sloop's collision layout.

    python art/build.py
"""
import json
import pathlib

from glb import write_glb
from models import barrel, crate, dock, items, palm, pirate, rock, sloop, slime

ROOT = pathlib.Path(__file__).resolve().parent.parent
MODELS = ROOT / "game" / "assets" / "models"
LAYOUT = ROOT / "game" / "ships" / "sloop_layout.json"


def models():
    """File name to finished model."""
    found = {"pirate": pirate.build(), "sloop": sloop.build(), "dock": dock.build(),
             "barrel": barrel.build(), "crate": crate.build(), "slime": slime.build()}
    for kind in (palm, rock, items):
        found.update(kind.build_all())
    return found


def write_layout(path):
    layout = sloop.layout()
    lines = [f'"{key}": {json.dumps(layout[key])}' for key in ("length", "width", "draft", "deck_height")]
    lines.append('"boxes": [\n    ' + ",\n    ".join(map(json.dumps, layout["boxes"])) + "\n  ]")
    lines.append(f'"outline": {json.dumps(layout["outline"])}')
    points = ",\n    ".join(f"{json.dumps(k)}: {json.dumps(v)}" for k, v in layout["points"].items())
    lines.append('"points": {\n    ' + points + "\n  }")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("{\n  " + ",\n  ".join(lines) + "\n}\n", encoding="utf-8", newline="\n")


def main():
    MODELS.mkdir(parents=True, exist_ok=True)
    for name, root in models().items():
        path = MODELS / f"{name}.glb"
        write_glb(str(path), root)
        triangles = sum(2 * len(part.model.faces()) for part in root.walk() if part.model)
        print(f"{name}: {triangles} triangles, {path.stat().st_size // 1024} KB")
    write_layout(LAYOUT)
    print(f"sloop_layout.json: {len(sloop.layout()['boxes'])} boxes")


if __name__ == "__main__":
    main()
