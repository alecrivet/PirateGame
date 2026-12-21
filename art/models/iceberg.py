"""Icebergs, in the same 1 m blocks as the land. The origin is at sea level, and most of the ice is below it.

Each is cut from flat faces like a gem. A face that rises less than 1 m per meter becomes stairs of 1 m
that a player can jump up; a steeper one becomes a cliff. Snow lies only where you can walk or climb, so
white is the way up.
"""
import math
import random

from voxel import Part, VoxelModel

SNOW = [(240, 245, 249), (226, 236, 243)]
ICE = [(158, 201, 219), (144, 190, 211), (130, 179, 203)]  # darker than the haze at the horizon
SEAM = (74, 136, 178)  # a layer of old, clear ice
WET = (110, 164, 192)  # where the waves wash
SUNKEN = [(104, 164, 190), (78, 138, 170), (56, 112, 148), (42, 90, 126)]  # deeper is darker
LAYER = 3  # meters of water to each of those

SHELF = 0.6  # how steeply the ice falls away just under the water
UNDERSIDE = 2.0
LEDGE = 3  # the underside comes in big steps, because nobody sees it up close


def _berg(peaks, wide, deep, seams, seed):
    """Each peak is (height, faces), and a face is (direction it looks in degrees, meters from the
    middle to where it meets the sea, meters it rises per meter). Under water the ice reaches `wide`
    meters further out, and `deep` meters down."""
    chance = random.Random(seed)
    tints = {}
    m = VoxelModel(1.0)
    reach = math.ceil(max(away for _, faces in peaks for _, away, _ in faces) * 1.5 + wide)
    columns = {}
    for x in range(-reach, reach):
        for z in range(-reach, reach):
            tops, floors = [], []
            for height, faces in peaks:
                inward = [away - (x + 0.5) * math.cos(math.radians(turn)) - (z + 0.5) * math.sin(math.radians(turn))
                          for turn, away, _ in faces]
                tops.append(min([height] + [far * (rise if far > 0 else SHELF)
                                            for far, (_, _, rise) in zip(inward, faces)]))
                floors.append(max(-deep, -wide * SHELF - UNDERSIDE * (min(inward) + wide)))
            top, floor = round(max(tops)), LEDGE * math.floor(min(floors) / LEDGE)
            if top > floor:
                columns[x, z] = (floor, top)
    middle_x, middle_z = ((min(line) + max(line) + 1) // 2 for line in zip(*columns))
    for (x, z), (floor, top) in sorted(columns.items()):
        highest = max(columns.get((x + i, z + k), (0, floor))[1] for i in (-1, 0, 1) for k in (-1, 0, 1))
        for y in range(floor, top):
            patch = (x // 3, y // 2, z // 3)
            if patch not in tints:
                tints[patch] = (chance.choice(ICE), chance.choice(SNOW))
            ice, snow = tints[patch]
            if y < 0:
                color = SUNKEN[min((-1 - y) // LAYER, len(SUNKEN) - 1)]
            elif y == top - 1 and highest <= top + 1:
                color = snow
            elif y == 0:
                color = WET
            else:
                color = SEAM if y in seams else ice
            m.box(x - middle_x, y, z - middle_z, 1, 1, 1, color)
    return Part("Iceberg", m)


def build_all():
    return {
        # Flat, and low enough to hop onto from a deck.
        "iceberg_floe": _berg([(1, [(0, 3.4, 0.8), (70, 2.6, 2), (130, 3, 2), (190, 3.2, 2), (250, 2.8, 2), (310, 3, 2)])],
                              wide=1.5, deep=3, seams=(), seed=1),
        # A tipped block, the height of a sloop's deck and then some.
        "iceberg_block": _berg([(5, [(0, 6, 0.8), (90, 4, 4), (135, 4.4, 5), (180, 4, 5), (270, 4, 4), (315, 5.5, 4)])],
                               wide=2, deep=6, seams=(2,), seed=5),
        # A flat top with cliffs around it, and stairs at one end.
        "iceberg_table": _berg([(7, [(0, 13, 0.85), (45, 11, 5), (90, 8, 6), (135, 10, 5), (180, 9, 6), (240, 8, 5), (300, 8.5, 5)])],
                               wide=3, deep=9, seams=(3,), seed=2),
        # Two sheer horns with a low saddle between them.
        "iceberg_horns": _berg([
            (17, [(12, -1, 4), (95, 6, 4), (150, 9, 5), (200, 11, 3), (275, 6, 5)]),
            (10, [(-12, 11, 2.6), (40, 9.5, 5), (90, 5, 4), (168, -4, 4), (270, 6, 4)]),
            (2, [(0, 9, 0.8), (60, 8, 0.8), (120, 8, 2), (180, 9, 2), (240, 8, 2), (300, 8, 2)]),
        ], wide=3, deep=9, seams=(5, 6), seed=3),
        # Towers over a sloop's mast. One long ridge leads all the way up.
        "iceberg_peak": _berg([
            (24, [(0, 19, 0.95), (40, 17, 6), (90, 7, 7), (145, 11, 6), (180, 12, 7), (225, 13, 6), (270, 7, 6),
                  (320, 17, 6)]),
            (12, [(0, 5, 5), (45, 11, 5), (90, 13, 4), (145, 11, 5), (180, 11, 5), (270, 0, 3)]),
        ], wide=3, deep=9, seams=(7, 8, 16), seed=4),
    }
