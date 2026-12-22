"""Checks for the voxel tools, the models and the sounds.

    python -m unittest art/test_art.py
"""
import array
import json
import math
import pathlib
import struct
import sys
import tempfile
import unittest
import wave

ART = pathlib.Path(__file__).resolve().parent
ROOT = ART.parent
sys.path.insert(0, str(ART))

import build  # noqa: E402
import sounds  # noqa: E402
from glb import srgb_to_linear, write_glb  # noqa: E402
from models import iceberg, sloop  # noqa: E402
from voxel import Part, VoxelModel  # noqa: E402

RED = (200, 30, 30)
BLUE = (30, 30, 200)
DECK = 1.5


def read_glb(data):
    """Return the glTF description and the binary block, checking the container on the way."""
    magic, version, length = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF" and version == 2 and length == len(data), "bad header"
    json_length, json_kind = struct.unpack_from("<I4s", data, 12)
    assert json_kind == b"JSON" and json_length % 4 == 0, "bad JSON chunk"
    start = 20 + json_length
    bin_length, bin_kind = struct.unpack_from("<I4s", data, start)
    assert bin_kind == b"BIN\0" and start + 8 + bin_length == len(data), "bad BIN chunk"
    return json.loads(data[20:start]), data[start + 8:]


def read_accessor(gltf, blob, index):
    accessor = gltf["accessors"][index]
    view = gltf["bufferViews"][accessor["bufferView"]]
    width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[accessor["type"]]
    kind = {5126: "f", 5123: "H", 5125: "I"}[accessor["componentType"]]
    values = struct.unpack_from(f"<{accessor['count'] * width}{kind}", blob, view["byteOffset"])
    return [values[i:i + width] for i in range(0, len(values), width)]


def node(gltf, name):
    return next(n for n in gltf["nodes"] if n["name"] == name)


def world_bounds(root):
    lows, highs = zip(*(part.model.bounds() for part in root.walk() if part.model))
    return [min(v) for v in zip(*lows)], [max(v) for v in zip(*highs)]


class VoxelTests(unittest.TestCase):
    def two_touching(self):
        model = VoxelModel(1.0)
        model.box(0, 0, 0, 2, 1, 1, RED)
        return model

    def lumpy(self):
        model = VoxelModel(0.25)
        model.box(-3, 0, -2, 6, 4, 5, RED)
        model.box(0, 2, 0, 2, 4, 2, BLUE)
        model.clear(-1, 1, -2, 2, 2, 3)
        return model

    def test_two_touching_voxels_have_ten_outer_faces(self):
        self.assertEqual(len(self.two_touching().faces(merge=False)), 10)

    def test_merging_joins_same_color_faces(self):
        self.assertEqual(len(self.two_touching().faces()), 6)

    def test_merging_keeps_colors_apart(self):
        model = self.two_touching()
        model.box(1, 0, 0, 1, 1, 1, BLUE)
        self.assertEqual(len(model.faces()), 10)

    def test_merged_faces_cover_the_same_area(self):
        def area(faces):
            total = {}
            for face in faces:
                key = (face.normal, face.color)
                total[key] = total.get(key, 0) + face.area()
            return total
        model = self.lumpy()
        self.assertLess(len(model.faces()), len(model.faces(merge=False)))
        self.assertEqual(area(model.faces()), area(model.faces(merge=False)))

    def test_every_triangle_points_outward(self):
        model = self.lumpy()
        for face in model.faces():
            a, b, c, d = face.corners
            for p, q, r in ((a, b, c), (a, c, d)):
                u = [q[i] - p[i] for i in range(3)]
                v = [r[i] - p[i] for i in range(3)]
                cross = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
                size = math.sqrt(sum(n * n for n in cross))
                self.assertEqual(tuple(round(n / size) for n in cross), face.normal)
            middle = [sum(p[i] for p in face.corners) / 4 for i in range(3)]
            # Step off the exact middle so the sample is never on a voxel edge.
            along = [0.0 if face.normal[i] else 0.01 for i in range(3)]
            inside = tuple(math.floor(middle[i] + along[i] - face.normal[i] * 0.5) for i in range(3))
            outside = tuple(math.floor(middle[i] + along[i] + face.normal[i] * 0.5) for i in range(3))
            self.assertIn(inside, model.voxels)
            self.assertNotIn(outside, model.voxels)

    def test_clear_removes_voxels(self):
        model = self.two_touching()
        model.clear(1, 0, 0, 1, 1, 1)
        self.assertEqual(len(model.faces(merge=False)), 6)


class GlbTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = pathlib.Path(folder.name)

    def example(self):
        body = VoxelModel(0.5)
        body.box(-1, 0, -1, 2, 4, 2, RED)
        arm = VoxelModel(0.5)
        arm.box(1, 2, 0, 1, 2, 1, BLUE)
        hand = VoxelModel(0.5)
        hand.box(1, 1, 0, 1, 1, 1, RED)
        return Part("Root", None, (0, 0, 0), [
            Part("Body", body, (0, 1, 0), [Part("Arm", arm, (0.5, 2, 0.25), [Part("Hand", hand, (0.5, 1, 0.25))])]),
        ])

    def write(self, root, name="x.glb"):
        write_glb(str(self.folder / name), root)
        return (self.folder / name).read_bytes()

    def test_container_and_named_nodes(self):
        gltf, blob = read_glb(self.write(self.example()))
        self.assertEqual(gltf["asset"]["version"], "2.0")
        self.assertEqual(gltf["buffers"][0]["byteLength"], len(blob))
        self.assertEqual([n["name"] for n in gltf["nodes"]], ["Root", "Body", "Arm", "Hand"])
        for view in gltf["bufferViews"]:
            self.assertLessEqual(view["byteOffset"] + view["byteLength"], len(blob))

    def test_pivots_become_translations_relative_to_the_parent(self):
        gltf, blob = read_glb(self.write(self.example()))
        self.assertEqual(node(gltf, "Body")["translation"], [0, 1, 0])
        self.assertEqual(node(gltf, "Arm")["translation"], [0.5, 1, 0.25])
        self.assertEqual(node(gltf, "Hand")["translation"], [0, -1, 0])
        mesh = gltf["meshes"][node(gltf, "Arm")["mesh"]]["primitives"][0]
        ys = [p[1] for p in read_accessor(gltf, blob, mesh["attributes"]["POSITION"])]
        self.assertEqual((min(ys), max(ys)), (-1.0, 0.0))

    def test_colors_are_linear(self):
        self.assertAlmostEqual(srgb_to_linear(255), 1.0)
        self.assertAlmostEqual(srgb_to_linear(0), 0.0)
        self.assertAlmostEqual(srgb_to_linear(188), 0.5029, places=3)
        gltf, blob = read_glb(self.write(self.example()))
        mesh = gltf["meshes"][node(gltf, "Arm")["mesh"]]["primitives"][0]
        color = read_accessor(gltf, blob, mesh["attributes"]["COLOR_0"])[0]
        for got, wanted in zip(color, BLUE):
            self.assertAlmostEqual(got / 65535, srgb_to_linear(wanted), places=4)
        self.assertEqual(color[3], 65535)

    def test_same_input_gives_identical_bytes(self):
        self.assertEqual(self.write(self.example(), "a.glb"), self.write(self.example(), "b.glb"))


class ModelTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.models = build.models()

    def names(self, model):
        return {part.name for part in self.models[model].walk()}

    def size(self, model):
        low, high = world_bounds(self.models[model])
        return [high[i] - low[i] for i in range(3)]

    def test_everything_is_there(self):
        for prefix in ("pirate", "sloop", "palm_1", "palm_2", "rock_1", "rock_2", "dock", "barrel", "crate"):
            self.assertIn(prefix, self.models)

    def test_built_files_are_up_to_date(self):
        with tempfile.TemporaryDirectory() as folder:
            for name, root in self.models.items():
                path = pathlib.Path(folder) / "x.glb"
                write_glb(str(path), root)
                self.assertEqual(path.read_bytes(), (build.MODELS / f"{name}.glb").read_bytes(),
                                 f"{name} changed: run python art/build.py")
        self.assertEqual(json.loads(build.LAYOUT.read_text("utf-8")), json.loads(json.dumps(sloop.layout())))
        for name in build.sea_props():
            self.assertEqual(json.loads((build.MODELS / f"{name}.json").read_text("utf-8")),
                             json.loads(json.dumps(build.solid(self.models[name]))), f"{name} changed: run python art/build.py")

    def test_models_stay_light(self):
        for name, root in self.models.items():
            triangles = sum(2 * len(part.model.faces()) for part in root.walk() if part.model)
            self.assertLess(triangles, 12000 if name == "sloop" else 6000, name)

    def test_pirate(self):
        self.assertLessEqual({"Body", "Head", "ArmL", "ArmR", "LegL", "LegR"}, self.names("pirate"))
        width, height, _ = self.size("pirate")
        self.assertAlmostEqual(height, 1.8, delta=0.05)
        self.assertAlmostEqual(width, 0.6, delta=0.1)
        self.assertAlmostEqual(world_bounds(self.models["pirate"])[0][1], 0.0)
        parts = {part.name: part for part in self.models["pirate"].walk()}
        # The left arm is on the pirate's own left, which is -X when facing -Z.
        self.assertLess(parts["ArmL"].pivot[0], 0)
        self.assertGreater(parts["ArmR"].pivot[0], 0)
        self.assertLess(parts["LegL"].pivot[0], 0)

    def test_only_the_coat_is_magenta(self):
        def magentas(root):
            colors = {c for part in root.walk() if part.model for c in part.model.voxels.values()}
            return {c for c in colors if c[0] > c[1] + 25 and c[2] > c[1] + 25}
        for name, root in self.models.items():
            if name != "pirate":
                self.assertEqual(magentas(root), set(), name)
        coat = magentas(self.models["pirate"])
        self.assertIn((255, 0, 255), coat)
        for color in coat:
            self.assertEqual((color[0], color[1]), (color[2], 0))

    def test_prop_sizes(self):
        self.assertAlmostEqual(self.size("barrel")[1], 1.0, delta=0.1)
        for side in self.size("crate"):
            self.assertAlmostEqual(side, 1.0, delta=0.1)
        for name in self.models:
            top = world_bounds(self.models[name])[1][1]
            if name.startswith("palm"):
                self.assertTrue(5.0 <= top <= 8.0, f"{name} is {top} m")
            if name.startswith("rock"):
                self.assertTrue(0.9 <= top <= 2.5, f"{name} is {top} m")

    def test_items(self):
        """Every item in the game has a model that lies on the ground. tools/check_models.py checks its size."""
        kinds = json.loads((ROOT / "game" / "data" / "items.json").read_text("utf-8"))
        for item in kinds.values():
            low, _ = world_bounds(self.models[item["model"]])
            self.assertEqual(low[1], 0.0, item["model"])

    def test_dock(self):
        low, high = world_bounds(self.models["dock"])
        self.assertEqual((low[0], high[0], low[1]), (-2.0, 2.0, -6.0))
        self.assertEqual((low[2], high[2]), (-16.0, 0.0))
        voxels = self.models["dock"].model.voxels
        for x in range(-24, 24, 3):
            for z in range(-255, 0, 5):
                if not (x >= 20 and -234 <= z <= -214):  # the bell post
                    self.assertIn((x, -1, z), voxels)
                    self.assertNotIn((x, 0, z), voxels)
        self.assertTrue(any(22 <= x <= 29 and y > 12 and -230 <= z <= -218 for x, y, z in voxels))

    def test_creatures(self):
        """Every creature in the game has a model as wide as it says, with its head above the water."""
        kinds = json.loads((ROOT / "game" / "data" / "creatures.json").read_text("utf-8"))
        for kind in kinds.values():
            low, high = world_bounds(self.models[kind["model"]])
            self.assertEqual(low[1], 0.0, kind["model"])
            self.assertAlmostEqual(high[0] - low[0], kind["size"], delta=0.1)
            self.assertGreater(high[1] - kind["draft"], 0.5, kind["model"])


class SolidTests(unittest.TestCase):
    """Whatever stands in the sea is as solid as it looks."""

    def test_boxes_fill_exactly_the_model(self):
        models = build.models()
        for name in build.sea_props():
            shape = build.solid(models[name])
            size = shape["voxel"]
            filled = set()
            for box in shape["boxes"]:
                x, y, z, w, h, d = (round(n / size) for n in box)
                filled.update((i, j, k) for i in range(x, x + w) for j in range(y, y + h) for k in range(z, z + d))
            self.assertEqual(filled, set(models[name].model.voxels), name)
            self.assertLess(len(shape["boxes"]), 200, name)


class IcebergTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.bergs = {name: part.model.voxels for name, part in iceberg.build_all().items()}

    @staticmethod
    def tops(voxels):
        found = {}
        for x, y, z in voxels:
            found[x, z] = max(found.get((x, z), y + 1), y + 1)
        return found

    def test_most_of_the_ice_is_under_water(self):
        for name, voxels in self.bergs.items():
            below = sum(y < 0 for _, y, _ in voxels)
            self.assertGreater(below, len(voxels) / 2, name)

    def test_from_a_hop_to_taller_than_a_sloop(self):
        heights = sorted(max(self.tops(voxels).values()) for voxels in self.bergs.values())
        mast = world_bounds(sloop.build())[1][1]
        self.assertEqual(heights[0], 1)
        self.assertGreater(heights[-1], mast + 5)
        self.assertEqual(len(set(heights)), len(heights), "each has its own outline")

    def climb(self, tops):
        """The highest block reached from the water by steps of 1 m."""
        found = {spot for spot, top in tops.items() if top == 0}
        queue = list(found)
        while queue:
            x, z = queue.pop()
            for spot in ((x + 1, z), (x - 1, z), (x, z + 1), (x, z - 1)):
                if spot in tops and spot not in found and tops[spot] - tops[x, z] <= 1:
                    found.add(spot)
                    queue.append(spot)
        return max(tops[spot] for spot in found)

    def test_a_player_can_climb_most_of_them(self):
        for name in ("iceberg_floe", "iceberg_block", "iceberg_table", "iceberg_peak"):
            tops = self.tops(self.bergs[name])
            self.assertEqual(self.climb(tops), max(tops.values()), name)
        tops = self.tops(self.bergs["iceberg_horns"])
        self.assertGreaterEqual(self.climb(tops), 2, "the saddle between the horns")


class SloopTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.root = sloop.build()
        cls.parts = {part.name: part for part in cls.root.walk()}
        cls.layout = sloop.layout()
        cls.boxes = cls.layout["boxes"]
        cls.decks = [b for b in cls.boxes if abs(b[1] + b[4] - DECK) < 1e-9]
        cls.above = [b for b in cls.boxes if b[1] + b[4] > DECK + 1e-9]

    @staticmethod
    def distance(x, z, box):
        """How far a spot on the deck is from a box, seen from above."""
        dx = max(box[0] - x, 0, x - box[0] - box[3])
        dz = max(box[2] - z, 0, z - box[2] - box[5])
        return math.hypot(dx, dz)

    def deck_under(self, x, z):
        return any(self.distance(x, z, box) == 0 for box in self.decks)

    def test_nodes_and_pivots(self):
        self.assertLessEqual({"Hull", "Wheel", "Sail", "Anchor"}, set(self.parts))
        sail = self.parts["Sail"]
        self.assertAlmostEqual(sail.pivot[1], sail.model.bounds()[1][1])
        low, high = self.parts["Wheel"].model.bounds()
        hub = self.parts["Wheel"].pivot
        for axis in range(3):
            self.assertAlmostEqual(hub[axis], (low[axis] + high[axis]) / 2)

    def test_hull_size(self):
        self.assertEqual((self.layout["length"], self.layout["width"]), (14.0, 5.0))
        self.assertEqual((self.layout["draft"], self.layout["deck_height"]), (1.5, 1.5))
        planks = [v for v in self.parts["Hull"].model.voxels if v[1] < 6 and -28 <= v[2] < 28]
        self.assertEqual((min(v[0] for v in planks), max(v[0] for v in planks) + 1), (-10, 10))
        self.assertEqual((min(v[2] for v in planks), max(v[2] for v in planks) + 1), (-28, 28))
        self.assertEqual(min(v[1] for v in planks), -6)

    def test_box_count_and_shape(self):
        self.assertLess(len(self.boxes), 40)
        for box in self.boxes:
            self.assertEqual(len(box), 6)
            self.assertTrue(all(size > 0 for size in box[3:]), box)

    def test_decks_are_flat_and_thick(self):
        for box in self.boxes:
            top = box[1] + box[4]
            self.assertTrue(top == DECK or top <= DECK - 1 or top >= DECK + 0.99, f"a lip at {top}")
        for box in self.decks:
            self.assertGreaterEqual(box[4], 1.0)

    def test_deck_has_no_holes(self):
        """Every bit of drawn deck has solid ground under it, and nothing solid hangs outside."""
        hull = self.parts["Hull"].model.voxels
        for x in range(-12, 12):
            for z in range(-30, 30):
                drawn = (x, 5, z) in hull and -28 <= z < 28
                for dx, dz in ((0.01, 0.01), (0.125, 0.125), (0.24, 0.24)):
                    self.assertEqual(self.deck_under(x * 0.25 + dx, z * 0.25 + dz), drawn, (x, z))

    def test_solid_things_on_deck_match_the_art(self):
        """Below head height, whatever stands on the deck is solid, and nothing invisible is."""
        hull = self.parts["Hull"].model.voxels
        for x in range(-10, 10):
            for z in range(-28, 28):
                drawn = any((x, y, z) in hull for y in range(6, 10))
                solid = any(self.distance((x + 0.5) * 0.25, (z + 0.5) * 0.25, b) == 0 for b in self.above)
                if (x, 5, z) in hull and (x, 5, z) not in self.wheel_area():
                    self.assertEqual(drawn, solid, (x, z))

    def wheel_area(self):
        low, high = self.parts["Wheel"].model.bounds()
        return {(x, 5, z) for x in range(int(low[0] * 4) - 1, int(high[0] * 4) + 2)
                for z in range(int(low[2] * 4) - 1, int(high[2] * 4) + 1)}

    def test_rails_go_round_with_gaps(self):
        """Walk along the deck edge: rails everywhere, except both sides amidships and the stern."""
        def blocked(x, z):
            return any(self.distance(x, z, b) == 0 and b[1] + b[4] >= DECK + 1.0 - 1e-9 for b in self.above)
        for side in (-1, 1):
            open_spots = []
            for step in range(-275, 275):
                z = step * 0.025 + 0.001
                edge = max(x for x in range(0, 200) if self.deck_under(x * 0.0125, z)) * 0.0125
                if not blocked(side * (edge - 0.1), z):
                    open_spots.append(z)
            self.assertAlmostEqual(max(open_spots) - min(open_spots), 1.5, delta=0.06)
            self.assertAlmostEqual((max(open_spots) + min(open_spots)) / 2, 0.0, delta=0.5)
        stern = [x * 0.025 for x in range(-60, 61) if not blocked(x * 0.025, 6.9)]
        self.assertGreaterEqual(max(stern) - min(stern), 0.95)
        self.assertAlmostEqual(max(stern) + min(stern), 0.0, delta=0.05)

    def test_outline(self):
        outline = self.layout["outline"]
        self.assertTrue(8 <= len(outline) <= 16)
        for i, (x, z) in enumerate(outline):
            (x2, z2), (x3, z3) = outline[(i + 1) % len(outline)], outline[(i + 2) % len(outline)]
            turn = (x2 - x) * (z3 - z2) - (z2 - z) * (x3 - x2)
            self.assertGreater(turn, 0, "must be convex and clockwise seen from above")
            self.assertLessEqual(abs(x), 2.5)
            self.assertLessEqual(abs(z), 7.0)
        waterline = [(v[0] * 0.25 + 0.125, v[2] * 0.25 + 0.125)
                     for v in self.parts["Hull"].model.voxels if v[1] == -1 and -28 <= v[2] < 28]
        for px, pz in waterline:
            for i, (x, z) in enumerate(outline):
                x2, z2 = outline[(i + 1) % len(outline)]
                side = ((x2 - x) * (pz - z) - (z2 - z) * (px - x)) / math.hypot(x2 - x, z2 - z)
                self.assertGreater(side, -0.2, f"hull at {px},{pz} sticks out of the outline")

    def test_points(self):
        points = self.layout["points"]
        self.assertEqual(set(points), {"wheel", "sail", "anchor", "ladder_bottom", "ladder_top", "spawn", "hatch"})
        for name, (x, y, z) in points.items():
            if name == "ladder_bottom":
                continue
            self.assertEqual(y, DECK, name)
            for turn in range(16):
                spot = (x + 0.45 * math.cos(turn * math.pi / 8), z + 0.45 * math.sin(turn * math.pi / 8))
                self.assertTrue(self.deck_under(*spot), f"{name} is too close to the edge")
            for box in self.above:
                self.assertGreaterEqual(self.distance(x, z, box), 0.5, f"{name} is too close to {box}")
        names = sorted(points)
        for i, a in enumerate(names):
            for b in names[i + 1:]:
                # Nothing is used from the spawn point, and the closest of two points wins, so the hatch may be near.
                if {a, b} != {"ladder_bottom", "ladder_top"} and "hatch" not in (a, b):
                    self.assertGreaterEqual(math.dist(points[a], points[b]), 2.5, f"{a} and {b}")

    def test_hatch_is_drawn_where_the_hold_opens(self):
        x, y, z = self.layout["points"]["hatch"]
        grate = {self.parts["Hull"].model.voxels[int(x * 4) + i, int(y * 4) - 1, int(z * 4) + j]
                 for i in (-1, 0) for j in (-1, 0, 1)}
        self.assertIn(sloop.BLACK, grate)
        for other in ("wheel", "sail", "anchor"):
            self.assertGreaterEqual(math.dist((x, y, z), self.layout["points"][other]), 1.5, other)

    def test_ladder(self):
        x, y, z = self.layout["points"]["ladder_bottom"]
        self.assertEqual(y, -0.8)
        self.assertTrue(7.25 <= z <= 7.9, "just outside the stern")
        for box in self.boxes:
            self.assertGreaterEqual(self.distance(x, z, box), 0.3)
        self.assertGreater(self.layout["points"]["ladder_top"][2], 6.0)
        self.assertEqual(self.layout["points"]["ladder_top"][0], x)
        rungs = [v for v in self.parts["Hull"].model.voxels if v[2] == 28 and abs(v[0]) <= 2]
        self.assertLessEqual(min(v[1] for v in rungs), -4)
        self.assertGreaterEqual(max(v[1] for v in rungs) + 1, 6)

    def test_wheel_is_in_front_of_its_point(self):
        x, _, z = self.layout["points"]["wheel"]
        hub = self.parts["Wheel"].pivot
        self.assertAlmostEqual(x, hub[0])
        self.assertTrue(0.4 <= z - hub[2] <= 1.0)

    def test_sail_clears_heads(self):
        self.assertGreaterEqual(self.parts["Sail"].model.bounds()[0][1], DECK + 2.2)


