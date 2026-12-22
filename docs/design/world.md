# World

Read this when working on terrain, biomes, islands, places or lore. **(proposal)** marks ideas Brandon hasn't agreed to.

## Premise (proposal)

The approved design has pirates, a drowned captain, a living Aztec civilization, an empire and undead Vikings, but nothing that connects them. One sentence does:

> **The sea keeps what it is owed.** Whatever is lost on it comes back changed.

| Sea | Relationship with the sea | What it kept: the boss | What players should feel |
|-|-|-|-|
| Home Waters | Pirates live off its leavings | The Drowned Captain, who tried to cheat it | Safe, sunny, scrappy |
| Jungle Coast | The cities pay it, and it leaves them alone | The Feathered Serpent, its collector | Watched, overgrown, deep |
| The Empire | Thinks it can own it | The Governor's flagship, crewed by men already lost | Exposed, ordered, outgunned |
| Frozen North | Broke a bargain and can't die | The World Serpent, the debt itself | Alone, cold, small |

Use it as a test. A new enemy, place or item should answer: *what does it take from the sea, or owe it?* If nothing, it probably belongs in another game.

## Method: layers, not one big noise function

Minecraft and Valheim both work this way. Each layer is a function of `(seed, x, z)` and the layers above it. It never depends on what was generated earlier, so any PC can build any chunk in any order and get the same land.

| Layer | Question | Method |
|-|-|-|
| 1. Sea | Which biome is this? | Direction and distance from the center, with the border bent by noise |
| 2. Islands | Where is land, and how big? | One possible island per 520 m square, moved around inside it, then shrunk to leave a channel |
| 3. Height | How high is this column? | The island's shape for its biome, plus noise. This is the height map |
| 4. Surface | What is it made of? | Height above sea, slope and biome |
| 5. Places | Where do docks, villages and temples go? | Score flat spots, pick the best, then level the ground under them |
| 6. Props | Where do trees and rocks go? | One roll per 4 m square, using the biome's list, skipping places |

`IslandMap` is layers 1 and 2, and `IslandGenerator` is 3, 4 and 6. `python tools/world_map.py --seeds 1-4` draws them from above, without opening a window.

![A whole world, 8 km across](img/world-map.png)

![The largest island of each kind, each picture 560 m across, with its outline from the sea](img/biome-islands.png)

### Rules a generator must keep

`test_island_map.gd` and `test_terrain.gd` check these.

1. The same seed gives the same land, whatever order it's asked in.
2. At least 60 m of water separates any two islands.
3. No land lies outside an island's radius, so a chunk only looks at nearby squares.
4. Every world has the home island, and what each kind promises: `promised` in its entry is the radius of its largest island, at least.
5. An island is all one biome. Borders fall at sea, so there's no blending problem.
6. `RandomNumberGenerator` is seeded from the place, such as `hash([seed, "props", chunk.x, chunk.y])`, never shared between chunks.

## Biomes

A biome is **data**: an entry in a file, not an `if` in the generator. It must differ in silhouette, not only color, because players see it first as an outline on the horizon.

| Biome | Shape | Tallest | Why this shape |
|-|-|-|-|
| Home | Round hill, wide beach | 0.22 x radius | Easy to land on and build on |
| Jungle | Flat terraces with cliffs between | 0.30 | Steps make room for temples, and for ambushes |
| Empire | Gentle on one side, cliff on the other | 0.20 | Forts sit on the cliff; the beach is the way in |
| Frozen | Sharp ridges cut by inlets | 0.42 | Fjords hide longships |

These are the entries `home`, `jungle`, `empire` and `frozen` in `game/data/islands.json`. Three more are there:

| Kind | Where | What it's for |
|-|-|-|
| `cay` | South | Flat sand, nowhere to hide. The south's own story is still undecided |
| `needle` | Anywhere, rare | 100 m tall with one path winding up it. A lookout sees it from two islands away, and everything from the top |
| `ring` | Anywhere, rare | A lagoon with one gate. Sail in to hide, and hope nobody follows |

To add one, add an entry. Every shape is the same few numbers, explained in `game/world/island_kind.gd`, so no code changes. Draw a few seeds, compare its outline with the others in black, then give it props, places and enemies. If the shape you want isn't possible, add a number that every kind can use, never an `if` for one kind.

**The sea can have biomes too** (#35: gooey water, icebergs). Treat those as a separate layer of noise over the four seas, not as more seas, so that they can overlap each other and any region. Each is an entry with a color, what floats in it and how it changes sailing.

## Size and pacing

At the sloop's 10 m/s:

| Distance | Time | Used for |
|-|-|-|
| 230 m | 23 s | Usual gap from one shore to the next |
| 1,400 m | 2 min 20 s | Edge of the Home Waters |
| 4,000 m | 6 min 40 s | Edge of the world |

- Islands are 25-45 m in radius (a stop), 60-100 m (a visit) or 150-250 m (an evening). Home is always 170 m.
- From any shore, at least one other island should be visible. `FarIslands` draws them in 4 m blocks out to 2,000 m.
- Every large island gets one landmark readable from the sea, such as a wreck, temple or tower.

## Using the islands from other code

Ask `world.terrain.generator.map`, and never keep a second list.

| You want | Ask |
|-|-|
| Islands around a place, nearest first | `map.near(point, meters)` |
| The island a place belongs to, or null at sea | `map.at(point)` |
| One you saved or were sent | `map.island(id)`. The `id` is permanent for a seed and version |
| All of them | `map.islands`, home first |

Each `Island` has an `id`, `title`, `kind`, `center`, `radius` and `peak`.

**Changed what a seed makes?** Raise `IslandGenerator.VERSION`, which also keeps older games out, and put the new answer in `test_known_answer`. Players' changes are saved against the original height, so new rules under an old save would corrupt it.
