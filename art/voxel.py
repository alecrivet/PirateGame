"""Building blocks for voxel models.

Models face -Z with Y up. All parts of a model are drawn in one shared space, so a hand is drawn
where the hand is; `Part.pivot` says which point of that space, in meters, the part turns around.
"""
from dataclasses import dataclass, field
from typing import Optional


@dataclass(frozen=True)
class Face:
    corners: tuple  # four (x, y, z) in voxels, counterclockwise seen from outside
    normal: tuple
    color: tuple

    def area(self):
        size = [max(c[i] for c in self.corners) - min(c[i] for c in self.corners) for i in range(3)]
        return max(size[0] * size[1], size[1] * size[2], size[0] * size[2])


class VoxelModel:
    """Colored cubes on a grid. Positions and sizes are whole voxels; colors are sRGB 0-255."""

    def __init__(self, voxel_size):
        self.voxel_size = voxel_size
        self.voxels = {}

    def box(self, x, y, z, w, h, d, color):
        for i in range(x, x + w):
            for j in range(y, y + h):
                for k in range(z, z + d):
                    self.voxels[i, j, k] = color

    def clear(self, x, y, z, w, h, d):
        for i in range(x, x + w):
            for j in range(y, y + h):
                for k in range(z, z + d):
                    self.voxels.pop((i, j, k), None)

    def bounds(self):
        """Lowest and highest corner in meters."""
        low = tuple(min(v[i] for v in self.voxels) * self.voxel_size for i in range(3))
        high = tuple((max(v[i] for v in self.voxels) + 1) * self.voxel_size for i in range(3))
        return low, high

    def faces(self, merge=True):
        """The visible faces. Merging joins neighbors of one color into bigger rectangles."""
        layers = {}
        for cell, color in self.voxels.items():
            for axis in range(3):
                for sign in (-1, 1):
                    beside = list(cell)
                    beside[axis] += sign
                    if tuple(beside) not in self.voxels:
                        u, v = cell[(axis + 1) % 3], cell[(axis + 2) % 3]
                        layers.setdefault((axis, sign, cell[axis]), {})[v, u] = color
        faces = []
        for (axis, sign, level), cells in sorted(layers.items()):
            for v, u in sorted(cells):
                color = cells.get((v, u))
                if color is None:
                    continue
                wide = tall = 1
                if merge:
                    while cells.get((v, u + wide)) == color:
                        wide += 1
                    while all(cells.get((v + tall, u + i)) == color for i in range(wide)):
                        tall += 1
                for j in range(tall):
                    for i in range(wide):
                        cells[v + j, u + i] = None
                faces.append(_face(axis, sign, level, u, v, wide, tall, color))
        return faces


def _face(axis, sign, level, u, v, wide, tall, color):
    # u, v and the axis follow x -> y -> z -> x, so this order is counterclockwise from +axis.
    spots = [(u, v), (u + wide, v), (u + wide, v + tall), (u, v + tall)]
    if sign < 0:
        spots.reverse()
    corners = []
    for a, b in spots:
        corner = [0, 0, 0]
        corner[axis] = level + (sign > 0)
        corner[(axis + 1) % 3] = a
        corner[(axis + 2) % 3] = b
        corners.append(tuple(corner))
    normal = [0, 0, 0]
    normal[axis] = sign
    return Face(tuple(corners), tuple(normal), color)


@dataclass
class Part:
    """A named piece that can move on its own. Use `model=None` for a plain group."""
    name: str
    model: Optional[VoxelModel]
    pivot: tuple = (0, 0, 0)
    children: list = field(default_factory=list)

    def walk(self):
        yield self
        for child in self.children:
            yield from child.walk()
