---
name: add-item
description: Add something players can carry - a tool, weapon, gun, food, drink, material or treasure. Use for any request like "add a knife", "we need a grenade launcher" or "put cigars in the game", from the model through to playing with it.
---

# Add an item

An item is **a model and a data entry**. If you're writing code for one particular item, stop: extend the system so the next one needs none.

1. **Size.** Small, one hand or two hands? Real size times 1.5. See the table in the [design bible](../../../docs/design/design-bible.md#size-classes-rule-checked).
2. **Style.** Voxels, 1/16 m, flat colors, from about 1500 to 1750. A modern gun becomes a flintlock; a grenade launcher becomes a hand mortar.
3. **Model.** Add a maker to `art/models/items.py` and list it in `build_all()`. Lay it flat, length along X, origin under its middle. Reuse the colors at the top of the file.
4. **Class.** Add `"item_NAME": "item_small"` (or the right class) under `"models"` in `art/sizes.json`.
5. **Data.** Add an entry to `game/data/items.json`: name, category, weight, stack, model, about. The id is permanent, because saves use it. Compare weights with the items already there.
6. **Build and look.** `python art/build.py`, `python tools/turntable.py`, then `python tools/check_models.py --chart`. Open `art/previews/item_NAME.gif` and `out/size-chart.png`. Does it look right beside the pirate and the other items? Commit the GIF and the gallery, and add any new look, color or rule to the [art bible](../../../docs/design/art-bible.md).
7. **Prove it.** `python tools/test.py items check_models` and `python -m unittest art/test_art.py`. Then start the game, take it from the hold, carry it and drop it.

**Food and drink** can do something: add what one holds in liters, such as `"holds": {"rum": 0.33}`, as the `game-systems` skill explains. Players use what's in hand with F.

**Guns** fire with a left click: add an entry under the item's name to `game/data/guns.json`. Pellets, spread, range, bounce, blast, push, kick and reload are all numbers there, so a new gun needs no code. `game/guns/gun_kind.gd` says what each means.

**A tool that digs** needs `"dig_seconds": 0.28`, the time for each block. Nothing else: a better shovel is a faster entry.

**What land is made of** is an item too: `"ground": {"surfaces": ["sand"], "look": "dug_sand", "sound": "dig_soft"}`. Digging gives it and piling up uses it. Every `IslandGenerator.Surface` must be in exactly one item, or the game won't start.

Other categories can't be used yet: build that for the whole category, not for your item. `game.hands.held_by(player)` says what anyone holds.
