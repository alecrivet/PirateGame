class_name PlayerState
extends RefCounted
## What everyone else needs to know to draw a player.

var id: int = 0
## Shared game time this was true.
var time: float = 0.0
var mode: PlayerMotor.Mode = PlayerMotor.Mode.LAND
## The ship they're on, or -1.
var ship_id: int = -1
## Feet, relative to the ship when on one, otherwise in the world.
var position: Vector3 = Vector3.ZERO
## Which way they face, relative to the ship when on one.
var yaw: float = 0.0
var speed: float = 0.0
var airborne: bool = false
