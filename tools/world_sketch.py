"""Draw a whole seeded world as a map, to try out biome and island rules before they go into the game.

    python tools/world_sketch.py                     map and one island per biome, into out/
    python tools/world_sketch.py --seed 7 --out docs/design/img

This is a sketch of the method in docs/design/world.md, not the game's generator. The rules to keep when
porting it to game/world/: every answer comes from (seed, x, z) alone, and looks at nearby cells only.
"""
import argparse
import concurrent.futures
import functools
import math
import os
import pathlib
import struct
import sys
import zlib

WORLD_RADIUS = 4000.0
CELL = 520.0        # one possible island per square of this size
JITTER = 0.3        # how far an island strays from the middle of its square, as a share of the square
CHANNEL = 60.0      # open water always left between two islands
HOME_RADIUS = 1400.0
SEA_DEPTH = 24.0
SEABED_SLOPE = 0.35  # the same as IslandGenerator

# (share of islands, smallest radius, largest radius)
SIZES = {"islet": (0.35, 25.0, 45.0), "small": (0.40, 60.0, 100.0), "large": (0.25, 150.0, 250.0)}

# peak: height for each meter of radius. The rest are colors: beach, low ground, high ground, cliff.
BIOMES = {
    "home":   {"shape": "hill",    "peak": 0.22, "colors": ((214, 190, 134), (92, 146, 66), (128, 128, 130), (110, 104, 98))},
    "jungle": {"shape": "terrace", "peak": 0.30, "colors": ((196, 170, 112), (34, 92, 48), (62, 122, 52), (124, 108, 78))},
    "empire": {"shape": "bluff",   "peak": 0.20, "colors": ((226, 204, 156), (170, 164, 84), (190, 150, 96), (206, 186, 150))},
    "frozen": {"shape": "fjord",   "peak": 0.42, "colors": ((112, 116, 124), (124, 138, 128), (236, 242, 248), (78, 86, 100))},
    "south":  {"shape": "hill",    "peak": 0.10, "colors": ((226, 206, 160), (118, 160, 96), (150, 150, 140), (140, 130, 120))},
}
SEA_TINT = {"home": (30, 98, 142), "jungle": (24, 112, 118), "empire": (44, 112, 160),
            "frozen": (58, 88, 116), "south": (22, 72, 122)}


# ---- Chance and noise, from the seed and a place only ----

def chance(seed, *key):
    """A fixed random number from 0 up to 1 for this key."""
    value = seed & 0xFFFFFFFF
    for part in key:
        value = ((value ^ (part & 0xFFFFFFFF)) * 0x9E3779B1) & 0xFFFFFFFF
        value ^= value >> 15
        value = (value * 0x85EBCA6B) & 0xFFFFFFFF
        value ^= value >> 13
    return value / 4294967296.0


def smooth(low, high, value):
    t = min(1.0, max(0.0, (value - low) / (high - low)))
    return t * t * (3.0 - 2.0 * t)


def noise(seed, x, z, size, octaves=3):
    """Smooth noise, about -1 to 1. `size` is the width in meters of its biggest bumps."""
    total, strength, most = 0.0, 1.0, 0.0
    for octave in range(octaves):
        u, v = x / size, z / size
        i, j = math.floor(u), math.floor(v)
        a, b = smooth(0, 1, u - i), smooth(0, 1, v - j)
        near = chance(seed, octave, i, j) * (1 - a) + chance(seed, octave, i + 1, j) * a
        far = chance(seed, octave, i, j + 1) * (1 - a) + chance(seed, octave, i + 1, j + 1) * a
        total += strength * (2.0 * (near * (1 - b) + far * b) - 1.0)
        most += strength
        strength, size = strength / 2, size / 2
    return total / most


# ---- Layer 1: which sea is this? ----

