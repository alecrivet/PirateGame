class_name ChunkGeometry
extends RefCounted
## The shape of one chunk, measured from its corner at sea level.

## For ArrayMesh.add_surface_from_arrays().
var arrays: Array = []
## The same triangles, three corners each, for ConcavePolygonShape3D.
var faces: PackedVector3Array = []
## What stands on it, in the world.
var props: Array[PropSpot] = []
