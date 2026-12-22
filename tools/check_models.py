"""Check every model in the game against the sizes, voxels and budgets in art/sizes.json.

    python tools/check_models.py                 check them all
    python tools/check_models.py item_club       check some
    python tools/check_models.py --chart         also draw them beside the pirate, into out/size-chart.png

It reads the finished .glb files, so it doesn't matter which program made them.
"""
import argparse
import json
import pathlib
import struct
import sys

from png import write_png

ROOT = pathlib.Path(__file__).resolve().parent.parent
MODELS = ROOT / "game" / "assets" / "models"
SIZES = ROOT / "art" / "sizes.json"
SLACK = 0.002  # meters
PARTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
CODES = {5126: "f", 5123: "H", 5125: "I", 5121: "B"}


class Model:
    """The corners, colors and triangles of a .glb, in the place each part is drawn."""

    def __init__(self, path):
        data = path.read_bytes()
        length = struct.unpack_from("<I", data, 12)[0]
        self.gltf = json.loads(data[20:20 + length])
        self.blob = data[28 + length:]
        self.points, self.colors, self.triangles, self.problems = [], [], [], []
        for index in self.gltf["scenes"][self.gltf.get("scene", 0)]["nodes"]:
            self._add(index, (0.0, 0.0, 0.0))

    def _add(self, index, base):
        node = self.gltf["nodes"][index]
        if "matrix" in node or node.get("rotation", [0, 0, 0, 1]) != [0, 0, 0, 1] or node.get("scale", [1, 1, 1]) != [1, 1, 1]:
            self.problems.append(f"part \"{node.get('name')}\" is rotated or scaled: apply that to the mesh first")
        at = tuple(a + b for a, b in zip(base, node.get("translation", (0.0, 0.0, 0.0))))
        if "mesh" in node:
            for part in self.gltf["meshes"][node["mesh"]]["primitives"]:
                first = len(self.points)
                self.points += [tuple(a + b for a, b in zip(p, at)) for p in self._values(part["attributes"]["POSITION"])]
                if "COLOR_0" in part["attributes"]:
                    self.colors += [tuple(c[:3]) for c in self._values(part["attributes"]["COLOR_0"])]
                else:
                    self.colors += [(32768, 32768, 32768)] * (len(self.points) - first)
                    self.problems.append("has no corner colors: the game ignores textures and would draw it white")
                order = [i[0] + first for i in self._values(part["indices"])]
                self.triangles += [order[i:i + 3] for i in range(0, len(order), 3)]
        for child in node.get("children", []):
            self._add(child, at)

    def _values(self, index):
        accessor = self.gltf["accessors"][index]
        view = self.gltf["bufferViews"][accessor["bufferView"]]
        wide, code = PARTS[accessor["type"]], CODES[accessor["componentType"]]
        step = view.get("byteStride", wide * struct.calcsize(code))
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        return [struct.unpack_from(f"<{wide}{code}", self.blob, start + i * step) for i in range(accessor["count"])]

    def bounds(self):
        return [min(axis) for axis in zip(*self.points)], [max(axis) for axis in zip(*self.points)]


def check(name, model, rule):
    """Everything wrong with one model, in words that say how to fix it."""
    low, high = model.bounds()
    problems = list(dict.fromkeys(model.problems))
    length, height = max(high[0] - low[0], high[2] - low[2]), high[1]
    for title, value, (least, most) in (("long", length, rule["length"]), ("tall", height, rule["height"])):
        if not least - SLACK <= value <= most + SLACK:
            problems.append(f"is {value:.2f} m {title}, and should be {least:g} to {most:g} m")
    if low[1] < -rule.get("roots", 0.0) - SLACK:
        problems.append(f"reaches {-low[1]:.2f} m below the ground: put the origin at its foot")
    elif "roots" not in rule and low[1] > SLACK:
        problems.append(f"floats {low[1]:.2f} m above the ground: put the origin at its foot")
    if not (low[0] - SLACK <= 0 <= high[0] + SLACK and low[2] - SLACK <= 0 <= high[2] + SLACK):
        problems.append("isn't standing on its origin")
    finest = min(rule["voxels"])
    if any(abs(v / finest - round(v / finest)) > 0.01 for point in model.points for v in point):
        problems.append(f"isn't made of {finest:g} m voxels")
    if len(model.triangles) > rule["triangles"]:
        problems.append(f"has {len(model.triangles):,} triangles, and the most is {rule['triangles']:,}")
    return [f"{name} {problem}" for problem in problems]


