class_name DeckSections
extends RefCounted
## Cuts any ship's deck into pieces that can each be soaked, burned or slimed on their own.
## It works from the layout alone, so a new ship needs no code. The pieces are seen from above,
## in the ship's own x and z, and always come in the same order, so their numbers are permanent.


static func of(layout: ShipLayout, size: float) -> Array[Rect2]:
	var floors: Array[Rect2] = []
	var all: Rect2 = Rect2()
	for box: AABB in layout.boxes:
		if not is_equal_approx(box.end.y, layout.deck_height):
			continue
		var top: Rect2 = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		all = top if floors.is_empty() else all.merge(top)
		floors.append(top)
	var found: Array[Rect2] = []
	if floors.is_empty():
		return found
	var columns: int = maxi(ceili(all.size.x / size), 1)
	var rows: int = maxi(ceili(all.size.y / size), 1)
	var cell: Vector2 = all.size / Vector2(columns, rows)
	for row: int in rows:
		for column: int in columns:
			var piece: Rect2 = Rect2(all.position + cell * Vector2(column, row), cell)
			if floors.any(func(top: Rect2) -> bool: return top.has_point(piece.get_center())):
				found.append(piece)
	return found


## The section at this spot on the ship, or the nearest one. -1 if it's nowhere near the deck.
static func under(sections: Array[Rect2], local: Vector3) -> int:
	var at: Vector2 = Vector2(local.x, local.z)
	var best: int = -1
	var closest: float = INF
	for i: int in sections.size():
		if sections[i].has_point(at):
			return i
		var away: float = at.distance_to(sections[i].get_center())
		if away < closest and away <= sections[i].size.length():
			closest = away
			best = i
	return best


## The section's id as a thing.
static func id(ship_id: int, section: int) -> StringName:
	return StringName("ship/%d/deck/%d" % [ship_id, section])