def biome_at(seed, x, z):
    """North is -Z. The border is bent by noise so it doesn't look drawn with a ruler."""
    x += 260.0 * noise(seed + 1, x, z, 1300.0, 2)
    z += 260.0 * noise(seed + 2, x, z, 1300.0, 2)
    if math.hypot(x, z) < HOME_RADIUS:
        return "home"
    if abs(x) > abs(z):
        return "empire" if x > 0 else "jungle"
    return "south" if z > 0 else "frozen"


# ---- Layer 2: where are the islands, and how big? ----

@functools.lru_cache(maxsize=None)
def _wanted(seed, i, j):
    """The island this square would like: (x, z, radius), or None."""
    if (i, j) == (0, 0):
        return 0.0, 0.0, 170.0  # home base: always there, always roomy
    x = (i + JITTER * (2 * chance(seed, 10, i, j) - 1)) * CELL
    z = (j + JITTER * (2 * chance(seed, 11, i, j) - 1)) * CELL
    if math.hypot(x, z) > WORLD_RADIUS - 300 or chance(seed, 12, i, j) > 0.85:
        return None
    roll, size = chance(seed, 13, i, j), chance(seed, 14, i, j)
    for share, low, high in SIZES.values():
        if roll < share:
            return x, z, low + (high - low) * size
        roll -= share
    return x, z, high


@functools.lru_cache(maxsize=None)
def island(seed, i, j):
    """The island in this square as (x, z, radius, biome), or None. One island is all one biome."""
    own = _wanted(seed, i, j)
    if own is None:
        return None
    x, z, radius = own
    if (i, j) != (0, 0):
        # Shrink to leave a channel. Looking one square away is enough, because of JITTER.
        for di in (-1, 0, 1):
            for dj in (-1, 0, 1):
                other = _wanted(seed, i + di, j + dj) if di or dj else None
                if other:
                    room = math.hypot(other[0] - x, other[1] - z) - CHANNEL
                    room = room - other[2] if (i + di, j + dj) == (0, 0) else room / 2
                    radius = min(radius, room)
    return x, z, max(radius, 20.0), biome_at(seed, x, z)


def islands(seed):
    reach = math.ceil(WORLD_RADIUS / CELL)
    found = (island(seed, i, j) for i in range(-reach, reach + 1) for j in range(-reach, reach + 1))
    return [each for each in found if each]


# ---- Layer 3: the height of one column ----

def height(seed, x, z):
    """(meters above the sea, biome). Only the islands in the nearest squares can matter."""
    i, j = round(x / CELL), round(z / CELL)
    best, best_biome = -SEA_DEPTH, None
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            land = island(seed, i + di, j + dj)
            if land:
                here = _island_height(seed, land, x, z)
                if here > best:
                    best, best_biome = here, land[3]
    return best, best_biome or biome_at(seed, x, z)


def _island_height(seed, land, x, z):
    cx, cz, radius, biome = land
    away = math.hypot(x - cx, z - cz)
    if away > radius + SEA_DEPTH / SEABED_SLOPE:
        return -SEA_DEPTH
    rule = BIOMES[biome]
    shape, peak = rule["shape"], rule["peak"] * radius
    # Noise only ever eats into the radius, so the channel between islands stays open.
    bays = smooth(-0.55, 0.55, noise(seed + 3, x, z, max(radius * 0.8, 30.0)))
    inland = radius * (1.0 - 0.6 * bays) - away
    if shape == "fjord":  # long inlets that a longship can sail into
        cut = 1.0 - abs(noise(seed + 4, x, z, radius * 1.1, 2)) * 5.0
        inland -= max(0.0, cut) * radius * 0.45 * smooth(0.15, 0.7, away / radius)
    if inland <= 0.0:
        return max(inland * SEABED_SLOPE, -SEA_DEPTH)
    share = min(1.0, inland / (radius * 0.75))
    bumps = noise(seed + 5, x, z, 45.0)
    beach = min(inland * 0.2, 1.5)
    if shape == "terrace":  # flat steps with cliffs between: room for temples
        steps = 4
        level = min(1.0, max(0.0, share + 0.12 * noise(seed + 7, x, z, 70.0, 2))) * steps
        flat = (math.floor(level) + smooth(0.75, 1.0, level % 1.0)) / steps
        return beach + peak * flat + bumps
    if shape == "bluff":  # a gentle side to land on, a cliff on the other: room for a fort
        side = (x - cx) / radius
        rise = smooth(0.0, 0.18 + 0.7 * smooth(-0.2, 0.5, -side), share)
        return beach + peak * rise + bumps * 0.7
    if shape == "fjord":
        ridge = 1.0 - abs(noise(seed + 6, x, z, radius * 0.6))
        return beach + peak * smooth(0.0, 0.7, share) * (0.35 + 0.65 * ridge ** 3)
    return beach + peak * smooth(0.05, 1.0, share) * (1.0 + 0.25 * bumps) + bumps