def check_all(names=None):
    """Returns (what to print, what is wrong)."""
    sizes = json.loads(SIZES.read_text("utf-8"))
    found = {path.stem: path for path in sorted(MODELS.glob("*.glb"))}
    lines, problems = [], []
    for name in names or found:
        if name not in found:
            problems.append(f"There is no model called {name}")
            continue
        kind = sizes["models"].get(name)
        if kind not in sizes["classes"]:
            problems.append(f"{name} has no size class: add it under \"models\" in art/sizes.json, "
                            f"as one of {', '.join(sizes['classes'])}")
            continue
        model = Model(found[name])
        wrong = check(name, model, sizes["classes"][kind])
        low, high = model.bounds()
        lines.append(f"{'BAD' if wrong else 'ok ':4}{name:18}{kind:16}{high[0] - low[0]:6.2f} x{high[1]:6.2f} x{high[2] - low[2]:6.2f} m"
                     f"{len(model.triangles):7,} of {sizes['classes'][kind]['triangles']:,} triangles")
        problems += wrong
    if not names:
        problems += [f"art/sizes.json lists {name}, but there is no such model" for name in sizes["models"] if name not in found]
    return lines, problems


# ---- Drawing without any library ----

def screen_color(linear):
    """A .glb corner color as the sRGB 0-255 to draw it with."""
    return tuple(int(255 * (channel / 65535) ** (1 / 2.2) + 0.5) for channel in linear)


def fill(spots, color, rows, depth):
    """Draws a triangle of one color, where it's nearer than what's there. Each spot is (x, y, nearness)
    in pixels. Positions are rounded to a sixteenth of a pixel and worked out in whole numbers, so every
    computer colors the same pixels."""
    (x0, y0, z0), (x1, y1, z1), (x2, y2, z2) = ((round(x * 16), round(y * 16), z) for x, y, z in spots)
    area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
    if area == 0:
        return
    if area < 0:
        x1, y1, z1, x2, y2, z2, area = x2, y2, z2, x1, y1, z1, -area
    # Reach a sixteenth of a pixel past each edge, so that no gap opens where a small face meets a big one.
    slack = [abs(x2 - x0) + abs(y2 - y0), abs(x1 - x0) + abs(y1 - y0), abs(x2 - x1) + abs(y2 - y1)]
    for v in range(max(0, min(y0, y1, y2) // 16), min(len(rows), max(y0, y1, y2) // 16 + 1)):
        row, nearest, y = rows[v], depth[v], v * 16 + 8
        for u in range(max(0, min(x0, x1, x2) // 16), min(len(row), max(x0, x1, x2) // 16 + 1)):
            x = u * 16 + 8
            s = (x - x0) * (y2 - y0) - (x2 - x0) * (y - y0)
            t = (x1 - x0) * (y - y0) - (x - x0) * (y1 - y0)
            if s >= -slack[0] and t >= -slack[1] and s + t <= area + slack[2]:
                near = z0 + (s * (z1 - z0) + t * (z2 - z0)) / area
                if near > nearest[u]:
                    nearest[u], row[u] = near, color


# ---- A picture of everything at one scale ----

def chart(path, names, pixels_per_meter=72, tallest=2.6):
    """Seen from the side, with a line every half meter and a pirate at each end."""
    placed, x = [], 0.4
    for name in ["pirate", *names, "pirate"]:
        model = Model(MODELS / f"{name}.glb")
        low, high = model.bounds()
        side = high[2] - low[2] > high[0] - low[0]  # turn long things so their length shows
        left, right = (low[2], high[2]) if side else (low[0], high[0])
        placed.append((model, side, x - left))
        x += right - left + 0.35
    wide, high = int(x * pixels_per_meter), int(tallest * pixels_per_meter)
    rows = [[(150, 160, 168)] * wide for _ in range(high)]
    for half in range(int(tallest * 2) + 1):
        y = high - 1 - int(half * 0.5 * pixels_per_meter)
        if 0 <= y < high:
            rows[y] = [(96, 106, 114) if half % 2 == 0 else (134, 144, 152)] * wide
    depth = [[-1e9] * wide for _ in range(high)]
    for model, side, shift in placed:
        for a, b, c in model.triangles:
            spots = []
            for index in (a, b, c):
                px, py, pz = model.points[index]
                across, near = (pz, px) if side else (px, -pz)
                spots.append(((across + shift) * pixels_per_meter, high - py * pixels_per_meter, near))
            fill(spots, screen_color(model.colors[a]), rows, depth)
    path.parent.mkdir(parents=True, exist_ok=True)
    write_png(path, rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    parser.add_argument("names", nargs="*")
    parser.add_argument("--chart", nargs="?", type=pathlib.Path, const=pathlib.Path("out/size-chart.png"), metavar="PATH")
    args = parser.parse_args()
    lines, problems = check_all(args.names)
    print("\n".join(lines))
    if args.chart:
        small = [name for name in args.names or sorted(path.stem for path in MODELS.glob("*.glb"))
                 if name != "pirate" and Model(MODELS / f"{name}.glb").bounds()[1][1] <= 2.5
                 and name != "dock"]
        chart(args.chart, small)
        print(args.chart)
    if problems:
        print("\nTo fix, see docs/design/design-bible.md:\n  " + "\n  ".join(problems))
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
