# Design bible: how big, how fast, how far

Every size, speed and distance in the game follows from the player. Look here **before** you make anything, and use these numbers instead of guessing. What it should *look* like is in the [art bible](art-bible.md).

- **Now** means it's in the game. Tests compare those numbers with `game/data/`, so they can't go stale.
- **Rule** means build to this. To change a rule, change it here and say so in the chat.

![Everything at one scale. There's a line every half meter.](img/size-chart.png)

Redraw it with `python tools/check_models.py --chart`.

## The player (now)

| | Value | Setting |
|-|-|-|
| Walk | 4 m/s | `player.walk_speed` |
| Run | 7 m/s | `player.run_speed` |
| Swim | 3 m/s | `player.swim_speed` |
| Jump height | 1.25 m | `player.jump_height` |
| Gravity | 20 m/s² | `player.gravity` |
| Reach, to use things | 2 m | `player.reach` |
| Reach, to pick things up | 1.6 m | `inventory.pick_up_reach` |
| Nearby speech and bubbles, to reach the whole sloop and the dock beside it | 20 m | `chat.range` |
| Speech bubble above the feet, to clear a tall hat | 2.3 m | `chat.bubble_height` |

The body is a capsule 1.8 m tall and 0.6 m wide. The camera sits 6 m behind (2 to 12 m), at 1.7 m high. A jump lasts 0.7 s and covers 2.8 m walking or 4.9 m running.

## What stops a player (now)

Measured in the game by walking into ledges:

| Ledge | What happens |
|-|-|
| Up to 0.08 m: one small voxel | Walks over it |
| **0.1 m to 1.2 m** | **Stops dead. Has to jump** |
| 2 m: two terrain blocks | A wall |

**So normal stairs don't work.** Until there's step assist, give stairs and doorsteps a hidden ramp of 40° or less as their collision. Never leave a lip of two voxels or more where people walk.

## Speeds (rule)

Players must be able to tell what they can outrun. Pick a row; don't invent a speed.

| Speed | Who | Feels like |
|-|-|-|
| 1.5 m/s | Wandering, grazing, patrolling | Calm |
| 3 m/s | Slow and heavy: undead, golems, big slimes | Walk away from it |
| 5.5 m/s | Most enemies | Walking won't do, running will |
| 7 m/s | Never, except below | Can't be escaped or caught, so it's dull |
| 9 m/s, for 2 s at most, then 2 s of rest | Leaps and charges: jaguar, boar, slime jump | Dodge it |

In water, subtract a third for anything that isn't at home there. Anything at home there may swim 5 m/s, which beats every swimmer, so give people a way out.

| Ship | Top speed | Turning |
|-|-|-|
| Rowboat | 4 m/s | 45° a second |
| Sloop (now) | 10 m/s, `ship.max_speed` | 18° a second, `ship.turn_degrees_per_second` |
| Brigantine | 11 m/s | 13° a second |
| Galleon | 8 m/s | 8° a second |

A small ship escapes by turning, a big one wins by staying. Other ways to travel, such as skateboards and dolphins, stay at or below 12 m/s: at 256 m of drawn land, faster than that outruns the world.

## Size classes (rule, checked)

Every model has one class, in [`art/sizes.json`](../../art/sizes.json). `python tools/check_models.py` compares the finished file with its class, and the tests fail if it doesn't fit.

| Class | Longest side | Tall | Voxel | Triangles |
|-|-|-|-|-|
| `item_small`: knife, bottle, fruit | 0.2-0.55 m | up to 0.55 m | 1/16 m | 700 |
| `item_one_hand`: axe, cutlass, pistol | 0.55-0.95 m | up to 0.45 m | 1/16 m | 700 |
| `item_two_hand`: musket, harpoon, blunderbuss | 0.95-1.8 m | up to 0.45 m | 1/16 m | 1,000 |
| `prop`: barrel, crate, chest | 0.4-1.5 m | 0.4-1.2 m | 1/16 or 1/8 m | 1,200 |
| `rock` | 1-3 m | 0.9-2.5 m | 1/8 m | 1,500 |
| `iceberg` | 8-45 m | 0.9-30 m | 1 m | 2,500 |
| `tree` | 2-7 m | 4-12 m | 1/8 m | 4,000 |
| `person` | 0.5-1 m | 1.7-2 m | 1/16 m | 1,500 |
| `creature_small`: crab, slime | 0.4-1.4 m | 0.3-1 m | 1/16 m | 1,000 |
| `creature_large`: boar, jaguar | 1.4-4 m | 1-3 m | 1/16 or 1/8 m | 2,500 |
| `boss` | 4-40 m | 3-20 m | 1/8 or 1/4 m | 10,000 |
| `building_piece` | up to 2 m | up to 3 m | 1/8 m | 800 |
| `dock` | 4-24 m | up to 2.5 m | 1/16 m | 3,000 |
| `ship` | 3-45 m | up to 35 m | 1/8 or 1/4 m | 12,000 |

- **Handheld things are about 1.5 times real size,** so they read from 6 m away. A real 30 cm knife becomes 0.45 m.
- **The origin is at the foot, in the middle,** and `y = 0` is the ground. Only rocks, trees, docks and ships reach below it.
- **Items lie flat with their length along X.** Everything else faces `-Z`.
- **Color comes from the corners of each voxel.** The game draws no textures.
- Nothing fits? Add a class to `art/sizes.json` and this table, in its own commit, and say why.

## Buildings (rule)

Pieces snap to 2 m across and 3 m up, so two terrain blocks carry one piece.

| Thing | Size |
|-|-|
| Wall | 2 x 3 m, 0.25 m thick |
| Floor, roof | 2 x 2 m, 0.25 m thick |
| Door opening | 1.5 x 2.5 m: a player, a hat and a carried chest |
| Window | 1 x 1 m, 1 m above the floor |
| Smallest room | 4 x 4 m, 3 m high, or the camera ends up in the player's back |
| Room to fight in | 8 x 8 m, 4 m high |
| Table, bench, counter | 0.8, 0.5 and 1 m high |
| Rail, low cover | 1 m: stops walking, can be jumped |
| High cover | 2 m: hides a whole player |
| Ladder | 0.75 m wide; climbing is 2 m/s |

## Ground (rule)

| Thing | Size |
|-|-|
| Terrain block | 1 m. One block up is a jump, two is a wall: use two on purpose |
| Path | 3 m wide; 2 m between trees |
| Fall | 4 m or less never hurts, more bruises: `matter.safe_fall_height`. Water breaks any fall |
| Gap to jump | 2 m easy, 4 m needs a run, 6 m impossible |
| Clearing for a base | 20 x 20 m, with no more than 1 m of height change |
| Village | 40-80 m across, with 4 m streets |
| Cave tunnel | 4 m wide and 4 m high; 3 m is the least |
| Landmark | At least 15 m tall, or it can't be seen from the next island |

## Ships (rule)

| Ship | Hull | Draft | Channel | Clear deck past anything |
|-|-|-|-|-|
| Rowboat | 4 x 1.5 m | 0.5 m | 6 m | None |
| Sloop (now) | 14 x 5 m | 1.5 m | 12 m | 1.5 m |
| Brigantine | 24 x 7 m | 2.5 m | 20 m | 2 m |
| Galleon | 36 x 10 m | 3.5 m | 30 m | 2 m |

## Fighting distances (rule)

| | Reach or range |
|-|-|
| Small, one-handed, two-handed swing | 1.5, 2 and 2.6 m |
| Thrown | 20 m |
| Pistol, blunderbuss, musket | 25, 10 and 60 m |
| Ship's cannon | 150 m |
| An enemy notices you | 15 m, or 25 m if you run |
| An enemy gives up | 40 m from where it started |

People need to notice each other from further than they fight:

| | Range |
|-|-|
| A shout or a laugh is heard (now) | 60 m, `sound.voice_heard_within` |
| A friend's pointing is shown (now) | 300 m, `pointing.seen_within`: more than a crew spreads out on one island |

An enemy always shows an attack at least 0.5 s before it lands. With other players drawn 0.1 s in the past, anything quicker feels unfair.

## Distances at sea (now and rule)

A sloop covers 100 m in 10 s. Something worth looking at should appear at least every 45 s, so every 450 m. Island sizes and spacing are in [world.md](world.md).
