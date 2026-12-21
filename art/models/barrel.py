"""A barrel about 1 m tall, standing on its end."""
import math

from voxel import Part, VoxelModel

STAVES = [(150, 98, 56), (136, 86, 48), (162, 108, 64)]
IRON = (74, 74, 82)
IRON_LIGHT = (96, 96, 106)
LID = (176, 124, 76)
LID_DARK = (150, 102, 60)

HEIGHT = 16


def build():
    m = VoxelModel(1 / 16)
    for y in range(HEIGHT):
        middle = (HEIGHT - 1) / 2
        radius = 6.9 - 1.4 * (abs(y - middle) / middle) ** 2
        hoop = y in (2, 3, 12, 13)
        for x in range(-8, 8):
            for z in range(-8, 8):
                away = math.hypot(x + 0.5, z + 0.5)
                if away > radius + (0.35 if hoop else 0):
                    continue
                if y == HEIGHT - 1 and away < radius - 1.2:
                    continue  # the lid sits a little below the rim
                stave = int((math.atan2(z + 0.5, x + 0.5) + math.pi) / math.tau * 18)
                color = STAVES[stave * 7 % 3]
                if hoop:
                    color = IRON_LIGHT if y in (3, 13) else IRON
                elif y == HEIGHT - 2 and away < radius - 1.2:
                    color = LID if x // 3 % 2 else LID_DARK
                m.box(x, y, z, 1, 1, 1, color)
    m.box(-1, HEIGHT - 2, 2, 2, 1, 2, IRON)
    return Part("Barrel", m)
