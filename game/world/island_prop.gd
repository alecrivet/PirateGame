class_name IslandProp
extends RefCounted
## One rule for what stands on a kind of island, such as palms on its low ground.

## assets/models/<model>.glb
var model: StringName = &""
## One of IslandGenerator.Surface.
var on: int = 0
## How likely it is in each square of IslandGenerator.PROP_CELL meters, from 0 to 1.
var chance: float
## Only where the ground is at least this many meters above the sea.
var above: float
## Only where no neighboring block is lower, for things wider than one block.
var level: bool
