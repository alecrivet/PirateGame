# Architecture: things, prefabs and replication

Read this before adding a new kind of thing to the game, or sending anything new over the network. **Now** is what the code does; **next** is a proposal.

## One way to build things

**This is settled. Don't mix in another.** Two half-used architectures are worse than either one.

> Content is a **data entry**. What's true about a thing now is **plain state**. What changes it is a **plain rule**. A **Godot node** draws it.

No ECS: it pays off with tens of thousands of similar things, we expect hundreds, and it would cost us Godot's physics and scenes. No component framework, event bus, service locator or class trees either. Changing this is a decision for the whole team in the chat, never something one pull request does.

Every thing has three parts, as `Ship` shows:

| Part | Example | Rule |
|-|-|-|
| **State**: plain data | `ShipState` | No nodes. This is what gets sent and saved |
| **Rules**: change the state | `SailModel`, `ShipControl` | No nodes, clock or global chance. Tests and simulations use these |
| **Node**: draws the state | `Ship` | Decides nothing |

How things affect each other (conditions, stats, fire that spreads) is in [systems.md](systems.md).

Prefer parts over inheritance: a burning crate is a crate with the condition burning, not a `BurningCrate`.

**When there are many of something**, such as arrows or debris, don't give each a script with `_process`. Keep their states in one array, update them in one loop, and draw them with a `MultiMesh`. Do this above roughly 200, or when a measurement says so.

### One system for each job

Before creating a manager, catalog or message, look here. If the job is listed, **extend that one**, even if yours would be nicer. Built a new one? Add it here in the same pull request.

| Job | The only system |
|-|-|
| A number to adjust | `Tuning` and `game/data/*.json` |
| What kinds of a thing exist | A catalog, as `ItemCatalog`: one JSON file, checked on loading, permanent names |
| Who holds what, and what lies around | `ItemWorld`, `Storage`, `ItemStack` |
| Changing the land | `DigWorld` asks and tells, `DigRules` decides, `TerrainData` holds every changed column |
| What a player holds, on every PC | `Hands` |
| Throwing and catching items, or launching one from anything (`Throwing.launch`) | `Throwing`, `throwing.json`, `ItemWorld.land` |
| Guns, and anything that flies, bounces, bursts or throws players | `Gunnery`, `GunCatalog` and `guns.json`, `PlayerMotor.shove` |
| One thing affecting another | `ConditionWorld`, `Things`, `Matter`, `Conditions`, `Stats` |
| What can be pointed at, and what it's called | `Sight`: whoever keeps the things has a `sights` method, listed in `Pointing.sources` |
| Showing a player where something is | `Markers` and `Marker` |
| Emotes | `EmoteCatalog` and `emotes.json`, `Emotes` |
| Particles and flashes | `EffectCatalog` and `effects.json` |
| Doing something with E | `Interaction` |
| Positions sent many times a second | `StateCodec`, `SnapshotBuffer` |
| Shared time | `NetClock` |
| Who's in the game | `Session` |
| Who can play together, and what a build is called | `Protocol` |
| Switching features on and off, and turning numbers, during play | `Features`, `Dials`, `LiveRules` |
| Holding or freeing the mouse | `MouseGrab` |
| Things that stand still: drawing them and bumping into them | `PropCatalog`, and `PropGroup` for any list of spots. `IslandProps` does it for the islands |
| Which islands there are, where, and their names | `IslandMap`: the one list for maps, villages and saves |
| Kinds of island | `IslandCatalog` and `islands.json` |
| The shape of the land, and what stands on it | `IslandGenerator`, and a biome catalog for the sea |
| How the sea looks, from above and from below | `Ocean` with `UnderWater`, colored by `SeaColors` |
| Sky, sun, moon and fog | `DayNight` and `DayLook` |

## Prefabs (next)

A prefab is a thing defined once and placed many times: change the definition, and every copy changes. Godot calls it a `PackedScene`. There are none yet: the sloop is wired into `Game` and the dock into `Ground`. Step 2's building pieces and step 4's cities, made of those same pieces, both depend on them.

```
game/prefabs/wall_wood/
  wall_wood.tscn     how it's put together: model, collision, sockets, scripts
  wall_wood.json     its numbers: health, material, cost
```

- `.tscn` files are text, so agents can write them without the editor.
- `Prefabs.create(&"wall_wood")` is the only way to make one. Nothing else loads a scene by path.
- The folder name is the **kind**. Saves and network messages use the kind, never a path. Never rename one that's been saved.
- Collision is made of boxes, not the detailed model.
- **Sockets** are `Marker3D` nodes named for what fits, such as `SocketWall1`. The origin is at the bottom center, facing `-Z`.
- A prefab can contain prefabs: a hut is walls and a roof, and a village is huts.
- One test loads every folder and checks: it opens, has collision, has all its numbers, fits the [grid](design-bible.md), and stays in its triangle budget.

Start with these, because they exist already: barrel, crate, palm, rock, dock, sloop. The sloop's collision keeps coming from `art/models/sloop.py`.

## Replication

### Now

- The host is also a player. It decides everything except each player's own movement.
- 20 times a second, players send their state to the host, and the host sends one packet with everything to everyone.
- Others are drawn about 0.1 s in the past, blended by `SnapshotBuffer`.
- Anyone aboard is sent relative to the ship. **Do the same for anything on a ship:** cargo, enemies, fires.

### Pick one of these for anything new

| Kind | Example | How to send it |
|-|-|-|
| **Can be worked out** | Waves, generated land, day and night | Don't. Use the seed and shared time |
| **Changes constantly** | Positions | Unreliable, 20 times a second, blended. A lost one doesn't matter |
| **Changes sometimes and must be right** | Door open, chest contents, dug land | Reliable, when it changes, **plus the full current state to anyone who joins or comes near** |
| **Happens once** | Cannon fired, sound | Event. Never the only record of a change, because late joiners miss it |
| **Asking for something** | Open, buy, fire | Reliable request to the host, which checks it and changes the state |

The usual bug is the third row sent as the fourth: a door opens for everyone present and stays shut for whoever joins later. Every new state needs a test where someone joins afterward.

### Room to grow (next, before step 3)

A player takes 31 bytes and a ship 32. Ten players and a ship make a 344-byte packet; to nine other players, the host uploads about 62 kB/s.

| Limit | Reached at | Fix |
|-|-|-|
| About 1,200 bytes a packet, before it's split | About 26 more things | Send each player only what's near them, in several packets |
| Host's upload | 100 enemies sent to everyone is about 640 kB/s | Near (60 m): 20 times a second. To 250 m: 5 times. Further: nothing |
| `ship_id` is one byte | 255 ships | Give everything one 32-bit network ID before adding a second kind of moving thing |

**Who can play together** is worked out, not numbered: `Protocol` fingerprints the rpcs, the packed state, content names, what the world and ships are made from, and the engine, so builds that agree on those join each other. Raise `Protocol.REVISION` only for a change it can't see, such as a message that keeps its shape but means something else.

"Near" is measured for each player. Crews split up, so nothing may use one current area.
