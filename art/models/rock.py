"""Boulders on the same chunky 1/8 m grid as the palms."""
import math
import random

from voxel import Part, VoxelModel

STONE = [(122, 122, 126), (110, 110, 116), (132, 131, 132)]
STONE_TOP = (156, 154, 150)
STONE_LOW = (92, 92, 100)
MOSS = [(96, 128, 66), (84, 114, 60)]


def _rock(blobs, seed, moss):
    """`blobs` are (x, y, z, radius x, y, z) in voxels."""
    chance = random.Random(seed)
    tints = {}
    m = VoxelModel(1 / 8)
    filled = set()
    for bx, by, bz, rx, ry, rz in blobs:
        for x in range(math.floor(bx - rx), math.ceil(bx + rx)):
            for y in range(-3, math.ceil(by + ry)):
                for z in range(math.floor(bz - rz), math.ceil(bz + rz)):
                    # A higher power than 2 gives flat faces with rounded corners.
                    far = (abs((x + 0.5 - bx) / rx) ** 3 + abs((y + 0.5 - by) / ry) ** 3
                           + abs((z + 0.5 - bz) / rz) ** 3)
                    if far <= 1:
                        filled.add((x, y, z))
    for x, y, z in sorted(filled):
        patch = (x // 4, y // 3, z // 4)
        if patch not in tints:
            tints[patch] = (chance.choice(STONE), chance.random() < moss, chance.choice(MOSS))
        color, mossy, green = tints[patch]
        if y < 1:
            color = STONE_LOW
        if (x, y + 1, z) not in filled and y > 1:
            color = green if mossy else STONE_TOP
        m.box(x, y, z, 1, 1, 1, color)
    return Part("Rock", m)


def build_all():
    return {
        "rock_1": _rock([(0, 2, 0, 6, 6, 5), (4, 1, 2, 4, 4, 4)], seed=1, moss=0.2),
        "rock_2": _rock([(0, 4, 0, 8, 9, 7), (-6, 2, 3, 5, 5, 5), (5, 2, -3, 5, 6, 5)], seed=2, moss=0.35),
        "rock_3": _rock([(0, 6, 0, 7, 13, 6), (4, 3, 3, 6, 9, 5), (-5, 2, -2, 5, 5, 5)], seed=3, moss=0.3),
    }
