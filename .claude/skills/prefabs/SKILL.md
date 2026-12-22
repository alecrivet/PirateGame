---
name: prefabs
description: Add things that stand in the world - props, furniture, building pieces, docks, chests, creatures, ships - using the one structure this game has. Use when adding a new kind of thing, before creating any new system, manager or base class, or when code hard-codes one specific object.
---

# Prefabs and structure

**The structure is decided: don't pick another or mix in a second.** Data entry, plain state, plain rules, and a Godot node that draws. Look in the [one system for each job](../../../docs/design/architecture.md#one-system-for-each-job) table before creating anything that manages anything.

For things players carry, use `add-item` instead.

**Does it only stand there and get bumped into?** Then it's a prop: a one-part model and an entry in `game/data/props.json`, as `prop_catalog.gd` explains. `PropGroup` draws any list of spots.

1. **Size and speed first.** Pick its class and numbers from the [design bible](../../../docs/design/design-bible.md). A building piece must fit the 2 x 3 m grid.
2. **Model.** A script in `art/models/`, listed in `art/build.py`, with its class in `art/sizes.json`. Then `python art/build.py`, `python tools/check_models.py` and `python tools/turntable.py`. Look at `art/previews/NAME.gif` and commit it with the gallery. A new look, color or rule goes into the [art bible](../../../docs/design/art-bible.md) in the same pull request.
3. **Split it** into state (plain data), rules (plain class) and node (only draws). `ShipState`, `SailModel` and `Ship` are the example. No ECS, no component framework, no class trees.
4. **Placed more than once?** Then it's a prefab: a text `.tscn` plus its numbers in JSON, in `game/prefabs/KIND/`. Saves and messages use the kind, never a path.
5. **Collision is a few boxes**, not the detailed model. No lips over 0.08 m where people walk.
6. **It's in the world by rule,** never at fixed coordinates.

The prefab system isn't built yet. If your task needs it, build the small version from the architecture page first, starting with barrel and crate, as its own pull request.

Read more only if you need it: [prefab layout, sockets, why it's built this way](../../../docs/design/architecture.md).
