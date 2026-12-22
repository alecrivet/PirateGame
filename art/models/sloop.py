"""The sloop, and the collision layout that goes with it.

The hull, rigging and sail use 1/4 m voxels. The wheel and anchor use 1/8 m, because at 1/4 m they
turn into lumps. Everything solid comes from the same tables the art is drawn from, so collision
always matches what players see.
"""
from voxel import Part, VoxelModel

V = 0.25
FINE = 0.125
DECK = 6  # voxel row players stand on: 1.5 m

DECK_WOOD = [(196, 152, 98), (184, 140, 88), (204, 162, 108)]
PLANK = [(142, 88, 50), (128, 78, 44), (152, 98, 58)]
BULWARK = [(164, 106, 62), (150, 95, 54)]
DARK = (80, 50, 32)
TRIM_RED = (158, 42, 36)
GOLD = (236, 184, 64)
CREAM = (222, 206, 172)
BOTTOM = [(60, 66, 64), (52, 58, 58)]
MAST = (150, 104, 62)
MAST_BAND = (92, 62, 40)
ROPE = (112, 88, 60)
CANVAS = [(238, 228, 202), (228, 216, 188)]
CANVAS_HEM = (158, 42, 36)
BLACK = (34, 30, 34)
BONE = (240, 236, 224)
IRON = (62, 64, 74)
IRON_LIGHT = (88, 90, 102)
GLOW = (255, 214, 112)

# Half-width of the deck in voxels, one entry per row from the bow (z = -28) to the stern (z = 28).
# It changes by one at a time so the rail never has a hole.
HALF_WIDTHS = ([2, 3, 4, 5] + [6] * 2 + [7] * 2 + [8] * 3 + [9] * 5 + [10] * 26 + [9] * 8 + [8] * 6)
FRONT, BACK = -28, 28

# For each layer below the deck: how much narrower it is, and how far the bow and stern are cut back.
LAYERS = {5: (0, 0, 0), 4: (0, 0, 0), 3: (1, 0, 0), 2: (1, 1, 0), 1: (1, 1, 0), 0: (1, 2, 0),
          -1: (1, 2, 1), -2: (2, 3, 2), -3: (3, 4, 3), -4: (4, 5, 4), -5: (6, 7, 4), -6: (8, 9, 4)}

GATE = (-3, 3)  # rows left open amidships for boarding
STERN_GAP = 3  # half-width of the opening above the ladder
MAST_AT = (-1, -7, 2, 2)  # x, z, width, depth
MAST_TOP = 60
WHEEL_STAND = (-1, 11, 2, 1)
YARD = 44

SKULL = """
....XXXXXXXX....
...XXXXXXXXXX...
..XXXXXXXXXXXX..
..XXXXXXXXXXXX..
..XX...XX...XX..
..XX...XX...XX..
..XXX.XXXX.XXX..
...XXXX..XXXX...
....XXXXXXXX....
.....X.XX.X.....
XX...X.XX.X...XX
XXXX........XXXX
..XXXXX..XXXXX..
.....XXXXXX.....
..XXXXX..XXXXX..
XXXX........XXXX
XX............XX
""".split()

FLAG = """
KKKKKKKKKKKK
KKKKXXXXKKKK
KKKXXXXXXKKK
KKKXKXXKXKKK
KKKKXXXXKKKK
KXXKKKKKKXXK
KKKXXXXXXKKK
KXXKKKKKKXXK
KKKKKKKKKKKK
""".split()


def _half(z):
    return HALF_WIDTHS[z - FRONT]


def _rail_height(half, z):
    """Rails are 1 m, sweeping up a little at the bow and stern."""
    if z < 0:
        return 6 if half <= 5 else 5 if half <= 7 else 4
    return 5 if half == 8 else 4


def _runs():
    """Stretches of deck with one width: (half-width, first row, row after the last)."""
    runs, start = [], FRONT
    for z in range(FRONT + 1, BACK + 1):
        if z == BACK or _half(z) != _half(start):
            runs.append((_half(start), start, z))
            start = z
    return runs


def _hull_half(y, z):
    """Half-width of the hull in one layer, or 0 where there is none."""
    narrower, bow_cut, stern_cut = LAYERS[y]
    if z - bow_cut < FRONT or z >= BACK - stern_cut:
        return 0
    half = _half(z - bow_cut) - narrower
    if y < 0 and z > 10:
        half -= (z - 10) * -y // 24  # tuck the stern in below the water
    return max(half, 1)


