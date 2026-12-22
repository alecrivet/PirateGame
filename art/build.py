"""Builds every model into game/assets/models, plus the sloop's collision layout and the solid shape
of everything that stands in the sea.

    python art/build.py
"""
import itertools
import json
import pathlib

from glb import write_glb
from models import barrel, crate, dock, iceberg, items, palm, pirate, rock, sloop, slime

ROOT = pathlib.Path(__file__).resolve().parent.parent
MODELS = ROOT / "game" / "assets" / "models"
LAYOUT = ROOT / "game" / "ships" / "sloop_layout.json"
SEA_BIOMES = ROOT / "game" / "data" / "sea_biomes.json"


def models():
    """File name to finished model."""
    found = {"pirate": pirate.build(), "sloop": sloop.build(), "dock": dock.build(),
             "barrel": barrel.build(), "crate": crate.build(), "slime": slime.build()}
    for kind in (palm, rock, items, iceberg):
        found.update(kind.build_all())
    return found


def write_layout(path):
    layout = sloop.layout()
    lines = [f'"{key}": {json.dumps(layout[key])}' for key in ("name", "length", "width", "draft", "deck_height", "hold_slots")]
    lines.append('"boxes": [\n    ' + ",\n    ".join(map(json.dumps, layout["boxes"])) + "\n  ]")
    lines.append(f'"outline": {json.dumps(layout["outline"])}')
    points = ",\n    ".join(f"{json.dumps(k)}: {json.dumps(v)}" for k, v in layout["points"].items())
    lines.append('"points": {\n    ' + points + "\n  }")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("{\n  " + ",\n  ".join(lines) + "\n}\n", encoding="utf-8", newline="\n")


def sea_props():
    """Names of everything that stands in the sea."""
    biomes = json.loads(SEA_BIOMES.read_text("utf-8"))
    return sorted({kind for biome in biomes.values() for kind in biome["props"]})


def solid(root):
    """What the game needs to make a model solid: a few boxes that fill exactly the same space, as
    [x, y, z, width, height, depth] in meters. They overlap."""
    parts = [part.model for part in root.walk() if part.model]
    return {"voxel": min(model.voxel_size for model in parts),
            "boxes": [[n * model.voxel_size for n in box] for model in parts for box in _cover(model.voxels)]}


def _cover(voxels):
    left = set(voxels)
    boxes = []
    while left:
        start = min(left)
        best = max((_grow(voxels, start, order) for order in itertools.permutations(range(3))),
                   key=lambda box: box[3] * box[4] * box[5])
        boxes.append(best)
        left.difference_update(_cells(best))
    return boxes


def _grow(voxels, start, order):
    """Stretches a box from one voxel as far as it goes along each axis in turn, both ways."""
    low, size = list(start), [1, 1, 1]
    for axis in order:
        for way in (-1, 1):
            while True:
                side = low + size
                side[axis] = low[axis] - 1 if way < 0 else low[axis] + size[axis]
                side[axis + 3] = 1
                if not all(cell in voxels for cell in _cells(side)):
                    break
                low[axis] = min(low[axis], side[axis])
                size[axis] += 1
    return low + size


def _cells(box):
    return itertools.product(*(range(box[i], box[i] + box[i + 3]) for i in range(3)))


def write_solid(path, shape):
    boxes = ",\n    ".join(map(json.dumps, shape["boxes"]))
    path.write_text(f'{{\n  "voxel": {shape["voxel"]},\n  "boxes": [\n    {boxes}\n  ]\n}}\n', encoding="utf-8", newline="\n")


def main():
    MODELS.mkdir(parents=True, exist_ok=True)
    found = models()
    for name, root in found.items():
        path = MODELS / f"{name}.glb"
        write_glb(str(path), root)
        triangles = sum(2 * len(part.model.faces()) for part in root.walk() if part.model)
        print(f"{name}: {triangles} triangles, {path.stat().st_size // 1024} KB")
    for name in sea_props():
        shape = solid(found[name])
        write_solid(MODELS / f"{name}.json", shape)
        print(f"{name}.json: {len(shape['boxes'])} boxes")
    write_layout(LAYOUT)
    print(f"sloop_layout.json: {len(sloop.layout()['boxes'])} boxes")


if __name__ == "__main__":
    main()
