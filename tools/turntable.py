"""Draw every model turning once around, as a small looping GIF, and list them all in one gallery.

    python tools/turntable.py              every model that changed, and the gallery
    python tools/turntable.py sloop slime  only these
    python tools/turntable.py --all        draw them again even if they look up to date

Writes art/previews/NAME.gif and art/previews/README.md. It reads the finished .glb files, so build
those first: python art/build.py. The same model gives the same bytes on every PC, because the files
are committed. The little figures in the corner compare the model with a pirate.
"""
import argparse
import concurrent.futures
import hashlib
import json
import math
import struct
import sys

import check_models as check

MODELS = check.MODELS
OUT = check.ROOT / "art" / "previews"

# Everything that changes how a GIF looks. Raise "version" after changing the drawing code.
SETTINGS = {
    "version": 1,
    "frames": 24,
    "delay": 12,  # hundredths of a second
    "size": (224, 176),
    "big_size": (340, 272),  # for models longer or taller than "big_from" meters
    "big_from": 6.0,
    "corner": 64,  # width of the strip that holds the scale figures
    "margin": 6,
    "most_pixels_per_meter": 300,  # so a coconut doesn't fill the picture like a boulder
    "start": 215,  # degrees: the front, turned a little
    "tilt": 24,
    "light": (-0.45, 0.62, 0.64),  # from the upper left of whoever is looking
    "background": (178, 192, 202),
    "shape": (112, 126, 142),
    "under": (38, 84, 120),  # tints whatever is below sea or ground level
    "coat": (158, 42, 36),  # stands in for the magenta the game recolors
    # A plain pirate for scale: left, bottom, width and height in meters, and a color. It isn't the real
    # model, or every change to that would redraw every GIF. A test keeps it the same size.
    "figure": (
        (0.12, 0.0, 0.38, 0.68, (72, 54, 44)),
        (0.0, 0.62, 0.62, 0.66, (158, 42, 36)),
        (0.12, 1.28, 0.38, 0.33, (214, 160, 120)),
        (0.0, 1.6, 0.62, 0.21, (40, 36, 44)),
    ),
}
LIMIT = 100 * 1024
BIG_LIMIT = 200 * 1024


def model_names():
    return sorted(path.stem for path in MODELS.glob("*.glb"))


def limit(name):
    return BIG_LIMIT if _is_big(check.Model(MODELS / f"{name}.glb")) else LIMIT


def _is_big(model):
    low, high = model.bounds()
    return max(b - a for a, b in zip(low, high)) > SETTINGS["big_from"]


def fingerprint(path):
    """Changes when the model or the drawing settings do."""
    parts = [path.read_bytes(), json.dumps(SETTINGS, sort_keys=True).encode()]
    return "turntable " + " ".join(hashlib.sha256(part).hexdigest()[:16] for part in parts)


def up_to_date(name):
    path = OUT / f"{name}.gif"
    if not path.exists():
        return False
    with open(path, "rb") as file:
        head = file.read(1024)
    return fingerprint(MODELS / f"{name}.glb").encode() in head


# ---- Drawing ----

def _turn(angle):
    """Rounded so that every computer's math library gives the same picture."""
    radians = math.radians(angle)
    return round(math.cos(radians), 6), round(math.sin(radians), 6)


