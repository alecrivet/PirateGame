# AI: finding a way, sensing, and proving it works

Read this before building an enemy, animal, crew member, enemy ship or test robot. It borrows from robotics, because a character in this game has a robot's problem: a goal, imperfect knowledge, and a world that changes.

## Sense, think, act

| Step | Does | Runs | Rule |
|-|-|-|-|
| **Sense** | Turns the world into a small list of facts | 5-10 times a second | The only step that may ask about the world |
| **Think** | Chooses a goal and a path | 2-5 times a second | Plain class: facts in, decision out |
| **Act** | Turns the decision into a `MoveInput` | Every tick | Uses the same input as a player, never sets a position |

`Robot` already acts through `MoveInput`, and `Helmsman` is a plain class. Keep both habits: AI then obeys the same speed, collision and boarding rules as people, and can run headless. Spread thinking across ticks so 50 enemies don't all think at once.

## Finding a way: three maps

| Where | Use | Why |
|-|-|-|
| **Land and buildings** | Navmesh, one region per 32 m chunk | Handles floors above floors, and one chunk can be rebuilt alone |
| **On a ship** | One navmesh per kind of ship, in the ship's own space | Players already move on a still `DeckCopy`. A navmesh there never moves either |
| **Sea** | A coarse grid of water deep enough for the hull, then steering | A ship can't turn on the spot, so a navmesh path is no use to it |

A **navmesh** is a simplified map of where a body can stand. Godot bakes it from collision shapes for a body of a given size, and `NavigationServer3D` finds paths on it.

Tried headless on this project's own land and sloop:

| Test | Result |
|-|-|
| One chunk, climbing at most 0.25 m (Godot's default) | **43 disconnected pieces.** Every 1 m block is a wall |
| The same chunk, climbing 1 m | 3 pieces, baked in 11 ms |
| Sloop deck, built from `sloop_layout.json` | Baked in 2 ms; the path from wheel to bow goes around the mast |

So:

- Set `agent_max_climb` to 1.0. The body must then really be able to climb 1 m, which is the step assist decision in [design-bible.md](design-bible.md). Otherwise characters walk into steps forever.
- Bake from the same faces and boxes as collision, away from the main thread. 11 ms is most of a 16.7 ms frame.
- Rebuild a chunk's region when `chunk_changed` fires or a building piece changes, at most about twice a second.
- Bake only near players, for **every** player on the host. Far enemies move along a straight line, or not at all.
- Use a separate navigation map for each kind of ship and body size.
- In scripts and tests, wait a few physics frames after adding a region. Before that, every path is empty. For repeatable tests, turn off `use_async_iterations` on the map and region.

A path says where to go, not how to avoid a barrel that just rolled in the way. That's what sensing is for.

## Sensing: "lidar" and friends

Lidar sends out a fan of rays and records how far each one gets. In a game that's a cheap, honest sense: what blocks the ray blocks the character.

| Sensor | Tells you | Use for |
|-|-|-|
| **Ray fan** | Distance to the nearest thing in each direction | Avoiding obstacles |
| **Down rays ahead** | Whether there's ground, and how far down | Edges, docks, rails |
| **Body sweep** (`ShapeCast3D`) | Whether the whole body fits | Doors and gaps that a thin ray slips through |
| **Sight ray plus a view angle** | Whether A can see B | Noticing players. Remember where they were last seen |
| **Height sampling** | Whether water is too shallow along a line | Ships. No physics needed, so simulations can use it |

`Helmsman` is already a height-sampling lidar: up to 49 courses, three lines wide, 90 m ahead. It takes the first clear course nearest its goal. A 15-ray, 60 m scan of real island data took 0.46 ms here, so scan 5-10 times a second, not every tick, and share the results.

**Turning a scan into a direction.** Score each direction, then take the best:

```
score = how well it faces the goal
      - danger, rising as the ray gets shorter
      + a small bonus for the current direction, to stop dithering
```

Sensors see the world as it was drawn or simulated at that moment. On a ship, cast rays in the deck copy's space, not the world's.

## Getting unstuck

Every moving AI needs this from the first day:

1. Moved less than 0.5 m in 2 s while trying to move? It's stuck.
2. Sidestep or jump. Then find a new path. Then give up on the goal.
3. **Count and log every time.** A rising count is a bug in the land, the navmesh or the AI.

## Telemetry: explain it, don't guess

Telemetry is a record of what happened, tick by tick. `Recorder` reports only totals, such as "fastest walker: 8.3 m/s". It can't say when, where or why. A timeline can.

**One JSON object per line**, in `out/telemetry/RUN.jsonl`, only when `--telemetry=PATH` is given (next):

```json
{"t": 12.35, "seed": 7, "who": "Bot3", "event": "tick", "mode": "ABOARD", "ship": 1, "pos": [1.2, 1.5, -3.0], "speed": 4.0, "goal": [0, 1.5, 4], "nearest": 0.8}
{"t": 12.40, "seed": 7, "who": "Bot3", "event": "stuck", "pos": [1.2, 1.5, -3.0], "path_left": 6.1}
```

- Use game time, never the PC's clock, so two PCs' logs line up.
- Log **ticks** at 10 a second, and **events** when they happen: changed mode, chose a goal, new path, stuck, boarded, fell in, corrected.
- Record what it sensed and what it chose. "Why did it do that?" is the question you'll have.
- Write positions relative to the ship when aboard.
- Never log names, Steam IDs or addresses. The repository is public.

**The loop:** run many seeds, collect numbers, find the worst seed, replay only that one with full telemetry, fix it, and keep the seed as a test.

| Measure | First limit |
|-|-|
| Reached its goal | At least 99% |
| Stuck | Under 1 per 10 minutes, and never for good |
| Path walked / shortest path | Under 1.3 |
| Left the ship or dock by accident | 0 |
| Time spent thinking, all AI, on the host | Under 2 ms a tick |

## Build in this order

1. `--telemetry` for the robots that exist. It helps with #13 today.
2. Stuck detection in `Robot`, replacing random walking on islands with "walk to a point".
3. The deck navmesh. It's small, still, and has clear right answers.
4. The land navmesh for chunks near players.
5. A first animal, such as a crab, using all of it.
