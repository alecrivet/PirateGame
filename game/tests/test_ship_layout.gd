extends TestCase

var _layout: ShipLayout = ShipLayout.load_file("res://ships/sloop_layout.json")


func test_reads_the_sloop() -> void:
	check(_layout.boxes.size() > 10, "has boxes")
	near(_layout.draft, 1.5, 0.001, "draft")
	equal(_layout.hold_slots, 32, "room in the hold")
	for point: StringName in [&"wheel", &"sail", &"anchor", &"ladder_bottom", &"ladder_top", &"spawn", &"hatch"]:
		check(_layout.points.has(point), "has " + point)


func test_swimmer_is_pushed_out_of_the_hull() -> void:
	for start: Vector3 in [Vector3(0, -1, 0), Vector3(2, -0.5, 3), Vector3(-1, 0, -5), Vector3(0, -1, 6.6)]:
		var moved: Vector3 = _layout.push_outside(start, 0.3)
		equal(moved.y, start.y, "height unchanged")
		check(not Geometry2D.is_point_in_polygon(Vector2(moved.x, moved.z), _layout.outline), "%s ended outside at %s" % [start, moved])
		check(_layout.push_outside(moved, 0.29).distance_to(moved) < 0.001, "stays put once outside")


func test_swimmer_far_away_or_below_is_left_alone() -> void:
	for start: Vector3 in [Vector3(5, 0, 0), Vector3(0, -4, 0), Vector3(0, 0, 9)]:
		equal(_layout.push_outside(start, 0.3), start, "untouched")
