"""A fat slime. The game draws the part called "Jelly" see-through, so what it has swallowed shows inside."""
from voxel import Part, VoxelModel

JELLY = (150, 226, 62)
JELLY_LOW = (104, 184, 48)
JELLY_LIGHT = (208, 250, 128)
MOUTH = (34, 62, 30)
WHITE = (244, 240, 230)
BLACK = (24, 20, 22)
LEATHER = (168, 74, 38)
SOLE = (52, 32, 24)
GOLD = (236, 184, 64)

SIZE = 1 / 8
# How far it reaches sideways in each layer, from the bottom up.
LAYERS = (6.2, 7.2, 7.8, 8, 8, 8, 7.8, 7.4, 6.8, 6, 4.8, 3.2)


def _jelly():
    m = VoxelModel(SIZE)
    for y, reach in enumerate(LAYERS):
        color = JELLY_LOW if y < 5 else JELLY
        for x in range(-8, 8):
            for z in range(-8, 8):
                if abs(x + 0.5) ** 2.4 + abs(z + 0.5) ** 2.4 <= reach ** 2.4:
                    m.box(x, y, z, 1, 1, 1, color)
    # One patch of shine, high on its back.
    m.box(1, 11, 0, 2, 1, 1, JELLY_LIGHT)
    m.box(3, 10, 1, 1, 1, 2, JELLY_LIGHT)
    return m


def _face(jelly):
    m = VoxelModel(SIZE)
    # Eyes on top, like a frog's, so they stay above the water. They don't quite agree on where to look.
    for x, pupil_x, pupil_y in ((-6, -4, 11), (2, 3, 12)):
        m.box(x, 10, -7, 4, 5, 4, WHITE)
        for corner_x in (x, x + 3):
            for corner_y in (10, 14):
                m.clear(corner_x, corner_y, -7, 1, 1, 4)
        m.box(pupil_x, pupil_y, -7, 2, 2, 1, BLACK)
    # A wide grin, set into the front of the jelly.
    for x in range(-5, 5):
        y = 8 if x in (-5, 4) else 7
        z = min(k for i, j, k in jelly.voxels if (i, j) == (x, y))
        jelly.clear(x, y, z, 1, 1, 1)
        m.box(x, y, z, 1, 1, 1, WHITE if x in (-3, 1) else MOUTH)
    # Somebody's boot, floating upside down and sideways, so its outline shows from the front and the back.
    m.box(-3, 5, -1, 3, 3, 3, LEATHER)
    m.box(-3, 8, -1, 7, 2, 3, LEATHER)
    m.box(-3, 10, -1, 7, 1, 3, SOLE)
    m.box(-3, 6, -1, 3, 1, 3, GOLD)
    return m


def build():
    jelly = _jelly()
    face = _face(jelly)
    return Part("Slime", None, (0, 0, 0), [Part("Jelly", jelly), Part("Face", face)])
