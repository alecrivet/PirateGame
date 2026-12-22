class_name EmoteKind
extends RefCounted
## One emote: how a pirate moves, and for how long. Described in data/emotes.json.

## Permanent: what players have unlocked will refer to it.
var id: StringName
var title: String
## In assets/sounds, or "" for none.
var sound: String
## Goes on until the player moves, over and over. The others happen once.
var stays: bool
## How long it takes, once.
var seconds: float
## When each pose is reached, and the poses: degrees for each of PirateVisual.PARTS.
var times: PackedFloat32Array = []
var poses: Array[Dictionary] = []


## How the pirate stands this long after it began.
func pose_at(time: float) -> Dictionary[StringName, Vector3]:
	var at: float = fposmod(time, seconds) if stays else clampf(time, 0.0, seconds)
	var next: int = 0
	while next < times.size() and times[next] <= at:
		next += 1
	var before: int = maxi(next - 1, 0)
	next = mini(next, times.size() - 1)
	var weight: float = 0.0 if next == before else inverse_lerp(times[before], times[next], at)
	var pose: Dictionary[StringName, Vector3] = {}
	for part: StringName in poses[before]:
		pose[part] = (poses[before][part] as Vector3).lerp(poses[next][part], weight)
	return pose
