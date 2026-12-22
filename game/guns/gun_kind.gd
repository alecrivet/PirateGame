class_name GunKind
extends RefCounted
## How one kind of gun shoots. Described in data/guns.json, under the same name as its item.

var id: StringName
## How many fly out at once.
var pellets: int
## Meters across, as drawn.
var size: float
## Degrees each may stray from where you aim.
var spread: float
## Meters per second.
var speed: float
## How hard flying pellets are pulled down, in m/s².
var drop: float
## Pellets are gone after this many meters.
var range: float
## Seconds until a pellet bursts, or 0 if it only counts when it hits.
var fuse: float
## Share of its speed a pellet keeps when it bounces, or 0 if it stops.
var bounce: float
## Radius of the burst in meters, or 0 if it doesn't burst.
var blast: float
## Speed given to whoever is hit by one pellet, or stands in the middle of a burst.
var push: float
## What one pellet, or the middle of a burst, pours into whoever it hits: liters by place, then substance.
var hit: Dictionary = {}
## Speed given to whoever fires.
var kick: float
## Seconds before the next shot.
var reload: float
## In assets/sounds.
var sound: String
