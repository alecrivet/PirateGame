---
name: ai-navigation
description: Enemies, animals, crew, enemy ships and test robots, including navmesh, pathfinding, steering, ray or lidar sensing, stuck detection and telemetry. Use when something must move or decide by itself, or when working out why a bot misbehaved.
---

# AI and navigation

1. **Sense, think, act**, kept apart. Act through `MoveInput`, the same as a player. Never set a position.
2. Land uses a navmesh per chunk, ships a navmesh in the still deck copy, and the sea a depth grid plus steering.
3. Set `agent_max_climb` to 1.0. Godot's default of 0.25 breaks our 1 m blocks into dozens of islands.
4. A path avoids walls. A fan of rays ("lidar") avoids what the path doesn't know about.
5. Detect being stuck from the first day, and log it.
6. Speeds, notice distances and attack warnings come from the [design bible](../../../docs/design/design-bible.md#speeds-rule).
7. The host runs AI near every player, not around one place.

## Prove it

Run many seeds headless, find the worst, and replay only that one with telemetry. Fix it, and keep that seed as a test. Don't judge AI by watching it once.

If a path comes back empty in a test, wait a few physics frames: the navigation map isn't ready on the first.

Read more only if you need it: [settings, measurements, sensors, scoring, log format, limits](../../../docs/design/ai.md).
