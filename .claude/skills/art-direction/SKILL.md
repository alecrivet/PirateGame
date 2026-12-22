---
name: art-direction
description: Look, color, lighting, scale and voxel models. Use when making or changing a model, material, shader, sky, light, fog, effect or anything else players see, or when choosing dimensions for one.
---

# Art direction

1. Size it from the player, using its class in the [design bible](../../../docs/design/design-bible.md#size-classes-rule-checked). Every model needs a class in `art/sizes.json`.
2. Voxels: characters and small props 1/16 m, trees, rocks and building pieces 1/8 m, ships 1/4 m, terrain 1 m.
3. Outline first, few colors, no texture. Use the palette in the art bible.
4. Voxels only, with a flat color each. No smooth or textured models, and nothing newer than about 1750.
5. Warm light means safe. At night: sea darkest, then land, then players, then lamps.

## Do it

1. Edit the script in `art/models/`, never the `.glb`.
2. `python art/build.py`, then `python tools/turntable.py`. **Open `art/previews/NAME.gif` and look**, and commit it.
3. `python tools/check_models.py --chart`, then open `out/size-chart.png` to see it beside everything else.
4. Look at it in the game at 8:00, 18:00 and 0:00.
5. A new look, color or rule goes into the [art bible](../../../docs/design/art-bible.md) in the same pull request.
6. Never commit pictures from other games. Link to them.

Read more only if you need it: [palette, lighting, references, checklist](../../../docs/design/art-bible.md).
