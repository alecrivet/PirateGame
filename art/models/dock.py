"""A wooden dock. It starts at the shore (z = 0), runs 16 m toward -Z, and its top is at y = 0."""
from voxel import Part, VoxelModel

PLANKS = [(172, 128, 82), (160, 116, 72), (182, 138, 92), (150, 108, 68)]
GROOVE = (104, 72, 44)
BEAM = (112, 74, 44)
POST = (96, 64, 40)
POST_WET = (62, 52, 42)
POST_CUT = (190, 146, 96)
ROPE = (206, 180, 128)
BRASS = (232, 180, 62)
BRASS_DARK = (188, 134, 40)
IRON = (66, 64, 72)

POST_ROWS = (-6, -66, -126, -186, -250)


def _post(m, x, z, top):
    m.box(x, -96, z, 6, 96 + top, 6, POST)
    m.box(x, -96, z, 6, 88, 6, POST_WET)
    if top > 0:
        m.box(x, top - 1, z, 6, 1, 6, POST_CUT)
        m.box(x, top - 5, z, 6, 2, 6, ROPE)


def _bell(m):
    """Hangs from a bracket at x = 1.6, z = -14, facing whoever walks out to the sea end."""
    x, z = 26, -224
    m.box(x - 1, 0, z - 9, 3, 30, 3, POST)
    m.box(x - 1, 30, z - 10, 3, 2, 12, BEAM)
    m.box(x - 1, 24, z - 6, 3, 2, 2, BEAM)
    m.box(x - 1, 26, z - 5, 3, 2, 2, BEAM)
    m.box(x - 1, 28, z - 4, 3, 2, 2, BEAM)
    m.box(x, 28, z, 1, 2, 1, IRON)
    m.box(x - 1, 26, z - 1, 3, 2, 3, BRASS)
    m.box(x - 2, 21, z - 2, 5, 5, 5, BRASS)
    m.box(x - 3, 19, z - 3, 7, 2, 7, BRASS_DARK)
    m.box(x, 14, z, 1, 5, 1, ROPE)
    m.box(x - 1, 13, z - 1, 3, 1, 3, ROPE)


def build():
    m = VoxelModel(1 / 16)
    for row in range(43):
        z = -6 * (row + 1)
        depth = 6
        if z < -256:
            z, depth = -256, 4
        short = 1 if row % 5 in (1, 3) else 0
        m.box(-32 + short, -2, z, 64 - 2 * short, 2, depth, PLANKS[row * 5 % 4])
        m.box(-32 + short, -2, z, 64 - 2 * short, 2, 1, GROOVE)
    for x in (-28, -2, 24):
        m.box(x, -6, -256, 4, 4, 256, BEAM)
    for z in POST_ROWS:
        # Only the end posts rise above the planks, so ships can be boarded along the sides.
        top = 10 if z in (POST_ROWS[0], POST_ROWS[-1]) else -2
        m.box(-32, -11, z + 1, 64, 5, 4, BEAM)
        for x in (-32, 26):
            _post(m, x, z, top)
    _bell(m)
    return Part("Dock", m)
