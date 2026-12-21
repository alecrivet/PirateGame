# Design review, 2026-12-21

What was missing when this was written, with the evidence, and what to do first. Checked against `step-1-sail` with every open pull request merged on one PC.

## Already solid: don't redo it

- **Replication exists.** The host owns ships, each PC owns its player, deck positions are sent relative to the ship, and movement is smoothed. See [architecture.md](architecture.md).
- **Terrain is already a seeded height map** in 32 x 32 m chunks, built on other threads (#23, #26). It lacks biomes, not a method.
- **Rules are separate from drawing**, so they run headless and faster than real time.

## Missing, most urgent first

| # | Finding | Evidence | Do this |
|-|-|-|-|
| 1 | **You can't see where you're going.** The horizon from the starting dock is empty | Second shore is 297-335 m from the dock (seeds 1-20); land is drawn to 256 m. See the picture below | Draw a simple far version of whole islands, out to at least 1,500 m |
| 2 | **Hills are staircases you must jump up** | 25% of neighboring land columns on seed 1 differ by 1 m. `PlayerMotor` has no step-up | Decide on step assist, in [design-bible.md](design-bible.md). It affects feel, level design and AI |
| 3 | **The world generator knows exactly two islands** | `IslandGenerator` loops over two centers, with three surfaces and no biome | Move to the layers in [world.md](world.md) before step 2 saves worlds, because a new generator changes every saved island |
| 4 | **No prefabs** | The sloop is wired into `Game` (`const SLOOP`, `_add_ship`), the dock into `Ground` | Add prefabs before step 2's building pieces: [architecture.md](architecture.md) |
| 5 | **Every update goes to every player** | 344 bytes for 10 players and 1 ship. About 26 more things that size pass 1,200 bytes, where packets start to be split and lost | Send by distance before step 3 adds enemies |
| 6 | **No way for AI to find a path on land** | `Robot` walks in random directions; only `Helmsman` looks where it's going | [ai.md](ai.md), before step 3 |
| 7 | **Test reports have totals but no timeline** | `Recorder` keeps only the worst value. #13's unexplained 8.3 m/s walker is what a timeline would explain | Telemetry in [ai.md](ai.md). Useful now |
| 8 | **No art rules** | Voxel sizes and palettes are chosen in each model script | [art-bible.md](art-bible.md) |

![Morning view from the starting dock. The second island is straight ahead but isn't drawn.](img/dock-morning.png)

## Needs a decision from Brandon

1. **Step assist:** should walking up a 1 m block be automatic? Recommended: yes.
2. **The south:** open ocean, or the South Sea fleet from #27? The world map keeps the space free either way.
3. **What ties the world together:** the premise in [world.md](world.md) is a proposal.
