"""Small things to pick up. Each lies on the ground, about as big as it looks in the hand."""
from voxel import Part, VoxelModel

WOOD = [(158, 138, 112), (142, 122, 98), (172, 152, 126)]
HANDLE = [(136, 92, 54), (122, 80, 46)]
STONE = [(128, 130, 136), (112, 114, 120), (144, 146, 150)]
HIDE = [(150, 104, 66), (138, 94, 58)]
HIDE_EDGE = (198, 166, 124)
ROPE = (196, 172, 120)
HUSK = [(98, 66, 40), (84, 56, 34)]
EYE = (40, 26, 18)
GLASS = [(46, 84, 52), (56, 98, 62)]
LABEL = (222, 204, 160)
CORK = (188, 142, 92)
GRIP = [(58, 42, 34), (70, 52, 42)]
STEEL = (158, 164, 172)
STEEL_EDGE = (214, 220, 226)
IRON = [(74, 76, 84), (92, 95, 104)]
GOLD = [(236, 184, 64), (204, 150, 48)]
BORE = (28, 26, 30)
SAND = [(194, 168, 115), (180, 154, 102), (208, 184, 132)]
SHELL = (240, 226, 206)
DIRT = [(102, 74, 48), (90, 64, 42), (116, 86, 58)]
GRASS = (74, 117, 48)


def _blob(m, low, high, colors):
    """A rounded lump: a box without its corners and edges."""
    for x in range(low[0], high[0]):
        for y in range(low[1], high[1]):
            for z in range(low[2], high[2]):
                ends = sum(v in (a, b - 1) for v, a, b in zip((x, y, z), low, high))
                if ends < 2:
                    m.box(x, y, z, 1, 1, 1, colors[(x * 5 + y * 3 + z * 7) % len(colors)])


def _driftwood():
    m = VoxelModel(1 / 16)
    for x in range(-7, 7):
        bend = 1 if x > 2 else 0
        m.box(x, 0, bend - 1, 1, 2, 2, WOOD[x * 5 % 3])
    m.box(-3, 2, -1, 1, 2, 1, WOOD[1])
    m.box(-4, 3, -1, 1, 1, 1, WOOD[0])
    m.box(1, 0, -3, 1, 1, 2, WOOD[1])
    return m


def _stone():
    m = VoxelModel(1 / 16)
    _blob(m, (-3, 0, -3), (3, 4, 2), STONE)
    m.box(-2, 0, -2, 4, 1, 3, STONE[1])
    return m


def _hide():
    m = VoxelModel(1 / 16)
    for x in range(-5, 5):
        for z in range(-4, 4):
            m.box(x, 0, z, 1, 1, 1, HIDE_EDGE if x in (-5, 4) or z in (-4, 3) else HIDE[(x * 3 + z) % 5 == 0])
    for x in (-6, 5):  # legs
        for z in (-4, 2):
            m.box(x, 0, z, 1, 1, 2, HIDE_EDGE)
    m.box(-1, 0, -6, 2, 1, 2, HIDE[1])
    return m


def _stone_axe():
    m = VoxelModel(1 / 16)
    for x in range(-7, 6):
        m.box(x, 0, 0, 1, 1, 1, HANDLE[x % 2])
    m.box(2, 0, -4, 3, 1, 4, STONE[0])
    m.box(1, 0, -5, 5, 1, 2, STONE[2])
    m.box(2, 0, 1, 3, 1, 1, STONE[1])
    m.box(3, 1, 0, 1, 1, 1, ROPE)
    m.box(2, 1, -1, 3, 1, 1, ROPE)
    return m


def _heap(colors, bits):
    """A small mound, with odd bits sticking out of it."""
    m = VoxelModel(1 / 16)
    for y, half in enumerate((4, 3, 2)):
        for x in range(-half, half):
            for z in range(-half, half):
                if y == 2 or not (x in (-half, half - 1) and z in (-half, half - 1)):
                    m.box(x, y, z, 1, 1, 1, colors[(x * 5 + y * 3 + z * 7) % len(colors)])
    for x, y, z, color in bits:
        m.box(x, y, z, 1, 1, 1, color)
    return m


def _sand():
    return _heap(SAND, [(0, 3, -1, SHELL), (-1, 3, -1, SHELL), (2, 1, -3, SHELL)])


def _dirt():
    return _heap(DIRT, [(0, 3, 0, GRASS), (-1, 3, 0, GRASS), (-1, 4, 0, GRASS), (2, 2, -1, GRASS), (-3, 2, 1, STONE[0])])


def _shovel():
    """The blade points to +X."""
    m = VoxelModel(1 / 16)
    m.box(-12, 0, -3, 1, 2, 6, HANDLE[1])  # crossbar
    m.box(-11, 0, -1, 14, 2, 2, HANDLE[0])
    for x in (-9, -4):
        m.box(x, 0, -1, 1, 2, 2, ROPE)
    m.box(2, 0, -1, 2, 3, 2, IRON[0])  # socket
    for x in range(4, 13):  # the blade, narrowing to a point
        half = 4 if x < 9 else 13 - x
        m.box(x, 0, -half, 1, 1, half * 2, IRON[1] if x < 10 else STEEL)
        if x < 9:  # turned-up sides
            m.box(x, 1, -half, 1, 1, 1, IRON[0])
            m.box(x, 1, half - 1, 1, 1, 1, IRON[0])
    m.box(4, 1, -1, 4, 1, 2, IRON[0])
    return m


