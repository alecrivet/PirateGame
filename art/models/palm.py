"""Palm trees, on a chunkier 1/8 m grid because they are seen from far away."""
import math
import random

from voxel import Part, VoxelModel

BARK = [(148, 108, 68), (128, 90, 54)]
RING = (104, 72, 44)
LEAF = [(58, 132, 58), (72, 150, 62), (92, 168, 70)]
LEAF_DEAD = (166, 142, 74)
COCONUT = (92, 58, 36)

SIZE = 1 / 8


def _palm(height, lean, fronds, reach, seed):
    """`height` is the top of the trunk in voxels; `lean` how far it bends toward +X."""
    chance = random.Random(seed)
    m = VoxelModel(SIZE)

    def center(y):
        return round(lean * (max(y, 0) / height) ** 1.8)

    for y in range(-4, height):  # starts underground so slopes show no gap
        wide = 5 if y < 3 else 4 if y < height * 0.45 else 3
        color = RING if y % 5 == 0 else BARK[y // 5 % 2]
        m.box(center(y) - wide // 2, y, -(wide // 2), wide, 1, wide, color)
    top_x = center(height)
    for x, y, z in ((-3, -3, -1), (1, -4, -3), (0, -3, 2)):
        m.box(top_x + x, height + y, z, 2, 2, 2, COCONUT)
    for index in range(fronds):
        angle = math.tau * index / fronds + chance.uniform(-0.15, 0.15)
        _frond(m, top_x, height, angle, reach + chance.randint(-2, 2), index, chance)
    m.box(top_x - 1, height, -1, 3, 2, 3, LEAF[2])
    return Part("Palm", m)


def _frond(m, x0, y0, angle, reach, index, chance):
    dx, dz = math.cos(angle), math.sin(angle)
    droop = chance.uniform(0.85, 1.15)
    above = y0
    for half_step in range(reach * 2 + 1):
        out = half_step / 2
        t = out / reach
        y = y0 + round(4.5 * math.sin(min(t * 2.2, 1.6)) - 11 * droop * t ** 2.6)
        # Widest a third of the way out, with a notched edge that reads as separate leaves.
        half = 2.4 * math.sin(math.pi * min(1, 0.18 + t * 0.85)) + 0.3
        if int(out) % 3 == 2:
            half = max(half - 1, 0.3)
        side = -half
        while side <= half:
            x, z = x0 + dx * out - dz * side, dz * out + dx * side
            fold = 1 if abs(side) > 1.4 else 0
            shade = LEAF[2] if abs(side) < 0.5 else LEAF[index % 2]
            # Reach up to the previous step, so steep tips stay in one piece.
            tall = max(1, above - y)
            m.box(math.floor(x + 0.5), y - fold, math.floor(z + 0.5), 1, tall, 1, shade)
            side += 0.5
        above = y


def build_all():
    return {
        "palm_1": _palm(height=46, lean=9, fronds=8, reach=17, seed=1),
        "palm_2": _palm(height=36, lean=-5, fronds=7, reach=15, seed=2),
        "palm_3": _palm(height=54, lean=14, fronds=9, reach=18, seed=3),
    }
