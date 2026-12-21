"""Tests run side by side, so two that share a network port fail now and then, for no visible reason."""
import pathlib
import re
import unittest

TESTS = pathlib.Path(__file__).resolve().parent.parent / "game" / "tests"


class Ports(unittest.TestCase):
    def test_no_two_test_files_share_ports(self):
        ranges = []
        for path in sorted(TESTS.glob("test_*.gd")):
            text = path.read_text("utf-8")
            found = re.search(r"^\s*port = (\d+)(?: \+ (\d+) \* int\(Options\.number\(\"shard\"\)\))?", text, re.MULTILINE)
            if found:
                shards = re.search(r"const SHARDS := (\d+)", text)
                first, step = int(found[1]), int(found[2] or 50)
                self.assertTrue(found[2] or not shards, f"{path.name} runs in parts, so each needs its own port")
                ranges.append((first, first + step * int(shards[1] if shards else 1), path.name))
        ranges.sort()
        self.assertGreater(len(ranges), 5)
        free = ranges[-1][1]
        for (_, end, name), (start, _, other) in zip(ranges, ranges[1:]):
            self.assertLessEqual(end, start, f"{name} and {other} share ports. Ports from {free} are free")


if __name__ == "__main__":
    unittest.main()
