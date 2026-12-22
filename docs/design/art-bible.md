# Art bible

Read this before making or changing anything visible. Sizes are in [design-bible.md](design-bible.md). Pictures are from the game with pull requests #24 to #26 merged.

## The look in one line

**Chunky toy pirates in real light.** Shapes are simple and blocky; sun, haze and water do the work of making it feel like a place. That's the lesson from Valheim: low detail, rich light.

## Pillars

1. **Outline first.** You can name a ship, island or enemy from its black shape alone.
2. **Color means something.** Gold is treasure or usable. Red is pirate. Warm light is safe.
3. **Few colors, clearly apart.** No texture, no noise, no gradients inside a voxel.
4. **The sea is half of every picture.** It stays calmer than whatever floats on it.

## Where we are

| | |
|-|-|
| ![Island by day](img/island-day.png) | ![Aboard](img/aboard.png) |
| **Works:** clear outline, readable beach, grass and rock, soft haze at the horizon | **Works:** warm wood against blue water, strong shadows, a readable wheel |
| **Fix:** sand close to white, large hard-edged water patches that compete with the island | **Fix:** the ropes read as broken posts |
| ![Dusk](img/dock-dusk.png) | ![Night](img/dock-night.png) |
| **Works:** the best light in the game, use it for key moments | **Works:** stars, and a dark ship still readable |
| **Fix:** nothing glows as it gets dark | **Fix:** the sea is brighter than the land, and the sloop's lanterns give no light |

Every model, turning, is in the [gallery](../../art/previews/README.md). These four pictures are from before palms were added.

## Palette (now)

| | |
|-|-|
| Sand, grass, rock | `#C2A873` `#4A7530` `#6E6E73` |
| Sea, middle height | `#17618C` |
| Hull, deck, dark trim | `#8E5832` `#C49862` `#503220` |
| Pirate red, gold, canvas | `#9E2A24` `#ECB840` `#EEE4CA` |
| Ice: snow, pale, glacier, old seam | `#F0F5F9` `#9EC9DB` `#68A4BE` `#387094` |
| Slime, its shade | `#96E23E` `#68B830` |

Magenta in the pirate model is replaced by the player's coat color. Never use it for anything else.

Each sea adds three colors and one light **(proposal)**:

| Sea | Colors | Light | Shapes |
|-|-|-|-|
| Home Waters | Sand, palm green, sun-bleached wood | Clear and warm | Round, patched, leaning |
| Jungle Coast | Deep green, limestone, jade | Green haze, light shafts | Steps and wide bases; carved bands |
| The Empire | Whitewash, terracotta, steel | Hard and bright, short shadows | Square, repeated, symmetrical |
| Frozen North | Slate, snow, rune blue | Low sun, long shadows, thick fog | Sharp gables, tall prows |

Look at real Mexica, Spanish colonial and Norse buildings for these, not at other games' versions of them.

## Lighting

Light comes from `DayLook` (#25): one sun, one moon, a sky-colored fill, and fog that matches the horizon.

- **One warm, one cool.** Sun is warm and shade is blue by day. At night the moon is cool, so lanterns and fires must be warm.
- **Dark to light at night:** sea, then land, then players, then lamps. Darken the sea at night to restore this.
- **Light is a signal.** A lit window means someone's home. A lit dock means it's safe.
- **Anything that glows has a real light and an unshaded glowing face.** Keep about 8 lights near the camera, without shadows except the closest.
- **Fog hides the edge of the drawn world.** Change fog and draw distance together. Each sea changes fog color and thickness as you sail in, over about 200 m.

## References

Take the named quality, not the look. Link to references; don't commit other games' screenshots, because this repository is public.

| Reference | Take from it |
|-|-|
| [Valheim](https://store.steampowered.com/app/892970/) | Light and fog over simple models; each biome has its own mood |
| [Sea of Thieves](https://store.steampowered.com/app/1172620/) | Island outlines you can steer by; ships readable far away |
| [Veloren](https://veloren.net) | Voxel characters in a natural landscape |
| [Teardown](https://store.steampowered.com/app/1167630/) | Small voxels in realistic light; satisfying destruction |

## Blocky, always

Everything is voxels with one flat color each, including guns, animals and food. A smooth, detailed model makes everything beside it look broken, however good it is by itself: a realistic rifle has more triangles than 80 pirates. Real objects are welcome as *references*; rebuild them on the voxel grid in `art/models/`. Blender is fine for looking at a shape, not for the final file.

**Is it from the right time?** Think 1500 to 1750, plus the supernatural. Flintlocks, not modern guns. Jokes are welcome if they look like pirates made them: a skateboard is a plank on barrel-lid wheels.

## How this stays true

- Every model has a turning GIF in the [gallery](../../art/previews/README.md). `python tools/turntable.py` draws the changed ones and rewrites the page, and `tools/test_turntable.py` fails if one is missing, old, too big or left over.
- A new look, color or rule goes into this page in the same pull request. No test can check that.
- The GIFs show shape and color in plain light. Judge light in the game.
- This repository has no Git LFS, so every redrawn GIF stays in its history. Commit only the ones whose model changed.

## Before you call it done

1. Rebuild and draw it: `python art/build.py`, then `python tools/turntable.py`. Look at its GIF.
2. It reads at 64 pixels tall, and as a black outline.
3. It's the right size beside the pirate.
4. `python tools/check_models.py` passes, and its colors are from this page.
5. Take an in-game screenshot at 8:00, 18:00 and 0:00, and look at all three.