def _club():
    m = VoxelModel(1 / 16)
    for x in range(-7, 7):
        half = 1 if x < 0 else 2
        color = ROPE if x in (-6, -5) else HANDLE[x // 2 % 2]
        m.box(x, 0, -half, 1, half * 2, half * 2, color)
    for x, z in ((2, -3), (5, 2), (4, -3)):  # studs
        m.box(x, 1, z, 1, 1, 1, STONE[2])
    m.box(3, 4, 0, 1, 1, 1, STONE[2])
    return m


def _kitchen_knife():
    m = VoxelModel(1 / 16)
    m.box(-6, 0, 0, 5, 1, 1, GRIP[0])
    m.box(-6, 0, -1, 1, 1, 1, GRIP[1])  # hooks under the hand
    for x in range(-1, 6):  # the blade narrows to a point at its back
        edge = -2 if x < 3 else -1 if x < 5 else 0
        m.box(x, 0, edge, 1, 1, 1 - edge, STEEL)
        m.box(x, 0, edge, 1, 1, 1, STEEL_EDGE)
    return m


def _blunderbuss():
    """Lies on its side: the muzzle points to +X and the trigger to -Z."""
    m = VoxelModel(1 / 16)
    for x, low in ((-8, -3), (-7, -3), (-6, -2)):  # butt
        m.box(x, 0, low, 1, 3, 1 - low, HANDLE[1] if x == -8 else HANDLE[0])
    m.box(-5, 1, -1, 2, 2, 2, HANDLE[0])
    m.box(-3, 1, -1, 6, 2, 2, HANDLE[0])
    m.box(-3, 1, 1, 8, 2, 2, GOLD[0])  # barrel
    m.box(0, 1, 1, 1, 2, 2, GOLD[1])
    m.box(-2, 1, -2, 1, 2, 1, IRON[0])  # trigger
    m.box(-3, 3, 0, 3, 1, 1, IRON[0])  # lock and hammer
    m.box(-2, 3, 1, 1, 1, 2, IRON[1])
    m.box(5, 0, 1, 1, 4, 2, GOLD[0])  # the bell opens in two steps
    m.box(5, 1, 0, 1, 2, 4, GOLD[0])
    m.box(6, 0, 0, 2, 4, 4, GOLD[0])
    m.box(7, 0, 0, 1, 4, 4, GOLD[1])
    m.clear(7, 1, 1, 1, 2, 2)
    m.box(6, 1, 1, 1, 2, 2, BORE)
    return m


def _grenade_launcher():
    """Lies on its side: the muzzle points to +X and the grip to -Z."""
    m = VoxelModel(1 / 16)
    m.box(-8, 1, -2, 1, 3, 4, GOLD[1])  # butt plate
    m.box(-7, 1, -1, 3, 3, 3, HANDLE[0])
    m.box(-4, 1, 0, 2, 3, 2, IRON[1])
    m.box(-3, 2, -3, 1, 1, 3, HANDLE[1])  # grip
    for x in range(-2, 2):  # drum
        for y in range(5):
            for z in range(-1, 4):
                if (y in (0, 4)) + (z in (-1, 3)) < 2:
                    m.box(x, y, z, 1, 1, 1, GOLD[0] if x == -1 else IRON[0])
    m.box(2, 1, 0, 6, 3, 3, IRON[1])  # barrel
    m.box(4, 2, -2, 1, 1, 2, HANDLE[1])  # front grip
    m.box(7, 1, 0, 1, 3, 3, GOLD[1])
    m.box(7, 2, 1, 1, 1, 1, BORE)
    return m


def _coconut():
    m = VoxelModel(1 / 16)
    _blob(m, (-3, 0, -3), (3, 5, 3), HUSK)
    for x, y in ((-1, 3), (1, 3), (0, 1)):
        m.box(x, y, -3, 1, 1, 1, EYE)
    return m


def _rum():
    m = VoxelModel(1 / 16)
    for y in range(6):
        for x in range(-2, 2):
            for z in range(-2, 2):
                if y < 5 or (x in (-1, 0) and z in (-1, 0)):
                    m.box(x, y, z, 1, 1, 1, LABEL if y in (2, 3) else GLASS[(x + y) % 2])
    m.box(-1, 6, -1, 2, 1, 2, GLASS[1])
    m.box(-1, 7, -1, 2, 1, 2, CORK)
    return m


def build_all():
    makers = {"driftwood": _driftwood, "stone": _stone, "sand": _sand, "dirt": _dirt, "shovel": _shovel, "hide": _hide, "stone_axe": _stone_axe,
              "kitchen_knife": _kitchen_knife, "club": _club,
              "blunderbuss": _blunderbuss, "grenade_launcher": _grenade_launcher,
              "coconut": _coconut, "rum": _rum}
    return {f"item_{name}": Part("Item", make()) for name, make in makers.items()}
