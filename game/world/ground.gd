class_name Ground
extends Node3D
## The land, as the rest of the game sees it. FlatGround is a stand-in for testing;
## the real World extends this too, by overriding the methods marked "Override".

const DOCK_WIDTH: float = 4.0
const DOCK_LENGTH: float = 16.0
## Gap between the dock and a ship at its berth: an easy hop.
const BERTH_GAP: float = 0.6

## Anything else ships must stay out of, seen from above in the dock's own space.
var obstacles: Array[Rect2] = []

## The biomes of the sea around it.
var sea: SeaBiomes = SeaBiomes.plain()


## Override. Middle of the dock's shore end, on its top surface, with -Z pointing out to sea.
func dock_transform() -> Transform3D:
	return Transform3D.IDENTITY


## Override. True where the seabed or land rises above -draft.
func is_land(_point: Vector2, _draft: float) -> bool:
	return false


## Override. Keep land loaded around all of these places at once.
func set_anchors(_positions: Array[Vector3]) -> void:
	pass


## Override. Whether anything stands on the land, such as palms. Cheap to call every frame.
func show_island_props(_wanted: bool) -> void:
	pass


## Override. True once a player can stand here without falling through.
func is_ready_at(_position: Vector3) -> bool:
	return true


## True where a ship can't float, counting the dock.
func is_blocked(point: Vector2, draft: float) -> bool:
	var dock: Vector3 = dock_transform().affine_inverse() * Vector3(point.x, dock_transform().origin.y, point.y)
	if absf(dock.x) <= DOCK_WIDTH / 2.0 and dock.z <= 0.0 and dock.z >= -DOCK_LENGTH:
		return true
	for area: Rect2 in obstacles:
		if area.has_point(Vector2(dock.x, dock.z)):
			return true
	return is_land(point, draft)


## Where new players stand, facing the sea.
func dock_spawn() -> Transform3D:
	return dock_transform() * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, -6.0))


func bell_position() -> Vector3:
	return dock_transform() * Vector3(1.6, 0.0, -14.0)


## Middle of a ship tied up on the left of the dock, pointing out to sea.
func berth_position(ship_width: float) -> Vector2:
	var at: Vector3 = dock_transform() * Vector3(-(DOCK_WIDTH + ship_width) / 2.0 - BERTH_GAP, 0.0, -10.0)
	return Vector2(at.x, at.z)


func berth_heading() -> float:
	var out: Vector3 = -dock_transform().basis.z
	return atan2(out.x, -out.z)


## What's here to point at, seen along a line. The real World adds islands and what stands in the sea.
func sights(_from: Vector3, _way: Vector3) -> Array[Sight]:
	return [Sight.new("Bell", bell_position() + Vector3.UP * 1.6, 0.5)]


## What people would call this spot, or "".
func name_at(place: Vector3) -> String:
	var dock: Vector3 = dock_transform().affine_inverse() * place
	var on_dock: bool = absf(dock.x) <= DOCK_WIDTH / 2.0 and dock.z <= 0.0 and dock.z >= -DOCK_LENGTH and dock.y > -0.5
	return "Dock" if on_dock else ""


## Adds the dock's model and solid parts. Call once dock_transform() is known.
func add_dock() -> void:
	var dock: StaticBody3D = StaticBody3D.new()
	dock.transform = dock_transform()
	dock.add_child(VoxelModels.create(&"dock"))
	_add_box(dock, Vector3(DOCK_WIDTH, 0.5, DOCK_LENGTH), Vector3(0.0, -0.25, -DOCK_LENGTH / 2.0))
	_add_box(dock, Vector3(0.3, 2.0, 0.3), Vector3(1.6, 1.0, -14.0))
	add_child(dock)


func _add_box(body: StaticBody3D, size: Vector3, center: Vector3) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = box
	shape.position = center
	body.add_child(shape)
