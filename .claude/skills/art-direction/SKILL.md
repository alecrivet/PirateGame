---
name: art-direction
description: Look, color, lighting, scale and voxel models. Use when making or changing a model, material, shader, sky, light, fog, effect or anything else players see, or when choosing dimensions for one.
---

# Art direction

1. Size it from the player: 1.8 m tall, 0.6 m wide, jumps 1.25 m.
2. Voxels: characters and small props 1/16 m, trees, rocks and building pieces 1/8 m, ships 1/4 m, terrain 1 m.
3. Outline first, few colors, no texture. Use the palette in the art bible.
4. Warm light means safe. At night: sea darkest, then land, then players, then lamps.

## Do it

1. Edit the script in `art/models/`, never the `.glb`.
2. `python art/build.py`, then `python tools/preview.py NAME`. **Look at the picture.**
3. Check it beside the pirate, as a tiny image, and in the game at 8:00, 18:00 and 0:00.
4. Never commit pictures from other games. Link to them.

Read more only if you need it: [palette, lighting, references, checklist](../../../docs/design/art-bible.md), [every size and triangle budget](../../../docs/design/metrics.md).
