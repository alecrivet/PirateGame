---
name: vfx
description: Visual effects - particles, splashes, smoke, sparks, explosions, muzzle flashes, hit effects, trails, screen shake, and showing that something is wet, burning or cursed. Use when adding or changing any effect, or when something happens and players can't see it.
---

# Visual effects

An effect is **an entry in `game/data/effects.json`**, not a scene or a script. Say what it tells the player in `about`. If you can't, don't add it.

| Remember | |
|-|-|
| Look | Solid cubes of 1/16, 1/8 or 1/4 m that shrink away. No textures, soft smoke or fading |
| Limits | 64 cubes, 2 s, 4 colors. Checked when the game starts |
| Color | Orange fire, pale water, green slime, teal ghosts, gold only for treasure |
| Danger | Shows at least 0.5 s before it lands |
| Never | More than 3 flashes a second, blood, or hiding a player for over 0.5 s |

## Do it

1. Copy the closest entry in `effects.json`. `loop` lasts as long as a state, `burst` plays once.
2. A condition shows it through its `"look"`, which may also have a `"sound"` (see `humming`). For anything else, use `EffectCatalog.create(&"splash")`.
3. Add it to what it belongs to: the ship if it's aboard, the world if it should stay behind.
4. Draw it from state this PC already has. An effect never decides anything.
5. `python tools/test.py effects`, then look at it in the game: day, night, close, far, and with your back to a wall.

Read more only if you need it: [color, timing, priorities, multiplayer](../../../docs/design/vfx-bible.md).