# ---- Drawing ----

def color_at(seed, x, z, pixel):
    if math.hypot(x, z) > WORLD_RADIUS:
        return 16, 20, 30
    here, biome = height(seed, x, z)
    if here <= 0.0:
        depth = 0.72 + 0.6 * smooth(-10.0, 0.0, here)
        return tuple(min(255, int(c * depth)) for c in SEA_TINT[biome])
    beach, low, high, cliff = BIOMES[biome]["colors"]
    east, south = height(seed, x + pixel, z)[0], height(seed, x, z + pixel)[0]
    slope = max(abs(east - here), abs(south - here)) / pixel
    top = BIOMES[biome]["peak"] * 170.0
    color = beach if here < 1.8 else cliff if slope > 0.9 else high if here > top * 0.55 else low
    light = min(1.25, max(0.6, 1.0 + 0.25 * ((east - here) + (south - here)) / pixel))
    return tuple(min(255, int(c * light)) for c in color)


def write_png(path, rows):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    raw = b"".join(b"\0" + bytes(value for pixel in row for value in pixel) for row in rows)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", len(rows[0]), len(rows), 8, 2, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def draw_row(job):
    seed, cx, cz, width, pixels, v = job
    pixel = width / pixels
    start = -width / 2 + pixel / 2
    return [color_at(seed, cx + start + u * pixel, cz + start + v * pixel, pixel) for u in range(pixels)]


def draw(pool, seed, cx, cz, width, pixels):
    return pool.map(draw_row, [(seed, cx, cz, width, pixels, v) for v in range(pixels)], chunksize=8)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--out", type=pathlib.Path, default=pathlib.Path("out"))
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    found = islands(args.seed)
    for biome in BIOMES:
        sizes = sorted(land[2] for land in found if land[3] == biome)
        print(f"{biome}: {len(sizes)} islands, radius {sizes[0]:.0f}-{sizes[-1]:.0f} m" if sizes else f"{biome}: none")
    gaps = sorted(min(math.dist(a[:2], b[:2]) - a[2] - b[2] for b in found if b is not a) for a in found)
    print(f"shore to nearest shore: at least {gaps[0]:.0f} m, usually about {gaps[len(gaps) // 2]:.0f} m")
    # Leaves two cores free for whoever is using the PC.
    with concurrent.futures.ProcessPoolExecutor(max(1, (os.cpu_count() or 1) - 2)) as pool:
        whole = draw(pool, args.seed, 0, 0, 2 * WORLD_RADIUS, 640)
        # The biggest island of each main biome, side by side, at the same scale.
        panels = []
        for biome in ("home", "jungle", "empire", "frozen"):
            x, z, _, _ = max((land for land in found if land[3] == biome), key=lambda land: land[2])
            panels.append(draw(pool, args.seed, x, z, 560.0, 280))
        write_png(args.out / "world-map.png", list(whole))
        write_png(args.out / "biome-islands.png", [sum(row, []) for row in zip(*panels)])
    print(args.out / "world-map.png", args.out / "biome-islands.png")


if __name__ == "__main__":
    sys.exit(main())
