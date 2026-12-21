"""Every feature flag is used by the game, and there are never too many of them."""
import json
import pathlib
import re
import unittest

GAME = pathlib.Path(__file__).resolve().parent.parent / "game"
MOST = 15


class Features(unittest.TestCase):
    def setUp(self):
        self.listed = set(json.loads((GAME / "data" / "features.json").read_text("utf-8")))

    def test_flags_and_code_match(self):
        used = set()
        for path in GAME.rglob("*.gd"):
            if "tests" not in path.parts:
                used |= set(re.findall(r'features\.on\(&"(\w+)"\)', path.read_text("utf-8")))
        self.assertEqual(self.listed - used, set(), "in features.json, but no code asks for it: remove it")
        self.assertEqual(used - self.listed, set(), "used in the code, but not in game/data/features.json")

    def test_old_flags_get_removed(self):
        self.assertLessEqual(len(self.listed), MOST, "Too many flags. Remove some whose remove_when has come true.")


if __name__ == "__main__":
    unittest.main()
