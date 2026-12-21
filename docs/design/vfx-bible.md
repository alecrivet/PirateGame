# VFX bible: splashes, smoke, sparks and flashes

An effect **tells players something**. If you can't say what in one short sentence, don't add it: that sentence is the effect's `about`. Colors and light are in the [art bible](art-bible.md), sizes in the [design bible](design-bible.md).

## The look

**Little solid cubes that fly, fall and shrink.** The same toy world, coming apart for a moment.

| Do | Don't |
|-|-|
| Cubes of 1/16, 1/8 or 1/4 m | Soft smoke pictures, textures, streaks, lens flares |
| 1 to 4 flat colors, one for each cube | Blends and rainbows |
| Shrink away at the end | Fade out: see-through cubes sort badly and cost more |
| Break a thing into cubes of its own colors | The same gray puff for everything |
| Coins, feathers, fish bones, hats | Blood. Hits throw splinters, stuffing and stars |

Go larger than life in **shape and timing**: too many feathers, a smoke ring, a hat that lands last. Not in the number of cubes.

## What matters most

When there's too much on screen, the lowest goes first:

1. **Danger about to happen:** a lit fuse, a raised club. Never hidden, and at least 0.5 s early.
2. **What you just did:** hit, dug, fired.
3. **What state something is in:** wet, burning, drunk.
4. **Mood:** embers, spray, fireflies.

## Color means something

| Color | Means |
|-|-|
| Orange and yellow, glowing | Fire and heat. Always hurts |
| White and pale blue | Water, spray, cold |
| Amber | Drink and good cheer |
| Sickly green | Slime and poison |
| Teal, glowing | Ghosts and magic. Nothing ordinary glows teal |
| Gold sparkle | Treasure. Never anything else, or people stop looking |
| Gray and black | Gun smoke, burnt things |

Color is never the only sign: the shape or movement differs too, for color-blind players.

## Timing

| Effect | Lasts |
|-|-|
| Hit, spark, footstep | 0.1-0.3 s |
| Splash, puff, muzzle smoke | 0.5-1 s |
| Explosion | 1.5 s: a flash of 0.1 s, then debris, then smoke |
| A loop | As long as what it shows, and not a moment longer |

## Limits (checked when the game starts)

| | Limit |
|-|-|
| Cubes in one effect | 64 |
| A cube lasts | 2 s |
| Colors | 4 |
| Drawn from | 1.5 to 60 m from the camera |

**The 1.5 m matters.** When a wall pushes the camera in, one 6 cm droplet fills the screen.

These aren't checked, so look:

- About 2,000 cubes on screen in the busiest fight.
- Nothing hides a player or an enemy for more than 0.5 s.
- No more than 3 flashes a second, anywhere on screen. More can cause seizures.
- Screen shake is at most 0.3 s, and only from something big and close.
- An effect that glows shares the limit of 8 lights near the camera.

## Multiplayer

- **An effect decides nothing.** The host's state decides, and each PC draws.
- **A loop follows state.** `PlayerEffects` reads each player's conditions, so late joiners see it with nothing sent.
- **A burst follows a change this PC can see,** such as someone starting to swim. If it can't be seen from state, send an event.
- **On a ship, belong to the ship.** At 10 m/s, anything left in the world streams off the stern.
- **Where it happened, stays there.** A splash stays on the water, not on the diver.

## Adding one

1. An entry in `game/data/effects.json`. Start from the closest one.
2. Hook it up. For a condition, that's its `"look"`. Otherwise `EffectCatalog.create(&"splash")`, added to what it belongs to.
3. `python tools/test.py effects`.
4. Look at it in the game, by day and at night, from 3 m and from 30 m, and with your back against a wall.

Need something cubes can't do, such as a trail, a ring or a beam? Add it to `EffectCatalog` as a new `kind` with its own limits here. Don't make a one-off scene.
