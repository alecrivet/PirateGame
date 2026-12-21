---
name: prefabs
description: Reusable game objects and how code is structured. Use when adding a new kind of thing (item, building piece, prop, enemy, ship), when choosing between nodes, components, inheritance or ECS, or when code hard-codes one specific object.
---

# Prefabs and structure

1. Split every thing into **state** (plain data), **rules** (plain class) and **node** (only draws). `ShipState`, `SailModel` and `Ship` are the example.
2. Build from parts, not deep inheritance. No ECS.
3. Something placed more than once is a prefab: a text `.tscn` plus its numbers in JSON, in `game/prefabs/KIND/`.
4. Refer to it by kind in saves and messages, never by path.

The prefab system isn't built yet. If your task needs it, build the small version described in the architecture page first, starting with barrel and crate, as its own pull request.

Read more only if you need it: [prefab layout, sockets, the ECS decision](../../../docs/design/architecture.md), [grid and sizes](../../../docs/design/metrics.md).
