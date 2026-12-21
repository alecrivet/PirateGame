extends TestCase

## How far around the camera the squares are checked one by one: the first two rings and the seam between them.
const CHECKED: int = Ocean.HALF * 2

var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func before_each() -> void:
	_random.seed = 5


func _eye() -> Vector3:
	return Vector3(_random.randf_range(-3000, 3000), _random.randf_range(0, 40), _random.randf_range(-3000, 3000))


func _ocean_at(eye: Vector3) -> Ocean:
	var ocean: Ocean = Ocean.new()
	add_child(ocean)
	ocean.show_at(12.0, eye)
	return ocean


func _rings(ocean: Ocean) -> Array[MeshInstance3D]:
	var rings: Array[MeshInstance3D] = []
	for child: Node in ocean.get_children().slice(0, Ocean.RINGS):
		rings.append(child as MeshInstance3D)
	return rings


func test_moves_in_whole_meters() -> void:
	for ring: int in Ocean.RINGS:
		var square: float = Ocean.square_size(ring)
		for i: int in 200:
			var eye: Vector3 = _eye()
			var place: Vector2 = Ocean.ring_place(ring, eye)
			equal(place, place.snappedf(square * 2.0), "ring %d sits on its own grid" % ring)
			check(absf(place.x - eye.x) <= square * 2.0 and absf(place.y - eye.z) <= square * 2.0,
					"ring %d is at %s, far from the camera at %s" % [ring, place, eye])


func test_small_camera_moves_leave_the_water_in_place() -> void:
	for ring: int in Ocean.RINGS:
		equal(Ocean.ring_place(ring, Vector3(0.1, 2, -0.1)), Ocean.ring_place(ring, Vector3(1.9, 9, -1.9)),
				"ring %d" % ring)


func test_reaches_past_what_a_camera_can_see() -> void:
	var last: int = Ocean.RINGS - 1
	check((Ocean.HALF - 2) * Ocean.square_size(last) > 4000.0, "only reaches %s m" % (Ocean.HALF * Ocean.square_size(last)))


## Every square meter near the camera is covered once, and every pair of neighboring squares has a wall between
## them, including where small squares meet big ones. Together that means no holes at any wave height.
func test_no_gaps_or_overlaps() -> void:
	for corner: Vector2 in [Vector2(0, 0), Vector2(2, 0), Vector2(0, 2), Vector2(2, 2)]:
		var eye: Vector3 = Vector3(-37.5 + corner.x, 2.0, 1200.5 + corner.y)
		var ocean: Ocean = _ocean_at(eye)
		# Center of the square covering each square meter, and the walls standing on each meter of edge.
		var tops: Dictionary[Vector2i, Vector2] = {}
		var walls: Dictionary[Vector4i, Vector4] = {}
		var doubled: int = 0
		for ring: MeshInstance3D in _rings(ocean).slice(0, 2):
			doubled += _collect(ring, tops, walls)
		equal(doubled, 0, "places covered twice")
		var holes: int = 0
		var missing: int = 0
		var middle: Vector2i = Vector2i(Ocean.ring_place(1, eye))
		for x: int in range(middle.x - CHECKED, middle.x + CHECKED):
			for z: int in range(middle.y - CHECKED, middle.y + CHECKED):
				var here: Vector2i = Vector2i(x, z)
				if not tops.has(here):
					holes += 1
					continue
				for next: Vector2i in [here + Vector2i.RIGHT, here + Vector2i.DOWN]:
					if not tops.has(next) or tops[next] == tops[here]:
						continue
					var wall: Vector4 = walls.get(Vector4i(here.x, here.y, next.x, next.y), Vector4.ZERO)
					if wall != Vector4(tops[here].x, tops[here].y, tops[next].x, tops[next].y):
						missing += 1
		equal(holes, 0, "square meters without water")
		equal(missing, 0, "neighbors without the right wall between them")
		ocean.free()


