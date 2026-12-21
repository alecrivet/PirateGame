---
name: world-building
description: Environment work - terrain, islands, biomes, height maps, procedural generation, villages, caves, trees and rocks, places and lore. Use when changing game/world/, adding a biome or island shape, placing props or towns, or deciding what belongs in a region.
---

# World building

1. The world is made in layers, each a function of `(seed, x, z)`: sea, islands, height, surface, places, props. Change the right layer.
2. A kind of island is an entry in `game/data/islands.json`, not an `if`. It must have its own outline, not only its own colors.
3. Never use anything generated earlier, or a shared random generator. Seed from the place.
4. An island is all one biome, with at least 60 m of water around it.
5. Sizes come from the [design bible](../../../docs/design/design-bible.md#ground-rule): 1 m blocks, 3 m paths, 20 x 20 m clearings, 4 m tunnels, landmarks over 15 m.
6. A new tree, rock or prop needs a model with a class in `art/sizes.json`. See the `prefabs` skill.

## Before you build a place, answer these

Write the answers down, as [sea-biomes.md](../../../docs/design/sea-biomes.md) does for the first two. A weak answer means the idea isn't ready, so make it stranger or merge it into another.

1. What should the crew feel?
2. What do they do differently here, and which old habit stops working?
3. What do they see and hear before they're in it?
4. What can they only find, learn or see here?
5. What goes hilariously wrong, and how does a friend help?
6. How do they read the danger, beat it and get out?
7. Why is the fifth visit still good, and what happens where it meets each other biome?

## Do it

1. Try it first: change `game/data/islands.json`, run `python tools/world_map.py --seeds 1-4`, and look at `out/`. Try three seeds.
2. A new shape is a new number in `IslandKind`, used in `IslandGenerator` for every kind. Write a failing test first. A new kind needs no code.
3. Run `python tools/test.py terrain island chunks`, then take a screenshot from a ship's height, about 5 m up and 200 m away.

Read more only if you need it: [method, biomes, distances and lore](../../../docs/design/world.md).
