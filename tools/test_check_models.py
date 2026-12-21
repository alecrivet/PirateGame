"""Every model fits its size class, and the design bible tells the truth."""
import json
import pathlib
import re
import unittest

import check_models as check

ROOT = pathlib.Path(__file__).resolve().parent.parent
BIBLE = (ROOT / "docs" / "design" / "design-bible.md").read_text("utf-8")
CLASSES = json.loads(check.SIZES.read_text("utf-8"))["classes"]


class Fake:
    """A one meter box standing on the ground, unless told otherwise."""

    def __init__(self, low=(-0.5, 0, -0.5), high=(0.5, 1, 0.5), triangles=12, problems=()):
        self.points, self.triangles, self.problems = [low, high], [None] * triangles, list(problems)

    def bounds(self):
        return self.points


class Models(unittest.TestCase):
    def test_every_model_fits_its_class(self):
        _, problems = check.check_all()
        self.assertEqual(problems, [], "\n" + "\n".join(problems) + "\nSee docs/design/design-bible.md")

    def wrong(self, **changes):
        return " ".join(check.check("it", Fake(**changes), CLASSES["prop"]))

    def test_the_checks_catch_mistakes(self):
        self.assertEqual(self.wrong(), "")
        self.assertIn("m long", self.wrong(high=(3.0, 1, 0.5)))
        self.assertIn("m tall", self.wrong(high=(0.5, 2, 0.5)))
        self.assertIn("below the ground", self.wrong(low=(-0.5, -0.25, -0.5)))
        self.assertIn("floats", self.wrong(low=(-0.5, 0.25, -0.5)))
        self.assertIn("origin", self.wrong(low=(0.25, 0, -0.5), high=(1.25, 1, 0.5)))
        self.assertIn("voxels", self.wrong(high=(0.51, 1, 0.5)))
        self.assertIn("triangles", self.wrong(triangles=5000))


class Bible(unittest.TestCase):
    def test_numbers_match_the_game(self):
        """A table cell such as "4 m/s | `player.walk_speed`" must match game/data/player.json."""
        rows = re.findall(r"([\d.]+)[^|`\n]*[|,] `(\w+)\.(\w+)`", BIBLE)
        self.assertGreaterEqual(len(rows), 9)
        for value, file, key in rows:
            data = json.loads((ROOT / "game" / "data" / f"{file}.json").read_text("utf-8"))
            self.assertEqual(float(value), data[key], f"{file}.{key} changed: update docs/design/design-bible.md")

    def test_size_table_matches_the_file(self):
        rows = re.findall(r"^\| `(\w+)`.*?\| ([\d,]+) \|$", BIBLE, re.MULTILINE)
        self.assertEqual({name: int(most.replace(",", "")) for name, most in rows},
                         {name: rule["triangles"] for name, rule in CLASSES.items()})


if __name__ == "__main__":
    unittest.main()