## Reads a ring's triangles back in world meters. Returns how many places were already taken.
func _collect(ring: MeshInstance3D, tops: Dictionary[Vector2i, Vector2], walls: Dictionary[Vector4i, Vector4]) -> int:
	var doubled: int = 0
	var arrays: Array = ring.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var owns: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var others: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var size: float = ring.scale.x
	var place: Vector2 = Vector2(ring.position.x, ring.position.z)
	var seen: Dictionary[Vector2, bool] = {}
	for i: int in points.size():
		var own: Vector2 = owns[i] * size + place
		var other: Vector2 = others[i] * size + place
		if own == other:
			if not seen.has(own):
				seen[own] = true
				var corner: Vector2i = Vector2i((own - Vector2.ONE * size / 2.0).round())
				for x: int in int(size):
					for z: int in int(size):
						doubled += 1 if tops.has(corner + Vector2i(x, z)) else 0
						tops[corner + Vector2i(x, z)] = own
	# Walls are stored four corners at a time: two on one square's edge, then two on its neighbor's.
	var first: int = 0
	while first < points.size():
		if owns[first] == others[first]:
			first += 1
			continue
		var from: Vector2 = Vector2(points[first].x, points[first].z) * size + place
		var to: Vector2 = Vector2(points[first + 1].x, points[first + 1].z) * size + place
		var own: Vector2 = owns[first] * size + place
		var other: Vector2 = others[first] * size + place
		var along: Vector2 = (to - from).abs() / from.distance_to(to)
		var start: Vector2 = from.min(to)
		for meter: int in int(from.distance_to(to)):
			var after: Vector2 = start + along * (meter + 0.5) + Vector2(along.y, along.x) * 0.5
			var before: Vector2 = after - Vector2(along.y, along.x)
			var a: Vector2i = Vector2i(before.floor())
			var b: Vector2i = Vector2i(after.floor())
			var key: Vector4i = Vector4i(a.x, a.y, b.x, b.y)
			var forward: bool = (other - own).dot(Vector2(along.y, along.x)) > 0.0
			doubled += 1 if walls.has(key) else 0
			walls[key] = Vector4(own.x, own.y, other.x, other.y) if forward else Vector4(other.x, other.y, own.x, own.y)
		first += 4
	return doubled


func test_every_ring_fits_around_the_one_inside_it() -> void:
	var ocean: Ocean = Ocean.new()
	add_child(ocean)
	for i: int in 100:
		ocean.show_at(0.0, _eye())
		var rings: Array[MeshInstance3D] = _rings(ocean)
		for ring: int in range(1, rings.size()):
			var square: float = Ocean.square_size(ring)
			var gap: Vector3 = (rings[ring - 1].position - rings[ring].position) / square
			var hole: Vector2i = Vector2i(roundi(gap.x), roundi(gap.z))
			equal(Vector2(hole), Vector2(gap.x, gap.z), "ring %d is off by part of a square" % ring)
			check(rings[ring].mesh == ocean.ring_mesh(hole), "ring %d has its hole in the wrong place" % ring)
	ocean.free()


func test_sheet_lies_under_every_wave_and_hides_under_water() -> void:
	var lowest: float = 0.0
	for wave: Vector4 in WaveField.shader_waves(0.0):
		lowest -= wave.z
	var ocean: Ocean = _ocean_at(Vector3(300, 2, 300))
	var sheet: MeshInstance3D = ocean.get_child(Ocean.RINGS) as MeshInstance3D
	check(sheet.position.y < lowest, "sheet at %s, lowest wave at %s" % [sheet.position.y, lowest])
	check(-lowest < Ocean.WAVE_ROOM, "waves fit inside the room left for them")
	check(sheet.visible, "seen from above")
	ocean.show_at(12.0, Vector3(300, -2, 300))
	check(not sheet.visible, "hidden from below")
	ocean.free()


func test_follows_the_clock_it_is_given() -> void:
	var camera: Camera3D = Camera3D.new()
	add_child(camera)
	camera.position = Vector3(500, 3, -700)
	camera.make_current()
	var net: Session = Session.new()
	add_child(net)
	var clock: NetClock = NetClock.new()
	clock.net = net
	clock.read_local = func() -> float: return 42.0
	add_child(clock)
	var ocean: Ocean = Ocean.new()
	ocean.clock = clock
	add_child(ocean)
	await get_tree().process_frame
	await get_tree().process_frame
	equal(ocean.material.get_shader_parameter(&"waves"), WaveField.shader_waves(clock.render_time()), "waves drawn")
	equal(_rings(ocean)[0].position, Vector3(500, 0, -700), "nearest water")
	for node: Node in [ocean, clock, net, camera]:
		node.queue_free()


func test_takes_its_colors_from_the_sea_around_the_camera() -> void:
	var world: World = World.new()
	var ocean: Ocean = Ocean.new()
	ocean.sea = world.sea
	add_child(ocean)
	for eye: Vector3 in [Vector3(300, 5, 300), Vector3(5000, 5, -2000)]:
		ocean.show_at(12.0, eye)
		while ocean.is_in_group(&"loading"):
			OS.delay_msec(1)
			ocean.show_at(12.0, eye)
		for title: String in ["near", "far"]:
			var chart: Vector3 = ocean.material.get_shader_parameter(title + "_chart")
			check(Rect2(chart.x, chart.y, chart.z, chart.z).grow(chart.z * -0.4).has_point(Vector2(eye.x, eye.z)),
					"%s chart at %s is not around %s" % [title, chart, eye])
			equal(ocean.material.get_shader_parameter(title + "_colors"), ocean.charts[title].texture, title + " colors")
	ocean.free()
	world.free()
