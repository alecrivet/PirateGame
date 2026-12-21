---
name: world-building
description: Environment work - terrain, islands, biomes, height maps, procedural generation, villages, caves, trees and rocks, places and lore. Use when changing game/world/, adding a biome or island shape, placing props or towns, or deciding what belongs in a region.
---

# World building

1. The world is made in layers, each a function of `(seed, x, z)`: sea, islands, height, surface, places, props. Change the right layer.
2. A biome is an entry in a data file, not an `if`. It must have its own outline, not only its own colors.
3. Never use anything generated earlier, or a shared random generator. Seed from the place.
4. An island is all one biome, with at least 60 m of water around it.
5. Sizes come from the [design bible](../../../docs/design/design-bible.md#ground-rule): 1 m blocks, 3 m paths, 20 x 20 m clearings, 4 m tunnels, landmarks over 15 m.
6. A new tree, rock or prop needs a model with a class in `art/sizes.json`. See the `prefabs` skill.

## Do it

1. Try it first: change `tools/world_sketch.py`, run `python tools/world_sketch.py --seed 7`, and look at `out/`. Try three seeds.
2. Port it to `game/world/`, with a failing test first. `tools/test_world_sketch.py` lists the rules to port.
3. Run `python tools/test.py terrain chunks`, then take a screenshot from a ship's height, about 5 m up and 200 m away.

Read more only if you need it: [method, biomes, distances and lore](../../../docs/design/world.md).
