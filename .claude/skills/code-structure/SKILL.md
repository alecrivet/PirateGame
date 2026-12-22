---
name: code-structure
description: Where code goes and how it's shared, so the game doesn't fill up with copies. Use BEFORE writing a new function, file or helper, when about to copy or paste code or follow an existing file as a pattern, when adding to a big file such as game.gd, main.gd or item_world.gd, and when tools/test_copies.py fails.
---

# Sharing code

**Agents copy what they see.** One copy becomes twelve. Find what exists and use it.

## Look before you write

Search for the Godot class or the word you'd use (`BoxShape3D`, `JSON.new`). Systems with a whole job, such as conditions or items, are in [one system for each job](../../../docs/design/architecture.md#one-system-for-each-job). The small helpers:

| I need to... | Use |
|-|-|
| Read a catalog, a JSON file of named entries | `CatalogFile.read` and `problem`, below |
| Read a number that can be tuned | `Tuning.number("ship.max_speed")` |
| Read a command-line option | `Options.has`, `text`, `number`, `vector` |
| Show a model from `art/` | `VoxelModels.create(&"dock")` |
| Make a prop solid from its boxes | `SolidShape.load_file(path).add_to(body)` |
| Make particles | `EffectCatalog.create(id)` |
| Build a menu or label | `Look.theme()`, `Look.label`, `Look.button`, `Look.column` |
| Hold or free the mouse | `MouseGrab` |
| Find the closest named point in reach | `Interaction.nearest(position, points, reach)` |
| Turn a player's state into a world position | `game.world_place(state)` |
| Know the shared time, or the sea's height | `game.clock`, `WaveField.height(xz, time)` |
| Smooth updates that arrive a few times a second | `SnapshotBuffer` |
| Test whole games, networking or movement | extend `GameTestCase`, `NetTestCase` or `MotorTestCase` |
| Run Godot from a Python tool | `tools/godot.py` |
| Write a PNG, a model or a `.glb` | `tools/png.py`, `art/voxel.py`, `art/glb.py` |
| Read or draw a `.glb` without Godot | `check_models.Model`, `fill` and `screen_color` |

Wrote a helper that others will need? Add a row.

## When to share

**At the second real copy, not before.** Real means a fix to one would have to be made in the other. Three similar lines are fine. Don't build a base class, framework or options for a user that doesn't exist yet. Prefer a `static func` in the class that owns the subject over a new `Utils` file.

## Where new code goes

**A feature gets its own file, and one line to hook it in.** `game.gd`, `main.gd` and `item_world.gd` are where every branch collides.

- Something in every game: a node in its own folder that takes the game, `add_child(CreatureWorld.new(self))` in `Game._init`. It connects itself to `game.net.joined`, `left`, `player_added` or `game.drawn`, and keeps its own `@rpc` messages. `PlayerEffects`, `Gunnery` and `DebugTable` do the same.
- A screen: its own file in `game/ui/`, added in `main.gd`'s `_ready`.
- Something that happens to items: call `ItemWorld` (`lay`, `take_away`, `break_open`) from your file.
- A simulator scenario or a test: a new file, picked up by its name.

## When a file is too big

**Past about 300 lines, don't add a new job to it.** Split by job, never into "part 2": move out what has its own state or could be tested alone, as rules (plain class) apart from the node. `item_world.gd` passed 500 by also holding where dropped things land and what breaking does. Either could be its own file. Move a shared file in its own small pull request, and say so in chat first.

## Example: before and after

`ground.gd` has `_add_box` and `debug_table.gd` has `_make_solid`: the same six lines under two names, so searching for one never finds the other.

```gdscript
# after: one, in the class about solid boxes, used by both
static func add_box(body: StaticBody3D, size: Vector3, center: Vector3) -> void:  # SolidShape
```

It isn't moved yet. Whoever next changes either file should do it.

## The copy check

`tools/test_copies.py` fails on six or more meaningful lines that appear twice, even with different comments, indentation or strings.

1. Move the lines into one function or file and call it from both places. If the other place is on someone's branch, say so in chat.
2. Never add to `KNOWN`, and don't reword or reorder lines to slip past.
3. Removed a known copy? Delete the files it names from `KNOWN`.

## A new catalog

**The biggest known copy is the JSON catalog.** Don't copy an old one: use `CatalogFile` (`game/data/catalog_file.gd`).

```gdscript
const PATH: String = "res://data/hats.json"

static func kinds() -> Dictionary[StringName, HatKind]:
	if _kinds.is_empty():
		var text: String = CatalogFile.read(PATH, "Hats", check_text)  # "" means it's wrong, and the game is stopping
		if text != "":
			_kinds = parse(text)
	return _kinds

static func check_text(text: String) -> String:
	return CatalogFile.problem(PATH, "named hats", text, _problem)

## Continues a sentence that starts with the hat's name.
static func _problem(id: String, hat: Variant) -> String:
```

`CreatureCatalog` and `Dials` do this. The older ones move over a few at a time, keeping their error messages (tests check them).
