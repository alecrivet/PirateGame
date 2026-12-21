# Pirate Game: Overall Design

Status: approved 2026-12-21
Date: 2026-12-21

Items marked **(call)** are Claude's decisions, not Brandon's. Change any of them.

## Intent

A blocky co-op pirate game for Brandon and friends, built over the holidays for fun and to try Claude's newer abilities, including code-generated 3D models. It is not a commercial product.

It works if a few friends can join one evening and each find something worth doing, together or apart.

## Goals

- 2-10 players, co-op.
- Minecraft-like blocky look.
- Valheim-like progression: gather, craft better gear, beat a boss, reach somewhere harder.
- Upgradeable tools, weapons, armor and ships.
- Sailing, ship battles, island exploration, base building and boss hunts, all able to happen at once in different places.
- Basic terraforming: dig, raise and level, down to a limit.
- Enemy cities you can raid, pillage and destroy.
- Pirates, conquistadors, Aztecs, and Vikings in the north.
- Built in steps, each one playable with friends.
- Fully developed by AI: Claude can build, run, test, look at and balance the game without anyone clicking through an editor.

## Non-goals

- A fully diggable world.
- Player-versus-player combat **(call)**.
- Realistic graphics or smooth, detailed characters.
- Cheat protection. Players are friends, so the game trusts them **(call)**.
- Voice chat. Use Discord **(call)**.
- Consoles, phones, or a store release.

## Anti-goals

The game has failed, even if it technically works, if:

- walking around on a moving ship feels jittery or slippery;
- joining a friend's game takes more than a few minutes of setup;
- everyone has to stay together for the game to work;
- progress turns into a grind with no trips worth taking.

## Constraints

- Costs nothing: free tools, no paid services, no Steam app fee.
- Any free software may be installed on Brandon's PC.
- Windows PCs only **(call)**.

## Approaches considered

| Approach | Strength | Trade-off |
|-|-|-|
| **Godot 4 (picked)** | Text-based scenes and code, small downloads, quick to change and test | Fewer ready-made systems; we write the ship handling |
| Unreal 5 | Strong built-in character networking and realistic visuals | Heavy tooling, slow builds, much of the content is binary; realism isn't needed |
| Browser (Three.js) | Friends join by clicking a link | Physics, saves, networking and performance are mostly on us |

Brandon chose Godot. Unity was dropped because it offered no clear gain over Godot here.

## The world

The home waters sit in the middle. Which way you sail decides what you face **(call)**.

```
                    NORTH
             The Frozen North
          Vikings, fjords, sea ice
                      |
  WEST                |                 EAST
  Jungle Coast --- Home Waters --- The Empire
  Aztec cities,    pirates,         conquistador
  temples          castaways        forts, galleons
```

| Tier | Sea | Who you meet | Materials | Signature gear | Boss |
|-|-|-|-|-|-|
| 0 | Starting island | Crabs, boars | Driftwood, stone, hide | Club, stone axe, hide armor | None |
| 1 | Home Waters | Rival pirates, cursed skeletons | Iron, copper, hardwood | Cutlass, flintlock pistol, buccaneer coat | The Drowned Captain and his ghost ship |
| 2 | Jungle Coast | Jaguar and eagle warriors, temple guardians | Obsidian, jade, gold | Macuahuitl (obsidian-edged club), atlatl (spear-thrower), jaguar armor | The Feathered Serpent |
| 3 | The Empire | Conquistadors, war galleons | Steel, black powder | Rapier, musket, breastplate and morion helmet | The Governor's flagship |
| 4 | Frozen North | Undead Vikings, longships | Rune-iron, whalebone | Bearded axe, harpoon, rune mail | The World Serpent |

Theme calls **(call)**:

- Players are pirates. The conquistadors are the rival empire, and their armor and guns can be looted and forged.
- The factions fight each other too. Conquistador landing parties attack the Jungle Coast, and players can join in or profit from it.
- The Aztecs are a living civilization, not only enemies. Some cities trade with you if you help defend them. Temple guardians and the serpent are supernatural.
- The Vikings are a lost expedition kept undead by the ice, which explains why they're still around.

World size **(call)**: everything fits within about 4 km of the center. That's roughly 7 minutes of sailing from middle to edge at 10 m/s, and it stays within the range where standard positions remain precise.

## Progression

1. Gather a tier's materials on its islands.
2. Build and improve workstations at your base.
3. Craft that tier's tools, weapons, armor and ship parts.
4. Find the items that summon the boss by exploring, raiding and following treasure maps.
5. Beat the boss. Its trophy unlocks the tool and hull needed for the next sea.

### Gear **(call)**

- **Tools:** axe, pickaxe, shovel, hammer. Better tools harvest tougher materials.
- **Weapons:** melee, thrown, and slow-loading firearms.
- **Armor:** head, chest, legs. Each tier's set has a small bonus that suits its theme.
- **Upgrades:** each item has levels 1 to 4. Higher levels need a better workstation and more material.
- **Old gear stays useful:** each tier adds choices, not only bigger numbers. A musket hits hard but reloads slowly; an atlatl is quick and quiet.

### Ships **(call)**

| Ship | Comfortable crew | Arrives in |
|-|-|-|
| Rowboat | 1-2 | Step 2 |
| Sloop | 1-4 | Step 1 |
| Brigantine | 3-6 | Step 4 |
| Galleon | 5-10 | Step 5 |

Hull, sails and cannons upgrade separately. Hull tier decides which seas you can survive. Ships are set designs with upgradeable parts, not built block by block.

### Death **(call)**

You respawn at your bed, or on a ship with a bed. Your carried items stay in a marker where you died. Equipped gear stays with you. A lost ship can be rebuilt, and its cargo floats where it sank.

## Terraforming and building

