"""A 1 m cargo crate with a framed, cross-braced plank on each side."""
from voxel import Part, VoxelModel

PLANKS = [(178, 130, 80), (166, 118, 70), (188, 140, 88)]
FRAME = (120, 78, 44)
BRACE = (136, 90, 52)
NAIL = (70, 68, 74)

N = 16


def _color(a, b):
    """What to paint at a spot on a side, or None where the panel is set back."""
    if (a in (1, N - 2)) and (b in (1, N - 2)):
        return NAIL
    if a < 2 or b < 2 or a >= N - 2 or b >= N - 2:
        return FRAME
    if abs(a - b) <= 1:
        return BRACE
    return None


def build():
    m = VoxelModel(1 / 16)
    for a in range(1, N - 1):
        for b in range(1, N - 1):
            for c in range(1, N - 1):
                m.box(a - 8, b, c - 8, 1, 1, 1, PLANKS[(b - 2) // 4 % 3])
    for a in range(N):
        for b in range(N):
            color = _color(a, b)
            if color:
                for near in (0, N - 1):
                    m.box(a - 8, b, near - 8, 1, 1, 1, color)
                    m.box(near - 8, b, a - 8, 1, 1, 1, color)
                    m.box(a - 8, near, b - 8, 1, 1, 1, color)
    return Part("Crate", m)