def _color(linear):
    color = check.screen_color(linear)
    red, green, blue = color
    if green < 3 and red > 30 and abs(red - blue) < 3:  # the coat, as in game/player/coat.gdshader
        return tuple(c * red // 255 for c in SETTINGS["coat"])
    return color


def _split(triangle):
    """Cuts a triangle where it crosses y = 0, into pieces that are each wholly above or below."""
    pieces = []
    for under in (False, True):
        kept = []
        for i, a in enumerate(triangle):
            b = triangle[(i + 1) % 3]
            a_in, b_in = (a[1] <= 0) == under or a[1] == 0, (b[1] <= 0) == under or b[1] == 0
            if a_in:
                kept.append(a)
            if a_in != b_in:
                share = a[1] / (a[1] - b[1])
                kept.append(tuple(p + (q - p) * share for p, q in zip(a, b)))
        pieces += [((kept[0], kept[i], kept[i + 1]), under) for i in range(1, len(kept) - 1)]
    return pieces


def _surfaces(model):
    """(corners, normal, color, is under) for every triangle, around the middle of the model."""
    low, high = model.bounds()
    middle = ((low[0] + high[0]) / 2, 0.0, (low[2] + high[2]) / 2)
    found = []
    for a, b, c in model.triangles:
        corners = [tuple(p - m for p, m in zip(model.points[i], middle)) for i in (a, b, c)]
        u = [corners[1][i] - corners[0][i] for i in range(3)]
        v = [corners[2][i] - corners[0][i] for i in range(3)]
        cross = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
        length = math.sqrt(cross[0] * cross[0] + cross[1] * cross[1] + cross[2] * cross[2])
        if length == 0:
            continue
        normal = tuple(n / length for n in cross)
        color = _color(model.colors[a])
        if low[1] < 0:
            found += [(piece, normal, color, under) for piece, under in _split(corners)]
        else:
            found.append((corners, normal, color, False))
    return found


def _view(point, turn, tilt):
    """Turns a point around the upright axis, then looks down on it: (right, up, nearness)."""
    x, y, z = point
    (c, s), (tc, ts) = turn, tilt
    x, z = x * c - z * s, x * s + z * c
    return x, y * tc - z * ts, y * ts + z * tc


def figure_size():
    return max(x + w for x, _, w, _, _ in SETTINGS["figure"]), max(y + h for _, y, _, h, _ in SETTINGS["figure"])


def _figures(rows, depth, model, height, name):
    """In the bottom left: a plain pirate, beside the model's outline at the same scale, from the side it's
    longest. The pirate's own picture doesn't need it."""
    if name == "pirate":
        return
    wide, top = figure_size()
    least, most = model.bounds()
    axis = 2 if most[2] - least[2] > most[0] - least[0] else 0
    margin = SETTINGS["margin"]
    scale = min((SETTINGS["corner"] - margin) / (wide + 0.3 + most[axis] - least[axis]), 64 / max(top, most[1]))
    floor = height - margin
    for x, y, w, h, color in SETTINGS["figure"]:
        left, right = margin + x * scale, margin + (x + w) * scale
        low, high = floor - y * scale, floor - (y + h) * scale
        for corners in (((left, low), (right, low), (right, high)), ((left, low), (right, high), (left, high))):
            check.fill([(*corner, 0.0) for corner in corners], color, rows, depth)
    start = margin + (wide + 0.3) * scale
    for triangle in model.triangles:
        spots = [(start + (model.points[i][axis] - least[axis]) * scale,
                  floor - max(model.points[i][1], 0.0) * scale, 0.0) for i in triangle]
        check.fill(spots, SETTINGS["shape"], rows, depth)


def render(name):
    """Every frame as rows of colors."""
    model = check.Model(MODELS / f"{name}.glb")
    width, height = SETTINGS["big_size" if _is_big(model) else "size"]
    surfaces = _surfaces(model)
    tilt = _turn(SETTINGS["tilt"])
    turns = [_turn(SETTINGS["start"] + 360 * i / SETTINGS["frames"]) for i in range(SETTINGS["frames"])]
    corners = sorted({corner for triangle, *_ in surfaces for corner in triangle})
    reach, bottom, top = 0.0, 1e9, -1e9
    for turn in turns:
        for corner in corners:
            right, up, _ = _view(corner, turn, tilt)
            reach, bottom, top = max(reach, abs(right)), min(bottom, up), max(top, up)
    corner, margin = SETTINGS["corner"], SETTINGS["margin"]
    scale = min((width - corner - 2 * margin) / (2 * reach), (height - 2 * margin) / (top - bottom),
                SETTINGS["most_pixels_per_meter"])
    center_x, center_y = corner + (width - corner) / 2, height / 2 + (top + bottom) / 2 * scale
    light = SETTINGS["light"]

    still = [[SETTINGS["background"]] * width for _ in range(height)]
    _figures(still, [[-1e9] * width for _ in range(height)], model, height, name)
    frames = []
    for turn in turns:
        rows = [row[:] for row in still]
        depth = [[-1e9] * width for _ in range(height)]
        shades = {}
        for triangle, normal, color, under in surfaces:
            key = normal, color, under
            if key not in shades:
                right, up, near = _view(normal, turn, tilt)
                lit = max(0.0, right * light[0] + up * light[1] + near * light[2])
                # In sixteenths, so that there are few colors to store.
                level = round((0.6 + 0.48 * lit) * 16) / 16
                shade = tuple(min(255, int(c * level)) for c in color)
                if under:
                    shade = tuple((a * 5 + b * 3) // 8 for a, b in zip(shade, SETTINGS["under"]))
                shades[key] = shade if near > 0 else None  # None: faces away
            if shades[key] is None:
                continue
            spots = []
            for point in triangle:
                right, up, near = _view(point, turn, tilt)
                spots.append((center_x + right * scale, center_y - up * scale, near))
            check.fill(spots, shades[key], rows, depth)
        frames.append(rows)
    return frames


# ---- Writing GIFs ----

def _lzw(pixels, least):
    """GIF's compression: codes of growing width, packed low bit first."""
    clear, end = 1 << least, (1 << least) + 1
    out = bytearray()
    held = bits = 0
    size = least + 1

    def put(code):
        nonlocal held, bits
        held |= code << bits
        bits += size
        while bits >= 8:
            out.append(held & 255)
            held >>= 8
            bits -= 8

    table, free = {}, end + 1
    put(clear)
    prefix = pixels[0]
    for value in pixels[1:]:
        key = prefix << 8 | value
        code = table.get(key)
        if code is not None:
            prefix = code
            continue
        put(prefix)
        if free < 4096:
            table[key] = free
            # The reader is one entry behind, so it widens when the code after this one is read.
            if free == 1 << size and size < 12:
                size += 1
            free += 1
        else:
            put(clear)
            table, free, size = {}, end + 1, least + 1
        prefix = value
    put(prefix)
    put(end)
    if bits:
        out.append(held & 255)
    return bytes(out)


def _blocks(data):
    return b"".join(bytes([len(data[i:i + 255])]) + data[i:i + 255] for i in range(0, len(data), 255)) + b"\0"


def gif(frames, palette, comment, delay):
    """A looping GIF from frames of palette numbers. After the first, each frame holds only the
    rectangle that changed, with the pixels inside it that stayed the same left see-through."""
    clear = len(palette)
    depth = max(1, clear.bit_length())
    if depth > 8:
        raise ValueError(f"{clear} colors, and a GIF holds 255 and a see-through one")
    height, width = len(frames[0]), len(frames[0][0])
    out = bytearray(b"GIF89a" + struct.pack("<HHBBB", width, height, 0xF0 | (depth - 1), 0, 0))
    out += bytes(value for color in palette for value in color) + bytes(3 * ((1 << depth) - clear))
    out += b"\x21\xfe" + _blocks(comment.encode("ascii"))
    out += b"\x21\xff\x0bNETSCAPE2.0\x03\x01\x00\x00\x00"
    before = None
    for rows in frames:
        left, top, right, bottom = 0, 0, width, height
        if before:
            changed = [y for y in range(height) if rows[y] != before[y]]
            columns = [x for y in changed for x in range(width) if rows[y][x] != before[y][x]]
            left, top, right, bottom = (min(columns), changed[0], max(columns) + 1, changed[-1] + 1) if changed else (0, 0, 1, 1)
        pixels = [clear if before and rows[y][x] == before[y][x] else rows[y][x]
                  for y in range(top, bottom) for x in range(left, right)]
        least = max(2, depth)
        out += b"\x21\xf9\x04" + struct.pack("<BHB", 5 if before else 4, delay, clear if before else 0) + b"\0"
        out += b"\x2c" + struct.pack("<HHHHB", left, top, right - left, bottom - top, 0)
        out += bytes([least]) + _blocks(_lzw(pixels, least))
        before = rows
    return bytes(out + b"\x3b")


def draw(name):
    """The whole GIF file for one model."""
    frames = render(name)
    palette = sorted({color for rows in frames for row in rows for color in row})
    number = {color: i for i, color in enumerate(palette)}
    indexed = [[[number[color] for color in row] for row in rows] for rows in frames]
    return gif(indexed, palette, fingerprint(MODELS / f"{name}.glb"), SETTINGS["delay"])


# ---- The gallery ----

def gallery(names):
    """One page with every model, grouped by the size classes in art/sizes.json."""
    sizes = json.loads(check.SIZES.read_text("utf-8"))
    lines = ["# Model gallery", "",
             "Every model in the game. In each corner: a pirate beside the model's outline, at one scale.",
             "Blue-tinted parts are below sea or ground level. Sizes are width x height x depth.", "",
             "Written by `python tools/turntable.py`, so don't edit it. The rules are in the",
             "[art bible](../../docs/design/art-bible.md)."]
    groups = list(sizes["classes"]) + ["unsorted"]
    for group in groups:
        members = [name for name in names
                   if (sizes["models"].get(name) if sizes["models"].get(name) in sizes["classes"] else "unsorted") == group]
        if not members:
            continue
        lines += ["", f"## {group.replace('_', ' ').capitalize()}", ""]
        if group in sizes["classes"]:
            lines += [sizes["classes"][group]["about"] + ".", ""]
        lines.append("<table>")
        for first in range(0, len(members), 3):
            lines.append("<tr>")
            for name in members[first:first + 3]:
                low, high = check.Model(MODELS / f"{name}.glb").bounds()
                size = " x ".join(f"{round(b - a, 4):.2f}" for a, b in zip(low, high))
                lines.append(f'<td align="center" valign="bottom"><img src="{name}.gif" alt="{name} turning">'
                             f"<br><code>{name}</code><br>{size} m</td>")
            lines.append("</tr>")
        lines.append("</table>")
    return "\n".join(lines) + "\n"


def _write(name):
    data = draw(name)
    (OUT / f"{name}.gif").write_bytes(data)
    return name, len(data)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    parser.add_argument("names", nargs="*")
    parser.add_argument("--all", action="store_true")
    args = parser.parse_args()
    found = model_names()
    unknown = [name for name in args.names if name not in found]
    if unknown:
        sys.exit(f"There is no model called {', '.join(unknown)}. Build models with: python art/build.py")
    OUT.mkdir(parents=True, exist_ok=True)
    if not args.names:
        for path in OUT.glob("*.gif"):
            if path.stem not in found:
                path.unlink()
                print(f"removed {path.name}: there is no such model now")
    todo = [name for name in args.names or found if args.all or not up_to_date(name)]
    too_big = []
    if todo:
        with concurrent.futures.ProcessPoolExecutor() as pool:
            for name, size in pool.map(_write, todo):
                print(f"art/previews/{name}.gif: {size / 1024:.1f} KB")
                if size > limit(name):
                    too_big.append(name)
    (OUT / "README.md").write_text(gallery(found), encoding="utf-8", newline="\n")
    total = sum(path.stat().st_size for path in OUT.glob("*.gif"))
    print(f"{len(todo)} drawn, {len(found) - len(todo)} left as they were, {total / 1024:.0f} KB in all")
    if too_big:
        sys.exit(f"Over the size limit: {', '.join(too_big)}")


if __name__ == "__main__":
    main()
