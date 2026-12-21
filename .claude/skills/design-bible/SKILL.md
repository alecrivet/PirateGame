---
name: design-bible
description: How big, how fast and how far things are. Use BEFORE adding or changing anything with a size, speed, height, range or distance - items, weapons, props, buildings, creatures, ships, terrain, villages, caves - and before choosing any number for game/data.
---

# Design bible

Don't guess a number. Look it up in [the design bible](../../../docs/design/design-bible.md), which has a section for each of these.

| Remember | |
|-|-|
| Player | 1.8 m tall, 0.6 m wide. Walks 4, runs 7, swims 3 m/s. Jumps 1.25 m |
| **Lips stop people** | Anything from 0.1 m up blocks walking. Stairs need a hidden ramp |
| Enemies | 3 (slow), 5.5 (normal) or 9 m/s (short burst). Nothing chases at 7 |
| Handheld things | 1.5 times real size: small under 0.55 m, one hand under 0.95, two hands under 1.8 |
| Doors, walls, rooms | 1.5 x 2.5 m, 2 x 3 m, at least 4 x 4 x 3 m |
| Terrain | 1 m blocks. One is a jump, two is a wall |

## Do it

1. Find the row that fits. Say which one you used in the pull request.
2. Put the number in `game/data/`, never in code.
3. Made a model? Give it a class in `art/sizes.json` and run `python tools/check_models.py`.
4. No row fits? Add one to the bible in the same pull request, with the reason in a few words.
