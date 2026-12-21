"""The player. The coat is pure magenta (and darker magentas) so the game can recolor it."""
from voxel import Part, VoxelModel

COAT = (255, 0, 255)
COAT_SHADE = (205, 0, 205)
COAT_DARK = (150, 0, 150)
SKIN = (226, 168, 124)
SKIN_SHADE = (202, 140, 98)
BEARD = (92, 54, 30)
SHIRT = (238, 228, 204)
TROUSERS = (70, 66, 82)
TROUSERS_SHADE = (54, 50, 64)
BOOT = (62, 40, 28)
BOOT_SHADE = (46, 30, 22)
BOOT_CUFF = (104, 68, 44)
LEATHER = (84, 50, 30)
GOLD = (240, 190, 60)
HAT = (44, 38, 44)
HAT_LIGHT = (62, 54, 62)
WHITE = (244, 240, 230)
BLACK = (24, 20, 22)

SIZE = 1 / 16


def _head():
    m = VoxelModel(SIZE)
    m.box(-4, 20, -4, 8, 7, 8, SKIN)
    # Hair down the back and sides, and a full beard.
    m.box(-4, 21, 0, 8, 5, 4, BEARD)
    m.box(-4, 20, -4, 8, 2, 5, BEARD)
    m.box(-4, 22, -2, 8, 1, 3, BEARD)
    m.box(-1, 21, -4, 2, 1, 1, SKIN_SHADE)
    m.box(-3, 22, -5, 6, 1, 1, BEARD)
    m.box(-1, 23, -5, 2, 1, 1, SKIN_SHADE)
    # One eye open, one under a patch.
    m.box(-3, 24, -4, 1, 1, 1, WHITE)
    m.box(-2, 24, -4, 1, 1, 1, BLACK)
    m.box(1, 23, -4, 2, 2, 1, BLACK)
    m.box(-4, 25, -4, 8, 1, 8, BLACK)
    # Tricorn: a brim with a point at the front, turned up along its three sides.
    m.box(-5, 26, -4, 10, 1, 9, HAT)
    m.box(-4, 26, -5, 8, 1, 1, HAT)
    m.box(-2, 26, -6, 4, 1, 1, HAT)
    m.box(-4, 27, 4, 8, 1, 1, HAT_LIGHT)
    m.box(-4, 28, 4, 8, 1, 1, GOLD)
    for side in (-1, 1):
        def edge(x, y, z, depth, color):
            m.box(x if side > 0 else -x - 1, y, z, 1, 1, depth, color)
        edge(4, 27, -2, 7, HAT_LIGHT)
        edge(4, 28, -1, 6, GOLD)
        edge(3, 27, -4, 2, HAT_LIGHT)
        edge(3, 28, -3, 2, GOLD)
        edge(2, 27, -5, 1, HAT_LIGHT)
        edge(2, 28, -4, 1, GOLD)
        edge(1, 27, -5, 1, GOLD)
    m.box(-3, 27, -3, 6, 2, 6, HAT)
    m.box(-1, 27, -5, 2, 1, 1, WHITE)
    m.box(-1, 28, -4, 2, 1, 1, WHITE)
    return m


def _body():
    m = VoxelModel(SIZE)
    m.box(-3, 10, -2, 6, 10, 4, COAT)
    m.box(-3, 10, 1, 1, 10, 1, COAT_SHADE)
    m.box(2, 10, 1, 1, 10, 1, COAT_SHADE)
    m.box(-1, 10, 1, 2, 5, 1, COAT_DARK)
    # Open front over a shirt, with lapels and buttons.
    m.box(-1, 12, -2, 2, 8, 1, SHIRT)
    m.box(-2, 14, -2, 1, 6, 1, COAT_DARK)
    m.box(1, 14, -2, 1, 6, 1, COAT_DARK)
    for y in (13, 15, 17):
        m.box(2, y, -2, 1, 1, 1, GOLD)
        m.box(-3, y, -2, 1, 1, 1, GOLD)
    m.box(-3, 11, -2, 6, 1, 4, LEATHER)
    m.box(-1, 11, -3, 2, 1, 1, GOLD)
    m.box(-3, 19, -2, 6, 1, 4, COAT_SHADE)
    m.box(-1, 19, -2, 2, 1, 1, SHIRT)
    return m


def _arm(left):
    m = VoxelModel(SIZE)
    x = -5 if left else 3
    m.box(x, 10, -1, 2, 2, 3, SKIN)
    m.box(x, 12, -2, 2, 8, 4, COAT)
    m.box(x, 12, -2, 2, 2, 4, COAT_DARK)
    m.box(x, 14, -2, 2, 1, 4, GOLD)
    m.box(x, 19, -2, 2, 1, 4, COAT_SHADE)
    return m


def _leg(left):
    m = VoxelModel(SIZE)
    x = -3 if left else 0
    outer = -3 if left else 2
    m.box(x, 4, -2, 3, 6, 4, TROUSERS)
    m.box(x, 0, -2, 3, 5, 4, BOOT)
    m.box(x, 0, -3, 3, 2, 1, BOOT)
    m.box(x, 4, -2, 3, 1, 4, BOOT_CUFF)
    # A darker inner side keeps the legs apart to the eye.
    inner = -1 if left else 0
    m.box(inner, 0, -3, 1, 4, 5, BOOT_SHADE)
    m.clear(inner, 2, -3, 1, 2, 1)
    m.box(inner, 5, -2, 1, 5, 4, TROUSERS_SHADE)
    # Coat tails hang over the hips and swing with the leg.
    m.box(outer, 6, -2, 1, 4, 4, COAT)
    m.box(x, 6, 1, 3, 4, 1, COAT)
    m.box(outer, 6, -2, 1, 1, 4, COAT_DARK)
    m.box(x, 6, 1, 3, 1, 1, COAT_DARK)
    return m


def build():
    hip = 10 * SIZE
    shoulder = 18 * SIZE
    body = Part("Body", _body(), (0, hip, 0), [
        Part("Head", _head(), (0, 20 * SIZE, 0)),
        Part("ArmL", _arm(True), (-4 * SIZE, shoulder, 0)),
        Part("ArmR", _arm(False), (4 * SIZE, shoulder, 0)),
    ])
    return Part("Pirate", None, (0, 0, 0), [
        body,
        Part("LegL", _leg(True), (-1.5 * SIZE, hip, 0)),
        Part("LegR", _leg(False), (1.5 * SIZE, hip, 0)),
    ])
