# Inventory and items: Plan

For issue #32. Design: `docs/superpowers/specs/2026-12-21-inventory-design.md`. Every task starts with failing tests.

### Task 1: Items and storage

**Files:** `game/data/items.json`, `game/data/inventory.json`, `game/items/item_kind.gd`, `item_catalog.gd`, `item_stack.gd`, `storage.gd`, `art/models/items.py`, `game/tests/test_items.gd`

**Interfaces:**
- `ItemCatalog.kind(id: StringName) -> ItemKind`, null if unknown; `ItemCatalog.check_text(text: String) -> String`, "" if fine.
- `ItemStack`: `kind: StringName`, `count: int`, `extras: Dictionary`.
- `Storage.new(size)`: `add(stack) -> int` (how many didn't fit), `take(slot, count) -> ItemStack`, `weight()`, `sort()`, `to_data()`, `load_data(data)`.
- `Storage.move(from, slot, to, to_slot, count) -> bool`, `Storage.send(from, slot, to) -> bool`.

- [x] Mistakes in the data name the item and what's wrong; every shipped item has a model.
- [x] Thousands of random moves, splits, merges and sorts leave every total unchanged.
- [x] Saving and loading gives back the same contents; an unknown item is skipped without losing the rest.

### Task 2: Sharing it between players

**Files:** `game/items/item_world.gd`, `dropped_item.gd`, `game/tests/test_item_world.gd`; small additions to `game.gd`, `interaction.gd`, `player_motor.gd`

**Interfaces:**
- `Game.items: ItemWorld`: `pack() -> Storage`, `hold(ship_id) -> Storage`, `drops`, signals `changed` and `hold_opened(ship_id)`.
- Requests: `move`, `send`, `sort`, `drop`, `pick_up`. `BACKPACK` (0) means your own backpack, and any other number is that ship's hold.

- [x] Two players grabbing one item: one gets it. Many random requests from three players keep every total.
- [x] Nobody reaches another backpack, or a hold they aren't standing at.
- [x] Late joiners see dropped items and the hold. Rejoining returns a backpack.
- [x] Drops stay put on a moving deck and float at sea. Too much weight slows walking.

### Task 3: Screens

**Files:** `game/ui/inventory_screen.gd`, `slot_view.gd`, `item_icons.gd`, `game/tests/test_inventory_screen.gd`; small additions to `main.gd`

- [x] The screens show what's stored, and dragging, sending, splitting and dropping ask for the right thing.
- [x] Walking away from the hatch closes the hold.
- [x] Screenshots: `python tools/shot.py out/hold.png --menu hold --with=host --with=spawn=sloop`

### Later

Chests and saving with #15, use and worn gear with #16, heavy cargo with #17.
