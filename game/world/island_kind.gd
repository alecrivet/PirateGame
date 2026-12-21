class_name IslandKind
extends RefCounted
## One kind of island: where in the world it grows, its outline, colors, props and names.
## Read from data/islands.json by IslandCatalog, which checks every value.

var id: StringName = &""

# ---- Where it grows ----
## Compass direction from the middle of the world, in degrees: 0 is north (-Z), 90 is east (+X).
var bearing: float
## Degrees to each side of that. 180 is all around.
var spread: float
## Meters from the middle of the world.
var from: float
var to: float
## How often it's picked, next to the others that grow in the same place.
var share: float
## Radius in meters.
var smallest: float
var largest: float
## Every world has at least one with this radius or more. 0 is no promise.
var promised: float

# ---- Its outline ----
## Height for each meter of radius.
var peak: float
## How far in from the coast the top is, as a share of the radius.
var climb: float
## Meters from the water to the top of the beach.
var beach: float
## How far bays cut in, as a share of the radius.
var bays: float
## The same for long, narrow inlets.
var inlets: float
## 0 is round, 1 is all sharp ridges.
var ridges: float
## 1 has a gentle coast on one side and a cliff on the other.
var lopsided: float
## Flat steps with cliffs between. 0 is a smooth slope.
var terraces: float
## 1 joins the terraces into one ramp that winds up to the top.
var spiral: float
## Water in the middle, as a share of the radius.
var lagoon: float
## Width in meters of a channel from the open sea to the middle.
var gate: float
## Height in meters of small hills.
var bumps: float
## The high ground starts at this share of the peak.
var high: float

# ---- How it looks ----
## For each IslandGenerator.Surface, the color of the top block and of what's under it.
var tops: Array[Color] = []
var below: Array[Color] = []
var props: Array[IslandProp] = []
var first_names: PackedStringArray = []
var last_names: PackedStringArray = []


## Whether it can grow at this place, measured from the middle of the world.
func grows_at(place: Vector2) -> bool:
	# Rounded, so nothing falls between two kinds that meet at a border.
	var away: float = roundf(place.length())
	if away < from or away > to:
		return false
	var toward: float = rad_to_deg(atan2(place.x, -place.y))
	return absf(wrapf(toward - bearing, -180.0, 180.0)) <= spread + 0.01