- Terrain is a grid of 1 m block columns. Each stores a height and a surface material.
- A shovel can dig, raise or level a column, up to 8 blocks from its original height **(call)**.
- No sideways tunnels. Caves and temples are separate, pre-made places with entrances.
- Bases are built from snap-together pieces such as walls, floors, roofs and docks, not single blocks.

## Raiding cities

Brandon wants enemy cities to be destructible, and raiding and pillaging them to be a main activity. How it works **(call)**:

- **Cities are made of the same pieces players build with.** Walls, roofs, gates and towers each have a material and health. One system covers building, damage and repair for both sides.
- **Destruction goes piece by piece.** Cannons, powder kegs, fire and axes break pieces into blocky debris. Pieces that lose their support collapse. Stone resists weapons that shred wood, so cannons and better tools open new targets.
- **Pillaging pays.** Storehouses, treasuries, homes and docks hold loot that suits their purpose. The best is locked up or defended, and heavy treasure has to be carried back to the ship while people chase you.
- **Cities fight back.** Lookouts raise an alarm, then garrisons, wall cannons and patrol ships respond. You can shell the walls from the sea, land and storm the gate, or sneak in at night.
- **Raids have consequences.** Each faction remembers what you've done. Wreck a city and its patrols hunt you and its friends stop trading. Aztec cities can be allies or targets, so that choice is yours.
- **Cities recover.** Survivors rebuild over several in-game days, with stronger defenses each time, so a city can be raided again but not farmed.
- **The host saves only the damage**, on top of the generated city, the same way terrain works.

| Sea | Raid targets |
|-|-|
| Home Waters | Pirate hideouts and a small colonial port |
| Jungle Coast | Walled temple cities |
| The Empire | Harbor forts and a fortified capital |
| Frozen North | Longhouse villages and a frozen stronghold |

Simulated crews also raid cities, to check loot per hour, difficulty by crew size, and that no weapon flattens a city too easily.

## Technical foundations

These apply from step 1, because they are hard to add later.

- **Hosting:** one player hosts and also plays. The world is saved on the host's PC and is available while the host is running it. A no-graphics server mode uses the same code.
- **Who decides what:** each player's game controls that player's own movement. The host decides everything else: ships, enemies, items, terrain and saves.
- **Split crews:** the host runs every area that has a player in it. No system may assume there is one "current" area.
- **Aboard ships:** a player on a ship is tracked relative to that ship, never by world position.
- **Seeded world:** islands come from a seed, so only changes are sent and saved.
- **Swappable connection:** game code doesn't know whether it runs over Steam or a direct address.
- **Language:** GDScript with typed variables **(call)**. A slow hot spot can be rewritten later if measurements show the need.

## Built for AI development

Brandon wants the game fully developed by LLMs, including simulating around 1,000 runs to find damage problems and gear that is too strong. That sets these rules for every step:

- **Rules are separate from graphics.** Damage, enemies, crafting, sailing and loot run without a window, much faster than real time. The game and the simulator use the same code, never a copy.
- **Numbers live in data files.** Damage, health, costs, speeds and drop rates sit in `game/data/*.json`, checked for mistakes on load. Balancing means editing data, not code.
- **Runs are repeatable.** All chance comes from a given seed, so any strange run can be replayed exactly.
- **Everything has a command.** Setup, tests, simulations, screenshots, model previews and exports each run from one command, and report results as text or JSON with a pass or fail code.
- **No editor-only work.** Scenes, models, sounds and settings are text or are generated by scripts.
- **`AGENTS.md` explains the project** well enough for a new session to start work from it.

### Balance simulations

From step 3 on, simulated crews play fights, ship battles, boss attempts and whole tiers of progression. Each combination of gear, crew size and player skill (poor, average, good) gets many seeded runs. Reports cover win rate, time to win, damage dealt and taken, deaths, and materials gathered per hour.

Starting limits **(call)**, adjusted once there is real data:

| Check | Flagged when |
|-|-|
| One weapon outclasses its tier | It wins over 15 percentage points more often than the tier's average |
| One item matters too much | Swapping only that item changes the win rate by over 20 points |
| An item is pointless | It is never the best choice in any situation |
| A boss is too easy or too hard | An average crew in that tier's gear wins under 40% or over 80% of attempts |
| Crew size is unfair | Win rate differs by over 20 points between 2 and 10 players |
| Progress is a grind | A tier takes over twice its planned time |

Simulations find broken numbers, dominant gear and dead ends. They can't tell whether the game is fun, and simulated players fight differently from people, so playtests with friends still decide the final feel.

## Art

- Models are blocky and generated by Python scripts that output `.glb` files, so any model can be changed and rebuilt.
- Characters, creatures and props use 1/16 m voxels. Ships use 1/4 m voxels **(call)**.
- Characters are made of rigid parts (head, body, arms, legs) that move like Minecraft's.
- Every model is rendered to an image and looked at before it goes into the game.
- Sound uses free, properly licensed effects, with licenses recorded in the project.

## Build order

Each step gets its own detailed design and plan.

| Step | What you can do at the end |
|-|-|
| 1. Sail | Join a friend, walk around on a moving ship, reach a second island |
| 2. Settle | Gather, craft tier 0 gear, build a base, terraform, save |
| 3. Fight | Swords, pistols, cannons, enemies, sinking and repairs, destructible buildings, tier 1 gear |
| 4. Conquer | Finish the Home Waters: raid and pillage the first port, treasure maps, the Drowned Captain, upgrades, brigantine |
| 5. Expand | Jungle Coast, then the Empire, then the Frozen North, one at a time, each with bigger cities to raid |

## Left to the builder

Exact numbers (damage, costs, speeds), island shapes, enemy behavior, menu layout, and names, within the rules above.