def _hull_color(x, y, z):
    if y <= -2:
        return BOTTOM[(y + z // 9) % 2]
    if y == -1:
        return CREAM
    if y == 4:
        return TRIM_RED
    if y == 5:
        return DARK
    return PLANK[(y * 2 + (z + y * 5) // 8) % 3]


def _draw_hull(m):
    for y in LAYERS:
        for z in range(FRONT, BACK):
            half = _hull_half(y, z)
            for x in range(-half, half):
                m.box(x, y, z, 1, 1, 1, _hull_color(x, y, z))
    for z in range(FRONT + 1, BACK - 1):
        half = _half(z) - 1
        for x in range(-half, half):
            m.box(x, DECK - 1, z, 1, 1, 1, DECK_WOOD[(x * 2 + (z + x * 5) // 11) % 3])
    # A flush hatch, so there is nothing to trip over.
    m.box(-3, DECK - 1, 1, 6, 1, 7, DARK)
    for x in range(-2, 2):
        for z in range(2, 7):
            m.box(x, DECK - 1, z, 1, 1, 1, BLACK if (x + z) % 2 else PLANK[0])
    for z in (-11, -5, 4, 10):  # gun ports, closed for now
        for side in (-1, 1):
            x = _hull_half(2, z) - 1 if side > 0 else -_hull_half(2, z)
            m.box(x, 1, z, 1, 2, 2, TRIM_RED)
            m.box(x, 3, z, 1, 1, 2, DARK)


def _draw_rails(m):
    for z in range(FRONT, BACK):
        half = _half(z)
        height = _rail_height(half, z)
        for side in (-1, 1):
            if GATE[0] <= z < GATE[1]:
                continue
            x = half - 1 if side > 0 else -half
            m.box(x, DECK, z, 1, height - 2, 1, BULWARK[(z // 7) % 2])
            if z % 3 == 0 or z < -21 or z in (GATE[0] - 1, GATE[1]):
                m.box(x, DECK + height - 2, z, 1, 1, 1, DARK)
            m.box(x, DECK + height - 1, z, 1, 1, 1, DARK)
    front, back = _half(FRONT), _half(BACK - 1)
    tall = _rail_height(front, FRONT)
    m.box(-front, DECK, FRONT, 2 * front, tall - 1, 1, BULWARK[0])
    m.box(-front, DECK + tall - 1, FRONT, 2 * front, 1, 1, DARK)
    tall = _rail_height(back, BACK - 1)
    for x in (-back, STERN_GAP):
        m.box(x, DECK, BACK - 1, back - STERN_GAP, tall - 1, 1, BULWARK[0])
        m.box(x, DECK + tall - 1, BACK - 1, back - STERN_GAP, 1, 1, DARK)
        m.box(x + 1, DECK + 1, BACK - 1, 3, 1, 1, GOLD)


def _draw_stern(m):
    for side in (-1, 1):
        def panel(x, y, w, h, color):
            m.box(x if side > 0 else -x - w, y, BACK - 1, w, h, 1, color)
        panel(2, 0, 5, 4, DARK)
        panel(3, 1, 3, 2, GLOW)
        panel(2, 0, 5, 1, GOLD)
        # Lanterns on the corners.
        x = 6 if side > 0 else -8
        m.box(x, 11, BACK - 2, 2, 1, 2, IRON)
        m.box(x, 12, BACK - 2, 2, 2, 2, GLOW)
        m.box(x, 14, BACK - 2, 2, 1, 2, IRON)
        # Ladder sides.
        m.box(1 if side > 0 else -2, -5, BACK, 1, 13, 1, DARK)
    for y in range(-4, DECK, 2):
        m.box(-1, y, BACK, 2, 1, 1, DECK_WOOD[2])
    m.box(-1, -6, 24, 2, 5, 3, PLANK[1])  # rudder
    m.box(-1, -4, 24, 2, 1, 3, IRON)


def _draw_bow(m):
    for step in range(10):
        m.box(-1, 9 + step // 3, -28 - step, 2, 1, 1, MAST_BAND if step in (4, 11) else MAST)
    m.box(-1, 0, -28, 2, 6, 1, DARK)  # stem post
    m.box(-1, 5, -30, 2, 2, 2, GOLD)  # gilded figurehead
    m.box(-1, 4, -29, 2, 1, 1, GOLD)
    m.box(-1, 7, -29, 2, 1, 1, GOLD)
    m.box(7, 10, -20, 3, 1, 1, DARK)  # beam the anchor hangs from


def _draw_rigging(m):
    x, z, w, d = MAST_AT
    m.box(x, DECK, z, w, MAST_TOP - DECK, d, MAST)
    for y in (9, 18, 30, 42):
        m.box(x, y, z, w, 1, d, MAST_BAND)
    m.box(-13, YARD, z - 2, 26, 1, 2, MAST_BAND)
    for end in (-14, 13):
        m.box(end, YARD, z - 2, 1, 1, 2, GOLD)
    # Crow's nest.
    m.box(-3, 47, z - 2, 6, 1, 6, DARK)
    m.box(-3, 48, z - 2, 6, 3, 6, BULWARK[0])
    m.box(-3, 50, z - 2, 6, 1, 6, DARK)
    m.clear(-2, 48, z - 1, 4, 3, 4)
    m.box(x, 48, z, w, 3, d, MAST)
    # Rope ladders from the rails to the mast.
    for y in range(10, 46):
        half = 9 - round((y - 10) * 7 / 35)
        for side in (-1, 1):
            at = half if side > 0 else -half - 1
            m.box(at, y, z, 1, 1, 1, ROPE)
            m.box(at, y, z + 3, 1, 1, 1, ROPE)
            if y % 4 == 0:
                m.box(at, y, z, 1, 1, 4, ROPE)
    for row, line in enumerate(FLAG):
        for column, mark in enumerate(line):
            # A gentle wave along the flag.
            sway = (0, 0, 0, 0, -1, -1, -1, -1, 0, 0, 0, 0)[column]
            m.box(sway, MAST_TOP - 1 - row, z + d + column, 1, 1, 1, BONE if mark == "X" else BLACK)
    m.box(x, MAST_TOP, z, w, 1, d, GOLD)


def _hull():
    m = VoxelModel(V)
    _draw_hull(m)
    _draw_rails(m)
    _draw_stern(m)
    _draw_bow(m)
    _draw_rigging(m)
    x, z, w, d = WHEEL_STAND
    m.box(x, DECK, z, w, 4, d, DARK)
    m.box(x, DECK + 4, z, w, 1, d, GOLD)
    return m


def _sail():
    """Hangs from the yard and swells forward."""
    m = VoxelModel(V)
    top, bottom, front = YARD, 17, MAST_AT[1] - 2
    for y in range(bottom, top):
        down = (top - 1 - y) / (top - 1 - bottom)
        half = 10 + round(2 * down)
        for x in range(-half, half):
            across = abs(x + 0.5) / half
            swell = 4.4 * (4 * down * (1.15 - down)) / 1.32 * (1 - 0.55 * across ** 2)
            color = CANVAS[(x + 24) // 4 % 2]
            row, column = 36 - y, x + 8
            if 0 <= row < len(SKULL) and 0 <= column < 16 and SKULL[row][column] == "X":
                color = BLACK
            if y == bottom or y == top - 1:
                color = CANVAS_HEM
            m.box(x, y, front - round(swell), 1, 1, 1, color)
    return m


def _wheel():
    m = VoxelModel(FINE)
    y0, z0 = 20, 25  # the hub is 1 m above the deck
    m.box(-1, y0 - 7, z0, 2, 14, 1, MAST)
    m.box(-7, y0 - 1, z0, 14, 2, 1, MAST)
    for x in range(-6, 6):
        for y in range(-6, 6):
            far = ((x + 0.5) ** 2 + (y + 0.5) ** 2) ** 0.5
            if 4.2 < far < 5.6:
                m.box(x, y0 + y, z0, 1, 1, 1, TRIM_RED)
    for x in (-5, 4):  # corner handles
        for y in (-5, 4):
            m.box(x, y0 + y, z0, 1, 1, 1, MAST)
    m.box(-1, y0 - 1, z0 - 1, 2, 2, 3, GOLD)
    return m


def _anchor():
    """Hangs flat against the starboard bow."""
    m = VoxelModel(FINE)
    x, z = 17, -39
    m.box(x, 14, z, 1, 6, 1, ROPE)
    m.box(x, 11, z - 1, 1, 3, 3, IRON_LIGHT)
    m.clear(x, 12, z, 1, 1, 1)
    m.box(x, 0, z, 1, 11, 1, IRON)
    m.box(x, 9, z - 3, 1, 1, 7, IRON_LIGHT)
    m.box(x, 0, z - 3, 1, 1, 7, IRON)
    m.box(x, -1, z - 1, 1, 1, 3, IRON)
    for end in (-1, 1):
        m.box(x, 1, z + 4 * end, 1, 3, 1, IRON)
        m.box(x, 2, z + 3 * end, 1, 1, 1, IRON)
        m.box(x, 3, z + 5 * end, 1, 1, 1, IRON)
    return m


def build():
    sail, wheel, anchor = _sail(), _wheel(), _anchor()
    return Part("Sloop", None, (0, 0, 0), [
        Part("Hull", _hull(), (0, 0, 0)),
        Part("Wheel", wheel, (0, 20 * FINE, 25.5 * FINE)),
        Part("Sail", sail, (0, YARD * V, (MAST_AT[1] - 1) * V)),
        Part("Anchor", anchor, (17.5 * FINE, 20 * FINE, -38.5 * FINE)),
    ])


def _box(x, y, z, w, h, d):
    return [x * V, y * V, z * V, w * V, h * V, d * V]


def _boxes():
    boxes = []
    runs = _runs()
    # Deck: for each width, one slab from the first row that wide to the last. They overlap.
    for half in sorted({run[0] for run in runs}):
        start = min(run[1] for run in runs if run[0] >= half)
        end = max(run[2] for run in runs if run[0] >= half)
        boxes.append(_box(-half, 0, start, 2 * half, DECK, end - start))
    # The hull below the water, so swimmers cannot get inside.
    boxes.append(_box(-8, -3, -22, 16, 3, 46))
    boxes.append(_box(-5, -6, -18, 10, 4, 42))
    for half, start, end in runs:
        height = _rail_height(half, start)
        if start == FRONT:
            boxes.append(_box(-half, DECK, start, 2 * half, height, end - start))
            continue
        spans = [(start, GATE[0]), (GATE[1], end)] if start < GATE[0] < end else [(start, end)]
        for a, b in spans:
            boxes.append(_box(-half, DECK, a, 1, height, b - a))
            boxes.append(_box(half - 1, DECK, a, 1, height, b - a))
    back = _half(BACK - 1)
    for x in (-back, STERN_GAP):
        boxes.append(_box(x, DECK, BACK - 1, back - STERN_GAP, _rail_height(back, BACK - 1), 1))
    x, z, w, d = MAST_AT
    boxes.append(_box(x, DECK, z, w, MAST_TOP - DECK, d))
    x, z, w, d = WHEEL_STAND
    boxes.append(_box(-3, DECK, z, 6, 6, d + 1))  # the stand and the wheel itself
    return boxes


def _outline():
    """The hull at the waterline as a convex shape, clockwise seen from above."""
    right = []
    for z in range(FRONT, BACK):
        if (half := _hull_half(-1, z)) and z < BACK - LAYERS[-1][2]:
            right += [(half * V, z * V), (half * V, (z + 1) * V)]
    curve = []
    for spot in right:
        while len(curve) >= 2 and _turn(curve[-2], curve[-1], spot) <= 0:
            curve.pop()
        curve.append(spot)
    while len(curve) > 7:  # drop the corners that matter least
        least = min(range(1, len(curve) - 1), key=lambda i: _turn(curve[i - 1], curve[i], curve[i + 1]))
        curve.pop(least)
    return [list(p) for p in curve] + [[-x, z] for x, z in reversed(curve)]


def _turn(a, b, c):
    return (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0])


def layout():
    deck = DECK * V
    return {
        "name": "Sloop",
        "length": (BACK - FRONT) * V,
        "width": 2 * max(HALF_WIDTHS) * V,
        "draft": -min(LAYERS) * V,
        "deck_height": deck,
        "hold_slots": 32,
        "boxes": _boxes(),
        "outline": _outline(),
        "points": {
            "wheel": [0.0, deck, 3.9],
            "sail": [0.75, deck, -0.5],
            "anchor": [0.75, deck, -4.75],
            "ladder_bottom": [0.0, -0.8, 7.6],
            "ladder_top": [0.0, deck, 6.5],
            "spawn": [-1.25, deck, 1.25],
            "hatch": [0.0, deck, 1.1],
        },
    }
