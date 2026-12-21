"""Every feature flag is used by the game, and every dial really does something while playing."""
import json
import pathlib
import re
import unittest

GAME = pathlib.Path(__file__).resolve().parent.parent / "game"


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

    def test_dials_are_read_live(self):
        """A number kept in a variable or read once at the start ignores its dial."""
        code = {path: path.read_text("utf-8") for path in GAME.rglob("*.gd") if not {"tests", "sim"} & set(path.parts)}
        for key in json.loads((GAME / "data" / "dials.json").read_text("utf-8")):
            call = f'Tuning.number("{key}")'
            self.assertTrue(any(call in text for text in code.values()), f"nothing reads {key}")
            for path, text in code.items():
                for line in text.splitlines():
                    if call in line:
                        self.assertNotRegex(line, r"^(static )?(var|const) ", f"{path.name} keeps {key}, so its dial does nothing")


if __name__ == "__main__":
    unittest.main()
