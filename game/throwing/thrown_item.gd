class_name ThrownItem
extends Node3D
## An item in the air. Every PC flies its own copy, to draw it; only the host's copy counts.

const SPIN: float = 9.0

var number: int
var thrower: int
var stack: ItemStack
var flight: Pellet


func _init(id: int, who: int, what: ItemStack, from: Vector3, velocity: Vector3) -> void:
	number = id
	thrower = who
	stack = what
	# It flies by the same rules as a shot that neither bounces nor bursts.
	var rules: GunKind = GunKind.new()
	rules.id = what.kind
	rules.drop = Tuning.number("throwing.drop")
	rules.range = INF
	flight = Pellet.new(rules, from, velocity)
	add_child(VoxelModels.create(ItemCatalog.kind(what.kind).model))
	draw()


func draw() -> void:
	var late: float = Engine.get_physics_interpolation_fraction() * Pellet.STEP if flight.end == Pellet.End.FLYING else 0.0
	position = flight.position + flight.velocity * late
	rotation = Vector3(-(flight.age + late) * SPIN, number * 2.4, 0.0)
