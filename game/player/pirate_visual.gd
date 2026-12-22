class_name PirateVisual
extends Node3D
## The pirate everyone sees: moves its parts to match what the player is doing.

const COATS: Array[Color] = [
	Color("c0392b"), Color("2471a3"), Color("229954"), Color("d4ac0d"), Color("7d3c98"),
	Color("e67e22"), Color("17a2a2"), Color("f0f0f0"), Color("2c2c34"), Color("e58fb1"),
]
const STRIDE: float = 2.2
## Where a gun is held, in front of the chest, and any other item, in the fist of a hanging arm.
const GUN_PLACE: Vector3 = Vector3(0.3, 1.2, -0.5)
const FIST: Vector3 = Vector3(0.0, -0.5, -0.2)
## Items lie on their side along +X. This points them ahead, right side up.
const UPRIGHT: Vector3 = Vector3(-PI / 2.0, PI / 2.0, 0.0)
const RECOIL: float = 0.35

var _body: Node3D
var _head: Node3D
var _arm_left: Node3D
var _arm_right: Node3D
var _leg_left: Node3D
var _leg_right: Node3D
var _coat: ShaderMaterial = ShaderMaterial.new()
var _phase: float = 0.0
var _time: float = 0.0
var _item: Node3D = null
var _item_kind: StringName = &""
var _has_gun: bool = false
var _kicked: float = 0.0
var _posed_arms: Vector2 = Vector2.ZERO
var _posed_for: float = 0.0


func _init() -> void:
	var model: Node3D = VoxelModels.create(&"pirate")
	add_child(model)
	_coat.shader = preload("res://player/coat.gdshader")
	VoxelModels.paint(model, _coat)
	_body = model.find_child("Body", true, false)
	_head = model.find_child("Head", true, false)
	_arm_left = model.find_child("ArmL", true, false)
	_arm_right = model.find_child("ArmR", true, false)
	_leg_left = model.find_child("LegL", true, false)
	_leg_right = model.find_child("LegR", true, false)
	set_color_index(0)


func set_color_index(index: int) -> void:
	_coat.set_shader_parameter(&"coat", COATS[posmod(index, COATS.size())])


## Puts an item in the pirate's hands, or empties them with &"".
func hold(kind: StringName) -> void:
	if kind == _item_kind:
		return
	_item_kind = kind
	if _item != null:
		_item.queue_free()
		_item = null
	_has_gun = GunCatalog.kind(kind) != null
	if kind == &"":
		return
	_item = VoxelModels.create(ItemCatalog.kind(kind).model)
	_item.basis = Basis(Vector3.UP, UPRIGHT.y) * Basis(Vector3.RIGHT, UPRIGHT.x)
	if _has_gun:
		add_child(_item)
	else:
		_item.position = FIST
		_arm_right.add_child(_item)


## The gun jumps back.
func recoil() -> void:
	_kicked = RECOIL


## Holds the arms like this for a moment, whatever else they were doing.
func pose_arms(arms: Vector2, seconds: float) -> void:
	_posed_arms = arms
	_posed_for = seconds


func show_state(mode: PlayerMotor.Mode, speed: float, on_ground: bool, delta: float, steering: bool = false) -> void:
	_time += delta
	_phase = fmod(_phase + speed * STRIDE * delta, TAU)
	var swing: float = sin(_phase) * clampf(speed / 7.0, 0.0, 1.0)
	var lean: float = 0.0
	var arms: Vector2 = Vector2(-swing, swing) * 1.1
	var legs: Vector2 = Vector2(swing, -swing) * 1.1
	if mode == PlayerMotor.Mode.SWIM:
		lean = -1.1 * clampf(speed / 2.0, 0.0, 1.0)
		var stroke: float = sin(_time * 5.0)
		arms = Vector2(1.6 + stroke * 0.9, 1.6 - stroke * 0.9)
		legs = Vector2(stroke, -stroke) * 0.5
	elif mode == PlayerMotor.Mode.LADDER:
		var pull: float = sin(_time * 7.0)
		arms = Vector2(2.4 + pull * 0.5, 2.4 - pull * 0.5)
		legs = Vector2(0.4 - pull * 0.4, 0.4 + pull * 0.4)
	elif steering:
		arms = Vector2(1.3, 1.3)
	elif not on_ground:
		arms = Vector2(2.6, 2.6)
		legs = Vector2(0.5, -0.3)
	var busy: bool = steering or mode == PlayerMotor.Mode.LADDER
	if _has_gun and not busy:
		arms = Vector2(1.45, 1.35)
	if _posed_for > 0.0:
		_posed_for -= delta
		if not busy:
			arms = _posed_arms
	if _item != null:
		_item.visible = not busy
		if _has_gun:
			_kicked = move_toward(_kicked, 0.0, delta * 1.5)
			_item.position = GUN_PLACE + Vector3(0.0, _kicked * 0.4, _kicked)
	var ease_in: float = 1.0 - exp(-delta * 16.0)
	_arm_left.rotation.x = lerpf(_arm_left.rotation.x, arms.x, ease_in)
	_arm_right.rotation.x = lerpf(_arm_right.rotation.x, arms.y, ease_in)
	_leg_left.rotation.x = lerpf(_leg_left.rotation.x, legs.x, ease_in)
	_leg_right.rotation.x = lerpf(_leg_right.rotation.x, legs.y, ease_in)
	_head.rotation.x = lerpf(_head.rotation.x, -lean * 0.8, ease_in)
	_body.rotation.z = sin(_time * 1.7) * 0.01
	rotation.x = lerpf(rotation.x, lean, ease_in)