class SoundTests(unittest.TestCase):
    def load(self, name):
        path = sounds.SOUNDS / name
        with wave.open(str(path)) as file:
            self.assertEqual((file.getnchannels(), file.getsampwidth(), file.getframerate()), (1, 2, 44100))
            return array.array("h", file.readframes(file.getnframes()))

    def test_waves_loop_without_a_click(self):
        samples = self.load("waves.wav")
        self.assertAlmostEqual(len(samples) / 44100, 10, delta=2)
        steps = sorted(abs(b - a) for a, b in zip(samples, samples[1:]))
        self.assertLessEqual(abs(samples[0] - samples[-1]), steps[int(len(steps) * 0.99)])

        def loudness(part):
            return math.sqrt(sum(s * s for s in part) / len(part))
        before, after = loudness(samples[-4410:]), loudness(samples[:4410])
        self.assertLess(max(before, after) / min(before, after), 1.4)

    def test_waves_tell_players_where_to_loop(self):
        data = (sounds.SOUNDS / "waves.wav").read_bytes()
        at = data.index(b"smpl") + 8
        self.assertEqual(struct.unpack_from("<I", data, at + 28)[0], 1)
        start, end = struct.unpack_from("<II", data, at + 36 + 8)
        self.assertEqual((start, end), (0, len(self.load("waves.wav")) - 1))
        self.assertEqual(struct.unpack_from("<I", data, 4)[0], len(data) - 8)

    def test_sail_is_a_short_flap(self):
        samples = self.load("sail.wav")
        self.assertTrue(0.2 <= len(samples) / 44100 <= 1.5)
        self.assertLess(abs(samples[0]), 400)
        self.assertLess(abs(samples[-1]), 400)

    def test_loud_but_not_clipped(self):
        for name in ("waves.wav", "sail.wav"):
            self.assertTrue(8000 < max(map(abs, self.load(name))) < 32700, name)


if __name__ == "__main__":
    unittest.main()
