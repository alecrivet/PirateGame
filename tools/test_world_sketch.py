"""The rules any world generator for this game has to keep. Port these along with the method."""
import math
import unittest

import world_sketch as sketch

SEEDS = range(1, 6)


class WorldRules(unittest.TestCase):
    def test_same_seed_gives_the_same_place_in_any_order(self):
        places = [(x * 97.0, z * 131.0) for x in range(-20, 21, 4) for z in range(-20, 21, 4)]
        first = [sketch.height(3, x, z) for x, z in places]
        sketch._wanted.cache_clear()
        sketch.island.cache_clear()
        again = [sketch.height(3, x, z) for x, z in reversed(places)]
        self.assertEqual(first, again[::-1])
        self.assertNotEqual(first, [sketch.height(4, x, z) for x, z in places])

    def test_a_channel_always_stays_open(self):
        for seed in SEEDS:
            found = sketch.islands(seed)
            for index, a in enumerate(found):
                for b in found[index + 1:]:
                    self.assertGreaterEqual(math.dist(a[:2], b[:2]) - a[2] - b[2], sketch.CHANNEL - 0.001)

    def test_no_land_outside_an_islands_radius(self):
        for x, z, radius, _ in sketch.islands(1):
            for step in range(12):
                angle = math.tau * step / 12
                here, _ = sketch.height(1, x + (radius + 1) * math.cos(angle), z + (radius + 1) * math.sin(angle))
                self.assertLessEqual(here, 0.0)

    def test_every_world_has_a_home_and_all_four_directions(self):
        for seed in SEEDS:
            found = sketch.islands(seed)
            self.assertIn((0.0, 0.0, 170.0, "home"), found)
            for biome in sketch.BIOMES:
                big = [land for land in found if land[3] == biome and land[2] >= 100.0]
                self.assertTrue(big, f"seed {seed} has no large {biome} island")


if __name__ == "__main__":
    unittest.main()
