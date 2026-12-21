# Metrics: how big things are

Everything is sized around the player. Read this before making any model, building piece, ship or place. **Now** values were measured from the code and models; **rule** values are proposals to build to.

## The player (now)

| | |
|-|-|
| Collision | 1.8 m tall, 0.6 m wide |
| Model | 1.81 m tall, 0.62 m wide |
| Walk, run, swim | 4, 7, 3 m/s |
| Jump | 1.25 m high: clears one block, not two |
| Use things within | 2 m |
| Camera | 6 m behind (2 to 12), at 1.7 m |

From gravity 20 and those speeds, a jump lasts 0.71 s and covers about 2.8 m walking or 4.9 m running on the flat.

## What that means for the world (rule)

| Thing | Size | Why |
|-|-|-|
| Terrain step | 1 m: passable. 2 m: a wall | Use 2 m on purpose, to steer people |
| Path | 3 m wide | Two pirates pass, and the camera fits |
| Door opening | 1.5 x 2.5 m | Player plus a hat and a carried chest |
| Ceiling | 3 m, or 4 m in rooms where people fight | Lower than this, the camera is pushed into the player's back |
| Room | 4 x 4 m or more | The same reason |
| Gap to jump | 2 m easy, 4 m needs a run, 6 m impossible | Leaves a margin below the real limits |
| Low cover, rail | 1 m | Stops walking, can be jumped |
| High cover | 2 m | Hides a player completely |

## Step assist (decision needed)

A quarter of neighboring land columns differ by 1 m, so walking uphill means pressing jump constantly. Recommended: `PlayerMotor` walks up 1 m blocks by itself, with the camera and model easing up over about 0.15 s. Then 1 m is a slope and 2 m is a wall, for players and AI alike. Smoothing the terrain mesh instead would lose the blocky look and break digging.

## Grids

| Thing | Voxel | Snaps to |
|-|-|-|
| Terrain | 1 m | 1 m |
| Building pieces | 1/8 m | 2 m wide, 3 m tall, 0.25 m thick |
| Ships | 1/4 m, with 1/8 m for wheel and anchor | |
| Trees and rocks | 1/8 m | |
| Characters, handheld things, small props | 1/16 m | |

A 2 m piece covers two terrain columns, so bases line up with the ground.

## Models (now)

| Model | Width x height x length (m) | Triangles |
|-|-|-|
| Pirate | 0.62 x 1.81 x 0.69 | 714 |
| Sloop | 7.0 x 16.75 x 16.5; the hull is 5 x 14 | 5,540 |
| Dock | 4 x 16, posts 6 m deep | 2,012 |
| Palms | 5 to 7.25 tall | 2,652-3,654 |
| Rocks | 1 to 2.4 tall | 552-1,272 |
| Barrel, crate | 1 tall | 1,096 and 1,068 |

A barrel costs more than a pirate. Budgets (rule): small prop 500, tree 2,000, character 1,500, ship 10,000. Draw repeated props with `MultiMeshInstance3D`.

## Ships (rule)

| Ship | Hull | Draft | Needs a channel |
|-|-|-|-|
| Rowboat | 4 x 1.5 m | 0.5 m | 6 m |
| Sloop | 14 x 5 m (now) | 1.5 m (now) | 12 m |
| Brigantine | 24 x 7 m | 2.5 m | 20 m |
| Galleon | 36 x 10 m | 3.5 m | 30 m |

Decks need 1.5 m of clear walkway past anything standing on them.
